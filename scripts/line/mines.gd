extends Node3D
## Mines in the ground. You can hardly see them: a small dark plate and a bit of turned earth. Whoever steps on one hears a
## click, and then it goes off. A bullet or a blast sets one off too. An animal that smells them marks them (`mark_near`):
## then a little flag stands there, they show on the map, and your squad walks round them.

var game: Node
var list: Array = []                 # {pos, node, flag, t (-1 = quiet), known}
var _mat: StandardMaterial3D
var _flag: StandardMaterial3D


func setup(g: Node) -> void:
	game = g
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.13, 0.12, 0.09)
	_mat.roughness = 0.9
	_flag = StandardMaterial3D.new()
	_flag.albedo_color = Color(1.0, 0.35, 0.1)
	_flag.emission_enabled = true
	_flag.emission = Color(1.0, 0.3, 0.08)
	_flag.emission_energy_multiplier = 0.8
	_flag.cull_mode = BaseMaterial3D.CULL_DISABLED


func add(p: Vector3) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.13
	c.bottom_radius = 0.17
	c.height = 0.05
	c.radial_segments = 14
	m.mesh = c
	m.material_override = _mat
	add_child(m)
	m.global_position = p + Vector3(0, 0.01, 0)
	list.append({"pos": p, "node": m, "flag": null, "t": -1.0, "known": false})


## Everything within `r` of `p` is found: how many new ones.
func mark_near(p: Vector3, r: float) -> int:
	var n := 0
	for m in list:
		if not m["known"] and (m["pos"] as Vector3).distance_to(p) < r:
			m["known"] = true
			n += 1
			var f := Node3D.new()
			var pole := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.008
			c.bottom_radius = 0.008
			c.height = 0.7
			pole.mesh = c
			pole.material_override = _mat
			pole.position.y = 0.35
			f.add_child(pole)
			var cloth := MeshInstance3D.new()
			var q := PrismMesh.new()
			q.size = Vector3(0.16, 0.24, 0.005)
			cloth.mesh = q
			cloth.material_override = _flag
			cloth.rotation.z = -PI / 2
			cloth.position = Vector3(0.12, 0.6, 0)
			f.add_child(cloth)
			add_child(f)
			f.global_position = m["pos"]
			f.rotation.y = randf() * TAU
			m["flag"] = f
	if n > 0 and game.wire:
		game.wire.did("mines", "mark_near", [p, r])
	return n


## Wi-Fi, a friend's computer: this one has gone off (the bang comes by itself).
func gone(p: Vector3) -> void:
	for m in list.duplicate():
		if (m["pos"] as Vector3).distance_to(p) < 0.2:
			list.erase(m)
			(m["node"] as Node).queue_free()
			if m["flag"]:
				(m["flag"] as Node).queue_free()


## Is there one your people know about within a step of here? (brains ask before they walk)
func known_near(p: Vector3, r: float) -> Vector3:
	for m in list:
		if m["known"] and (m["pos"] as Vector3).distance_squared_to(p) < r * r:
			return m["pos"]
	return Vector3.INF


func on_blast(p: Vector3, r: float) -> void:
	for m in list:
		if float(m["t"]) < 0.0 and (m["pos"] as Vector3).distance_to(p) < r * 0.8:
			m["t"] = randf_range(0.1, 0.4)


func _physics_process(dt: float) -> void:
	if game.wire and not game.wire.host:
		return
	for m in list.duplicate():
		if float(m["t"]) >= 0.0:
			m["t"] = float(m["t"]) - dt
			if float(m["t"]) <= 0.0:
				if game.wire:
					game.wire.did("mines", "gone", [m["pos"]])
				list.erase(m)
				(m["node"] as Node).queue_free()
				if m["flag"]:
					(m["flag"] as Node).queue_free()
				game.shots.explode((m["pos"] as Vector3) + Vector3(0, 0.2, 0), 120.0, 4.2, null, 0)
			continue
		for u in game.fighters:
			if u.active() and u.is_physics_processing() and absf(u.global_position.y - (m["pos"] as Vector3).y) < 0.7 and Vector2(u.global_position.x - m["pos"].x, u.global_position.z - m["pos"].z).length() < 0.42:
				if u.team == 0 or (not u.is_player and m["known"]):
					continue                       # they know where their own are, and your squad walks round the ones with a flag
				m["t"] = 0.55
				game.sound("hit/metal", m["pos"], 4.0, 1.8)
				game.note_for(u.uid, "CLICK!")
				break
