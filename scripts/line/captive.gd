extends Node3D
## Somebody you've caught: he walks along behind you with his hands in front of him in zip ties, very politely. The Marshal in
## level 5, Scorn himself at the end. Nobody shoots at him and he can't get lost: far away and out of sight, he catches up.

const Models := preload("res://scripts/line/soldier_model.gd")
const LOOKS := {"marshal": "marshal", "falconer": "falconer", "colonel": "colonel", "admiral": "admiral", "scorn": "scorn_boss"}

var game: Node
var who := ""
var model: Node3D
var riding: Node3D
var seat := Vector3.ZERO
var _st := {"speed": 0.0, "captive": true, "aim_pitch": 0.0, "dead": false}
var _path := PackedVector3Array()
var _pi := 0
var _path_t := -9.0
var _v := 0.0
var wait_t := 0.0                    # he stands still so long first, looking at you: you want to see him in zip ties


func setup(g: Node, id: String, p: Vector3) -> void:
	game = g
	who = id
	model = Models.build_soldier("assault", 0, str(LOOKS.get(who, "scorn")))
	add_child(model)
	global_position = p
	look_at_from_position(p, Vector3(game.me.global_position.x, p.y, game.me.global_position.z) + Vector3(0.01, 0, 0))


## He sits down in whatever you ride out on.
## With friends (wire.gd): the host's one walks, the others' only look like it.
func cast() -> Array:
	return [[self, _st]]


func play(_i: int, doing: Dictionary, dt: float, sp: float) -> void:
	if float(doing.get("crouch", 0.0)) > 0.5:          # he sits in something
		sp = 0.0
	doing["speed"] = sp
	doing["move"] = Vector2(0, 1) if sp > 0.3 else Vector2.ZERO
	Models.animate_soldier(model, doing, dt)


func board(c: Node3D, at: Vector3) -> void:
	riding = c
	seat = at


func _physics_process(dt: float) -> void:
	if game == null or game.me == null or game.wire and not game.wire.host:
		return
	if riding:
		if is_instance_valid(riding):
			global_transform = riding.global_transform * Transform3D(Basis(), seat)
		_st["speed"] = 0.0
		_st["crouch"] = 1.0
		Models.animate_soldier(model, _st, dt)
		return
	var me: Vector3 = game.me.global_position
	if wait_t > 0.0:
		wait_t -= dt
		rotation.y = lerp_angle(rotation.y, atan2(global_position.x - me.x, global_position.z - me.z), minf(1.0, dt * 4.0))
		_st["speed"] = 0.0
		_st["move"] = Vector2.ZERO
		Models.animate_soldier(model, _st, dt)
		return
	var b := Basis(Vector3.UP, float(game.me.ctl["yaw"]))
	var to: Vector3 = me + b * Vector3(1.1, 0, 2.3)
	var d := Vector2(to.x - global_position.x, to.z - global_position.z).length()
	var want := 0.0
	if d > 40.0 and not game.cam.is_position_in_frustum(global_position + Vector3(0, 1, 0)):
		global_position = game.level.near(to) if game.level.has_method("near") else to
		_path = PackedVector3Array()
	elif d > (0.9 if _v > 0.2 else 2.0):
		want = clampf(d * 1.6, 1.4, 6.2)
		if game.clock - _path_t > 0.7 or _pi >= _path.size():
			_path = game.level.path(global_position, to)
			_path_t = game.clock
			_pi = 0
		while _pi < _path.size() - 1 and Vector2(_path[_pi].x - global_position.x, _path[_pi].z - global_position.z).length() < 0.5:
			_pi += 1
		if _pi < _path.size():
			var dir := _path[_pi] - global_position
			dir.y = 0.0
			if dir.length() > 0.05:
				dir = dir.normalized()
				var p := global_position + dir * _v * dt
				var g: Dictionary = game.ground_under(p + Vector3(0, 0.6, 0))
				if not g.is_empty():
					p.y = lerpf(global_position.y, g["position"].y, minf(1.0, dt * 14.0))
				global_position = p
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 8.0))
	else:
		rotation.y = lerp_angle(rotation.y, b.get_euler().y, minf(1.0, dt * 2.0))
	_v = move_toward(_v, want, dt * 9.0)
	_st["speed"] = _v
	_st["move"] = Vector2(0, 1) if _v > 0.2 else Vector2.ZERO
	Models.animate_soldier(model, _st, dt)
