extends Node3D
## Jets, low over the sea: a run along a line, bombs walking up the road behind them.
##   run(game, from, to, count, hit: Callable(p, r))     three jets side by side; `hit` is told where each bomb lands
## Frees itself when they're gone.

const Models := preload("res://scripts/battle/models.gd")
const FAST := 125.0
const HIGH := 34.0

var game: Node
var _jets: Array = []                # {node, side, back}
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _s := 0.0
var _far := 420.0                    # how far before and after the line they fly
var _next := 0
var _bombs: Array = []               # {node, p, v, t, to}
var _count := 8
var _hit := Callable()
var _snd: AudioStreamPlayer3D


func run(g: Node, from: Vector3, to: Vector3, count: int, hit: Callable, jets := 3) -> void:
	game = g
	_a = from
	_b = to
	_count = count
	_hit = hit
	for i in jets:
		var n: Node3D = Models.build_vehicle("attack_jet" if i % 2 == 0 else "fighter", 1, "grey")
		if n == null:
			n = Models.build_vehicle("attack_jet", 1, "grey")
		add_child(n)
		_jets.append({"node": n, "side": (i - (jets - 1) * 0.5) * 17.0, "back": absf(i - (jets - 1) * 0.5) * 14.0})
	_s = -_far
	_snd = Sfx.engine("jet")
	if _snd:
		_snd.unit_size = 70.0
		_snd.volume_db = 4.0
		add_child(_snd)
		_snd.play()
	_place()


func _dir() -> Vector3:
	var d := _b - _a
	d.y = 0.0
	return d.normalized()


func _place() -> void:
	var d := _dir()
	var right := Vector3(-d.z, 0, d.x)
	var len_ := Vector2(_b.x - _a.x, _b.z - _a.z).length()
	var k := clampf(_s / len_, 0.0, 1.0)
	var ground := lerpf(_a.y, _b.y, k)
	var up := 0.0 if _s < len_ else pow((_s - len_) / 100.0, 1.7) * 26.0          # pulling up afterwards
	for j in _jets:
		var p: Vector3 = _a + d * (_s - float(j["back"])) + right * float(j["side"])
		p.y = ground + HIGH + up + absf(minf(0.0, _s)) * 0.05
		var n: Node3D = j["node"]
		n.global_position = p
		n.rotation = Vector3(clampf(up * 0.012, 0.0, 0.6), atan2(-d.x, -d.z), 0.0)
		Models.animate_vehicle(n, {"speed": FAST, "throttle": 1.0, "afterburner": true}, 0.016)
	if _snd:
		_snd.global_position = (_jets[0]["node"] as Node3D).global_position


func _physics_process(dt: float) -> void:
	if game == null:
		return
	_s += FAST * dt
	_place()
	var len_ := Vector2(_b.x - _a.x, _b.z - _a.z).length()
	# each bomb lets go so that it lands where it should
	var fall := sqrt(2.0 * HIGH / 14.0)
	while _next < _count and _s + FAST * 0.55 * fall > len_ * (_next + 0.5) / _count:
		var j: Dictionary = _jets[_next % _jets.size()]
		var n := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.24
		c.height = 1.9
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.22, 0.19)
		c.material = m
		n.mesh = c
		n.rotation.x = PI * 0.5
		add_child(n)
		var to := _a.lerp(_b, (_next + 0.5) / _count) + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		to.y = game.level.ground_at(to.x, to.z)
		_bombs.append({"node": n, "from": (j["node"] as Node3D).global_position, "to": to, "t": 0.0, "fall": fall})
		_next += 1
	for b in _bombs.duplicate():
		b["t"] = float(b["t"]) + dt
		var k := clampf(float(b["t"]) / float(b["fall"]), 0.0, 1.0)
		var p := (b["from"] as Vector3).lerp(b["to"], k)
		p.y = lerpf((b["from"] as Vector3).y, (b["to"] as Vector3).y, k * k)
		(b["node"] as Node3D).global_position = p
		if k >= 1.0:
			(b["node"] as Node3D).queue_free()
			_bombs.erase(b)
			_boom(b["to"])
	if _s > len_ + _far * 1.6 and _bombs.is_empty():
		queue_free()


func _boom(p: Vector3) -> void:
	if game.fx:
		game.fx.explosion(p + Vector3(0, 0.5, 0), Vector3.UP, 7.0, "ground")          # (11: the flash made the whole picture white)
	game.bank.play("big/howitzer", p, 6.0, randf_range(0.8, 1.05))
	game.shake(p, 26.0)
	if _hit.is_valid():
		_hit.call(p, 11.0)
