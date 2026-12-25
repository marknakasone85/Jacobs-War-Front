extends RefCounted
## A quarter past one on a clear, windy day in Sydney: a high white sun from the north-north-west (it goes round the north
## there), a deep blue sky with small torn clouds, blue-green water that glitters. (place_base.gd asks for these three.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 50.0
const SUN_AZ := -126.0           # 0 = from the south, 90 = from the east, -90 = from the west

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("island", q)
	var sky := Sky.new()
	var m := (Look.sky_material("island") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.10, 0.32, 0.72))
	m.set_shader_parameter("horizon_color", Color(0.58, 0.79, 0.95))
	m.set_shader_parameter("haze_color", Color(0.80, 0.90, 0.97))
	m.set_shader_parameter("ground_color", Color(0.34, 0.44, 0.50))
	m.set_shader_parameter("haze", 0.26)
	m.set_shader_parameter("horizon_falloff", 4.2)
	m.set_shader_parameter("mie", 0.30)
	m.set_shader_parameter("sky_energy", 1.05)
	m.set_shader_parameter("cloud_coverage", 0.33)
	m.set_shader_parameter("cloud_softness", 0.24)
	m.set_shader_parameter("cloud_scale", 1.9)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.99, 0.97))
	m.set_shader_parameter("cloud_dark", Color(0.66, 0.74, 0.84))
	m.set_shader_parameter("cloud_brightness", 1.35)
	m.set_shader_parameter("cloud_opacity", 0.86)
	m.set_shader_parameter("sun_disk_scale", 1.0)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.60          # the rest: light thrown back by pale concrete and painted steel
	env.ambient_light_color = Color(0.90, 0.88, 0.84)
	env.ambient_light_energy = 1.0
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	env.fog_light_color = Color(0.66, 0.82, 0.94)
	env.fog_density = 0.00028
	env.fog_sun_scatter = 0.05
	env.fog_aerial_perspective = 0.7
	env.fog_sky_affect = 0.05
	env.glow_hdr_threshold = 2.0                        # white and yellow paint at noon is bright, but it isn't a lamp
	env.glow_intensity = 0.42
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.volumetric_fog_enabled = false                  # clear air
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "island", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.965, 0.90)
	s.light_energy = 3.3
	s.directional_shadow_max_distance = [120.0, 180.0, 240.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.20
	s.directional_shadow_split_3 = 0.48
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.2
	return s


static func sea_material() -> ShaderMaterial:
	if _sea:
		return _sea
	_sea = (Look.water_material("island") as ShaderMaterial).duplicate() as ShaderMaterial
	_sea.set_shader_parameter("deep_color", Color(0.02, 0.22, 0.34))
	_sea.set_shader_parameter("absorption", Vector3(0.42, 0.11, 0.075))
	_sea.set_shader_parameter("ripple_strength", 0.34)
	_sea.set_shader_parameter("wave_strength", 0.24)
	_sea.set_shader_parameter("wave_speed", 1.15)
	_sea.set_shader_parameter("foam_amount", 0.8)
	return _sea
