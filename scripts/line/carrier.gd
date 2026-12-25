extends Node3D
## What you ride on while the fight goes on (the owner: "little bird helicopters... you can go around cities, shoot people,
## land on objectives, get back in, fly, shoot more. Same with river patrol boats... patrol on a 4-man vehicle").
## You and your squad sit on it and shoot in every direction; somebody else drives. Kinds: heli (on the skids of a small
## helicopter), boat (a river patrol boat), jeep (a four-man car).
##   go(points, speed, loop)     along a path (world points; heli: as high as they are)
##   circle(centre, r, h, speed, left)   heli: round and round, `left` = with your side towards the middle
##   hover()                     stay
##   offer = "land here"         E does it: signal `chosen`
## mission_base: carrier(), board_all(), get_off().

signal arrived
signal chosen

const Models := preload("res://scripts/battle/models.gd")
const SEATS := {
	"heli": [Vector3(1.32, 0.25, -0.35), Vector3(-1.32, 0.25, -0.35), Vector3(1.32, 0.25, 0.55), Vector3(-1.32, 0.25, 0.55), Vector3(0.0, 0.45, 0.75)],
	"jeep": [Vector3(0.0, 1.25, 0.55), Vector3(-0.62, 0.62, 0.75), Vector3(0.45, 0.35, -0.2), Vector3(-0.45, 0.35, -0.2), Vector3(0.0, 0.75, 1.45)],
	"boat": [Vector3(0.0, 0.75, -2.3), Vector3(0.85, 0.6, 0.6), Vector3(-0.85, 0.6, 0.6), Vector3(0.75, 0.6, 2.0), Vector3(-0.75, 0.6, 2.0)],
}

var game: Node
var kind := "heli"
var model: Node3D
var offer := ""                    # what E does while you ride ("land here"); empty = nothing
var riders: Array = []
var mode := "hover"                # path, circle, hover, land
var water := 0.0                   # boat: how high the water is
var _way: Array = []
var _s := 0.0
var _len := 0.0
var _loop := false
var _speed := 12.0
var _centre := Vector3.ZERO
var _r := 40.0
var _h := 20.0
var _ang := 0.0
var _turn := 1.0
var _vel := Vector3.ZERO
var _bank := 0.0
var _sound: AudioStreamPlayer3D
var _t := 0.0


func setup(g: Node, what: String, at: Vector3, yaw := 0.0) -> void:
	game = g
	kind = what
	g.add_child(self)
	global_position = at
	rotation.y = yaw
	match kind:
		"heli":
			model = Models.build_vehicle("scout_heli", 1, "desert")
		"jeep":
			model = Models.build_vehicle("jeep", 1, "desert")
		_:
			model = _boat()
	add_child(model)
	if kind == "jeep" and model.get_node_or_null("Turret"):          # you stand where the gun was: a free view all round
		model.get_node("Turret").visible = false
	_sound = AudioStreamPlayer3D.new()
	var a: Array = game.bank._sets.get("loop/helicopter", []) if kind == "heli" else []
	if not a.is_empty():
		_sound.stream = a[0]
	else:
		_sound = Sfx.engine("wheeled")
	if _sound:
		_sound.unit_size = 14.0
		_sound.volume_db = -9.0
		add_child(_sound)
		_sound.play()


## A river patrol boat: a green hull, a small bridge, sandbags round the bow.
func _boat() -> Node3D:
	var n := Node3D.new()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.20, 0.26, 0.17)
	green.roughness = 0.7
	var deck := StandardMaterial3D.new()
	deck.albedo_color = Color(0.36, 0.34, 0.27)
	deck.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.09, 0.09)
	dark.metallic = 0.4
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.55, 0.48, 0.34)
	sand.roughness = 1.0
	# the hull, from rings along its length
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for z in [[-4.6, 0.05, 0.95], [-3.6, 0.75, 0.85], [-2.2, 1.18, 0.72], [0.0, 1.35, 0.62], [2.6, 1.32, 0.60], [4.2, 1.22, 0.62]]:
		var w: float = z[1]
		var top: float = z[2]
		rings.append([Vector3(-w, top, z[0]), Vector3(-w * 0.82, 0.05, z[0]), Vector3(0, -0.42 if z[0] > -4.0 else 0.2, z[0]), Vector3(w * 0.82, 0.05, z[0]), Vector3(w, top, z[0])])
	for i in rings.size() - 1:
		for k in 4:
			for v in [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i][k], rings[i + 1][k + 1], rings[i + 1][k]]:
				st.add_vertex(v)
	for k in 3:                       # the stern
		for v in [rings[-1][0], rings[-1][k + 1], rings[-1][k + 2]]:
			st.add_vertex(v)
	st.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = st.commit()
	green.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull.material_override = green
	n.add_child(hull)
	var box := func(s: Vector3, p: Vector3, m: Material, r := Vector3.ZERO) -> void:
		var b := BoxMesh.new()
		b.size = s
		var i := MeshInstance3D.new()
		i.mesh = b
		i.material_override = m
		i.position = p
		i.rotation = r
		n.add_child(i)
	box.call(Vector3(2.3, 0.06, 6.4), Vector3(0, 0.5, 1.0), deck)
	box.call(Vector3(1.3, 0.06, 1.8), Vector3(0, 0.62, -2.6), deck)
	box.call(Vector3(1.25, 0.85, 1.1), Vector3(0, 0.95, -0.55), green)          # the bridge
	box.call(Vector3(1.35, 0.05, 1.3), Vector3(0, 2.25, -0.4), green)
	for sx in [-1.0, 1.0]:
		for z in [-0.98, 0.18]:
			box.call(Vector3(0.05, 0.9, 0.05), Vector3(sx * 0.6, 1.8, z), dark)
		box.call(Vector3(0.05, 0.05, 6.0), Vector3(sx * 1.28, 1.0, 1.0), dark)      # rails
		for z in [-1.6, 0.4, 2.4, 3.9]:
			box.call(Vector3(0.04, 0.45, 0.04), Vector3(sx * 1.28, 0.8, z), dark)
		for i in 4:                   # sandbags round the bow
			box.call(Vector3(0.28, 0.2, 0.5), Vector3(sx * (0.92 - i * 0.12), 0.88, -2.1 - i * 0.48), sand, Vector3(0, sx * -0.22, 0))
	for sx in [-0.45, 0.45]:          # two engines
		box.call(Vector3(0.36, 0.7, 0.5), Vector3(sx, 0.75, 4.35), dark)
	return n


# ---------------------------------------------------------------- who's on it
func seat_of(i: int) -> Vector3:
	var s: Array = SEATS[kind]
	return s[i % s.size()]


func board(u: Node) -> void:
	if u in riders:
		return
	u.riding = self
	u.seat = seat_of(0 if u == game.me else maxi(1, riders.size() + (0 if game.me in riders else 1)))
	riders.append(u)
	if u.brain:
		u.brain._leave_cover()
		u.brain._stop()
	if u == game.me:
		game.sight_on = false
		game._crouch_on = false


func let_off(u: Node, p: Vector3) -> void:
	riders.erase(u)
	u.riding = null
	u.global_position = p
	u.velocity = Vector3.ZERO
	u._fall = 0.0


# ---------------------------------------------------------------- driving
func go(points: Array, speed := 12.0, loop := false) -> void:
	_way = points.duplicate()
	_loop = loop
	if loop and _way.size() > 2:
		_way.append(_way[0])
	_speed = speed
	_s = 0.0
	_len = 0.0
	for i in _way.size() - 1:
		_len += (_way[i] as Vector3).distance_to(_way[i + 1])
	mode = "path"


func circle(centre: Vector3, r: float, h: float, speed := 11.0, my_side_in := true) -> void:
	_centre = centre
	_r = r
	_h = h
	_speed = speed
	var d := global_position - centre
	_ang = atan2(d.x, d.z)
	# you sit on the right: turning right keeps the middle on your side
	_turn = -1.0 if my_side_in else 1.0
	mode = "circle"


func hover() -> void:
	mode = "hover"


func _along(s: float) -> Vector3:
	for i in _way.size() - 1:
		var l := (_way[i] as Vector3).distance_to(_way[i + 1])
		if s <= l:
			return (_way[i] as Vector3).lerp(_way[i + 1], s / maxf(l, 0.001))
		s -= l
	return _way[-1]


var _was := Vector3.INF

## Wi-Fi, a friend's computer: the host drives (wire.gd moves it); here it only turns its rotor and splashes.
func _copy(dt: float) -> void:
	var flat := (global_position - _was) / maxf(dt, 0.001) if _was != Vector3.INF else Vector3.ZERO
	_was = global_position
	flat.y = 0.0
	if flat.length() > 40.0:
		flat = Vector3.ZERO
	match kind:
		"heli":
			Models.animate_vehicle(model, {"rotor": 1.0, "speed": flat.length()}, dt)
		"boat":
			_splash(flat, dt)
		"jeep":
			Models.animate_vehicle(model, {"speed": flat.length(), "steer": 0.0, "steer_axles": 1}, dt)
	if _sound:
		_sound.pitch_scale = lerpf(_sound.pitch_scale, clampf(0.92 + flat.length() * 0.012, 0.7, 1.4), minf(1.0, dt * 3.0))


func _splash(flat: Vector3, dt: float) -> void:
	if game.fx and flat.length() > 2.0 and fmod(_t, 0.09) < dt:
		for sx in [-1.0, 1.0]:
			game.fx._puff(to_global(Vector3(sx * 0.9, 0.1, 4.2)), Vector3(sx * 0.8, 0.9, 0) - flat * 0.1, Color(0.9, 0.95, 0.97, 0.5), 0.3, 1.5, 1.1, 0.6, 1.5, 0.0, 1.0)


func _physics_process(dt: float) -> void:
	_t += dt
	if game.wire and not game.wire.host:
		_copy(dt)
		return
	var want := global_position
	match mode:
		"path":
			var ahead := _along(minf(_len, _s + 3.0))
			if Vector2(ahead.x - global_position.x, ahead.z - global_position.z).length() < _speed * 1.1 + 3.0:
				_s = minf(_len, _s + _speed * dt)
			want = ahead
			if _s >= _len - 0.1 and global_position.distance_to(_way[-1]) < (3.0 if kind == "heli" else 4.5):
				if _loop:
					_s = 0.0
				else:
					mode = "hover"
					arrived.emit()
		"circle":
			_ang += _turn * _speed / _r * dt
			want = _centre + Vector3(sin(_ang + _turn * 0.12) * _r, _h + sin(_t * 0.4) * 1.2, cos(_ang + _turn * 0.12) * _r)
	var to := want - global_position
	if kind != "heli":
		to.y = 0.0
	var lim := _speed * (1.15 if mode != "hover" else 0.6)
	var goal := to.limit_length(1.0) * minf(lim, to.length() * 1.3)
	_vel = _vel.lerp(goal, minf(1.0, dt * (1.6 if kind == "heli" else 2.4)))
	global_position += _vel * dt
	var flat := Vector3(_vel.x, 0, _vel.z)
	var turn := 0.0
	if flat.length() > 1.2:
		var yaw := atan2(-flat.x, -flat.z)
		turn = angle_difference(rotation.y, yaw)
		rotation.y += clampf(turn, -1.2 * dt, 1.2 * dt) if kind == "heli" else turn * minf(1.0, dt * 3.0)
	match kind:
		"heli":
			_bank = lerpf(_bank, clampf(turn * 0.55, -0.30, 0.30), minf(1.0, dt * 1.8))
			rotation.z = _bank + sin(_t * 1.3) * 0.012
			rotation.x = lerpf(rotation.x, clampf(-flat.length() * 0.009, -0.16, 0.0) + sin(_t * 0.9) * 0.01, minf(1.0, dt * 1.5))
			Models.animate_vehicle(model, {"rotor": 1.0, "speed": flat.length()}, dt)
		"boat":
			global_position.y = water + sin(_t * 1.6) * 0.06 + flat.length() * 0.012
			rotation.x = lerpf(rotation.x, flat.length() * 0.007 + sin(_t * 1.9) * 0.015, minf(1.0, dt * 2.0))
			rotation.z = lerpf(rotation.z, clampf(turn * 0.3, -0.12, 0.12) + sin(_t * 1.2) * 0.02, minf(1.0, dt * 2.0))
			_splash(flat, dt)
		"jeep":
			var f := -global_basis.z
			var a: float = game.level.ground_at(global_position.x + f.x * 1.6, global_position.z + f.z * 1.6)
			var b: float = game.level.ground_at(global_position.x - f.x * 1.6, global_position.z - f.z * 1.6)
			global_position.y = lerpf(global_position.y, (a + b) * 0.5, minf(1.0, dt * 9.0))
			rotation.x = lerp_angle(rotation.x, atan2(a - b, 3.2) + sin(_t * 11.0) * 0.004 * flat.length() * 0.2, minf(1.0, dt * 6.0))
			Models.animate_vehicle(model, {"speed": flat.length(), "steer": clampf(-turn, -0.5, 0.5), "steer_axles": 1}, dt)
	if _sound:
		_sound.pitch_scale = clampf(0.92 + flat.length() * 0.012, 0.7, 1.4)
	for u in riders.duplicate():
		if not is_instance_valid(u) or not u.alive:
			riders.erase(u)


func choose() -> void:
	if game.wire and not game.wire.host:
		if offer != "":
			offer = ""
			game.wire.ask("choose", [])
		return
	if offer != "":
		offer = ""
		chosen.emit()
