extends CharacterBody3D
## Scorn's armoured car in the last wave on the square: it rolls down Fort Road, stops at the top of the steps and rakes the
## square with its gun. Bullets only scratch it: rockets, grenades, bomb packs and burning drums stop it. It has the same
## fields and functions as fighter.gd, so guns, brains, the radio and the screen treat it like anybody else.

const G := preload("res://scripts/line/guns.gd")
const Models := preload("res://scripts/battle/models.gd")

const SPEED := 5.0
const TURRET := 1.1               # radians a second
const HULL := 512                 # you can't walk through it; brains steer round it instead (brain.gd _round_hulls)

var game: Node
var uid := 0
var team := 0
var kit_id := "e_car"
var kit: Dictionary = {}
var call_sign := ""
var role := ""
var is_player := false
var peer := 0
var copy := false                 # Wi-Fi, on a friend's computer: the host drives it (wire.gd)
var asleep := false
var last_how := ""
var last_push := Vector3.ZERO     # how fast it was when it was hit for the last time (a helicopter falls on from there)
var last_blown := false
var brain = null
var hp := 600.0
var max_hp := 600.0
var alive := true
var downed := false
var bleed := 0.0
var ctl := {"yaw": 0.0, "pitch": 0.0, "fire": false}
var crouch := 0.0
var speed := 0.0
var sprinting := false
var model: Node3D
var place := ""
var last_hit_t := -99.0
var last_hit_from := Vector3.ZERO
var last_shooter := 0
var suppressed := 0.0
var fired_t := 0.0
var grenades := 0
var died_t := 0.0

var _gun := {}
var _road := PackedVector3Array()
var _at := 0
var _turret: Node3D
var _barrel: Node3D
var _muzzle: Node3D
var _target: Node = null
var _look_t := 0.0
var _burst := 0.0
var _rest := 2.0
var _err := Vector2.ZERO
var _yaw := 0.0                   # where the turret points in the world
var _pitch := 0.0
var _engine: AudioStreamPlayer3D
var _glow: OmniLight3D            # the fire's light, once it's a wreck


func setup(g: Node, id: int, road: PackedVector3Array) -> void:
	game = g
	uid = id
	kit = G.KIT[kit_id]
	max_hp = float(kit["hp"]) * lerpf(0.6, 1.0, (float(g.level_data["many"]) - 0.6) / 0.4)
	hp = max_hp
	_road = road
	_gun = {"id": "mg", "g": G.GUNS["mg"], "ammo": 999, "spare": 0, "cool": 0.0, "reload": 0.0, "heat": 0.0}
	collision_layer = 4
	collision_mask = 0
	for spec in _boxes():
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = spec[0]
		cs.shape = b
		cs.position = spec[1]
		add_child(cs)
	if _has_hull():
		_make_hull()
	_make_model()
	_turret = model.get_node_or_null("Turret")
	_barrel = model.get_node_or_null("Turret/Gun")
	_muzzle = model.find_child("Muzzle1*", true, false)


func _has_hull() -> bool:
	return true


## What you bump into. Bullets that hit it count as hits on the vehicle (shots.gd asks for "of").
func _make_hull() -> void:
	var wall := AnimatableBody3D.new()
	wall.set_meta("of", self)
	wall.set_meta("surface", "metal")
	wall.collision_layer = HULL
	wall.collision_mask = 0
	wall.sync_to_physics = false
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(2.9, 2.4, 7.6)
	ws.shape = wb
	ws.position.y = 1.2
	wall.add_child(ws)
	add_child(wall)


func _make_model() -> void:
	model = Models.build_vehicle("apc", 0, "black")
	model.name = "Model"
	add_child(model)


func _boxes() -> Array:
	return [[Vector3(2.8, 1.5, 7.4), Vector3(0, 1.45, 0)], [Vector3(1.4, 0.7, 1.6), Vector3(0, 2.6, 0.4)]]


func _bullet_share() -> float:
	return 0.03


func _burn_out() -> void:
	Models.set_wrecked(model)


func start() -> void:
	global_position = _road[0]
	var d := _road[1] - _road[0]
	rotation.y = atan2(-d.x, -d.z)
	_yaw = rotation.y
	_engine = Sfx.engine("wheeled")
	if _engine:
		add_child(_engine)
		_engine.play()


func eye() -> Vector3:
	return _barrel.global_position if _barrel else global_position + Vector3(0, 2.6, 0)


func chest() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)


func look() -> Vector3:
	return Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))


func gun() -> Dictionary:
	return _gun


func muzzle() -> Node3D:
	return _muzzle if _muzzle else self


func active() -> bool:
	return alive


func _process(_dt: float) -> void:
	if _glow:
		_glow.light_energy = 1.1 + sin(game.clock * 11.0) * 0.25 + sin(game.clock * 23.0 + 1.0) * 0.2


func _physics_process(dt: float) -> void:
	if not alive:
		return
	if game.wire and game.wire.steer(self, dt):
		return
	suppressed = 0.0
	fired_t = maxf(0.0, fired_t - dt)
	_drive(dt)
	_aim(dt)
	_looks(dt)


## Wheels and engine, whoever drives it.
func _looks(dt: float) -> void:
	Models.animate_vehicle(model, {"speed": speed, "steer": 0.0, "steer_axles": 2}, dt)
	if _engine:
		Sfx.set_engine(_engine, clampf(speed / SPEED, 0.12, 0.8), clampf(speed / SPEED, 0.0, 1.0) * 0.6)


func _drive(dt: float) -> void:
	var want := 0.0
	if _at < _road.size() - 1 and game.playing:
		var to := _road[_at + 1] - global_position
		to.y = 0.0
		if to.length() < 0.8:
			_at += 1
		else:
			# somebody's in the way (not one of theirs): slow down, don't drive over people
			want = SPEED
			for u in game.fighters:
				if u != self and u.alive and u.team == 1 and u.global_position.distance_to(global_position - global_basis.z * 5.5) < 3.0:
					want = 0.0
			var yaw := atan2(-to.x, -to.z)
			rotation.y = rotate_toward(rotation.y, yaw, dt * 0.8)
			if absf(angle_difference(rotation.y, yaw)) > 0.6:
				want = minf(want, 2.0)
	speed = move_toward(speed, want, dt * 2.5)
	var f := -Vector3(sin(rotation.y), 0, cos(rotation.y))
	var p := global_position + f * speed * dt
	var a: float = game.level.ground_at(p.x + f.x * 2.6, p.z + f.z * 2.6)
	var b: float = game.level.ground_at(p.x - f.x * 2.6, p.z - f.z * 2.6)
	p.y = lerpf(global_position.y, (a + b) * 0.5, minf(1.0, dt * 6.0))
	global_position = p
	rotation.x = lerp_angle(rotation.x, atan2(a - b, 5.2), minf(1.0, dt * 4.0))
	velocity = f * speed


func _aim(dt: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.35
		_target = null
		var best := 95.0
		for u in game.fighters:
			if u.team != 1 or not u.active():
				continue
			var d: float = u.global_position.distance_to(global_position) * (0.8 if u.is_player else 1.0)
			if d < best and game.can_see(self, u):
				best = d
				_target = u
		var e := 1.5 * float(game.level_data["aim"])
		_err = Vector2(randfn(0.0, deg_to_rad(e)), randfn(0.0, deg_to_rad(e * 0.5)))
	var yaw := rotation.y
	var pitch := 0.0
	if is_instance_valid(_target):
		var to: Vector3 = _target.chest() - eye()
		yaw = atan2(-to.x, -to.z) + _err.x
		pitch = atan2(to.y, Vector2(to.x, to.z).length()) + _err.y
	_yaw = rotate_toward(_yaw, yaw, TURRET * dt)
	_pitch = move_toward(_pitch, clampf(pitch, -0.35, 0.9), dt)
	_point()
	_gun["cool"] = maxf(0.0, float(_gun["cool"]) - dt)
	if not is_instance_valid(_target) or not game.playing:
		_burst = 0.0
		return
	if _burst > 0.0:
		_burst -= dt
		if float(_gun["cool"]) <= 0.0 and absf(angle_difference(_yaw, yaw)) < 0.06:
			_gun["cool"] = 60.0 / 420.0
			fired_t = 0.1
			game.shots.fire(self, _gun, 0.9)
		if _burst <= 0.0:
			_rest = randf_range(1.6, 3.0)
			game.done_shooting(self)
	else:
		_rest -= dt
		if _rest <= 0.0 and absf(angle_difference(_yaw, yaw)) < 0.1 and game.may_shoot(self, _target):
			_burst = randf_range(1.0, 1.9)


## The turret and the barrel, the way the gun looks.
func _point() -> void:
	if _turret:
		_turret.rotation.y = angle_difference(rotation.y, _yaw)
	if _barrel:
		_barrel.rotation.x = _pitch - rotation.x


func take_hit(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	if not alive or game.wire and not game.wire.host:
		return
	if how == "bullet":
		dmg *= _bullet_share()
		if game.fx and randf() < 0.5:
			game.fx.impact(at, (from - at).normalized(), "metal", 0.25)
		if kit_id == "e_car":
			game.tip_for(shooter, "car", "Bullets bounce off it. Use grenades (G), rockets, bomb packs, or a red drum.", 8.0)
	last_hit_t = game.clock
	last_hit_from = from
	last_shooter = shooter
	hp -= dmg
	game.on_hurt(self, dmg, from, shooter, how, at)
	if hp <= 0.0:
		hp = 0.0
		_blow_up(how)


## Gorillas turn it over: no fire, no bang, it just lies on its side and nobody in it feels like fighting.
func tip(side: float, by: int) -> void:
	if not alive:
		return
	alive = false
	last_how = "gorilla"
	speed = 0.0
	last_shooter = by
	if _engine:
		_engine.stop()
	collision_layer = HULL
	set_meta("surface", "metal")
	_emptied()
	game.on_dead(self, "gorilla")
	game.fighters.erase(self)
	set_process(false)
	var flat := Basis(Vector3.UP, rotation.y)
	var from := global_transform
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var b := flat * Basis(Vector3.BACK, -side * 1.5 * k)
		global_transform = Transform3D(from.basis.orthonormalized().slerp(b, minf(1.0, k * 2.0)), from.origin + flat.x * side * 1.5 * k + Vector3(0, 1.15 * k, 0)), 0.0, 1.0, 0.85).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		game.bank.play("break/metal", global_position, 8.0, 0.6)
		game.bank.play("ape/slam", global_position, 4.0, 0.8)
		game.shake(global_position, 9.0)
		if game.fx:
			for i in 14:
				game.fx._puff(global_position + Vector3(randf_range(-2.2, 2.2), 0.2, randf_range(-3, 3)), Vector3(randf_range(-2, 2), randf_range(0.4, 1.6), randf_range(-2, 2)), Color(0.62, 0.52, 0.38, 0.5), 0.6, 2.4, randf_range(1.0, 1.8), 0.2, 1.6, 0.0, 1.0))


func _emptied() -> void:
	pass


func _blow_up(how: String) -> void:
	alive = false
	last_how = how
	if game.wire and has_meta("thing"):          # one that every computer has made by itself (mission_base.gd thing())
		game.wire.did("mission", "thing_does", [str(get_meta("thing")), "_blow_up", [how]])
	speed = 0.0
	_burn_out()
	if _engine:
		_engine.stop()
	collision_layer = HULL              # a wreck stops bullets and you
	set_meta("surface", "metal")
	if how != "fall":                   # (a helicopter has already been counted when it hits the ground)
		game.on_dead(self, how)
	game.fighters.erase(self)            # it stays where it is, as cover
	if game.fx:
		game.fx.explosion(global_position + Vector3(0, 1.2, 0), Vector3.UP, 7.0, "vehicle")
		game.fx.wreck_fire(global_position + Vector3(0, 1.3, 0), 1.5, 3600.0)          # it burns until the mission ends
	game.bank.loop_on("fire/crackle", self, 4.0)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.16)
	_glow.omni_range = 11.0
	_glow.position = Vector3(0, 2.6, 0)
	add_child(_glow)
	game.shots.explode.call_deferred(global_position + Vector3(0, 1.0, 0), 160.0, 6.5, game.by_uid(last_shooter), 1, true)
