extends RefCounted
const R := preload("res://scripts/line/soldier_rig.gd")
const M := preload("res://scripts/line/soldier_mesh.gd")
const Body := preload("res://scripts/line/soldier_body.gd")
const Head := preload("res://scripts/line/soldier_head.gd")
const Mats := preload("res://scripts/line/soldier_mats.gd")

static func build(cls: String, team: int, look: String, _seed := 0) -> Node3D:
	var root := Node3D.new()
	root.name = cls
	var b := M.Buf.new()
	var bd := {}
	var k := {"cloth": M.CAMO}
	var t0 := Time.get_ticks_usec()
	Body.trousers(b, bd, k)
	Body.jacket(b, bd, k)
	Body.sleeves(b, bd, k)
	Body.boots(b, Body.BOOT_TAN)
	if look == "scorn":
		Head.scorn(b, cls)
	else:
		var f := Head.head(b, Head.PEOPLE[_seed % 8], true, cls != "assault")
		if cls == "scout":
			Head.cap(b, k)
			Head.scarf(b, Color(0.62, 0.55, 0.42))
		else:
			var d := Head.helmet(b, k)
			Head.chin_strap(b, f, d)
			if cls == "assault":
				Head.headset(b, f)
			if cls == "engineer":
				Head.goggles(b, d)
	var t1 := Time.get_ticks_usec()
	b.bake()
	var mesh := ArrayMesh.new()
	b.surface(mesh, b.v, 0.02, 0.06)
	print("built ", b.v.size(), " points, tris ", b.tris(0), " ", b.tris(1), " ", b.tris(2), "  ", (t1 - t0) / 1000, " + ", (Time.get_ticks_usec() - t1) / 1000, " ms")
	var g := R.bind_pose()
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	var sn := Skin.new()
	for i in R.COUNT:
		sk.add_bone(R.NAMES[i])
		sk.set_bone_parent(i, R.PARENT[i])
		sk.set_bone_rest(i, g[i] if R.PARENT[i] < 0 else g[R.PARENT[i]].affine_inverse() * g[i])
		sn.add_bind(i, g[i].affine_inverse())
	sk.reset_bone_poses()
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skin = sn
	mi.skeleton = NodePath("..")
	mi.set_surface_override_material(0, Mats.of("scorn" if look == "scorn" else "desert", team))
	return root
