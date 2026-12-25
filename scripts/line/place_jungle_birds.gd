extends Node3D
## Macaws at Sloth Border (level 7), scarlet, blue and gold, green: some fly in pairs in big rounds over the river and the village,
## some sit on the rails and roofs, turn their heads and now and then flap. Looks only: nothing to bump into, nothing hurts them.

const Kit := preload("res://scripts/line/town_kit.gd")
const COLS := [[Color(0.88, 0.10, 0.08), Color(0.98, 0.76, 0.12), Color(0.12, 0.34, 0.78)], [Color(0.12, 0.42, 0.82), Color(0.98, 0.72, 0.10), Color(0.10, 0.26, 0.60)], [Color(0.26, 0.62, 0.20), Color(0.92, 0.22, 0.14), Color(0.16, 0.40, 0.66)]]
const BLACK := Color(0.07, 0.07, 0.07, 16 / 255.0)
const FAR := 130.0

var _fly: Array = []                      # [node, centre, radius x, radius z, height, speed, phase]
var _sit: Array = []                      # [node, phase]
var _t := 0.0


func setup(place: Node3D) -> void:
	var k := 0
	for e: Array in [[122, 128, 46, 30, 21, 0.17], [122, 128, 46, 30, 21, 0.17], [150, 70, 60, 34, 26, -0.13], [150, 70, 60, 34, 26, -0.13], [70, 96, 40, 44, 30, 0.12], [196, 150, 44, 40, 27, 0.14], [196, 150, 44, 40, 27, 0.14], [110, 176, 30, 40, 24, -0.16]]:
		var b := _bird(k % 3)
		_fly.append([b, place.at(e[0], e[1]), float(e[2]), float(e[3]), float(e[4]) + (k % 2) * 1.1, float(e[5]), k * 2.6 if k % 2 == 0 else (k - 1) * 2.6 + 0.07])
		k += 1
	for e: Array in place.plan.get("perches", []):                   # [x, y, height, degrees]
		var b := _bird(k % 3)
		b.position = place._g.W(e[0], e[1], e[2])
		b.rotation.y = deg_to_rad(float(e[3]))
		_sit.append([b, k * 1.7])
		k += 1


func _bird(c: int) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var main: Color = COLS[c][0]
	var mid: Color = COLS[c][1]
	var tip: Color = COLS[c][2]
	var m := Kit.Geo.new()
	var p := func(q: Color) -> Color: return Kit.CK(Kit.PLAIN, q)
	m.dome(Vector3(0, 0, 0), Vector3(0.095, 0.10, 0.20), 9, 6, p.call(main), -PI * 0.5)
	m.dome(Vector3(0, 0.08, -0.20), Vector3(0.075, 0.08, 0.085), 9, 6, p.call(main), -PI * 0.5)
	for s: float in [-1.0, 1.0]:
		m.dome(Vector3(s * 0.052, 0.085, -0.235), Vector3(0.036, 0.034, 0.034), 7, 4, Kit.C(Kit.PLAIN, 0.94, 0.92, 0.86), -PI * 0.5)
		m.dome(Vector3(s * 0.078, 0.092, -0.245), Vector3(0.012, 0.012, 0.012), 5, 3, BLACK, -PI * 0.5)
	m.tube(Vector3(0, 0.085, -0.27), Vector3(0, 0.045, -0.335), 0.036, 0.022, 7, BLACK, false, true)
	m.tube(Vector3(0, 0.045, -0.335), Vector3(0, 0.0, -0.325), 0.022, 0.004, 6, BLACK, false, true)
	for q: Array in [[-0.03, main, 0.62], [0.03, main, 0.62], [0.0, tip, 0.74]]:      # a long tail
		var a := Vector3(q[0], 0.0, 0.16)
		var e := Vector3(float(q[0]) * 1.6, -0.05, q[2])
		for s: float in [1.0, -1.0]:
			m.face(a - Vector3(0.03, 0, 0), a + Vector3(0.03, 0, 0), e + Vector3(0.010, 0, 0), e - Vector3(0.010, 0, 0), p.call(q[1]), Vector3(0, s, 0))
	_mesh(n, "Body", m)
	for s: float in [-1.0, 1.0]:
		var w := Kit.Geo.new()
		var rows := [[0.0, 0.19, main, mid], [0.26, 0.20, mid, tip], [0.50, 0.13, tip, tip], [0.62, 0.03, tip, tip]]
		for q in 3:
			var x0: float = rows[q][0]
			var x1: float = rows[q + 1][0]
			var z0 := -0.09 + x0 * 0.10
			var z1 := -0.09 + x1 * 0.16
			for u: float in [1.0, -1.0]:
				w.face(Vector3(s * x0, 0, z0), Vector3(s * x1, 0, z1), Vector3(s * x1, 0, z1 + float(rows[q + 1][1]) * 0.5), Vector3(s * x0, 0, z0 + float(rows[q][1]) * 0.5), p.call(rows[q][2]), Vector3(0, u, 0))
				w.face(Vector3(s * x0, 0, z0 + float(rows[q][1]) * 0.5), Vector3(s * x1, 0, z1 + float(rows[q + 1][1]) * 0.5), Vector3(s * x1, 0, z1 + float(rows[q + 1][1])), Vector3(s * x0, 0, z0 + float(rows[q][1])), p.call(rows[q][3]), Vector3(0, u, 0))
		var wn := _mesh(n, "WingL" if s < 0.0 else "WingR", w)
		wn.position = Vector3(s * 0.06, 0.05, -0.02)
	n.scale = Vector3.ONE * 1.25
	return n


func _mesh(n: Node3D, nm: String, g: Kit.Geo) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = g.mesh(Kit.material())
	mi.visibility_range_end = FAR
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return mi


func _process(dt: float) -> void:
	_t += dt
	for e: Array in _fly:
		var n: Node3D = e[0]
		var a := _t * float(e[5]) + float(e[6])
		var c: Vector3 = e[1]
		var p := Vector3(c.x + cos(a) * float(e[2]), float(e[4]) + sin(a * 2.3) * 2.0, c.z + sin(a * 1.0) * float(e[3]) + sin(a * 2.0) * 7.0)
		var d := p - n.position
		n.position = p
		if d.length() > 0.001 and d.length() < 5.0:
			n.basis = Basis.looking_at(d.normalized(), Vector3.UP).scaled(Vector3.ONE * 1.25)
		var glide := smoothstep(-0.2, 0.5, sin(_t * 0.7 + float(e[6])))
		_wings(n, sin(_t * 11.0 + float(e[6])) * 0.75 * glide + 0.10)
	for e: Array in _sit:
		var n: Node3D = e[0]
		var s := _t + float(e[1])
		var flap := smoothstep(0.985, 1.0, sin(s * 0.31)) 
		var folded := 1.0 - flap
		n.get_node("WingL").rotation = Vector3(0, 1.30 * folded, 1.25 * folded + sin(s * 16.0) * 0.8 * flap)
		n.get_node("WingR").rotation = Vector3(0, -1.30 * folded, -1.25 * folded - sin(s * 16.0) * 0.8 * flap)
		n.get_node("Body").rotation = Vector3(0.75 + sin(s * 0.9) * 0.06, 0, sin(s * 1.7) * 0.05)


static func _wings(n: Node3D, a: float) -> void:
	n.get_node("WingL").rotation = Vector3(0, 0, -a)
	n.get_node("WingR").rotation = Vector3(0, 0, a)
