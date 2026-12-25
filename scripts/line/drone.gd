extends "res://scripts/line/car.gd"
## The Falconer's drones. Small, quick, loud. "scout": hangs over you and tells everybody where you are (shoot it, or get
## indoors). "gun": hovers and shoots in short bursts. "bomb": comes straight at you with a whine; shoot it or run.

var sort := "scout"
var _vel := Vector3.ZERO
var _seen_me := 0.0
var _hover := Vector3.ZERO
var _new_t := 0.0
var _dive := false
var _rotors: Array = []
var _blink: MeshInstance3D
var _whine: AudioStreamPlayer3D


func setup(g: Node, id: int, road: PackedVector3Array) -> void:
	kit_id = "e_drone"
	super.setup(g, id, road)
	_gun = {"id": "smg", "g": G.GUNS["smg"], "ammo": 999, "spare": 0, "cool": 0.0, "reload": 0.0, "heat": 0.0}
	global_position = road[0]
	_hover = road[0]


func _has_hull() -> bool:
	return false


func _boxes() -> Array:
	return [[Vector3(0.95, 0.42, 0.95), Vector3.ZERO]]


func _bullet_share() -> float:
	return 1.0


func _make_model() -> void:
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.07, 0.08)
	dark.roughness = 0.5
	dark.metallic = 0.3
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.9, 0.1, 0.05)
	red.emission_enabled = true
	red.emission = Color(1.0, 0.1, 0.05)
	red.emission_energy_multiplier = 3.0
	var blur := StandardMaterial3D.new()
	blur.albedo_color = Color(0.1, 0.1, 0.1, 0.32)
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	_piece(SphereMesh.new(), Vector3.ZERO, Vector3(0.44, 0.24, 0.58), dark)
	_piece(BoxMesh.new(), Vector3(0, -0.13, -0.16), Vector3(0.15, 0.12, 0.18), dark)      # the camera, or the gun
	if sort == "gun":
		_piece(BoxMesh.new(), Vector3(0, -0.14, -0.42), Vector3(0.035, 0.035, 0.5), dark)
	elif sort == "bomb":
		_piece(CylinderMesh.new(), Vector3(0, -0.2, 0.0), Vector3(0.18, 0.13, 0.18), red)
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var at := Vector3(sin(a) * 0.52, 0.06, cos(a) * 0.52)
		var arm := _piece(BoxMesh.new(), at * 0.55, Vector3(0.05, 0.035, 0.5), dark)
		arm.rotation.y = a
		_piece(CylinderMesh.new(), at + Vector3(0, 0.03, 0), Vector3(0.07, 0.05, 0.07), dark)
		_rotors.append(_piece(CylinderMesh.new(), at + Vector3(0, 0.075, 0), Vector3(0.42, 0.004, 0.42), blur))
	_blink = _piece(SphereMesh.new(), Vector3(0, 0.13, 0.2), Vector3(0.05, 0.05, 0.05), red)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, -0.14, -0.7)
	model.add_child(_muzzle)


## A unit-sized shape scaled to `s` (metres).
func _piece(mesh: Mesh, at: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	if mesh is SphereMesh:
		(mesh as SphereMesh).radius = 0.5
		(mesh as SphereMesh).height = 1.0
		(mesh as SphereMesh).radial_segments = 20
		(mesh as SphereMesh).rings = 10
	elif mesh is CylinderMesh:
		(mesh as CylinderMesh).top_radius = 0.5
		(mesh as CylinderMesh).bottom_radius = 0.5
		(mesh as CylinderMesh).height = 1.0
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.scale = s
	i.position = at
	i.material_override = m
	model.add_child(i)
	return i


func eye() -> Vector3:
	return global_position


func chest() -> Vector3:
	return global_position


func muzzle() -> Node3D:
	return _muzzle


func begin() -> void:
	_engine = AudioStreamPlayer3D.new()
	var a: Array = game.bank._sets.get("loop/drone", [])
	if not a.is_empty():
		_engine.stream = a[0]
		_engine.unit_size = 7.0
		_engine.max_db = 2.0
		_engine.volume_db = -8.0               # it hums all the time: a gun must be louder (tools/sound_levels.py)
		_engine.pitch_scale = {"scout": 1.0, "gun": 0.85, "bomb": 1.25}[sort]
		add_child(_engine)
		_engine.play()


func _physics_process(dt: float) -> void:
	if not alive:
		return
	if game.wire and game.wire.steer(self, dt):
		return
	suppressed = 0.0
	fired_t = maxf(0.0, fired_t - dt)
	_find(dt)
	var want := _hover
	var fast := 7.0
	var t: Node = _target if is_instance_valid(_target) else null
	if t:
		match sort:
			"scout":
				_new_t -= dt
				if _new_t <= 0.0:
					_new_t = randf_range(3.0, 6.0)
					_hover = t.global_position + Vector3(randf_range(-9, 9), randf_range(9.0, 13.0), randf_range(-9, 9))
				_seen_me += dt
				if _seen_me > 2.0 and t.team == 1:
					_seen_me = 0.0
					for u in game.foes():
						if u.active() and u.brain and u.global_position.distance_to(t.global_position) < 70.0:
							u.brain.alert(t.global_position)
					if t.is_player:
						game.tip_for(t.uid, "drone", "That drone tells them where you are. Shoot it down, or get indoors.", 8.0)
			"gun":
				_new_t -= dt
				if _new_t <= 0.0:
					_new_t = randf_range(2.0, 4.0)
					var off: Vector3 = global_position - t.global_position
					off.y = 0.0
					_hover = t.global_position + off.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) * randf_range(9.0, 15.0) + Vector3(0, randf_range(4.0, 7.0), 0)
			"bomb":
				if _dive or global_position.distance_to(t.global_position) < 34.0:
					if not _dive:
						_dive = true
						if t.is_player:
							game.tip_for(t.uid, "bombdrone", "A drone with a bomb! Shoot it, or run.", 6.0)
					want = t.chest()
					fast = 10.5
				else:
					_hover = t.global_position + Vector3(0, 14.0, 0)
	else:
		_seen_me = maxf(0.0, _seen_me - dt)
	if not (_dive and t):
		want = _hover
	var to := want - global_position
	# round walls, not through them
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + to.limit_length(3.0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		to = (hit["normal"] as Vector3) * 3.0 + Vector3(0, 2.5, 0)
	_vel = _vel.lerp(to.normalized() * minf(fast, to.length() * 1.6), minf(1.0, dt * 2.6))
	global_position += _vel * dt
	velocity = _vel
	speed = _vel.length()
	var look_at_: Vector3 = (t.global_position - global_position) if t else _vel
	if Vector2(look_at_.x, look_at_.z).length() > 0.3:
		rotation.y = lerp_angle(rotation.y, atan2(-look_at_.x, -look_at_.z), minf(1.0, dt * 4.0))
	_looks(dt)
	if sort == "gun":
		_burst_at(dt, t)
	elif sort == "bomb" and _dive and t and global_position.distance_to(t.chest()) < 1.9:
		hp = 0.0
		_blow_up("blast")


## It leans the way it goes, its light blinks, it hums.
func _looks(dt: float) -> void:
	if copy:
		_vel = velocity
		speed = _vel.length()
		_dive = sort == "bomb" and speed > 8.5
	var side := global_basis.inverse() * _vel
	model.rotation = model.rotation.lerp(Vector3(clampf(side.z * 0.05, -0.4, 0.4), 0, clampf(-side.x * 0.05, -0.4, 0.4)), minf(1.0, dt * 5.0))
	_blink.visible = fmod(game.clock * (6.0 if _dive else 1.6), 1.0) < 0.5
	if _engine:
		_engine.pitch_scale = lerpf(_engine.pitch_scale, {"scout": 1.0, "gun": 0.85, "bomb": 1.25}[sort] * (1.0 + speed * 0.03) * (1.35 if _dive else 1.0), dt * 3.0)


func _find(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 0.5
	var best := minf(80.0, game.see_far)
	_target = null
	for u in game.fighters:
		if u.team == 1 and u.active():
			var d: float = u.global_position.distance_to(global_position) * (0.7 if u.is_player else 1.0)
			if d < best and game.can_see(self, u):
				best = d
				_target = u
	var e := 1.9 * float(game.level_data["aim"])
	_err = Vector2(randfn(0.0, deg_to_rad(e)), randfn(0.0, deg_to_rad(e)))


func _burst_at(dt: float, t: Node) -> void:
	_gun["cool"] = maxf(0.0, float(_gun["cool"]) - dt)
	if t == null or not game.playing:
		return
	var to: Vector3 = t.chest() - eye()
	_yaw = atan2(-to.x, -to.z) + _err.x
	_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + _err.y
	if _burst > 0.0:
		_burst -= dt
		if float(_gun["cool"]) <= 0.0:
			_gun["cool"] = 60.0 / 480.0
			fired_t = 0.1
			game.shots.fire(self, _gun, 1.0)
		if _burst <= 0.0:
			_rest = randf_range(1.4, 2.6)
			game.done_shooting(self)
	else:
		_rest -= dt
		if _rest <= 0.0 and to.length() < 40.0 and game.may_shoot(self, t):
			_burst = randf_range(0.35, 0.7)


func take_hit(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	super.take_hit(dmg, from, shooter, at, how)


func _blow_up(how: String) -> void:
	alive = false
	last_how = how
	collision_layer = 0
	game.on_dead(self, how)
	game.fighters.erase(self)
	if _engine:
		_engine.stop()
	var who: Node = game.by_uid(last_shooter)
	if sort == "bomb":
		game.shots.explode(global_position, 95.0, 5.0, self if _dive and how == "blast" and hp <= 0.0 and last_shooter == 0 else who, 0 if last_shooter == 0 else 1)
	else:
		if game.fx:
			game.fx.explosion(global_position, Vector3.UP, 1.2, "he")
		game.bank.play("boom/bang", global_position, -8.0, 1.5)
	queue_free()


func _process(_dt: float) -> void:
	pass
