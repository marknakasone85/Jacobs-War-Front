extends "res://scripts/line/car.gd"
## A troop truck: it drives in, stops, and soldiers jump off the back one after the other. Hit it before it stops and
## nobody gets out. Bullets do go through this one, it just takes a lot of them; a rocket or two grenades is quicker.
## Empty, it backs away again; destroyed, it stays and burns.

const TRUCK := "res://scripts/line/truck_model.gd"
const FAST := 8.5

signal unloaded(at: Vector3, n: int)

var cargo := 0                    # soldiers still in the back
var goal := Vector3.INF           # where they go when they're out
var kits: Array = ["e_rifle", "e_storm", "e_rifle"]

var _s := 0.0                     # metres along the road
var _len := 0.0
var _state := "in"                # in, out (they jump), wait, back
var _wait := 0.0
var _tm = null


func setup(g: Node, id: int, road: PackedVector3Array) -> void:
	kit_id = "e_truck"
	super.setup(g, id, road)
	for i in road.size() - 1:
		_len += road[i].distance_to(road[i + 1])


func _make_model() -> void:
	if ResourceLoader.exists(TRUCK):
		_tm = load(TRUCK)
		model = _tm.build()
	else:
		model = Models.build_vehicle("apc", 0, "black")
	model.name = "Model"
	add_child(model)


func _boxes() -> Array:
	return [[Vector3(2.4, 2.3, 6.9), Vector3(0, 1.65, 0)]]


func eye() -> Vector3:
	return global_position + Vector3(0, 2.2, 0)


func _physics_process(dt: float) -> void:
	if not alive:
		return
	if game.wire and game.wire.steer(self, dt):
		return
	suppressed = 0.0
	match _state:
		"in":
			var want := FAST
			var left := _len - _s
			if left < 14.0:
				want = maxf(1.2, FAST * left / 14.0)
			if left < 0.3 or _blocked():
				want = 0.0
				if speed < 0.4:
					_state = "out"
					_wait = 0.6
			for u in game.fighters:           # it doesn't drive over people
				if u != self and u.alive and u.global_position.distance_to(global_position - global_basis.z * 5.0) < 2.4:
					want = 0.0
			speed = move_toward(speed, want if game.playing else 0.0, dt * (3.0 if want > speed else 6.5))
			_s += speed * dt
		"out":
			speed = 0.0
			_wait -= dt
			if _wait <= 0.0:
				_wait = 0.55
				if cargo > 0:
					cargo -= 1
					unloaded.emit(global_position + global_basis.z * 4.6 + global_basis.x * randf_range(-0.8, 0.8), kits[cargo % kits.size()])
				else:
					_state = "wait"
					_wait = 5.0
					game.fighters.erase(self)          # nobody needs to shoot at an empty truck (but you can)
		"wait":
			_wait -= dt
			if _wait <= 0.0:
				_state = "back"
		"back":
			var clear: bool = not game.fighters.any(func(u): return u.alive and u.global_position.distance_to(global_position + global_basis.z * 5.0) < 2.6)
			speed = move_toward(speed, -5.0 if _s > 0.5 and clear and game.playing else 0.0, dt * 2.5)
			_s = maxf(0.0, _s + speed * dt)
			if _s <= 0.6 and not _watched():
				game.hulls.erase(self)
				queue_free()
				return
	_place(dt)
	_looks(dt)


func _looks(dt: float) -> void:
	if _tm:
		_tm.animate(model, speed, dt)
	else:
		Models.animate_vehicle(model, {"speed": speed, "steer": 0.0, "steer_axles": 2}, dt)
	if _engine:
		Sfx.set_engine(_engine, clampf(absf(speed) / FAST, 0.12, 0.8), clampf(absf(speed) / FAST, 0.0, 1.0) * 0.6)


## On the road, `_s` metres along it, tilted with the ground.
func _place(dt: float) -> void:
	var left := _s
	var p := _road[0]
	var d := (_road[1] - _road[0]).normalized()
	for i in _road.size() - 1:
		var l := _road[i].distance_to(_road[i + 1])
		d = (_road[i + 1] - _road[i]) / l
		p = _road[i] + d * minf(left, l)
		if left <= l:
			break
		left -= l
	rotation.y = rotate_toward(rotation.y, atan2(-d.x, -d.z), dt * 1.2)
	var f := -Vector3(sin(rotation.y), 0, cos(rotation.y))
	var a: float = game.level.ground_at(p.x + f.x * 2.4, p.z + f.z * 2.4)
	var b: float = game.level.ground_at(p.x - f.x * 2.4, p.z - f.z * 2.4)
	p.y = lerpf(global_position.y, (a + b) * 0.5, minf(1.0, dt * 8.0))
	global_position = p
	rotation.x = lerp_angle(rotation.x, atan2(a - b, 4.8), minf(1.0, dt * 5.0))
	velocity = f * speed


## Would you see it vanish?
func _watched() -> bool:
	var p := global_position + Vector3(0, 1.8, 0)
	if not game.cam.is_position_in_frustum(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(game.cam.global_position, p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A wreck on the road ahead: stop here and let them out.
func _blocked() -> bool:
	for h in game.hulls:
		if is_instance_valid(h) and h != self:
			var p: Vector3 = h.global_position - global_position
			var ahead := p.dot(-global_basis.z)
			if ahead > 0.0 and ahead < 10.0 and absf(p.dot(global_basis.x)) < 2.7:
				return true
	return false


func _bullet_share() -> float:
	return 0.13


func _emptied() -> void:
	var inside := cargo
	cargo = 0
	if inside > 0 and not copy:
		game.stats["kills"] += inside
		game.hud.note("Truck turned over: %d soldiers are out" % inside)


func _blow_up(how: String) -> void:
	var inside := cargo
	cargo = 0
	if inside > 0:
		game.truck_stopped(game.by_uid(last_shooter), inside)
	super._blow_up(how)


func _burn_out() -> void:
	if _tm:
		_tm.set_wrecked(model)
	else:
		Models.set_wrecked(model)
