extends RefCounted
## Sunrise over the harbour: a low warm sun from the sea's eastern end, a pink sky, a calm pink sea, long shadows.

const Look := preload("res://scripts/battle/look.gd")
const WATER := preload("res://shaders/water_surface.gdshader")

const SUN_ELEV := 12.0
const SUN_AZ := 56.0             # 0 = from the south, 90 = from the east

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("island", q)
	var sky := Sky.new()
	var m := (Look.sky_material("island") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.30, 0.40, 0.62))
	m.set_shader_parameter("horizon_color", Color(0.93, 0.66, 0.56))
	m.set_shader_parameter("haze_color", Color(0.97, 0.70, 0.55))
	m.set_shader_parameter("ground_color", Color(0.46, 0.40, 0.44))
	m.set_shader_parameter("haze", 0.55)
	m.set_shader_parameter("horizon_falloff", 3.0)
	m.set_shader_parameter("mie", 0.85)
	m.set_shader_parameter("sky_energy", 0.95)
	m.set_shader_parameter("cloud_coverage", 0.36)
	m.set_shader_parameter("cloud_softness", 0.42)
	m.set_shader_parameter("cloud_scale", 2.4)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.80, 0.68))
	m.set_shader_parameter("cloud_dark", Color(0.50, 0.42, 0.52))
	m.set_shader_parameter("cloud_brightness", 1.05)
	m.set_shader_parameter("cloud_opacity", 0.8)
	m.set_shader_parameter("sun_disk_scale", 1.6)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_energy = 0.95
	env.tonemap_exposure = 1.02
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.06
	env.fog_light_color = Color(0.86, 0.70, 0.70)
	env.fog_density = 0.0005
	env.fog_sun_scatter = 0.08
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.08
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.0
	env.volumetric_fog_density = 0.0009            # a little haze: enemies have to be seen against the sun
	env.volumetric_fog_albedo = Color(0.96, 0.84, 0.76)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.2
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "island", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.79, 0.57)
	s.light_energy = 3.3
	s.light_volumetric_fog_energy = 0.7
	s.directional_shadow_max_distance = [110.0, 170.0, 220.0][q]      # close fighting: spend the shadow map near the eye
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
	_sea.set_shader_parameter("deep_color", Color(0.13, 0.22, 0.32))
	_sea.set_shader_parameter("absorption", Vector3(0.50, 0.14, 0.10))
	_sea.set_shader_parameter("ripple_strength", 0.16)
	_sea.set_shader_parameter("wave_strength", 0.10)
	_sea.set_shader_parameter("wave_speed", 0.6)
	_sea.set_shader_parameter("foam_amount", 0.5)
	return _sea
