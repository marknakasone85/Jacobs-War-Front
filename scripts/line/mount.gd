extends Node3D
## A gun fixed to the ground that you can use (E): a heavy machine gun behind a shield, or twin barrels for helicopters and
## drones. You stand behind it, the mouse turns it, a click fires; it gets hot instead of empty. E again lets go. While you
## leave it alone, somebody from your squad mans it if you send them there (X), and shoots at what flies first.

const G := preload("res://scripts/line/guns.gd")

var game: Node
var kind := "hmg"                 # hmg, aa
var home := 0.0                   # where it points when nobody turns it
var arc := 1.5                    # how far it turns either way (PI = all round)
var up := 0.7
var down := -0.35
var heat := 0.0
var hot := false                  # too hot: wait
var who: Node = null              # you (or a friend), while you use it
var id := 0                       # the same number on every computer (Wi-Fi)
var state := {}
var _body: Node3D
var _barrel: Node3D
var _muzzles: Array = []
var _yaw := 0.0
var _pitch := 0.0
var _side := 0


func setup(g: Node, what: String, at: Vector3, look: float, how_far := 1.5) -> void:
	game = g
	kind = what
	home = look
	arc = how_far
	if kind == "aa":
		up = 1.35
		down = -0.15
	state = G.state(kind)
	g.add_child(self)
	global_position = at
	_build()
	_yaw = home
	_turn()
	g.uses.append({"id": "mount", "pos": at + Vector3(sin(look), 0.9, cos(look)) * 0.9, "r": 1.9, "text": "Hold E: use the %s" % ("anti-air gun" if kind == "aa" else "heavy machine gun"), "secs": 0.3, "mount": self})
	id = int(g.get_meta("mounts", 0)) + 1
	g.set_meta("mounts", id)
	g.mounts.append(self)


func _build() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.17, 0.19, 0.16)
	steel.metallic = 0.5
	steel.roughness = 0.55
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.07, 0.07)
	dark.metallic = 0.7
	dark.roughness = 0.4
	for i in 3:                    # three legs
		var a := TAU * i / 3.0 + 0.5
		_tube(self, Vector3(0, 0.72, 0), Vector3(sin(a) * 0.75, 0.03, cos(a) * 0.75), 0.035, steel)
	_tube(self, Vector3(0, 0.6, 0), Vector3(0, 1.02, 0), 0.06, steel)
	_body = Node3D.new()
	_body.position.y = 1.05
	add_child(_body)
	_barrel = Node3D.new()
	_barrel.position.y = 0.14
	_body.add_child(_barrel)
	_box(_body, Vector3(0, 0.02, 0), Vector3(0.26 if kind == "hmg" else 0.5, 0.12, 0.3), steel)
	var xs := [0.0] if kind == "hmg" else [-0.17, 0.17]
	for x in xs:
		_box(_barrel, Vector3(x, 0, 0.12), Vector3(0.12, 0.17, 0.62), dark)
		_tube(_barrel, Vector3(x, 0.02, -0.18), Vector3(x, 0.02, -1.25 if kind == "hmg" else -1.55), 0.024, dark)
		_tube(_barrel, Vector3(x, 0.02, -0.2), Vector3(x, 0.02, -0.75), 0.042, dark)
		_tube(_barrel, Vector3(x, 0.02, -1.2 if kind == "hmg" else -1.5), Vector3(x, 0.02, -1.32 if kind == "hmg" else -1.62), 0.038, dark)
		var m := Node3D.new()
		m.position = Vector3(x, 0.02, -1.35 if kind == "hmg" else -1.65)
		_barrel.add_child(m)
		_muzzles.append(m)
		_box(_barrel, Vector3(x + 0.15, -0.08, 0.05), Vector3(0.15, 0.2, 0.26), steel)          # the ammunition box
	for s in [-1.0, 1.0]:          # handles
		_tube(_barrel, Vector3(s * 0.09, 0, 0.42), Vector3(s * 0.13, 0.0, 0.58), 0.016, dark)
	# a shield with a slot to look through
	if kind == "hmg":
		_box(_body, Vector3(-0.36, 0.2, -0.28), Vector3(0.5, 0.62, 0.02), steel)
		_box(_body, Vector3(0.36, 0.2, -0.28), Vector3(0.5, 0.62, 0.02), steel)
	else:                          # a ring sight for things that fly
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.085
		t.outer_radius = 0.095
		ring.mesh = t
		ring.material_override = dark
		ring.position = Vector3(0, 0.32, -0.4)
		ring.rotation.x = PI / 2
		_barrel.add_child(ring)


func _box(p: Node3D, at: Vector3, s: Vector3, m: Material) -> void:
	var i := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	i.mesh = b
	i.material_override = m
	i.position = at
	p.add_child(i)


func _tube(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var i := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 12
	i.mesh = c
	i.material_override = m
	i.position = (a + b) * 0.5
	i.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	p.add_child(i)


func _turn() -> void:
	_body.global_rotation = Vector3(0, _yaw, 0)
	_barrel.rotation.x = _pitch


func eye() -> Vector3:
	return _barrel.to_global(Vector3(0, 0.30, 0.55))


func muzzle() -> Node3D:
	_side = (_side + 1) % _muzzles.size()
	return _muzzles[_side]


func take(u: Node) -> void:
	who = u
	u.set_physics_process(false)
	u.velocity = Vector3.ZERO
	game._yaw = _yaw
	game._pitch = _pitch


## A friend's hands turn it (wire.gd).
func follow() -> void:
	if not is_instance_valid(who) or not who.active():
		who = null
		return
	_yaw = home + clampf(angle_difference(home, float(who.ctl["yaw"])), -arc, arc)
	_pitch = clampf(float(who.ctl["pitch"]), down, up)
	_turn()


func leave() -> void:
	if who == null:
		return
	var back := Vector3(sin(_yaw), 0, cos(_yaw))
	var p := global_position + back * 1.1
	who.global_position = game.level.near(p) + Vector3(0, 0.1, 0) if game.level.has_method("near") else p
	who.set_physics_process(true)
	who = null


## Every step while you hold it (game.gd _controls).
func use(dt: float, fire: bool) -> void:
	var off := clampf(angle_difference(home, game._yaw), -arc, arc)
	game._yaw = home + off
	game._pitch = clampf(game._pitch, down, up)
	_yaw = game._yaw
	_pitch = game._pitch
	_turn()
	who.global_position = global_position + Vector3(sin(_yaw), 0, cos(_yaw)) * 0.85
	who.ctl["yaw"] = _yaw
	who.ctl["pitch"] = _pitch
	_fire(dt, fire, who)


func _fire(dt: float, fire: bool, by: Node) -> void:
	state["cool"] = maxf(0.0, float(state["cool"]) - dt)
	heat = maxf(0.0, heat - dt * (0.03 if fire and not hot else 0.34))
	if hot and heat < 0.35:
		hot = false
	if not fire or hot or float(state["cool"]) > 0.0:
		return
	var g: Dictionary = state["g"]
	state["cool"] = 60.0 / float(g["rpm"])
	heat += 0.028 if kind == "hmg" else 0.022
	if heat >= 1.0:
		hot = true
		game.bank.play_flat("hit/metal", -6.0, 0.7)
	game.shots.fire_from(by, state, float(g["aim"]), eye(), -_barrel.global_basis.z, muzzle())
	if by == game.me:
		game._kick_v += Vector2(randf_range(0.2, 0.5), randf_range(-0.4, 0.4)) * 3.0
		game.stats["shots"] += 1
