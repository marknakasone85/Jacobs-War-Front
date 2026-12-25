extends Node3D
## The thing from the lab (level 12): as big as a bus, soft, wet, glowing a little, very shy, and only a baby. It walks along its
## way to the sea, breaks what it can't squeeze through, waits while somebody shoots, and nothing hurts it.
##   setup(game, from, way)   wait = true: it stands and trembles   ahead(m) -> a point in front of it   left() metres to go
##   home: it has reached the water      signal smashed(i): it went through the i-th wall (points of the way marked by the place)

signal smashed(i: int)

const Animals := preload("res://scripts/battle/models_animal.gd")
const WALK := 2.4

var game: Node
var wait := true
var home := false
var node: Node3D
var _way := PackedVector3Array()
var _s := 0.0
var _len := 0.0
var _v := 0.0
var _t := 0.0
var _walls: Array = []             # how far along the way each wall is
var _glow: OmniLight3D
var _fallback := false


func setup(g: Node, from: Vector3, way: Array) -> void:
	game = g
	for p in way:
		_way.append(p)
	for i in _way.size() - 1:
		_len += _way[i].distance_to(_way[i + 1])
	for w in g.level.spots.get("creature_walls", []):          # metres along the way
		_walls.append(float(w))
	if Animals.kinds().has("wobble"):
		node = Animals.build("wobble", 0)
	else:                                  # until it's finished: a big soft shape with eyes
		_fallback = true
		node = Node3D.new()
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.9
		s.height = 3.6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.42, 0.55)
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(0.1, 0.55, 0.6)
		mat.emission_energy_multiplier = 0.25
		s.material = mat
		m.mesh = s
		m.position.y = 1.8
		m.scale.z = 1.4
		node.add_child(m)
		for sx in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			var es := SphereMesh.new()
			es.radius = 0.32
			es.height = 0.64
			var em := StandardMaterial3D.new()
			em.albedo_color = Color(0.02, 0.02, 0.03)
			em.roughness = 0.05
			es.material = em
			e.mesh = es
			e.position = Vector3(sx * 0.7, 2.5, -2.1)
			node.add_child(e)
	add_child(node)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.35, 0.9, 0.95)
	_glow.omni_range = 9.0
	_glow.light_energy = 1.2
	_glow.position.y = 2.5
	add_child(_glow)
	global_position = from


var _st := {}

## With friends (wire.gd): the host's one walks, the others' only looks like it.
func cast() -> Array:
	return [[self, _st]]


func play(_i: int, doing: Dictionary, dt: float, _sp: float) -> void:
	_t += dt
	_glow.light_energy = 1.1 + 0.4 * sin(_t * 1.7)
	if not _fallback:
		Animals.animate(node, doing, dt)


func left() -> float:
	return maxf(0.0, _len - _s)


func ahead(m: float) -> Vector3:
	return _at(minf(_len, _s + m))


func _at(s: float) -> Vector3:
	for i in _way.size() - 1:
		var l := _way[i].distance_to(_way[i + 1])
		if s <= l:
			return _way[i].lerp(_way[i + 1], s / maxf(l, 0.001))
		s -= l
	return _way[-1] if not _way.is_empty() else global_position


func _physics_process(dt: float) -> void:
	if game == null or _way.is_empty() or game.wire and not game.wire.host:
		return
	_t += dt
	_v = move_toward(_v, 0.0 if wait and not home else WALK, dt * 2.0)
	_s = minf(_len, _s + _v * dt)
	for i in _walls.size():
		if float(_walls[i]) > 0.0 and _s > float(_walls[i]) - 2.2:
			_walls[i] = -1.0
			game.sound("break/rock", global_position, 10.0, 0.5)
			game.shake(global_position, 9.0)
			smashed.emit(i)
	var p := _at(_s)
	var d := _at(minf(_len, _s + 1.5)) - p
	d.y = 0.0
	if d.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 1.6))
	global_position = p + Vector3(0, absf(sin(_s * 1.1)) * 0.12 if _fallback else 0.0, 0)
	if _s >= _len - 0.2:
		home = true
		global_position.y -= minf(6.0, maxf(0.0, _t - _home_t) * 0.9)
	else:
		_home_t = _t
	_glow.light_energy = 1.1 + 0.4 * sin(_t * 1.7)
	if _fallback:
		node.scale = Vector3.ONE * (1.0 + 0.02 * sin(_t * 3.0)) if not wait else Vector3(1.0 + 0.012 * sin(_t * 31.0), 0.96, 1.0)
	else:
		_st = {"speed": _v, "shy": wait, "wave": home}
		Animals.animate(node, _st, dt)
	if fmod(_t, 1.3) < dt and _v > 0.5:
		game.shake(global_position, 3.0)


var _home_t := 0.0
