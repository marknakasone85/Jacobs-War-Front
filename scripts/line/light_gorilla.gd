extends RefCounted
## Ten past seven in the rainforest: a low warm sun comes slanting through the leaves in stripes, mist lies by the river and in
## the hollows, the sky over the fortress is open and clear. (place_base.gd asks for environment, sun and sea_material.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 27.0
const SUN_AZ := 34.0             # 0 = from the south, 90 = from the east

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("jungle", q)
	var sky := Sky.new()
	var m := (Look.sky_material("jungle") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.24, 0.43, 0.70))
	m.set_shader_parameter("horizon_color", Color(0.93, 0.84, 0.66))
	m.set_shader_parameter("haze_color", Color(0.98, 0.86, 0.64))
	m.set_shader_parameter("ground_color", Color(0.24, 0.27, 0.15))
	m.set_shader_parameter("haze", 0.55)
	m.set_shader_parameter("horizon_falloff", 3.4)
	m.set_shader_parameter("mie", 0.8)
	m.set_shader_parameter("sky_energy", 1.10)
	m.set_shader_parameter("cloud_coverage", 0.34)
	m.set_shader_parameter("cloud_softness", 0.42)
	m.set_shader_parameter("cloud_scale", 1.6)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.93, 0.80))
	m.set_shader_parameter("cloud_dark", Color(0.70, 0.68, 0.70))
	m.set_shader_parameter("cloud_brightness", 1.3)
	m.set_shader_parameter("cloud_opacity", 0.65)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.45      # the rest: green and gold light from leaf to leaf, so the shade isn't gloomy
	env.ambient_light_color = Color(0.74, 0.80, 0.62)
	env.ambient_light_energy = 1.35
	env.tonemap_exposure = 1.05
	env.adjustment_saturation = 1.14
	env.adjustment_contrast = 1.05
	env.fog_light_color = Color(0.90, 0.89, 0.78)
	env.fog_light_energy = 0.85
	env.fog_density = 0.0010
	env.fog_sun_scatter = 0.22
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.06
	env.fog_height = 1.6                            # (the mist by the river and in the hollows: fog volumes, place_gorilla.gd)
	env.fog_height_density = 0.0
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.7
	env.volumetric_fog_density = 0.0009            # (thicker under the trees: place_gorilla.gd _mist)
	env.volumetric_fog_albedo = Color(1.0, 0.96, 0.86)
	env.volumetric_fog_anisotropy = 0.60
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_ambient_inject = 0.10
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "jungle", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.875, 0.67)
	s.light_energy = 3.7
	s.light_volumetric_fog_energy = 2.6
	s.directional_shadow_max_distance = [80.0, 115.0, 145.0][q]
	s.directional_shadow_split_1 = 0.08 if q >= 1 else 0.18
	s.directional_shadow_split_2 = 0.22
	s.directional_shadow_split_3 = 0.50
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	return s


static func sea_material() -> ShaderMaterial:
	if _sea:
		return _sea
	_sea = (Look.water_material("jungle") as ShaderMaterial).duplicate() as ShaderMaterial
	_sea.set_shader_parameter("deep_color", Color(0.20, 0.145, 0.075))
	_sea.set_shader_parameter("murk", 1.0)
	_sea.set_shader_parameter("murk_color", Color(0.42, 0.31, 0.17))
	_sea.set_shader_parameter("absorption", Vector3(0.75, 0.85, 1.1))
	_sea.set_shader_parameter("ripple_strength", 0.16)
	_sea.set_shader_parameter("wave_strength", 0.07)
	_sea.set_shader_parameter("wave_speed", 0.7)
	_sea.set_shader_parameter("wind_dir", Vector2(-0.45, -0.9))
	_sea.set_shader_parameter("foam_amount", 0.07)
	return _sea
