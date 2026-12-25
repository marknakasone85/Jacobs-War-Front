extends "res://scripts/line/place_airfield_house.gd"
## A watchtower: four posts, a platform with a parapet and a tin roof, and a flight of steps up the outside.
##   "stairs": ["E", "n"]     which side they're on, and whether they climb north or south
##   "front": "W"             the side with sandbags

const RAIL := 1.02


## Explosions bring it down (breakables.gd): two grenades, or one rocket.
func breaks() -> Dictionary:
	return {"kind": "tower"}


func plan_openings() -> void:
	for side: String in ["S", "N"]:
		openings[0].append({"side": side, "bay": 0, "at": w * 0.5, "kind": "gate", "w": 2.9})


func make() -> void:
	for k in 2:
		var map := PackedInt32Array()
		map.resize(nu * nv)
		room_at.append(map)
		_add_room(k, 0, 0, nu, nv)
		rooms[k][0]["role"] = "lookout"
	var h := fh
	var st: Array = cfg.get("stairs", ["E", "n"])
	# posts, braces, the platform
	for e: Vector2 in [Vector2(0.12, 0.12), Vector2(w - 0.12, 0.12), Vector2(w - 0.12, d - 0.12), Vector2(0.12, d - 0.12)]:
		var foot := P(e.x, e.y, -0.7)
		shell.tube(foot, P(e.x, e.y, h + 2.42), 0.12, 0.09, 8, POLE, false, true)
		shell.tube(P(e.x, e.y, -0.2), P(e.x, e.y, 0.14), 0.26, 0.20, 8, Kit.C(Kit.CONCRETE, 0.55, 0.51, 0.44), false, true)
		sol.box(o.x + e.x - 0.13, z0 - 0.5, o.z - e.y - 0.13, o.x + e.x + 0.13, z0 + h + 2.4, o.z - e.y + 0.13, "wood")
	for u: float in [0.12, w - 0.12]:
		for q in 2:
			var a := P(u, 0.12, 0.35 + q * 2.4)
			var b := P(u, d - 0.12, 2.6 + q * 2.4)
			shell.tube(a, b, 0.05, 0.05, 6, POLE, false, false)
			shell.tube(P(u, d - 0.12, 0.35 + q * 2.4), P(u, 0.12, 2.6 + q * 2.4), 0.05, 0.05, 6, POLE, false, false)
	for v: float in [0.12, d - 0.12]:
		shell.tube(P(0.12, v, 2.55), P(w - 0.12, v, 2.55), 0.06, 0.06, 6, POLE, false, false)
		shell.tube(P(0.12, v, 3.0), P(w - 0.12, v, 4.9), 0.05, 0.05, 6, POLE, false, false)
	for q in 5:
		var v := lerpf(0.1, d - 0.1, q / 4.0)
		shell.box(o.x - 0.1, z0 + h - 0.24, o.z - v - 0.05, o.x + w + 0.1, z0 + h - 0.07, o.z - v + 0.05, POLE)
	shell.box(o.x - 0.12, z0 + h - 0.07, o.z - d - 0.12, o.x + w + 0.12, z0 + h, o.z + 0.12, Kit.C(Kit.BOARDS, 0.42, 0.34, 0.25))
	sol.box(o.x - 0.12, z0 + h - 0.16, o.z - d - 0.12, o.x + w + 0.12, z0 + h, o.z + 0.12, "wood")
	# the parapet: boards, and sandbags where they expect trouble
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var cuts := [[0.0, w]]
		if side == st[0]:
			cuts = [[0.0, w - 1.45]] if st[1] == "n" else [[1.45, w]]
		for c: Array in cuts:
			for q in 4:
				fbox(shell, f, c[0], c[1], h + 0.06 + q * 0.245, h + 0.27 + q * 0.245, -0.10, -0.055, Kit.C(Kit.WOOD, 0.44 + 0.05 * (q % 2), 0.36, 0.27))
			for q in 4:
				var a := lerpf(float(c[0]) + 0.03, float(c[1]) - 0.03, q / 3.0)
				fbox(shell, f, a - 0.03, a + 0.03, h, h + RAIL, -0.055, 0.0, POLE, 1)
			_sbox(f, c[0], c[1], h, h + RAIL, -0.11, 0.0, "wood", -1)
			cover_boxes.append([fp(f, (float(c[0]) + float(c[1])) * 0.5, h, -0.05), (f["A"] as Vector3).abs() * (float(c[1]) - float(c[0])) + Vector3(0, RAIL, 0) + (f["N"] as Vector3).abs() * 0.12, 0.0, nm])
			if side == str(cfg.get("front", "W")):
				var m := fp(f, w * 0.5, h, 0.32)
				Rooms.sandbags(shell, Transform3D(Basis(Vector3.UP, atan2((f["A"] as Vector3).z, (f["A"] as Vector3).x)), m), w - 0.5, vis)
				_sbox(f, 0.25, w - 0.25, h, h + 1.06, 0.0, 0.62, "sand", -1)
			for q in 2:
				posts.append({"pos": fp(f, lerpf(float(c[0]) + 0.75, float(c[1]) - 0.75, q), h, 1.15 if side == str(cfg.get("front", "W")) else 0.62), "look": f["N"], "place": nm, "floor": 1, "kind": "window"})
	# a tin roof, tipped to one side
	var hi := h + 2.62
	var lo := h + 2.30
	var a := P(-0.6, -0.6, lo)
	var b := P(w + 0.6, -0.6, lo)
	var c := P(w + 0.6, d + 0.6, hi)
	var e := P(-0.6, d + 0.6, hi)
	var up := Vector3(0, 0.05, 0)
	_sheet_roof(shell, a + up, b + up, c + up, e + up, cfg.get("roof_col", TIN))
	shell.day = Vector2(0.5, 0.0)
	shell.face(a, b, c, e, Kit.C(Kit.BOARDS, 0.36, 0.29, 0.21), Vector3.DOWN)
	shell.day = Vector2(1.0, 0.0)
	for q: Array in [[a, b], [b, c], [c, e], [e, a]]:
		shell.tube(q[0], q[1], 0.05, 0.05, 5, POLE, true, true)
	sol.hull(PackedVector3Array([a, b, c, e, a + up * 2.0, b + up * 2.0, c + up * 2.0, e + up * 2.0]), "metal")
	# a searchlight on the corner, not lit
	var lp := P(w - 0.25 if st[0] == "W" else 0.25, 0.25, h + 1.15)
	shell.tube(lp - Vector3(0, 0.2, 0), lp, 0.03, 0.03, 6, STEEL)
	shell.tube(lp + Vector3(0, 0.16, -0.12), lp + Vector3(0, 0.12, 0.14), 0.15, 0.20, 12, STEEL, true, false)
	shell.tube(lp + Vector3(0, 0.125, 0.10), lp + Vector3(0, 0.122, 0.12), 0.18, 0.18, 12, Kit.C(Kit.PLAIN, 0.70, 0.70, 0.62), false, true)
	_steps_outside(st)


func _steps_outside(st: Array) -> void:
	var f := _frame(st[0])
	var north: bool = st[1] == "n"
	var h := fh
	var wide := 1.35
	var land := 1.45
	var ln := h / 0.70
	var at := func(a: float, hh: float, t: float) -> Vector3:            # a counts back from the landing, down the steps
		return fp(f, d - a if north else a, hh, -t)
	# the landing
	for e: Array in [[0.0, land, h - 0.07, h, 0.12, wide]]:
		var p: Vector3 = at.call(e[0], e[2], e[4])
		var q: Vector3 = at.call(e[1], e[3], e[5])
		shell.box(minf(p.x, q.x), p.y, minf(p.z, q.z), maxf(p.x, q.x), q.y, maxf(p.z, q.z), Kit.C(Kit.BOARDS, 0.44, 0.35, 0.25))
		sol.box(minf(p.x, q.x), p.y - 0.1, minf(p.z, q.z), maxf(p.x, q.x), q.y, maxf(p.z, q.z), "wood")
	var n := 26
	for q in n:                                               # the treads
		var a := land + ln * (n - q - 0.5) / n
		var hh := h * (q + 0.5) / n
		var p: Vector3 = at.call(a, hh, 0.12 + (wide - 0.12) * 0.5)
		var s := (f["A"] as Vector3).abs() * (ln / n + 0.04) + Vector3(0, 0.05, 0) + (f["N"] as Vector3).abs() * (wide - 0.14)
		shell.box(p.x - s.x * 0.5, p.y - 0.05, p.z - s.z * 0.5, p.x + s.x * 0.5, p.y, p.z + s.z * 0.5, Kit.C(Kit.BOARDS, 0.46, 0.37, 0.27))
	for t: float in [0.12, wide]:
		var hi: Vector3 = at.call(land, h, t)
		var lo: Vector3 = at.call(land + ln, 0.0, t)
		shell.tube(hi - Vector3(0, 0.12, 0), lo - Vector3(0, 0.12, 0), 0.075, 0.075, 6, POLE, true, true)
		shell.tube(hi + Vector3(0, 0.98, 0), lo + Vector3(0, 0.98, 0), 0.035, 0.035, 6, POLE, true, true)
		for q in 6:
			var p := hi.lerp(lo, q / 5.0)
			shell.tube(p - Vector3(0, 0.1, 0), p + Vector3(0, 0.98, 0), 0.032, 0.032, 5, POLE)
			if q in [0, 2]:
				var foot := p
				foot.y = g.ground(g.px(p.x), g.py(p.z)) - 0.2
				shell.tube(foot, p, 0.085, 0.08, 7, POLE, false, false)
				sol.box(foot.x - 0.08, foot.y, foot.z - 0.08, foot.x + 0.08, p.y - 0.1, foot.z + 0.08, "wood")
	# rails round the landing
	for e: Array in [[at.call(0.0, h, 0.12), at.call(0.0, h, wide)], [at.call(0.0, h, wide), at.call(land, h, wide)]]:
		for hh: float in [0.35, 0.68, 0.98]:
			shell.tube((e[0] as Vector3) + Vector3(0, hh, 0), (e[1] as Vector3) + Vector3(0, hh, 0), 0.032, 0.032, 5, POLE, true, true)
		var p: Vector3 = e[0]
		var q: Vector3 = e[1]
		sol.box(minf(p.x, q.x) - 0.03, z0 + h, minf(p.z, q.z) - 0.03, maxf(p.x, q.x) + 0.03, z0 + h + 1.0, maxf(p.z, q.z) + 0.03, "wood")
	var c: Vector3 = at.call(0.0, h, wide)
	shell.tube(Vector3(c.x, z0 - 0.4, c.z), c + Vector3(0, 0.98, 0), 0.085, 0.07, 7, POLE)
	sol.box(c.x - 0.09, z0 - 0.4, c.z - 0.09, c.x + 0.09, z0 + h, c.z + 0.09, "wood")
	var pts := PackedVector3Array()
	for t: float in [0.12, wide]:
		for e: Array in [[land, h + 0.01], [land + ln, 0.0]]:
			pts.append(at.call(e[0], e[1], t))
			pts.append(at.call(e[0], float(e[1]) - 0.22, t))
	sol.hull(pts, "wood")
