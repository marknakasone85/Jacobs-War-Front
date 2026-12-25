extends RefCounted
## A banana: in your hand, in a gorilla's fist, and in bunches on the plants. state 0 whole, 1 peeled, 2 only the skin.
## About 18 cm long, bent, the middle of it at the origin, stalk up (+Y).

const YELLOW := Color(0.94, 0.74, 0.10)
const GREEN := Color(0.62, 0.66, 0.16)
const DARK := Color(0.20, 0.13, 0.06)
const CREAM := Color(0.96, 0.89, 0.68)
static var _made := {}
static var _mat: StandardMaterial3D


static func build(state := 0) -> MeshInstance3D:
	if not _made.has(state):
		_made[state] = _mesh(state)
	var m := MeshInstance3D.new()
	m.name = "Banana"
	m.mesh = _made[state]
	return m


## Five to seven of them on one stalk.
static func bunch(n := 6) -> Node3D:
	var b := Node3D.new()
	b.name = "Bunch"
	for i in n:
		var m := build(0)
		var a := TAU * i / n
		m.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.5)
		m.position = Vector3(sin(a) * 0.055, -0.06 - 0.02 * (i % 2), cos(a) * 0.055)
		b.add_child(m)
	return b


static func _at(t: float) -> Array:          # [the middle line, its direction] from the blossom end (0) to the stalk (1)
	var a := lerpf(-0.75, 0.75, t)
	var r := 0.125
	return [Vector3(0, sin(a) * r, r - cos(a) * r - 0.018), Vector3(0, cos(a), sin(a))]


static func _tube(st: SurfaceTool, from: float, to: float, fat: float, body: Color, tip: Color, sides := 10) -> void:
	var rows := 14
	for i in rows:
		for j in sides:
			var q := []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var t := lerpf(from, to, float(c[0]) / rows)
				var p: Array = _at(t)
				var r := fat * (0.32 + 0.68 * pow(maxf(0.0, sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0))), 0.45))
				if t > 0.9:
					r = lerpf(r, fat * 0.24, (t - 0.9) / 0.1)
				var ang := TAU * float(c[1]) / sides
				var side := Vector3.RIGHT
				var up: Vector3 = (p[1] as Vector3).cross(side).normalized()
				var n := side * cos(ang) + up * sin(ang)
				r *= 1.0 + 0.055 * cos(ang * 5.0)          # five soft edges
				var col := body.lerp(tip, smoothstep(0.90, 1.0, t) + smoothstep(0.06, 0.0, t))
				q.append([p[0] + n * r, n, col])
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[k][2])
				st.set_normal(q[k][1])
				st.add_vertex(q[k][0])


static func _mesh(state: int) -> ArrayMesh:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.5
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if state == 0:
		_tube(st, 0.0, 1.0, 0.019, YELLOW, DARK)
	else:
		_tube(st, 0.0, 0.48, 0.019, YELLOW, DARK)
		if state == 1:
			_tube(st, 0.40, 0.90, 0.0165, CREAM, CREAM)
		for i in 4:                       # the skin hangs down in four flaps
			var a := TAU * (i + 0.5) / 4.0
			var out := Vector3(cos(a), 0, sin(a))
			var root: Vector3 = _at(0.47)[0] + out * 0.016
			var last := root
			for k in 5:
				var u := (k + 1) / 5.0
				var p := root + out * (0.042 * sin(u * 2.1)) + Vector3(0, 0.020 * sin(u * PI) - 0.062 * u * u, 0)
				var w := out.cross(Vector3.UP) * 0.0125
				var w0 := w * (1.0 - 0.75 * (k / 5.0))
				var w1 := w * (1.0 - 0.75 * u)
				for v in [last - w0, p + w1, last + w0, last - w0, p - w1, p + w1]:
					st.set_color(YELLOW.lerp(CREAM, 0.35))
					st.set_normal((out + Vector3.UP * 0.6).normalized())
					st.add_vertex(v)
				last = p
	st.set_material(_mat)
	return st.commit()
