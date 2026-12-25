extends Node3D
## Two things from the team room that help you find people: the heartbeat sensor on your wrist (a sweep every two seconds: a beep
## and a dot for everybody near, behind walls too), and Pixel the drone guy (O): his drone circles where you look and marks
## everybody there. Pixel sits somewhere safe with a cup of tea and talks to you.

const Gear := preload("res://scripts/line/gear.gd")
const SWEEP := 2.1
const WAIT := [0.0, 95.0, 65.0]
const STAYS := [0.0, 20.0, 32.0]

var game: Node
var dots: Array = []                 # what the last sweep found: [offset from you (x right, y ahead), how far, floor]
var sweep := 0.0                     # 0..1: how far the ring has got
var range_ := 0.0
var _t := 0.0
var _drone: Node3D
var _rotors: Array = []
var _up := 0.0
var _wait := 0.0
var _over := Vector3.ZERO
var _mark_t := 0.0
var _hum: AudioStreamPlayer3D


func setup(g: Node) -> void:
	game = g
	range_ = [0.0, 20.0, 34.0][Gear.tier("sensor")]


# ---------------------------------------------------------------- the sensor
func _physics_process(dt: float) -> void:
	if game == null or game.me == null or not game.playing or game.mission.done:
		return
	if range_ > 0.0 and game.me.active():
		_t += dt
		sweep = _t / SWEEP
		if _t >= SWEEP:
			_t = 0.0
			_sweep()
	_fly(dt)


func _sweep() -> void:
	dots.clear()
	var me: Vector3 = game.me.global_position
	var near := 999.0
	for u in game.foes():
		if u.brain == null and not (u.copy and "guns" in u):                   # machines have no heart
			continue
		var d: Vector3 = u.global_position - me
		var l := Vector2(d.x, d.z).length()
		if l > range_ or absf(d.y) > 14.0:
			continue
		near = minf(near, l)
		var yaw: float = game._yaw
		dots.append([Vector2(d.x * cos(yaw) - d.z * sin(yaw), -d.x * sin(yaw) - d.z * cos(yaw)), l, signf(d.y) if absf(d.y) > 2.2 else 0.0])
		game.hud.map.seen[u.uid] = {"who": u, "pos": u.global_position, "t": game.clock - 0.8, "car": false}
	if game.wire and not dots.is_empty():          # your friends' maps show them, too
		game.wire.sensed(game.foes().filter(func(u): return game.hud.map.seen.has(u.uid) and float(game.hud.map.seen[u.uid]["t"]) == game.clock - 0.8).map(func(u): return u.uid))
	if not dots.is_empty():
		game.bank.play_flat("hit/metal", -30.0 + 10.0 * (1.0 - near / range_), 2.6 + 1.2 * (1.0 - near / range_))


# ---------------------------------------------------------------- Pixel
func ready_() -> bool:
	return Gear.tier("drone") > 0 and _up <= 0.0 and _wait <= 0.0


## O. What to tell the player ("" = it's on its way).
func call_() -> String:
	if Gear.tier("drone") == 0:
		return "Pixel, the drone guy, works for medals: see the team room"
	if _up > 0.0:
		return "The drone is up: %d s" % ceili(_up)
	if _wait > 0.0:
		return "Pixel is changing the battery: %d s" % ceili(_wait)
	var from: Vector3 = game.cam.global_position
	var ahead: Vector3 = -game.cam.global_basis.z
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 90.0, 1))
	var p: Vector3 = h["position"] if not h.is_empty() else from + ahead * 45.0
	_over = Vector3(p.x, game.level.ground_at(p.x, p.z), p.z)
	_up = STAYS[Gear.tier("drone")]
	_make()
	_drone.global_position = game.me.global_position + Vector3(0, 3.0, 0)
	game.calls.to_me("Pixel", ["Drone's up. Give me a second... there.", "On it. I've got tea AND a drone. Best job in the army.", "Flying. Nobody shoot the little one, it's new."][randi() % 3], 4, "", 0.0)
	return ""


func line() -> String:
	if Gear.tier("drone") == 0:
		return ""
	return "O: drone " + ("up %d s" % ceili(_up) if _up > 0.0 else ("in %d s" % ceili(_wait) if _wait > 0.0 else "ready"))


func _make() -> void:
	if _drone:
		_drone.visible = true
		return
	_drone = Node3D.new()
	add_child(_drone)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.86, 0.88, 0.9)
	white.roughness = 0.4
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.15, 0.4, 0.95)
	blue.emission_enabled = true
	blue.emission = Color(0.15, 0.45, 1.0)
	blue.emission_energy_multiplier = 1.4
	var blur := StandardMaterial3D.new()
	blur.albedo_color = Color(0.85, 0.88, 0.9, 0.3)
	blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := SphereMesh.new()
	body.radius = 0.2
	body.height = 0.2
	_part(body, white, Vector3.ZERO)
	var eye := SphereMesh.new()
	eye.radius = 0.06
	eye.height = 0.12
	_part(eye, blue, Vector3(0, -0.1, -0.1))
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var at := Vector3(sin(a) * 0.36, 0.03, cos(a) * 0.36)
		var arm := BoxMesh.new()
		arm.size = Vector3(0.03, 0.025, 0.36)
		_part(arm, white, at * 0.5).rotation.y = a
		var disc := CylinderMesh.new()
		disc.top_radius = 0.17
		disc.bottom_radius = 0.17
		disc.height = 0.004
		_rotors.append(_part(disc, blur, at + Vector3(0, 0.05, 0)))
	var s: Array = game.bank._sets.get("loop/drone", [])
	if not s.is_empty():
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = s[0]
		_hum.unit_size = 5.0
		_hum.volume_db = -10.0
		_hum.pitch_scale = 1.35
		_drone.add_child(_hum)


func _part(m: Mesh, mat: Material, p: Vector3) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.position = p
	_drone.add_child(i)
	return i


func _fly(dt: float) -> void:
	_wait = maxf(0.0, _wait - dt)
	if _up <= 0.0:
		return
	_up -= dt
	if _hum and not _hum.playing:
		_hum.play()
	var a := _up * 0.9
	var to := _over + Vector3(cos(a) * 9.0, 13.0, sin(a) * 9.0)
	if _up <= 2.5:
		to = game.me.global_position + Vector3(0, 6.0, 0)
	var d := to - _drone.global_position
	_drone.global_position += d.limit_length(17.0 * dt)
	_drone.rotation = Vector3(clampf(-d.length() * 0.02, -0.3, 0.0), lerp_angle(_drone.rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 4.0)), 0)
	for r in _rotors:
		(r as Node3D).rotation.y += dt * 60.0
	_mark_t -= dt
	if _mark_t <= 0.0 and _drone.global_position.distance_to(_over) < 22.0:
		_mark_t = 1.0
		var n: int = game.mark_enemies(_over, 40.0, 2.5)
		if n > 0:
			game.calls.to_me("Pixel", "I see %d of them. Look for the red marks." % n if n > 1 else "Just one. He's picking his nose.", 3, "pixel_n", 24.0, _over)
	if _up <= 0.0:
		_drone.visible = false
		if _hum:
			_hum.stop()
		_wait = WAIT[Gear.tier("drone")]


## The little screen on your wrist, drawn by the HUD.
func paint(on: Control, c: Vector2, r: float) -> void:
	if range_ <= 0.0:
		return
	var g := Color(0.35, 1.0, 0.55)
	on.draw_circle(c, r + 5.0, Color(0.03, 0.04, 0.04, 0.85))
	on.draw_circle(c, r, Color(0.02, 0.10, 0.06, 0.9))
	for k in [0.5, 1.0]:
		on.draw_arc(c, r * k, 0, TAU, 40, Color(g, 0.25), 1.2, true)
	on.draw_arc(c, r * clampf(sweep, 0.0, 1.0), 0, TAU, 40, Color(g, 0.5 * (1.0 - sweep)), 2.0, true)
	on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 4), c + Vector2(-4, 4)]), Color(g, 0.9))
	for d in dots:
		var p := c + Vector2((d[0] as Vector2).x, -(d[0] as Vector2).y) / range_ * r
		var a := clampf(1.25 - sweep, 0.0, 1.0)
		on.draw_circle(p, 5.0, Color(1.0, 0.35, 0.25, a * 0.35))
		on.draw_circle(p, 3.0, Color(1.0, 0.45, 0.3, a))
		if float(d[2]) != 0.0:
			on.draw_line(p + Vector2(6, 0), p + Vector2(6, -5.0 * float(d[2])), Color(1.0, 0.45, 0.3, a), 2.0)
