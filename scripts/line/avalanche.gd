extends Node3D
## A mountain of snow coming down behind you: a wall of cloud as wide as the slope, rolling from north to south. Whoever it
## reaches is buried: enemies are gone, you start the run again. `front` is where it is now (plan y).

var game: Node
var front := 0.0                     # plan y of its edge; it comes down from big y to small y
var end := 0.0
var speed := 7.0
var x0 := 0.0
var x1 := 0.0
var running := false
var _puffs: Array = []
var _rumble: AudioStreamPlayer
var _t := 0.0


func setup(g: Node, from_y: float, to_y: float, west: float, east: float, fast: float) -> void:
	game = g
	front = from_y
	end = to_y
	x0 = west
	x1 = east
	speed = fast
	running = true
	var a: Array = game.bank._sets.get("weather/thunder", [])
	_rumble = AudioStreamPlayer.new()
	if not a.is_empty():
		_rumble.stream = a[0]
		_rumble.pitch_scale = 0.55
		_rumble.volume_db = -8.0
		add_child(_rumble)
		_rumble.finished.connect(func() -> void:
			if running:
				_rumble.play())
		_rumble.play()
	if DisplayServer.get_name() == "headless":
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.93, 0.95, 1.0, 0.62)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 2.5
	m.albedo_texture = _cloud()
	var n := int((x1 - x0) / 9.0) + 1
	for i in n:
		var p := GPUParticles3D.new()
		p.amount = [22, 36, 52][Settings.quality]
		p.lifetime = 2.6
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 60, 60))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(6.5, 2.0, 2.5)
		pm.direction = Vector3(0, 0.8, 1.0)
		pm.spread = 38.0
		pm.initial_velocity_min = 5.0
		pm.initial_velocity_max = 13.0
		pm.gravity = Vector3(0, -3.0, 0)
		pm.scale_min = 6.0
		pm.scale_max = 14.0
		pm.angle_min = 0.0
		pm.angle_max = 360.0
		pm.angular_velocity_min = -40.0
		pm.angular_velocity_max = 40.0
		var g1 := Gradient.new()
		g1.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9), Color(0.9, 0.93, 1.0, 0.7), Color(0.9, 0.93, 1.0, 0.0)])
		g1.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
		var gt := GradientTexture1D.new()
		gt.gradient = g1
		pm.color_ramp = gt
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.material = m
		p.draw_pass_1 = q
		add_child(p)
		_puffs.append([p, x0 + (x1 - x0) * i / maxf(1.0, n - 1.0), randf() * TAU])


static func _cloud() -> Texture2D:
	var n := FastNoiseLite.new()
	n.frequency = 0.045
	n.fractal_octaves = 4
	var im := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	for x in 96:
		for y in 96:
			var d := Vector2(x - 47.5, y - 47.5).length() / 47.5
			var a := clampf(1.15 - d * 1.15 + n.get_noise_2d(x, y) * 0.55, 0.0, 1.0)
			var l := clampf(0.86 + n.get_noise_2d(x + 200.0, y) * 0.3, 0.6, 1.0)
			im.set_pixel(x, y, Color(l, l, l, smoothstep(0.0, 0.7, a)))
	return ImageTexture.create_from_image(im)


func stop() -> void:
	running = false
	for p in _puffs:
		(p[0] as GPUParticles3D).emitting = false


func _physics_process(dt: float) -> void:
	if not running:
		return
	_t += dt
	front -= speed * dt
	if front <= end:
		stop()
		return
	for p in _puffs:
		var wob := sin(_t * 0.9 + float(p[2])) * 4.0
		var at: Vector3 = game.mission.at(float(p[1]), clampf(front + wob, end, 9999.0))
		(p[0] as Node3D).global_position = at + Vector3(0, 2.0, 0)
	# louder and shakier the closer it is
	if game.me:
		var gap: float = front - game.plan_of(game.me.global_position).y
		_rumble.volume_db = clampf(2.0 + gap * 0.35, -22.0, 6.0)
		game._shake = maxf(game._shake, clampf(0.75 - absf(gap) * 0.012, 0.12, 0.75))
	for u in game.fighters.duplicate():
		if not u.alive or game.plan_of(u.global_position).y < front + 1.0 or game.plan_of(u.global_position).x < x0 - 5.0 or game.plan_of(u.global_position).x > x1 + 5.0:
			continue
		if game.level.floor_of(u.global_position) >= 0:
			continue                         # inside the mountain nothing happens
		if u.team == 0:
			u.take_hit(9999.0, u.global_position + Vector3(0, 0, -3), 0, u.chest(), "snow")


## How far it is behind somebody, in metres (negative = they're in it).
func gap(p: Vector3) -> float:
	return front - game.plan_of(p).y
