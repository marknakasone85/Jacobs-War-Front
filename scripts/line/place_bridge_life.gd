extends Node3D
## Who's happy about the rain in level 10: ducks in a row, on the pond and through the rice, and frogs that sit in the road and hop
## out of the way of whoever comes. Looks only: nothing to bump into, and nothing hurts them (they're always somewhere else).
##   plan "ducks": [[x, y, r, how many, way round (1 or -1)], ...]      plan "frogs": [[x, y], ...]

const Kit := preload("res://scripts/line/town_kit.gd")
const FAR := 60.0

var place: Node3D
var _rows: Array = []                     # {c, r, way, birds: [node], a}
var _frogs: Array = []                    # {node, home, at, to, t, wait}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(pl: Node3D) -> void:
	place = pl
	_rng.seed = 5
	var white := _duck(Color(0.93, 0.91, 0.84), 1.0)
	var brown := _duck(Color(0.46, 0.34, 0.22), 0.95)
	var small := _duck(Color(0.95, 0.80, 0.30), 0.42)
	for e: Array in pl.plan.get("ducks", []):
		var row := {"c": pl.at(e[0], e[1]), "r": float(e[2]), "way": float(e[4]), "birds": [], "a": _rng.randf() * TAU}
		for k in int(e[3]):
			row["birds"].append(_put(white if k == 0 else (brown if k == 1 else small)))
		_rows.append(row)
	var frog := _frog()
	for e: Array in pl.plan.get("frogs", []):
		var p: Vector3 = pl.at(e[0], e[1])
		var n := _put(frog)
		n.position = p
		n.rotation.y = _rng.randf() * TAU
		_frogs.append({"node": n, "home": p, "at": p, "to": p, "t": 1.0, "wait": _rng.randf_range(1.0, 5.0), "ph": _rng.randf() * TAU})


func _put(m: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.visibility_range_end = FAR
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _duck(c: Color, s: float) -> ArrayMesh:
	var m := Kit.Geo.new()
	var body := Kit.CK(Kit.PLAIN, c)
	var bill := Kit.C(Kit.PLAIN, 0.94, 0.56, 0.12)
	m.dome(Vector3(0, 0.10, 0) * s, Vector3(0.13, 0.12, 0.22) * s, 11, 7, body, -PI * 0.5)
	m.tube(Vector3(0, 0.14, 0.16) * s, Vector3(0, 0.22, 0.30) * s, 0.07 * s, 0.015 * s, 7, body, false, true)
	m.tube(Vector3(0, 0.14, -0.15) * s, Vector3(0, 0.32, -0.20) * s, 0.055 * s, 0.045 * s, 8, body, false, false)
	m.dome(Vector3(0, 0.35, -0.22) * s, Vector3(0.062, 0.062, 0.075) * s, 9, 6, body, -PI * 0.5)
	m.obox(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.34, -0.32) * s), Vector3(0.055, 0.022, 0.09) * s, bill, 0)
	for e: float in [-1.0, 1.0]:
		m.dome(Vector3(e * 0.045, 0.37, -0.255) * s, Vector3(0.012, 0.012, 0.012) * s, 5, 3, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05), -PI * 0.5)
		m.dome(Vector3(e * 0.105, 0.13, 0.03) * s, Vector3(0.04, 0.075, 0.15) * s, 8, 5, Kit.CK(Kit.PLAIN, c * 0.86), -PI * 0.5)
	return m.mesh(Kit.material())


func _frog() -> ArrayMesh:
	var m := Kit.Geo.new()
	var g := Kit.C(Kit.PLAIN, 0.34, 0.52, 0.16)
	m.dome(Vector3(0, 0.045, 0), Vector3(0.050, 0.042, 0.070), 9, 6, g, -PI * 0.5)
	m.dome(Vector3(0, 0.062, -0.055), Vector3(0.040, 0.030, 0.036), 8, 5, g, -PI * 0.5)
	for e: float in [-1.0, 1.0]:
		m.dome(Vector3(e * 0.024, 0.090, -0.058), Vector3(0.014, 0.014, 0.014), 7, 5, Kit.C(Kit.PLAIN, 0.86, 0.70, 0.20), -PI * 0.5)
		m.dome(Vector3(e * 0.027, 0.092, -0.068), Vector3(0.007, 0.007, 0.007), 5, 3, Kit.C(Kit.PLAIN, 0.04, 0.04, 0.04), -PI * 0.5)
		m.tube(Vector3(e * 0.045, 0.035, 0.03), Vector3(e * 0.085, 0.045, 0.0), 0.020, 0.014, 6, g, true, true)
		m.tube(Vector3(e * 0.085, 0.045, 0.0), Vector3(e * 0.075, 0.008, 0.055), 0.013, 0.009, 5, g, true, true)
		m.tube(Vector3(e * 0.034, 0.03, -0.045), Vector3(e * 0.050, 0.005, -0.075), 0.010, 0.008, 5, g, true, true)
	return m.mesh(Kit.material())


func _process(dt: float) -> void:
	_t += dt
	for r: Dictionary in _rows:                                     # one behind the other, the smallest ones hurrying
		r["a"] = float(r["a"]) + dt * 0.36 / float(r["r"]) * float(r["way"])
		var c: Vector3 = r["c"]
		for k in (r["birds"] as Array).size():
			var n: Node3D = r["birds"][k]
			var back := 0.0 if k == 0 else 0.52 + (k - 1) * 0.36
			var a: float = float(r["a"]) - back / float(r["r"]) * float(r["way"])
			var rad: float = float(r["r"]) * (1.0 + 0.16 * sin(a * 3.0))
			var p := c + Vector3(cos(a) * rad, 0.13 + sin(_t * 2.6 + k) * 0.012, sin(a) * rad)
			var to := p - n.position
			n.position = p
			if to.length() > 0.0005 and to.length() < 1.0:
				n.rotation.y = atan2(-to.x, -to.z)
			n.rotation.z = sin(_t * 5.0 + k * 1.3) * 0.06
	var cam := get_viewport().get_camera_3d()
	for f: Dictionary in _frogs:
		var n: Node3D = f["node"]
		if cam and cam.global_position.distance_to(n.position) > FAR:
			continue
		if float(f["t"]) < 1.0:                                       # in the air
			f["t"] = minf(1.0, float(f["t"]) + dt / 0.38)
			var t: float = f["t"]
			n.position = (f["at"] as Vector3).lerp(f["to"], t) + Vector3(0, 0.30 * 4.0 * t * (1.0 - t), 0)
			n.rotation.x = lerpf(0.5, -0.5, t) * (1.0 if t < 1.0 else 0.0)
			continue
		n.rotation.x = 0.0
		n.scale = Vector3(1.0, 1.0 + 0.05 * sin(_t * 7.0 + float(f["ph"])), 1.0)
		f["wait"] = float(f["wait"]) - dt
		var scared := cam != null and cam.global_position.distance_to(n.position) < 4.2
		if float(f["wait"]) > 0.0 and not (scared and float(f["wait"]) < 30.0 and _t > 1.0):
			continue
		f["wait"] = _rng.randf_range(4.0, 11.0)
		var d := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
		if scared:
			d = n.position - cam.global_position
		elif n.position.distance_to(f["home"]) > 2.5:
			d = (f["home"] as Vector3) - n.position
		d.y = 0.0
		var to: Vector3 = n.position + d.normalized() * _rng.randf_range(0.6, 1.3)
		to.y = place.ground_at(to.x, to.z) + 0.01
		if absf(to.y - n.position.y) > 0.7:
			continue
		f["at"] = n.position
		f["to"] = to
		f["t"] = 0.0
		n.rotation.y = atan2(-d.x, -d.z)
