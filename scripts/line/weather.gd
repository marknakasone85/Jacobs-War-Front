extends Node3D
## Snow, rain and sandstorms round the camera. Nothing falls through a roof (a height map of what's above follows you).
##   start("snow", 0.6)      kind: snow, rain, sand; how strong 0..1
##   change(1.0, 20.0)       stronger or weaker over so many seconds
##   wind                    metres a second; bends what falls
## Thick weather hides people: `game.see_far` shrinks with it, for them and for your squad alike.

const KINDS := {
	"snow": {"n": 9000, "life": 6.0, "size": Vector2(0.085, 0.085), "fall": 1.7, "color": Color(1.0, 1.0, 1.0, 1.0), "fog": 0.030, "haze": Color(0.80, 0.84, 0.90), "far": 38.0, "loop": "loop/wind"},
	"rain": {"n": 9000, "life": 0.9, "size": Vector2(0.012, 0.62), "fall": 18.0, "color": Color(0.80, 0.86, 0.94, 0.55), "fog": 0.012, "haze": Color(0.45, 0.50, 0.55), "far": 60.0, "loop": "loop/rain"},
	"sand": {"n": 2600, "life": 2.2, "size": Vector2(2.4, 1.0), "fall": 0.3, "color": Color(0.80, 0.62, 0.38, 0.30), "fog": 0.085, "haze": Color(0.72, 0.54, 0.33), "far": 16.0, "loop": "loop/wind"},
}
const BOX := Vector3(13, 12, 13)
const Kit := preload("res://scripts/line/town_kit.gd")

var game: Node
var kind := ""
var strength := 0.0
var wind := Vector3(2, 0, 1)
var tint := Color.WHITE:           # snow at night isn't white: a place may darken what falls
	set(c):
		tint = c
		if _look:
			_look.albedo_color = (KINDS[kind]["color"] as Color) * c
var _look: StandardMaterial3D
var _to := 0.0
var _wet := 0.0                    # how wet the ground is (plan "wet": how it is at the start)
var _rate := 1.0
var _p: GPUParticles3D
var _mat: ParticleProcessMaterial
var _env: Environment
var _fog0 := 0.0
var _haze0 := Color.WHITE
var _sound: AudioStreamPlayer
var _roof: GPUParticlesCollisionHeightField3D


func setup(g: Node) -> void:
	game = g
	_wet = float(g.level_plan.get("wet", 0.0))
	var w: Array = g.level_plan.get("wind", [0.8, 0.6, 0.4])
	Kit.breeze(Vector2(w[0], w[1]), w[2])
	_soak(0.0)


## Wet stones and puddles, with the sky and the houses in them (reflections only where it's wet, and not on Low).
func _soak(rain: float) -> void:
	Kit.wet(_wet, rain)
	var we := get_viewport().find_world_3d().environment if is_inside_tree() else null
	if we == null:
		for n in game.find_children("*", "WorldEnvironment", true, false):
			we = (n as WorldEnvironment).environment
	# measured (gfx_bench.gd, 1920 x 1080 in full): puddles 1 ms a frame, reflections of people and houses in them 3 to 4 ms.
	# So those are only there when it really rains, on Best; otherwise the puddles mirror the sky.
	if we and Settings.quality >= 2 and _wet > 0.5 and not we.ssr_enabled:
		we.ssr_enabled = true
		we.ssr_max_steps = 40
		we.ssr_fade_in = 0.12
		we.ssr_fade_out = 1.6
		we.ssr_depth_tolerance = 0.35


func start(what: String, how_strong: float, blow := Vector3(2, 0, 1)) -> void:
	if game.wire:
		game.wire.did("weather", "start", [what, how_strong, blow])
	kind = what
	wind = blow
	Kit.breeze(Vector2(blow.x, blow.z), clampf(blow.length() * 0.11 + 0.15, 0.3, 1.2))
	_to = how_strong
	strength = how_strong
	var d: Dictionary = KINDS[kind]
	var we := get_viewport().find_world_3d().environment
	if we == null:
		for n in game.level.find_children("*", "WorldEnvironment", true, false) + game.find_children("*", "WorldEnvironment", true, false):
			we = (n as WorldEnvironment).environment
	_env = we
	if _env:
		_env.fog_enabled = true
		_fog0 = _env.fog_density
		_haze0 = _env.fog_light_color
	var a: Array = game.bank._sets.get(d["loop"], [])
	if not a.is_empty():
		_sound = AudioStreamPlayer.new()
		_sound.stream = a[0]
		_sound.volume_db = -60.0
		_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(_sound)
		_sound.play()
	if DisplayServer.get_name() == "headless":
		return
	_p = GPUParticles3D.new()
	_p.amount = int(float(d["n"]) * [0.4, 0.75, 1.0][Settings.quality])
	_p.lifetime = d["life"]
	_p.local_coords = false
	_p.visibility_aabb = AABB(-BOX * 3.0, BOX * 6.0)
	_p.preprocess = float(d["life"])
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ParticleProcessMaterial.new()
	_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_mat.emission_box_extents = Vector3(BOX.x, {"snow": 7.0, "rain": 3.0, "sand": 5.0}[kind], BOX.z)
	_mat.direction = Vector3(0, -1, 0)
	_mat.spread = 4.0 if kind == "rain" else 25.0
	_mat.gravity = Vector3.ZERO
	_mat.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_mat.scale_min = 0.6
	_mat.scale_max = 1.5
	if kind == "snow":
		_mat.turbulence_enabled = true
		_mat.turbulence_noise_strength = 0.6
		_mat.turbulence_noise_scale = 5.0
	_p.process_material = _mat
	var q := QuadMesh.new()
	q.size = d["size"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = (d["color"] as Color) * tint
	_look = m
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if kind == "rain" else BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _soft(kind == "rain")
	m.disable_receive_shadows = true
	if kind == "rain":                     # a drop right in front of your eye would be as thick as a plank
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		m.distance_fade_min_distance = 1.2
		m.distance_fade_max_distance = 5.0
	m.proximity_fade_enabled = kind == "sand"
	m.proximity_fade_distance = 1.5
	q.material = m
	_p.draw_pass_1 = q
	add_child(_p)
	_roof = GPUParticlesCollisionHeightField3D.new()
	_roof.size = Vector3(BOX.x * 3.0, 60, BOX.z * 3.0)
	_roof.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	_roof.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	add_child(_roof)


static func _soft(streak: bool) -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL if not streak else GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0.5, 0.5) if not streak else Vector2(0.5, 1)
	t.fill_to = Vector2(1.0, 0.5) if not streak else Vector2(0.5, 0)
	t.width = 32
	t.height = 32
	return t


func change(how_strong: float, secs: float) -> void:
	if game.wire:
		game.wire.did("weather", "change", [how_strong, secs])
	_rate = absf(how_strong - strength) / maxf(0.1, secs)
	_to = how_strong


func _process(dt: float) -> void:
	if kind == "":
		return
	strength = move_toward(strength, _to, _rate * dt)
	if kind == "rain":
		_wet = move_toward(_wet, maxf(strength, _wet if strength < _wet else 0.0), dt / 22.0)          # it takes a while to get wet, and longer to dry
		_soak(strength)
	var d: Dictionary = KINDS[kind]
	game.see_far = lerpf(120.0, float(d["far"]), pow(strength, 0.7))
	var c: Vector3 = game.cam.global_position
	var inside: bool = game.me != null and game.level.floor_of(game.me.global_position) >= 0 and game.level.floor_of(game.me.global_position + Vector3(0, 3.2, 0)) >= 0
	if _env:
		_env.fog_density = _fog0 + float(d["fog"]) * strength * strength
		_env.fog_light_color = _haze0.lerp(d["haze"], strength)
		if kind == "sand":
			_env.fog_sky_affect = lerpf(0.3, 1.0, strength)
	if _sound:
		_sound.volume_db = lerpf(_sound.volume_db, linear_to_db(maxf(0.001, strength * (0.22 if inside else 0.6))), minf(1.0, dt * 3.0))
	if _p:
		_p.amount_ratio = clampf(strength, 0.0, 1.0)
		_p.global_position = c + Vector3(-wind.x, 0, -wind.z) * float(d["life"]) * 0.45 + Vector3(0, {"snow": 5.0, "rain": 8.0, "sand": 1.0}[kind], 0)
		var v := Vector3(wind.x, -float(d["fall"]), wind.z) * (1.0 if kind != "sand" else 1.0 + strength)
		_mat.direction = v.normalized()
		_mat.initial_velocity_min = v.length() * 0.85
		_mat.initial_velocity_max = v.length() * 1.15
		var at := (c / 4.0).round() * 4.0
		if _roof.global_position.distance_to(at) > 3.0:
			_roof.global_position = at
