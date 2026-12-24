extends Node3D
## A plain stand-in town (--stub): the plan's ground and solid boxes for houses, with the same functions as level.gd, so the
## game can be tested without the real one.

var places: Array = []
var posts: Array = []
var covers: Array = []
var spots := {}
var _p: Dictionary
var _grid := AStarGrid2D.new()
const PROFILE := [[0, -3.0], [44, 0.2], [50, 2.0], [62, 2.0], [84, 4.0], [110, 7.0], [128, 7.0], [146, 11.0], [170, 15.0], [186, 22.0], [232, 22.0]]


func _h(y: float) -> float:
	for i in PROFILE.size() - 1:
		if y <= float(PROFILE[i + 1][0]):
			return lerpf(PROFILE[i][1], PROFILE[i + 1][1], clampf((y - PROFILE[i][0]) / float(PROFILE[i + 1][0] - PROFILE[i][0]), 0.0, 1.0))
	return 22.0


func ground_at(_x: float, z: float) -> float:
	return _h(116.0 - z)


func light(_q: int) -> void:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-35, 60, 0)
	add_child(s)


func build(plan: Dictionary, _q: int) -> void:
	_p = plan
	var body := StaticBody3D.new()
	body.set_meta("surface", "stone")
	add_child(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(0, 232, 2):
		var a := Vector3(-130, _h(y), 116 - y)
		var b := Vector3(130, _h(y), 116 - y)
		var c := Vector3(130, _h(y + 2), 114 - y)
		var d := Vector3(-130, _h(y + 2), 114 - y)
		for v in [a, d, c, a, c, b]:
			st.add_vertex(v)
	st.generate_normals()
	var m := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	body.add_child(cs)
	_grid.region = Rect2i(0, 0, 130, 116)
	_grid.cell_size = Vector2(2, 2)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for b in plan["buildings"] + plan["fort"]["buildings"]:
		var x := float(b[1]) - 130.0
		var y := float(b[2])
		var w := float(b[3])
		var d := float(b[4])
		var h0 := _h(y)
		var bh := float(b[5]) * 3.0
		var hb := StaticBody3D.new()
		hb.set_meta("surface", "stone")
		var bs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(w, bh + 3.0, d)
		bs.shape = bx
		hb.add_child(bs)
		var bm := BoxMesh.new()
		bm.size = bx.size
		var bi := MeshInstance3D.new()
		bi.mesh = bm
		hb.add_child(bi)
		add_child(hb)
		hb.position = Vector3(x + w * 0.5, h0 + bh * 0.5 - 1.0, 116.0 - y - d * 0.5)
		places.append({"name": b[0], "kind": "building", "box": AABB(Vector3(x, h0, 116.0 - y - d), Vector3(w, bh + 3.0, d)), "floors": b[5], "roof": b[6]})
		for q in [[Vector3(x + w * 0.5, h0 + bh + 0.55, 116.0 - y - 0.6), Vector3(0, 0, 1)], [Vector3(x + 0.6, h0 + bh + 0.55, 116.0 - y - d * 0.5), Vector3(-1, 0, 0)]]:
			posts.append({"pos": q[0], "look": q[1], "place": b[0], "floor": b[5], "kind": "roof"})
		for q in [[Vector3(x - 0.7, 0, 116.0 - y - 1.0), Vector3(1, 0, 0)], [Vector3(x + w + 0.7, 0, 116.0 - y - 1.0), Vector3(-1, 0, 0)], [Vector3(x + 1.0, 0, 116.0 - y - d - 0.7), Vector3(0, 0, 1)]]:
			var cp: Vector3 = q[0]
			cp.y = ground_at(cp.x, cp.z)
			covers.append({"pos": cp, "normal": q[1], "high": true, "place": b[0]})
		var head := str(b[0]) == "Headquarters"
		if not head:
			_grid.fill_solid_region(Rect2i(int((x + 130.0) / 2.0), int(y / 2.0), int(w / 2.0) + 1, int(d / 2.0) + 1))
		else:
			bs.disabled = true
	for s in plan["sandbags"]:
		var sp := Vector3(float(s[0]) - 130.0, 0, 116.0 - float(s[1]))
		sp.y = ground_at(sp.x, sp.z)
		for n in [Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			covers.append({"pos": sp - n * 0.8, "normal": n, "high": false, "place": "the square"})
		var wb := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var wx := BoxShape3D.new()
		wx.size = Vector3(4, 1.1, 0.6)
		ws.shape = wx
		wb.add_child(ws)
		add_child(wb)
		wb.position = sp + Vector3(0, 0.5, 0)
	var sf: Array = plan["fort"]["safe"]
	spots["safe"] = Vector3(float(sf[0]) - 130.0, 22.0, 116.0 - float(sf[1]))


func place_name(p: Vector3) -> String:
	for pl in places:
		if (pl["box"] as AABB).grow(0.3).has_point(p + Vector3(0, 0.3, 0)):
			return str(pl["name"])
	var y := 116.0 - p.z
	if y > 112 and y < 144 and p.x > -20 and p.x < 23:
		return "the square"
	if y < 62:
		return "the quay" if y > 50 else "the beach"
	return "Baker Street" if y < 118 else ("High Street" if y < 150 else "Fort Road")


func floor_of(p: Vector3) -> int:
	for pl in places:
		var b: AABB = pl["box"]
		if b.grow(0.3).has_point(p + Vector3(0, 0.3, 0)):
			return mini(int((p.y - b.position.y + 0.3) / 3.0), int(pl["floors"]))
	return -1


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := Vector2i(clampi(int((from.x + 130.0) / 2.0), 0, 129), clampi(int((116.0 - from.z) / 2.0), 0, 115))
	var b := Vector2i(clampi(int((to.x + 130.0) / 2.0), 0, 129), clampi(int((116.0 - to.z) / 2.0), 0, 115))
	var out := PackedVector3Array()
	if _grid.is_point_solid(a):
		out.append(from)
		out.append(to)
		return out
	for q in _grid.get_point_path(a, b, true):
		var x := q.x - 129.0
		var z := 115.0 - q.y
		out.append(Vector3(x, ground_at(x, z), z))
	if out.size() > 0:
		out.append(to)
	return out


func blast(_p0: Vector3, _r: float, _d: float) -> int:
	return 0


func break_glass(_b: Object, _p0: Vector3) -> void:
	pass


func open_gate(_w: String) -> void:
	pass
