extends RefCounted
## The shelf in the team room: a little one of every monster you've beaten (Profile.data["line_hunts"]), asleep or up to something.
## Bronze, silver or gold under it says how hard it was: easy, normal, hard.
##   put_up(world) -> [[node, st]...]        animate(list, dt)

const Beasts := preload("res://scripts/line/beasts.gd")
const Monsters := preload("res://scripts/battle/models_monster.gd")
const METAL := {"easy": Color(0.72, 0.45, 0.25), "normal": Color(0.80, 0.82, 0.86), "hard": Color(1.0, 0.80, 0.30)}
const LEFT := Vector3(-2.06, 3.56, -5.66)          # over the big window
const GAP := 0.59


static func put_up(world: Node3D) -> Array:
	var out := []
	var had: Dictionary = Profile.data.get("line_hunts", {})
	if had.is_empty():
		return out
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.40, 0.26, 0.15)
	wood.roughness = 0.6
	_box(world, Vector3(GAP * Beasts.ROWS.size() + 0.1, 0.05, 0.46), LEFT + Vector3(GAP * (Beasts.ROWS.size() - 1) * 0.5, -0.10, 0), wood)
	for i in Beasts.ROWS.size():
		var r: Dictionary = Beasts.ROWS[i]
		if not had.has(str(r["id"])) or not r.has("toy"):
			continue
		var m: Node3D = Monsters.build(str(r["model"]))
		if m == null:
			continue
		var toy: Dictionary = r["toy"]
		world.add_child(m)
		m.position = LEFT + Vector3(GAP * i, -0.03 + float(toy.get("up", 0.0)), 0.0)
		m.scale = Vector3.ONE * float(toy["scale"])
		m.rotation.y = deg_to_rad(float(toy["turn"]))
		var steel := StandardMaterial3D.new()
		steel.albedo_color = METAL.get(str(had[r["id"]]), METAL["easy"])
		steel.metallic = 0.8
		steel.roughness = 0.3
		_box(world, Vector3(GAP - 0.08, 0.045, 0.42), LEFT + Vector3(GAP * i, -0.055, 0), steel)
		out.append([m, (toy["st"] as Dictionary).duplicate()])
	return out


static func _box(world: Node3D, size: Vector3, p: Vector3, m: Material) -> void:
	var i := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	i.mesh = b
	i.material_override = m
	i.position = p
	world.add_child(i)


static func animate(list: Array, dt: float) -> void:
	for q in list:
		Monsters.animate(q[0], q[1], dt)
