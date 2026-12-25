extends "res://scripts/line/place_airfield_house.gd"
## A big old hangar: corrugated iron on steel ribs, a round roof with windows in it, an open front with sliding doors, a gate
## at the back, doors in both sides, and a gallery along the back wall with a flight of stairs at each end.
##   "leaves": [[from, to], ...]     the sliding doors, metres from the west corner (what they leave open is the gate)
##   "load": [[thing, u, v, turned 0..3], ...]    what stands in it: floor things of place_airfield_house.gd / town_rooms.gd
##   "loft": [[thing, u], ...]       along the back wall of the gallery

const RISE := 2.4                        # how much higher the roof is in the middle
const DOOR_H := 6.3
const PIER := 2.4
const DEEP := 2.7                        # the gallery
const WIDE := 1.4                        # its stairs
const SLOPE := 0.70
const SKY := [[3.4, 5.6], [6.4, 8.6], [12.4, 14.6]]        # roof windows, along the building
const TRUSS := [3.0, 6.0, 9.0, 12.0, 15.0]

var edge_ := 0.0                         # where the gallery begins (metres from the front)
var gate_a := 0.0
var gate_b := 0.0


func _arch(u: float) -> float:
	var q := (u - w * 0.5) / (w * 0.5)
	return floors * fh + RISE * (1.0 - q * q)


func plan_openings() -> void:
	edge_ = d - T - DEEP
	gate_a = PIER
	gate_b = w - PIER
	for e: Array in cfg.get("leaves", []):
		if (float(e[0]) + float(e[1])) * 0.5 < w * 0.5:
			gate_a = maxf(gate_a, e[1])
		else:
			gate_b = minf(gate_b, e[0])
	for q in 3:                                              # the front: three ways through one big gate
		openings[0].append({"side": "S", "bay": 100 + q, "at": lerpf(gate_a + 1.6, gate_b - 1.6, q / 2.0), "kind": "gate", "w": 2.9})
	var put := func(k: int, side: String, i: int, kind: String) -> void:
		var bl := bw if side == "N" else bh
		openings[k].append({"side": side, "bay": i, "at": (i + 0.5) * bl, "kind": kind, "w": minf(float(OPEN[kind][0]), bl - 0.5)})
	put.call(0, "N", nu / 2, "gate")
	for i: int in [1, nu - 2]:
		put.call(0, "N", i, "window")
	for side: String in ["W", "E"]:
		put.call(0, side, 1, "door")
		put.call(0, side, 2, "window")
		put.call(0, side, nv - 1, "door")
		for i in nv - 1:
			put.call(1, side, i, "shop")
	for i in nu:
		put.call(1, "N", i, "window")


func make() -> void:
	for k in 2:
		var map := PackedInt32Array()
		map.resize(nu * nv)
		room_at.append(map)
	_add_room(0, 0, 0, nu, nv)
	_add_room(1, 0, nv - 1, nu, nv)
	rooms[1][0]["v0"] = edge_
	for q in nu * nv:
		room_at[1][q] = 0
	var l := Light.new()
	l.base = 0.12
	for q in 4:                                              # daylight from the gate, the back gate and the roof
		l.win.append(P(lerpf(gate_a + 0.8, gate_b - 0.8, q / 3.0), 0.2, 2.8))
		l.pow.append(1.35)
	l.win.append(P(w * 0.5, d - 0.4, 1.6))
	l.pow.append(0.7)
	for s: Array in SKY:
		for u: float in [w * 0.28, w * 0.72]:
			l.win.append(P(u, (float(s[0]) + float(s[1])) * 0.5, 7.0))
			l.pow.append(1.1)
	for u: float in [w * 0.25, w * 0.5, w * 0.75]:
		for v: float in [4.5, 10.5]:
			l.lamps.append(P(u, v, 4.6))
			l.warm.append(0.75)
		lamps_real.append([P(u, 7.5, 5.0), 1.1, 11.0, Color(1.0, 0.74, 0.46)])
	for k in 2:
		rooms[k][0]["light"] = l
		rooms[k][0]["role"] = "hangar" if k == 0 else "loft"
		rooms[k][0]["paint"] = Kit.C(Kit.METAL, 0.37, 0.37, 0.34)
		_walls(k)
	_slab(0)
	inn.lit = l                                              # lanes and a parking square painted on the floor, half worn off
	for e: Array in [[gate_a + 0.6, 0.4, gate_a + 0.72, 13.6], [gate_b - 0.72, 0.4, gate_b - 0.6, 13.6], [gate_a + 0.6, 13.6, gate_b - 0.6, 13.72], [T + 2.2, 7.9, gate_a + 0.6, 8.02]]:
		var n := maxi(1, roundi(maxf(float(e[2]) - float(e[0]), float(e[3]) - float(e[1])) / 0.9))
		for q in n:
			if (q * 7 + int(float(e[0]))) % 5 == 0:
				continue
			var a := Vector2(e[0], e[1]).lerp(Vector2(e[2], e[3]), float(q) / n)
			var b := Vector2(e[0], e[1]).lerp(Vector2(e[2], e[3]), (q + 0.93) / n)
			_ibox(a.x if b.x - a.x > 0.2 else float(e[0]), a.y if b.y - a.y > 0.2 else float(e[1]), 0.0, b.x if b.x - a.x > 0.2 else float(e[2]), b.y if b.y - a.y > 0.2 else float(e[3]), 0.006, Kit.C(Kit.CONCRETE, 0.62, 0.47, 0.13), 1)
	inn.lit = null
	_front_wall()
	_arch_roof(l)
	_gallery()
	_flight(T)
	_flight(w - T - WIDE)
	var keep_mesh := inn
	inn = things
	inn.lit = l
	keep[0].append(Rect2(w * 0.5 - 1.0, d * 0.5 - 1.0, 2.0, 2.0))
	keep[0].append(Rect2(T, edge_ - 6.2, WIDE + 0.3, 6.2))
	keep[0].append(Rect2(w - T - WIDE - 0.3, edge_ - 6.2, WIDE + 0.3, 6.2))
	for e: Array in cfg.get("load", []):
		var s: Array = OWN_SIZE.get(e[0], Rooms.SIZE.get(e[0], [1.0, 1.0, "mid"]))
		var deep := float(s[1]) if int(e[3]) % 2 == 0 else float(s[0])
		var long := float(s[0]) if int(e[3]) % 2 == 0 else float(s[1])
		if place_at(0, minf(float(e[1]), w - T - long - 0.01), minf(float(e[2]), d - T - deep - 0.01), s[0], s[1], int(e[3])):
			draw(str(e[0]), rooms[0][0])
		else:
			push_warning("%s: no room for the %s at %s, %s" % [nm, e[0], e[1], e[2]])
	for e: Array in cfg.get("loft", []):
		var s: Array = OWN_SIZE.get(e[0], Rooms.SIZE.get(e[0], [1.0, 1.0, "mid"]))
		if place_at(1, float(e[1]), d - T - float(s[1]) - 0.01, s[0], s[1], 2):
			draw(str(e[0]), rooms[1][0])
	for u: float in [w * 0.25, w * 0.5, w * 0.75]:
		for v: float in [4.5, 10.5]:
			_hang(Vector2(u, v), 0, 2.3, true, 7.85)
	inn.lit = null
	inn = keep_mesh


func _walls(k: int) -> void:
	for side: String in ["N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side == "N" else nv
		var bl := bw if side == "N" else bh
		for i in n:
			var a0 := i * bl
			var a1 := (i + 1) * bl
			if side != "N":
				a0 = maxf(a0, T)
				a1 = minf(a1, d - T)
			_panel(k, f, a0, a1, _opening(k, side, i), T, cfg["wall"], rooms[k][0], rooms[k][0], side)
		inn.lit = rooms[k][0]["light"]                             # (its panels stop where a floor would be: close that, and the top)
		var ln := w if side == "N" else d
		var up := (k + 1) * fh
		if side == "N":
			fq(inn, f, T, ln - T, up - SLAB - 0.01, up + 0.01, T, -1.0, rooms[0][0]["paint"])
		else:
			fbox(inn, f, T, ln - T, up - SLAB - 0.01, up + (0.01 if k == 0 else 0.24), T - 0.05, T + (0.10 if k == 0 else 0.0), rooms[0][0]["paint"] if k else STEEL)
		for h: float in ([1.6] if k == 0 else [fh + 0.62, fh + 2.55]):      # rails along the wall
			for i in n:
				if _opening(k, side, i).is_empty() or h > fh * k + 2.4 or h < fh * k + 0.7:
					fbox(inn, f, maxf(i * bl, T), minf((i + 1) * bl, ln - T), h - 0.05, h + 0.05, T, T + 0.09, STEEL)
		inn.lit = null


# ---------------------------------------------------------------- the front
func _front_wall() -> void:
	var f := _frame("S")
	var col: Color = cfg["wall"]
	var top := floors * fh
	var ins: Color = rooms[0][0]["paint"]
	for e: Array in [[0.0, PIER, 0.0, top], [w - PIER, w, 0.0, top], [PIER, w - PIER, DOOR_H, top]]:
		_ridges(shell, f, e[0], e[1], e[2], e[3], [], col)
		inn.lit = rooms[0][0]["light"]
		fq(inn, f, e[0], e[1], e[2], e[3], T, -1.0, ins)
		inn.lit = null
		_sbox(f, e[0], e[1], e[2], e[3], 0.0, T, "metal", -1)
	shell.day = Vector2(0.8, 0.0)
	fbox(shell, f, PIER - 0.02, w - PIER + 0.02, DOOR_H - 0.12, DOOR_H + 0.02, -0.02, T + 0.02, YELLOW)      # the edges of the gate, striped once
	for a: float in [PIER, w - PIER]:
		fbox(shell, f, a - 0.06, a + 0.06, 0.0, DOOR_H, -0.02, T + 0.04, YELLOW)
	shell.day = Vector2(1.0, 0.0)
	for a: float in [0.0, w]:                                # the ends of the wall at the corners
		shell.face(fp(f, a, 0, 0), fp(f, a, top, 0), fp(f, a, top, T), fp(f, a, 0, T), col, (f["A"] as Vector3) * (-1.0 if a == 0.0 else 1.0))
	# the round gable, front and back
	for s in 2:
		var g_ := f if s == 0 else _frame("N")
		var N: Vector3 = g_["N"]
		var A: Vector3 = g_["A"]
		var n := int(w / 0.2)
		var pts := PackedVector3Array()
		for q in n:
			var p := w * q / n
			var r := w * (q + 1) / n
			var o0 := -0.006 - (WAVE if q % 2 else 0.0)
			var o1 := -0.006 - (0.0 if q % 2 else WAVE)
			shell.face(fp(g_, p, _arch(p) + 0.045, o0), fp(g_, r, _arch(r) + 0.045, o1), fp(g_, r, top - 0.02, o1), fp(g_, p, top - 0.02, o0), _tint(col, p, 9.0), N + A * (0.6 if q % 2 else -0.6))
		inn.lit = rooms[0][0]["light"]
		for q in 12:
			var p := w * q / 12.0
			var r := w * (q + 1) / 12.0
			inn.face(fp(g_, p, _arch(p) + 0.045, T), fp(g_, r, _arch(r) + 0.045, T), fp(g_, r, top - 0.02, T), fp(g_, p, top - 0.02, T), ins, -N)
			for t: float in [0.0, T]:
				pts.append(fp(g_, p, _arch(p), t))
		inn.lit = null
		for t: float in [0.0, T]:
			pts.append(fp(g_, w, top, t))
			pts.append(fp(g_, 0.0, top, t))
		sol.hull(pts, "metal")
	# the sliding doors: ribbed leaves with a row of panes, hung on a rail
	fbox(shell, f, -0.3, w + 0.3, DOOR_H + 0.12, DOOR_H + 0.34, -0.42, -0.02, STEEL)
	fbox(shell, f, 0.0, w, -0.02, 0.025, -0.40, -0.08, DARK, 1)
	var q := 0
	for e: Array in cfg.get("leaves", []):
		var t := 0.10 + 0.17 * (q % 2)
		q += 1
		var a0 := float(e[0])
		var a1 := float(e[1])
		var lc: Color = cfg.get("leaf", Kit.C(Kit.METAL, 0.29, 0.36, 0.33))
		var hole := [a0 + 0.35, a1 - 0.35, 4.15, 4.95]
		_ridges(shell, f, a0, a1, 0.05, DOOR_H + 0.1, [hole], lc, t + 0.06)
		for s in 2:                                          # its back
			shell.day = Vector2(0.6, 0.0)
			fq(shell, f, a0, a1, 0.05 if s == 0 else 4.95, 4.15 if s == 0 else DOOR_H + 0.1, -t, -1.0, lc)
			shell.day = Vector2(1.0, 0.0)
		for b: Array in [[a0, a0 + 0.12, 0.05, DOOR_H + 0.1], [a1 - 0.12, a1, 0.05, DOOR_H + 0.1], [a0, a1, 0.05, 0.25], [a0, a1, 2.05, 2.17], [a0, a1, 4.03, 4.15], [a0, a1, 4.95, 5.07]]:
			fbox(shell, f, b[0], b[1], b[2], b[3], -t - 0.11, -t + 0.02, STEEL)
		for x_ in range(1, 4):
			var m := lerpf(hole[0], hole[1], x_ / 4.0)
			fbox(shell, f, m - 0.03, m + 0.03, 4.15, 4.95, -t - 0.08, -t, STEEL, 3)
		fq(glass, f, a0 + 0.12, a1 - 0.12, 4.15, 4.95, -t - 0.04, 1.0, Color.WHITE)
		_sbox(f, a0, a1, 0.0, DOOR_H + 0.1, -t - 0.09, -t, "metal", -1)
		cover_boxes.append([fp(f, (a0 + a1) * 0.5, 0.0, -t - 0.04), Vector3(a1 - a0, 1.9, 0.2), 0.0, nm])
	fbox(det, f, w * 0.5 - 3.3, w * 0.5 + 3.3, 6.72, 7.74, -0.10, -0.02, Kit.C(Kit.PAINT, 0.18, 0.20, 0.17))
	labels.append([str(cfg.get("sign_", nm.to_upper())), fp(f, w * 0.5, 7.23, -0.12), f["N"], 0.82])


# ---------------------------------------------------------------- the roof
func _arch_roof(l: Light) -> void:
	var segs := 14
	var over := 0.5
	var tin: Color = cfg.get("roof_col", TIN)
	var under := Kit.C(Kit.METAL, 0.30, 0.29, 0.26)
	var sky_a := [2, 3]                                       # which strips of the roof have windows: west and east of the middle
	var sky_b := [segs - 4, segs - 3]
	for q in segs:
		var u0 := lerpf(-over, w + over, float(q) / segs)
		var u1 := lerpf(-over, w + over, float(q + 1) / segs)
		var h0 := _arch(u0)
		var h1 := _arch(u1)
		var lit := q in sky_a or q in sky_b
		var spans := [[-over, d + over]]
		if lit:
			spans = [[-over, SKY[0][0]]]
			for e in SKY.size():
				spans.append([SKY[e][1], SKY[e + 1][0] if e + 1 < SKY.size() else d + over])
				# the window: dusty glass between bars
				var a := P(u0, SKY[e][0], h0 + 0.05)
				var b := P(u0, SKY[e][1], h0 + 0.05)
				var c := P(u1, SKY[e][1], h1 + 0.05)
				var g_ := P(u1, SKY[e][0], h1 + 0.05)
				glass.face(a, b, c, g_, Color.WHITE, Vector3.UP)
				for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
					shell.tube(a.lerp(b, t), g_.lerp(c, t), 0.028, 0.028, 5, STEEL, false, false)
				for ed: Array in [[a, b], [g_, c]]:
					shell.tube(ed[0], ed[1], 0.04, 0.04, 5, STEEL, true, true)
		for s: Array in spans:
			_sheet_roof(shell, P(u0, s[0], h0 + 0.05), P(u0, s[1], h0 + 0.05), P(u1, s[1], h1 + 0.05), P(u1, s[0], h1 + 0.05), tin, 1)
			inn.lit = l
			var n := maxi(1, roundi((float(s[1]) - float(s[0])) / 3.0))
			for e in n:
				var v0 := lerpf(s[0], s[1], float(e) / n)
				var v1 := lerpf(s[0], s[1], float(e + 1) / n)
				inn.face(P(u0, v0, h0), P(u1, v0, h1), P(u1, v1, h1), P(u0, v1, h0), under, Vector3.DOWN)
			inn.lit = null
		for v: float in [-over, d + over]:                    # its edge
			shell.face(P(u0, v, h0 - 0.05), P(u1, v, h1 - 0.05), P(u1, v, h1 + 0.1), P(u0, v, h0 + 0.1), tin, Vector3(0, 0, 1.0 if v < 0.0 else -1.0))
		if q % 2 == 0:
			var u2 := lerpf(-over, w + over, float(q + 2) / segs)
			var pts := PackedVector3Array()
			for v: float in [-over, d + over]:
				for e: Array in [[u0, h0], [u1, h1], [u2, _arch(u2)]]:
					pts.append(P(e[0], v, e[1]))
					pts.append(P(e[0], v, float(e[1]) + 0.14))
			sol.hull(pts, "metal")
	# the ribs
	inn.lit = l
	var low := floors * fh - 0.18
	for v: float in TRUSS:
		inn.tube(P(T, v, low), P(w - T, v, low), 0.055, 0.055, 5, STEEL, false, false)
		var n := 10
		for q in n:
			var a := lerpf(T, w - T, float(q) / n)
			var b := lerpf(T, w - T, float(q + 1) / n)
			inn.tube(P(a, v, _arch(a) - 0.10), P(b, v, _arch(b) - 0.10), 0.05, 0.05, 5, STEEL, false, false)
			var m := (a + b) * 0.5
			if _arch(m) - low > 0.5:
				inn.tube(P(a, v, _arch(a) - 0.10), P(m, v, low), 0.028, 0.028, 4, STEEL, false, false)
				inn.tube(P(m, v, low), P(b, v, _arch(b) - 0.10), 0.028, 0.028, 4, STEEL, false, false)
		for u: float in [T, w - T - 0.2]:
			_ibox(u, v - 0.1, 0.0, u + 0.2, v + 0.1, low, STEEL, 3)
			if v < edge_ - 6.0:
				sol.box(o.x + u, z0, o.z - v - 0.1, o.x + u + 0.2, z0 + low, o.z - v + 0.1, "metal")
	inn.lit = null


# ---------------------------------------------------------------- the gallery
func _gallery() -> void:
	var h := fh
	var l: Light = rooms[0][0]["light"]
	inn.lit = l
	var grate := Kit.C(Kit.METAL, 0.20, 0.21, 0.20)
	_sheet(inn, T, edge_, w - T, d - T, h, true, Rect2(), Kit.C(Kit.BOARDS, 0.36, 0.29, 0.21), 1.7)
	_sheet(inn, T, edge_, w - T, d - T, h - 0.18, false, Rect2(), grate, 2.4)
	_ibox(T, edge_ - 0.06, h - 0.24, w - T, edge_ + 0.02, h + 0.02, YELLOW, 0)
	sol.box(o.x + T * 0.5, z0 + h - 0.18, o.z - d + T * 0.5, o.x + w - T * 0.5, z0 + h, o.z - edge_, "wood")
	for q in 6:                                               # columns
		var u := lerpf(T + WIDE + 0.5, w - T - WIDE - 0.5, q / 5.0)
		_ibox(u - 0.09, edge_ + 0.02, 0.0, u + 0.09, edge_ + 0.20, h - 0.18, STEEL, 3)
		sol.box(o.x + u - 0.1, z0, o.z - edge_ - 0.21, o.x + u + 0.1, z0 + h - 0.18, o.z - edge_ - 0.01, "metal")
		inn.tube(P(u, edge_ + 0.11, h - 1.0), P(u + 0.8, edge_ + 0.11, h - 0.2), 0.03, 0.03, 4, STEEL, false, false)
		inn.tube(P(u, edge_ + 0.11, h - 1.0), P(u - 0.8, edge_ + 0.11, h - 0.2), 0.03, 0.03, 4, STEEL, false, false)
	# the railing: posts, a rail, plates to duck behind
	var a := T + WIDE + 0.12
	var b := w - T - WIDE - 0.12
	var n := 8
	for q in n:
		var p := lerpf(a, b, float(q) / n)
		var r := lerpf(a, b, float(q + 1) / n)
		_ibox(p, edge_ + 0.03, h, p + 0.05, edge_ + 0.08, h + 1.02, STEEL, 3)
		_ibox(p + 0.06, edge_ + 0.045, h + 0.06, r - 0.01, edge_ + 0.065, h + 0.90, cfg.get("leaf", Kit.C(Kit.METAL, 0.29, 0.36, 0.33)), 0)
		_ibox(p, edge_ + 0.02, h + 0.97, r, edge_ + 0.09, h + 1.03, YELLOW, 0)
		posts.append({"pos": P((p + r) * 0.5, edge_ + 0.62, h), "look": Vector3(0, 0, 1), "place": nm, "floor": 1, "kind": "window"})
	_ibox(b - 0.05, edge_ + 0.03, h, b, edge_ + 0.08, h + 1.02, STEEL, 3)
	sol.box(o.x + a, z0 + h, o.z - edge_ - 0.09, o.x + b, z0 + h + 1.0, o.z - edge_ - 0.02, "metal")
	cover_boxes.append([P((a + b) * 0.5, edge_ + 0.05, h), Vector3(b - a, 1.0, 0.1), 0.0, nm])
	inn.lit = null


## One flight up to the gallery, against a side wall, climbing north.
func _flight(u0: float) -> void:
	var h := fh
	var ln := h / SLOPE
	var v0 := edge_ - ln
	var u1 := u0 + WIDE
	inn.lit = rooms[0][0]["light"]
	var n := 20
	for q in n:
		var a := v0 + ln * q / n
		var t := h * (q + 1) / n - 0.10
		_ibox(u0 + 0.05, a - 0.02, t - 0.035, u1 - 0.05, a + ln / n + 0.03, t, Kit.C(Kit.METAL, 0.27, 0.28, 0.26), 0)
	var west := u0 < w * 0.5
	var fu := u1 if west else u0
	var nn := Vector3(1, 0, 0) if west else Vector3(-1, 0, 0)
	for s: float in [1.0, -1.0]:                               # stringers
		for uu: float in [u0 + 0.03, u1 - 0.03]:
			inn.face(P(uu + 0.02 * s, v0 - 0.12, 0.0), P(uu + 0.02 * s, v0 + 0.22, 0.0), P(uu + 0.02 * s, edge_, h - 0.24), P(uu + 0.02 * s, edge_, h + 0.02), YELLOW, Vector3(s, 0, 0))
	for uu: float in [u0 + 0.03, u1 - 0.03]:
		inn.face(P(uu - 0.02, v0 - 0.12, 0.0), P(uu + 0.02, v0 - 0.12, 0.0), P(uu + 0.02, edge_, h + 0.02), P(uu - 0.02, edge_, h + 0.02), YELLOW, Vector3.UP)
	# closed underneath with boards
	inn.tri(P(fu, v0 + 0.2, 0.0), P(fu, edge_, 0.0), P(fu, edge_, h - 0.22), nn, Kit.C(Kit.WOOD, 0.36, 0.30, 0.22))
	inn.face(P(u0, edge_, 0.0), P(u1, edge_, 0.0), P(u1, edge_, h - 0.2), P(u0, edge_, h - 0.2), Kit.C(Kit.WOOD, 0.36, 0.30, 0.22), Vector3(0, 0, -1))
	# a handrail on the open side
	inn.tube(P(fu, v0, 0.95), P(fu, edge_, h + 0.98), 0.028, 0.028, 6, YELLOW, true, true)
	for q in 6:
		var v := v0 + ln * (q + 0.2) / 6.0
		var hb := h * (v - v0) / ln
		_ibox(fu - 0.02, v - 0.02, hb, fu + 0.02, v + 0.02, hb + 0.95, STEEL, 3)
	inn.lit = null
	var pts := PackedVector3Array()
	for u: float in [u0, u1]:
		pts.append(P(u, v0, 0.0))
		pts.append(P(u, edge_, h + 0.01))                       # (a hair higher than the gallery: no lip to catch a foot on)
		pts.append(P(u, edge_, -0.05))
		pts.append(P(u, v0, -0.05))
	sol.hull(pts, "metal")
