extends "res://scripts/line/car.gd"
## One of the Marshal's helicopters: it circles, comes in for a run with its gun, and now and then drops rockets where red
## circles show. Rifles hurt it a little, machine guns more, the anti-air gun a lot, a rocket most. It comes down burning.

const LIFE := 900.0

var centre := Vector3.ZERO        # what it circles
var radius := 48.0
var height := 24.0
var on_ground := false            # parked: doesn't fly, blows up like a truck
var _ang := 0.0
var _vel := Vector3.ZERO
var _run_t := 9.0                 # until the next attack run
var _mode := "circle"             # circle, run, fall
var _rockets := 14.0
var _smoke := 0.0
var _spin := 0.0


func setup(g: Node, id: int, road: PackedVector3Array) -> void:
	kit_id = "e_heli"
	super.setup(g, id, road)


func _make_model() -> void:
	model = Models.build_vehicle("scout_heli", 0, "black")
	model.name = "Model"
	add_child(model)


func _boxes() -> Array:
	return [[Vector3(2.0, 2.2, 4.4), Vector3(0, 1.5, -0.4)], [Vector3(0.7, 0.9, 4.0), Vector3(0, 2.0, 3.6)]]


func _has_hull() -> bool:
	return on_ground


func _bullet_share() -> float:
	return 0.22


func eye() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)


func fly_in(c: Vector3, r: float, h: float, from: Vector3) -> void:
	centre = c
	radius = r
	height = h
	global_position = from
	_ang = atan2(from.x - c.x, from.z - c.z)
	_engine = AudioStreamPlayer3D.new()
	var a: Array = game.bank._sets.get("loop/helicopter", [])
	if not a.is_empty():
		_engine.stream = a[0]
		_engine.unit_size = 22.0
		_engine.max_db = 4.0
		add_child(_engine)
		_engine.play()


func _physics_process(dt: float) -> void:
	if _mode == "fall":
		_fall(dt)
		return
	if not alive:
		return
	if not on_ground and game.wire and game.wire.steer(self, dt):          # Wi-Fi, a friend's computer: the host flies it
		return
	suppressed = 0.0
	fired_t = maxf(0.0, fired_t - dt)
	if on_ground:
		return
	_ang += dt * 0.26
	var want := centre + Vector3(sin(_ang) * radius, height + sin(_ang * 2.3) * 3.0, cos(_ang) * radius)
	_run_t -= dt
	_rockets -= dt
	if _run_t <= 0.0 and game.playing:
		_mode = "run" if _mode == "circle" else "circle"
		_run_t = 7.0 if _mode == "run" else randf_range(8.0, 14.0)
	_pick(dt)
	if _mode == "run" and is_instance_valid(_target):
		var t: Vector3 = _target.global_position
		var from := global_position - t
		from.y = 0.0
		want = t + from.normalized() * 22.0 + Vector3(0, 13.0, 0)
	var to := want - global_position
	_vel = _vel.lerp(to.normalized() * minf(17.0, to.length() * 0.8), minf(1.0, dt * 0.9))
	global_position += _vel * dt
	velocity = _vel
	speed = _vel.length()
	# the nose looks at who it's after, otherwise where it flies
	var yaw := atan2(-_vel.x, -_vel.z) if _vel.length() > 2.0 else rotation.y
	if is_instance_valid(_target) and _mode == "run":
		var d: Vector3 = _target.global_position - global_position
		yaw = atan2(-d.x, -d.z)
	var turn := angle_difference(rotation.y, yaw)
	rotation.y += clampf(turn, -1.3 * dt, 1.3 * dt)
	var ahead := _vel.dot(-global_basis.z)
	rotation.x = lerp_angle(rotation.x, clampf(-ahead * 0.018, -0.3, 0.2), dt * 2.0)
	rotation.z = lerp_angle(rotation.z, clampf(turn * 0.5, -0.4, 0.4), dt * 2.0)
	_shoot(dt)
	_looks(dt)


## The rotor, and smoke when it's badly hit.
func _looks(dt: float) -> void:
	Models.animate_vehicle(model, {"rotor": 1.0, "speed": speed}, dt)
	if copy:
		_vel = velocity
	if hp < max_hp * 0.5 and game.fx:
		_smoke -= dt
		if _smoke <= 0.0:
			_smoke = 0.09
			game.fx._puff(global_position + Vector3(0, 2.0, 0) + global_basis.z * 1.5, Vector3(0, 0.6, 0) - _vel * 0.1, Color(0.06, 0.06, 0.06, 0.6), 0.5, 2.6, 2.4, 0.3, 1.5, 0.0, 2.0)


func _pick(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 0.6
	_target = null
	var best := 110.0
	for u in game.fighters:
		if u.team == 1 and u.active():
			var d: float = u.global_position.distance_to(global_position) * (0.75 if u.is_player else 1.0)
			if d < best and game.can_see(self, u):
				best = d
				_target = u
	var e := 1.7 * float(game.level_data["aim"])
	_err = Vector2(randfn(0.0, deg_to_rad(e)), randfn(0.0, deg_to_rad(e * 0.7)))


func _shoot(dt: float) -> void:
	_gun["cool"] = maxf(0.0, float(_gun["cool"]) - dt)
	if not is_instance_valid(_target) or not game.playing:
		return
	var to: Vector3 = _target.chest() - eye()
	_yaw = atan2(-to.x, -to.z) + _err.x
	_pitch = atan2(to.y, Vector2(to.x, to.z).length()) + _err.y
	if _mode == "run":
		if _burst > 0.0:
			_burst -= dt
			if float(_gun["cool"]) <= 0.0:
				_gun["cool"] = 60.0 / 600.0
				fired_t = 0.1
				game.shots.fire(self, _gun, 1.2)
			if _burst <= 0.0:
				_rest = randf_range(1.2, 2.2)
				game.done_shooting(self)
		else:
			_rest -= dt
			if _rest <= 0.0 and game.may_shoot(self, _target):
				_burst = randf_range(0.8, 1.5)
	elif _rockets <= 0.0:
		_rockets = randf_range(16.0, 24.0)
		var p: Vector3 = _target.global_position
		for i in 2:
			var q := p + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
			q.y = game.level.ground_at(q.x, q.z) if game.level.floor_of(p) < 0 else p.y
			game.mission.strikes.append({"pos": q, "r": 5.0, "t": 2.4 + i * 0.4, "all": 2.4 + i * 0.4})
		game.sound("big/rocket_close", global_position, -2.0)


func _blow_up(how: String) -> void:
	if on_ground:
		super._blow_up(how)
		return
	alive = false
	last_how = how
	last_push = _vel
	_mode = "fall"
	collision_layer = 0
	_spin = 2.5 if uid % 2 == 0 else -2.5
	game.on_dead(self, how)
	game.fighters.erase(self)
	if game.fx:
		game.fx.explosion(global_position + Vector3(0, 2.0, 0), Vector3.UP, 4.0, "vehicle")
	game.bank.play("boom/cannon", global_position, 3.0)
	if not copy:
		game.note_for(last_shooter, "Helicopter shot down!")


func _fall(dt: float) -> void:
	_vel.y -= 7.5 * dt
	_vel.x *= 1.0 - dt * 0.3
	_vel.z *= 1.0 - dt * 0.3
	_spin *= 1.0 + dt * 0.5
	rotation.y += _spin * dt
	rotation.z = lerpf(rotation.z, 0.5, dt)
	global_position += _vel * dt
	Models.animate_vehicle(model, {"rotor": 0.7, "speed": 5.0}, dt)
	if game.fx:
		_smoke -= dt
		if _smoke <= 0.0:
			_smoke = 0.05
			game.fx._puff(global_position + Vector3(0, 1.8, 0), Vector3(0, 1.5, 0), Color(0.05, 0.05, 0.05, 0.75), 0.8, 3.2, 2.6, 0.3, 1.5, 0.0, 2.0)
	var floor_: float = game.level.ground_at(global_position.x, global_position.z)
	if global_position.y <= floor_ + 0.3:
		global_position.y = floor_
		_touch_down()


## What's left of it lies here now. (Wi-Fi: a friend's computer lets it fall by itself, and the host says where it came down.)
func _touch_down() -> void:
	rotation.x = 0.0
	rotation.z = 0.22
	_mode = "down"
	game.hulls.append(self)
	super._blow_up("fall")


func _process(dt: float) -> void:
	super._process(dt)
