extends "res://scripts/line/place_jungle_plants.gd"
## What grows in level 10: the jungle's trees, ferns and grass (place_jungle_plants.gd), and coconut palms, banana plants, bamboo,
## and rice, in rows, in every field with water in it.
##   plant(list, quality)      the big ones, where place_bridge_props.gd wants them       setup(...)      everything soft, rice too

const STEM := {"tall": 0.36, "tall2": 0.30, "gold": 0.32, "thin": 0.12, "thin2": 0.10, "cecropia": 0.15, "acai": 0.20, "low_palm": 0.24, "coco": 0.20, "banana": 0.17, "bamboo": 0.62}
const MINE := ["coco", "banana", "bamboo"]
const RICE_FAR := [30.0, 40.0, 50.0]
const RICE_SQUARE := 24.0

static var _own := {}

var _rice_bits: Array = []


static func own_mesh(kind: String) -> Mesh:
	if _own.has(kind):
		return _own[kind]
	var r := RandomNumberGenerator.new()
	r.seed = hash("monsoon " + kind) & 0x7fffffff
	var m: Mesh
	match kind:
		"coco": m = Trees._palm(r, {"h": 9.6, "lean": 0.17, "fronds": 15, "flen": 4.1, "fw": 0.62, "r": 0.17, "leaf": "palm", "tint": Color(0.86, 1.14, 0.62), "dead": 2, "nuts": true})
		"banana": m = Trees._banana(r, 3.9, 9)
		_: m = _bamboo(r)
	for k in m.get_surface_count():                                 # wet leaves shine, but only a little
		var mat := m.surface_get_material(k) as ShaderMaterial
		if mat and mat.shader == Trees.LEAF_SHADER:
			mat = mat.duplicate()
			mat.set_shader_parameter("leaf_specular", 0.30)
			mat.set_shader_parameter("leaf_roughness", 0.55)
			(m as ArrayMesh).surface_set_material(k, mat)
	_own[kind] = m
	return m


## A clump of bamboo: canes that lean out and bow under the rain.
static func _bamboo(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var H := 9.0
	for k in 15:
		var a := k * 2.39996 + rng.randf_range(-0.3, 0.3)
		var o := Vector3(cos(a), 0, sin(a))
		var foot := o * rng.randf_range(0.10, 0.62)
		var h := H * rng.randf_range(0.62, 1.05)
		var bow := rng.randf_range(0.12, 0.34)
		var pts := [foot - Vector3(0, 0.3, 0)]
		var radii := [0.055]
		for q in 6:
			var t := q / 5.0
			pts.append(foot + o * h * bow * pow(t, 2.2) + Vector3(0, h * (t - 0.16 * bow * t * t * 3.0), 0))
			radii.append(lerpf(0.05, 0.016, t))
		Trees.tube(bark, pts, radii, 5, H, 1.0, 0.0, 0.7)
		for q in 9:
			var t := lerpf(0.34, 1.0, q / 8.0)
			var i := clampi(int(t * 5.0), 0, 4)
			var c: Vector3 = (pts[i + 1] as Vector3).lerp(pts[i + 2], clampf(t * 5.0 - i, 0.0, 1.0)) if i + 2 < pts.size() else pts[-1]
			var fr: Array = Trees._random_frame(rng, Vector3(o.x, 0.2, o.z), 0.8)
			var s := rng.randf_range(0.50, 0.95) * lerpf(1.0, 0.7, t)
			Trees.card(leaves, c + o * 0.18 - Vector3(0, 0.12, 0), fr[0] * s, fr[1] * s, Vector3(0, c.y - 1.2, 0), H, clampf(0.45 + t * 0.5, 0.3, 1.0), rng.randf(), Rect2(0, 0, 1, 1), 0.7, 1.0)
	return Trees._finish(bark, leaves, Trees.bark_material(4, Color(0.44, 0.52, 0.22), Color(0.30, 0.38, 0.14), 0.0, 0.0), Trees.leaf_material("birch", Color(0.86, 1.22, 0.60), 0.0, 0.8, 0.35))


func plant(list: Dictionary, q: int) -> Array:
	var rest := {}
	var tris := 0
	for kind: String in list:
		if kind in MINE:
			tris += _groups("Own_" + kind, list[kind], own_mesh(kind), NEAR, [120.0, 170.0, 0.0][q], 0)
		else:
			rest[kind] = list[kind]
	var n := super.plant(rest, q)
	return [int(n[0]) + tris, get_child_count()]


# ================================================================ rice
func _grow() -> void:
	super._grow()
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var some: float = [0.55, 0.85, 1.0][quality]
	var y0 := -24.0
	while y0 < ground.half.y * 2.0 + 24.0:
		var x0 := -24.0
		while x0 < ground.half.x * 2.0 + 24.0:
			if _any_rice(x0, y0):
				var b := PackedFloat32Array()
				var y := y0
				while y < y0 + RICE_SQUARE - 0.01:
					var x := x0
					while x < x0 + RICE_SQUARE - 0.01:
						var px := x + r.randf_range(-0.09, 0.09)
						var py := y + r.randf_range(-0.07, 0.07)
						var dice := r.randf()
						var turn := r.randf() * TAU
						var s := r.randf_range(0.46, 0.74)
						if dice < some and ground.in_rice(px, py):
							var bs := Basis(Vector3.UP, turn).scaled(Vector3(s * 0.62, s, s * 0.62))
							b.append_array(PackedFloat32Array([bs.x.x, bs.y.x, bs.z.x, ground.wx(px), bs.x.y, bs.y.y, bs.z.y, float(ground.nature(px, py)) + 0.02, bs.x.z, bs.y.z, bs.z.z, ground.wz(py)]))
						x += 0.86
					y += 0.60
				if not b.is_empty():
					_rice_bits.append([Vector2(x0, y0), b])
			x0 += RICE_SQUARE
		y0 += RICE_SQUARE


func _any_rice(x0: float, y0: float) -> bool:
	for i in 5:
		for j in 5:
			if ground.at_mask(x0 + 2.0 + i * 5.0, y0 + 2.0 + j * 5.0).b > 0.5:
				return true
	return false


func _draw_soft() -> void:
	super._draw_soft()
	var far: float = RICE_FAR[quality]
	var m := _soft_mesh("grass", far)
	for k in m.get_surface_count():
		for e: Array in [["grass_lush", Color(0.36, 0.52, 0.13)], ["grass_dry", Color(0.52, 0.58, 0.20)], ["grass_dark", Color(0.20, 0.36, 0.09)], ["dryness", 0.22], ["brightness", 1.05]]:
			(m.surface_get_material(k) as ShaderMaterial).set_shader_parameter(e[0], e[1])
	for e: Array in _rice_bits:
		var b: PackedFloat32Array = e[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = b.size() / 12
		mm.buffer = b
		var mi := MultiMeshInstance3D.new()
		mi.name = "Rice"
		mi.multimesh = mm
		mi.visibility_range_end = far + RICE_SQUARE * 0.72
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_rice_bits.clear()
