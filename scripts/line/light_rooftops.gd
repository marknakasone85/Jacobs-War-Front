extends RefCounted
## Noon over the old city: a high white sun, a deep blue sky with a few small clouds, short hard shadows, light haze over
## the river. (place_base.gd asks for environment, sun and sea_material.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 58.0
const SUN_AZ := -34.0            # 0 = from the south, 90 = from the east

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("island", q)
	var sky := Sky.new()
	var m := (Look.sky_material("island") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.10, 0.27, 0.62))
	m.set_shader_parameter("horizon_color", Color(0.55, 0.73, 0.92))
	m.set_shader_parameter("haze_color", Color(0.76, 0.84, 0.92))
	m.set_shader_parameter("ground_color", Color(0.52, 0.49, 0.44))
	m.set_shader_parameter("haze", 0.30)
	m.set_shader_parameter("horizon_falloff", 4.6)
	m.set_shader_parameter("mie", 0.35)
	m.set_shader_parameter("sky_energy", 1.05)
	m.set_shader_parameter("cloud_coverage", 0.24)
	m.set_shader_parameter("cloud_softness", 0.30)
	m.set_shader_parameter("cloud_scale", 2.1)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.99, 0.97))
	m.set_shader_parameter("cloud_dark", Color(0.66, 0.72, 0.82))
	m.set_shader_parameter("cloud_brightness", 1.35)
	m.set_shader_parameter("cloud_opacity", 0.75)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.42      # the rest is light thrown back by pale walls and streets: the shade isn't blue
	env.ambient_light_color = Color(0.80, 0.74, 0.66)
	env.ambient_light_energy = 0.95
	env.tonemap_exposure = 0.88
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.06
	env.fog_light_color = Color(0.72, 0.82, 0.93)
	env.fog_density = 0.00055
	env.fog_sun_scatter = 0.03
	env.fog_aerial_perspective = 0.7
	env.fog_sky_affect = 0.05
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.1
	env.volumetric_fog_density = 0.0005
	env.volumetric_fog_albedo = Color(0.92, 0.95, 1.0)
	env.volumetric_fog_anisotropy = 0.4
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.2
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "island", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.965, 0.90)
	s.light_energy = 3.2
	s.light_volumetric_fog_energy = 0.4
	s.directional_shadow_max_distance = [110.0, 170.0, 220.0][q]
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
	_sea.set_shader_parameter("deep_color", Color(0.035, 0.13, 0.20))
	_sea.set_shader_parameter("absorption", Vector3(0.55, 0.16, 0.12))
	_sea.set_shader_parameter("ripple_strength", 0.22)
	_sea.set_shader_parameter("wave_strength", 0.12)
	_sea.set_shader_parameter("wave_speed", 0.8)
	_sea.set_shader_parameter("foam_amount", 0.4)
	return _sea
