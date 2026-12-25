extends RefCounted
## Steel plates over a soldier's own uniform: the armoured soldier's chest, back, shoulders and thighs. They hang on the
## skeleton's bones, so they move with him. His head has none: that's the way to stop him.

static var _mesh := {}
static var _mat: StandardMaterial3D


static func put_on(model: Node3D) -> void:
	var sk := model.get_node_or_null("Skeleton") as Skeleton3D
	if sk == null:
		return
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.40, 0.41, 0.43)
		_mat.metallic = 0.65
		_mat.roughness = 0.42
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# [bone, where from the bone, turn, radius, half the angle, height, how much the bottom narrows]
	for p in [
			["Spine", Vector3(0, 0.255, 0.015), 0.0, 0.215, 1.05, 0.34, 0.86], ["Spine", Vector3(0, 0.03, 0.01), 0.0, 0.205, 0.85, 0.12, 0.95],
			["Spine", Vector3(0, 0.24, 0.0), PI, 0.235, 0.95, 0.38, 0.9],
			["ArmL", Vector3(-0.015, -0.05, 0.0), PI * 0.5, 0.115, 1.25, 0.20, 1.12], ["ArmR", Vector3(0.015, -0.05, 0.0), -PI * 0.5, 0.115, 1.25, 0.20, 1.12],
			["LegL", Vector3(0, -0.20, 0.0), 0.25, 0.118, 1.15, 0.25, 0.88], ["LegR", Vector3(0, -0.20, 0.0), -0.25, 0.118, 1.15, 0.25, 0.88]]:
		var at := BoneAttachment3D.new()
		at.bone_name = p[0]
		sk.add_child(at)
		var m := MeshInstance3D.new()
		m.mesh = _plate(p[3], p[4], p[5], p[6])
		m.material_override = _mat
		m.position = p[1]
		m.rotation.y = p[2]
		at.add_child(m)


## A piece of a tube, bulging towards -Z, with a rolled edge and bevelled corners.
static func _plate(r: float, half: float, h: float, low: float) -> ArrayMesh:
	var key := "%s|%s|%s|%s" % [r, half, h, low]
	if _mesh.has(key):
		return _mesh[key]
	const N := 12
	const T := 0.012
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(i: int, up: float, out: float) -> Vector3:
		var u := float(i) / N * 2.0 - 1.0
		var cut := 1.0 - 0.32 * pow(absf(u), 5.0)                     # corners rounded off
		var rr := (r + out) * lerpf(low, 1.0, up * 0.5 + 0.5) * (1.0 + 0.05 * (1.0 - u * u))
		return Vector3(sin(u * half) * rr, up * h * 0.5 * cut, -cos(u * half) * rr)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		for v in [a, b, c, a, c, d]:
			st.set_normal(n)
			st.add_vertex(v)
	for i in N:
		var u := (float(i) + 0.5) / N * 2.0 - 1.0
		var n := Vector3(sin(u * half), 0.12, -cos(u * half)).normalized()
		quad.call(pt.call(i, 1.0, T), pt.call(i + 1, 1.0, T), pt.call(i + 1, -1.0, T), pt.call(i, -1.0, T), n)
		quad.call(pt.call(i, 1.0, 0.0), pt.call(i + 1, 1.0, 0.0), pt.call(i + 1, 1.0, T), pt.call(i, 1.0, T), Vector3.UP)
		quad.call(pt.call(i, -1.0, 0.0), pt.call(i + 1, -1.0, 0.0), pt.call(i + 1, -1.0, T), pt.call(i, -1.0, T), Vector3.DOWN)
		if i % 4 == 2:                                                # a rib every so often
			var o := T + 0.007
			quad.call(pt.call(i, 0.7, o), pt.call(i + 1, 0.7, o), pt.call(i + 1, -0.7, o), pt.call(i, -0.7, o), n)
	for i in [0, N]:
		var s := -1.0 if i == 0 else 1.0
		quad.call(pt.call(i, 1.0, 0.0), pt.call(i, 1.0, T), pt.call(i, -1.0, T), pt.call(i, -1.0, 0.0), Vector3(s, 0, 0))
	var m := st.commit()
	_mesh[key] = m
	return m
