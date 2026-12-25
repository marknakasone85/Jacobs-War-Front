extends "res://scripts/line/place_gorilla_house.gd"
## An army tent: canvas over a ridge pole, low side walls, both ends tied back so you walk right through.
##   "load": [[thing, u, v, turned 0..3], ...]    what stands in it

const EAVE := 1.55
const RIDGE_H := 2.95


## A good bang and it sinks onto what stands in it.
func breaks() -> Dictionary:
	return {"kind": "tent", "keep": ["wood", "metal", "stone", "concrete", "gravel"]}


func plan_openings() -> void:
	for side: String in ["S", "N"]:
		openings[0].append({"side": side, "bay": 0, "at": w * 0.5, "kind": "door", "w": 1.5})


func make() -> void:
	var map := PackedInt32Array()
	map.resize(nu * nv)
	room_at.append(map)
	_add_room(0, 0, 0, nu, nv)
	var l := Light.new()
	l.base = 0.75
	for v: float in [d * 0.25, d * 0.75]:                       # (the sun comes through the canvas)
		l.lamps.append(P(w * 0.5, v, 2.1))
		l.warm.append(0.55)
	for v: float in [0.3, d - 0.3]:
		l.win.append(P(w * 0.5, v, 1.2))
		l.pow.append(1.0)
	rooms[0][0]["light"] = l
	rooms[0][0]["role"] = "tent"
	var c: Color = cfg["wall"]
	var dark := Color(c.r * 0.95, c.g * 0.93, c.b * 0.80, c.a)
	var glow := Color(c.r * 1.05, c.g * 1.0, c.b * 0.8, c.a)
	# the ground sheet
	inn.lit = l
	_ibox(0.1, 0.1, -0.02, w - 0.1, d - 0.1, 0.02, Kit.C(Kit.BURLAP, 0.34, 0.30, 0.20), 1)
	inn.lit = null
	var nb := 4
	for s in 2:
		var u0 := 0.0 if s == 0 else w
		var out := Vector3(-1, 0, 0) if s == 0 else Vector3(1, 0, 0)
		for q in nb:                                                # the slope, sagging a little between the poles
			var v0 := d * q / nb
			var v1 := d * (q + 1) / nb
			for e in 3:
				var t0 := e / 3.0
				var t1 := (e + 1) / 3.0
				var pt := func(t: float, v: float) -> Vector3:
					var sag := sin(t * PI) * 0.07 + sin(v / d * PI * nb) * sin(v / d * PI * nb) * 0.05 * (1.0 - t)
					return P(lerpf(u0 + out.x * 0.30, w * 0.5, t), v, lerpf(EAVE - 0.12, RIDGE_H, t) - sag)
				var nn := (Vector3.UP + out * 1.1).normalized()
				var k := vis.randf_range(0.92, 1.07)
				shell.face(pt.call(t0, v0), pt.call(t0, v1), pt.call(t1, v1), pt.call(t1, v0), Color(c.r * k, c.g * k, c.b * k, c.a), nn)
				inn.lit = l
				var dn := Vector3(0, -0.03, 0)
				inn.face((pt.call(t0, v0) as Vector3) + dn, (pt.call(t0, v1) as Vector3) + dn, (pt.call(t1, v1) as Vector3) + dn, (pt.call(t1, v0) as Vector3) + dn, glow, -nn)
				inn.lit = null
		# the wall under it
		shell.face(P(u0, 0, EAVE), P(u0, d, EAVE), P(u0, d, -0.1), P(u0, 0, -0.1), c, out)
		inn.lit = l
		inn.face(P(u0 - out.x * 0.04, 0, EAVE), P(u0 - out.x * 0.04, d, EAVE), P(u0 - out.x * 0.04, d, 0), P(u0 - out.x * 0.04, 0, 0), dark, -out)
		inn.lit = null
		sol.box(minf(o.x + u0, o.x + u0 - out.x * 0.08), z0 - 0.2, o.z - d, maxf(o.x + u0, o.x + u0 - out.x * 0.08), z0 + EAVE, o.z, "sand")
		sol.hull(PackedVector3Array([P(u0, 0, EAVE), P(u0, d, EAVE), P(w * 0.5, 0, RIDGE_H), P(w * 0.5, d, RIDGE_H), P(u0, 0, EAVE + 0.06), P(u0, d, EAVE + 0.06), P(w * 0.5, 0, RIDGE_H + 0.06), P(w * 0.5, d, RIDGE_H + 0.06)]), "sand")
		for q in 5:                                                 # ropes and pegs
			var v := d * q / 4.0
			var peg := P(u0 + out.x * 1.35, v, 0.0)
			peg.y = g.ground(g.px(peg.x), g.py(peg.z))
			det.tube(P(u0 + out.x * 0.28, v, EAVE - 0.10), peg + Vector3(0, 0.12, 0), 0.012, 0.012, 4, Kit.C(Kit.BURLAP, 0.62, 0.55, 0.38))
			det.tube(peg - Vector3(0, 0.1, 0), peg + Vector3(0, 0.20, 0), 0.028, 0.02, 5, POLE)
	for e in 2:                                                     # the ends: flaps tied back
		var v := 0.0 if e == 0 else d
		var out := Vector3(0, 0, 1) if e == 0 else Vector3(0, 0, -1)
		for s in 2:
			var a := 0.0 if s == 0 else w
			var b := w * 0.5 - 0.80 if s == 0 else w * 0.5 + 0.80
			var top := lerpf(EAVE, RIDGE_H, absf(b - a) / (w * 0.5))
			for f: Array in [[out, c, 0.0], [-out, dark, 0.03]]:
				var z := P(0, v, 0) - P(0, 0, 0) - out * float(f[2])
				shell.day = Vector2(1.0 if float(f[2]) == 0.0 else 0.6, 0)
				shell.face(P(a, 0, -0.1) + z, P(b, 0, -0.1) + z, P(b, 0, top) + z, P(a, 0, EAVE) + z, f[1], f[0])
			shell.day = Vector2(1, 0)
			shell.tube(P(b, v, 0.1) + out * 0.05, P(b, v, top - 0.1) + out * 0.05, 0.10, 0.06, 7, dark, true, true)
			sol.box(o.x + minf(a, b), z0 - 0.2, o.z - v - 0.04, o.x + maxf(a, b), z0 + EAVE, o.z - v + 0.04, "sand")
			keep[0].append(Rect2(b - 0.2 if s == 0 else b - 0.2, 0.0, 0.4, d))
		shell.tri(P(w * 0.5 - 0.80, v, 2.42) + out * 0.02, P(w * 0.5 + 0.80, v, 2.42) + out * 0.02, P(w * 0.5, v, RIDGE_H) + out * 0.02, out, c)
		shell.tri(P(w * 0.5 - 0.80, v, 2.42) - out * 0.02, P(w * 0.5 + 0.80, v, 2.42) - out * 0.02, P(w * 0.5, v, RIDGE_H) - out * 0.02, -out, dark)
		posts.append({"pos": P(w * 0.5, v, 0) - out * 0.95, "look": out, "place": nm, "floor": 0, "kind": "door"})
	shell.tube(P(w * 0.5, -0.25, RIDGE_H - 0.02), P(w * 0.5, d + 0.25, RIDGE_H - 0.02), 0.05, 0.05, 7, POLE, true, true)
	keep[0].append(Rect2(w * 0.5 - 0.8, 0.0, 1.6, d))
	_ibox(w * 0.5 - 0.09, d * 0.5 - 0.09, 2.30, w * 0.5 + 0.09, d * 0.5 + 0.09, 2.52, Kit.C(Kit.GLOW, 1.0, 0.70, 0.36), 0)
	var rooms_mesh := inn
	inn = things
	inn.lit = l
	for e: Array in cfg.get("load", []):
		var s: Array = OWN_SIZE.get(e[0], Rooms.SIZE.get(e[0], [1.0, 1.0, "mid"]))
		if place_at(0, float(e[1]), float(e[2]), s[0], s[1], int(e[3])):
			draw(str(e[0]), rooms[0][0])
	inn.lit = null
	inn = rooms_mesh
