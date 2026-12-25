extends "res://scripts/line/place_airfield_house.gd"
## A round hut of the rangers' camp: a mud wall with a painted band, a doorway in front and one at the back, small windows,
## and a thick pointed roof of grass on poles.
##   "load": [[thing, u, v, turned 0..3], ...]    what stands in it

const R := 2.95                          # to the middle of the wall
const TALL := 2.38
const EAVE := 3.75
const EAVE_H := 2.16
const TOP := 5.0
const SIDES := 12


func plan_openings() -> void:
	for side: String in ["S", "N"]:
		openings[0].append({"side": side, "bay": 0, "at": w * 0.5, "kind": "door", "w": 1.34})


func _dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, -sin(a))


func make() -> void:
	var map := PackedInt32Array()
	map.resize(nu * nv)
	room_at.append(map)
	_add_room(0, 0, 0, nu, nv)
	var l := Light.new()
	l.base = 0.26
	for v: float in [0.4, d - 0.4]:
		l.win.append(P(w * 0.5, v, 1.2))
		l.pow.append(0.75)
	for u: float in [0.5, w - 0.5]:
		l.win.append(P(u, d * 0.5, 1.4))
		l.pow.append(0.4)
	rooms[0][0]["light"] = l
	rooms[0][0]["role"] = "hut"
	var c := P(w * 0.5, d * 0.5, 0.0)
	var mud: Color = cfg["wall"]
	var band: Color = cfg.get("band", Kit.C(Kit.PLASTER, 0.42, 0.22, 0.13))
	var ins := Kit.C(Kit.PLASTER, 0.60, 0.47, 0.34)
	var sw := 2.0 * R * tan(PI / SIDES)
	for q in SIDES:
		var a := q * TAU / SIDES
		var out := _dir(a)
		var yaw := atan2(out.x, out.z)
		var bs := Basis(Vector3.UP, yaw)
		var open := []                                         # [half width, bottom, top]
		if q == 3 or q == 9:
			open = [0.67, 0.0, 2.2]
		elif q in [0, 1, 5, 6, 8, 10]:
			open = [0.34, 1.02, 1.78]
		var parts := [[-sw * 0.5 - 0.03, sw * 0.5 + 0.03, -0.3, TALL]]
		if open:
			var hw := float(open[0])
			parts = [[-sw * 0.5 - 0.03, -hw, -0.3, TALL], [hw, sw * 0.5 + 0.03, -0.3, TALL], [-hw, hw, open[2], TALL]]
			if float(open[1]) > 0.0:
				parts.append([-hw, hw, -0.3, open[1]])
			else:
				for s: float in [-1.0, 1.0]:                       # the door posts
					shell.obox(Transform3D(bs, c + out * R + bs.x * s * (hw + 0.02) + Vector3(0, 1.1, 0)), Vector3(0.09, 2.2, 0.30), POLE, 0)
				shell.obox(Transform3D(bs, c + out * R + Vector3(0, 2.2, 0)), Vector3(hw * 2.0 + 0.3, 0.10, 0.30), POLE, 0)
			if q in [0, 6]:
				posts.append({"pos": c + out * (R - 0.65), "look": out, "place": nm, "floor": 0, "kind": "window"})
			elif float(open[1]) == 0.0:
				posts.append({"pos": c + out * (R - 0.95), "look": out, "place": nm, "floor": 0, "kind": "door"})
		for p: Array in parts:
			var m := (float(p[0]) + float(p[1])) * 0.5
			var size := Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 0.11)
			var hm := (float(p[2]) + float(p[3])) * 0.5
			shell.obox(Transform3D(bs, c + out * (R + 0.055) + bs.x * m + Vector3(0, hm, 0)), size, mud, 1)
			inn.lit = l
			inn.obox(Transform3D(bs, c + out * (R - 0.055) + bs.x * m + Vector3(0, hm, 0)), size, ins, 1)
			inn.lit = null
			sol.cbox(c + out * R + bs.x * m + Vector3(0, hm, 0), Vector3(size.x, size.y, 0.22), yaw, "stone")
			if float(p[2]) < 0.0:                                 # the painted band: a dark foot and a row of points
				shell.obox(Transform3D(bs, c + out * (R + 0.062) + bs.x * m + Vector3(0, 0.16, 0)), Vector3(size.x, 0.62, 0.11), band, 1)
				var np := roundi(size.x / 0.22)
				for e in np:
					var x0 := float(p[0]) + size.x * e / np
					var x1 := float(p[0]) + size.x * (e + 1) / np
					var base := c + out * (R + 0.121)
					shell.tri(base + bs.x * x0 + Vector3(0, 0.47, 0), base + bs.x * x1 + Vector3(0, 0.47, 0), base + bs.x * (x0 + x1) * 0.5 + Vector3(0, 0.66, 0), out, band)
	keep[0].append(Rect2(w * 0.5 - 0.95, 0.0, 1.9, d))          # you can walk straight through
	# the floor: earth trodden hard, a mat
	inn.lit = l
	inn.tube(P(w * 0.5, d * 0.5, -0.1), P(w * 0.5, d * 0.5, 0.02), R + 0.1, R + 0.1, 24, Kit.C(Kit.CONCRETE, 0.50, 0.37, 0.26), false, true)
	_ibox(w * 0.5 - 0.6, d * 0.5 - 0.9, 0.02, w * 0.5 + 0.6, d * 0.5 + 0.9, 0.035, Kit.C(Kit.STRIPES, 0.46, 0.13, 0.08), 1)
	inn.lit = null
	_grass_roof(c, l)
	var keep_mesh := inn
	inn = things
	inn.lit = l
	for e: Array in cfg.get("load", []):
		var s: Array = OWN_SIZE.get(e[0], Rooms.SIZE.get(e[0], [1.0, 1.0, "mid"]))
		if place_at(0, float(e[1]), float(e[2]), s[0], s[1], int(e[3])):
			draw(str(e[0]), rooms[0][0])
		else:
			push_warning("%s: no room for the %s" % [nm, e[0]])
	inn.lit = null
	inn = keep_mesh


## A cone of thatch in thick courses, ragged at every edge, on poles.
func _grass_roof(c: Vector3, l: Light) -> void:
	var n := 26
	var rows := 5
	var slope := (TOP - EAVE_H) / EAVE
	for r in rows:
		var r0 := lerpf(EAVE, 0.16, float(r) / rows)
		var r1 := lerpf(EAVE, 0.16, float(r + 1) / rows) - 0.05
		var h0 := EAVE_H + (EAVE - r0) * slope
		var h1 := EAVE_H + (EAVE - r1) * slope
		for q in n:
			var a0 := (q + r * 0.5) * TAU / n
			var a1 := (q + 1 + r * 0.5) * TAU / n
			var d0 := _dir(a0)
			var d1 := _dir(a1)
			var dm := (d0 + d1).normalized()
			var k := vis.randf_range(0.82, 1.12)
			var col := Kit.C(Kit.BURLAP, 0.60 * k, 0.475 * k, 0.29 * k)
			var nn := (dm * slope + Vector3.UP).normalized()
			var lip := vis.randf_range(0.0, 0.10)
			var o0 := c + d0 * (r0 + lip) + Vector3(0, h0 + 0.13 - lip * slope, 0)
			var o1 := c + d1 * (r0 + lip) + Vector3(0, h0 + 0.13 - lip * slope, 0)
			var t0 := c + d0 * r1 + Vector3(0, h1 + 0.02, 0)
			var t1 := c + d1 * r1 + Vector3(0, h1 + 0.02, 0)
			shell.face(o0, o1, t1, t0, col, nn)
			var dn := Vector3(0, -0.15 - vis.randf() * 0.06, 0) - dm * 0.05
			shell.face(o0, o1, o1 + dn, o0 + dn, Color(col.r * 0.7, col.g * 0.66, col.b * 0.6, col.a), dm)
			for e in 3 if r == 0 else 1:                          # loose straws
				var s := o0.lerp(o1, vis.randf()) + dn * 0.7
				var sd := (d1 - d0).normalized() * vis.randf_range(0.02, 0.05)
				shell.tri(s - sd, s + sd, s + Vector3(0, -vis.randf_range(0.12, 0.30), 0) + dm * 0.04, dm, Color(col.r * 0.85, col.g * 0.82, col.b * 0.75, col.a))
	shell.tube(c + Vector3(0, TOP - 0.12, 0), c + Vector3(0, TOP + 0.34, 0), 0.24, 0.10, 9, Kit.C(Kit.BURLAP, 0.46, 0.36, 0.21), false, true)
	inn.lit = l
	for q in 13:                                                # the poles and the underside
		var a := q * TAU / 13.0
		inn.tube(c + _dir(a) * (EAVE - 0.12) + Vector3(0, EAVE_H + 0.02, 0), c + _dir(a) * 0.12 + Vector3(0, TOP - 0.22, 0), 0.045, 0.03, 5, POLE, true, false)
		var b := (q + 1) * TAU / 13.0
		inn.tri(c + _dir(a) * EAVE + Vector3(0, EAVE_H + 0.06, 0), c + _dir(b) * EAVE + Vector3(0, EAVE_H + 0.06, 0), c + Vector3(0, TOP - 0.1, 0), Vector3.DOWN, Kit.C(Kit.BURLAP, 0.40, 0.31, 0.19))
	inn.lit = null
	var pts := PackedVector3Array()
	for q in 10:
		pts.append(c + _dir(q * TAU / 10.0) * (EAVE - 0.05) + Vector3(0, EAVE_H + 0.05, 0))
	pts.append(c + Vector3(0, TOP + 0.1, 0))
	sol.hull(pts, "sand")
