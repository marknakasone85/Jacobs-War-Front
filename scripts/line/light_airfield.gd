extends RefCounted
## Late afternoon over the savanna: a low golden sun from the west-north-west, long shadows, warm dust in the air, a pale sky
## with a few thin clouds. (place_base.gd asks for environment, sun and sea_material.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 20.0
const SUN_AZ := -112.0           # 0 = from the south, 90 = from the east

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("desert", q)
	var sky := Sky.new()
	var m := (Look.sky_material("desert") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.24, 0.40, 0.64))
	m.set_shader_parameter("horizon_color", Color(0.86, 0.74, 0.55))
	m.set_shader_parameter("haze_color", Color(0.95, 0.76, 0.50))
	m.set_shader_parameter("ground_color", Color(0.80, 0.65, 0.45))
	m.set_shader_parameter("haze", 0.62)
	m.set_shader_parameter("horizon_falloff", 3.2)
	m.set_shader_parameter("mie", 0.85)
	m.set_shader_parameter("sky_energy", 1.0)
	m.set_shader_parameter("cloud_coverage", 0.30)
	m.set_shader_parameter("cloud_softness", 0.45)
	m.set_shader_parameter("cloud_scale", 1.7)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.90, 0.74))
	m.set_shader_parameter("cloud_dark", Color(0.66, 0.60, 0.60))
	m.set_shader_parameter("cloud_brightness", 1.15)
	m.set_shader_parameter("cloud_opacity", 0.62)
	m.set_shader_parameter("sun_disk_scale", 1.4)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.55      # the rest: light thrown back by dry grass and dust
	env.ambient_light_color = Color(0.80, 0.71, 0.60)
	env.ambient_light_energy = 0.95
	env.tonemap_exposure = 0.98
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.07
	env.fog_light_color = Color(0.93, 0.74, 0.51)
	env.fog_density = 0.00105
	env.fog_sun_scatter = 0.16
	env.fog_aerial_perspective = 0.45
	env.fog_sky_affect = 0.10
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.1
	env.volumetric_fog_density = 0.0026            # dust: it shows the light that falls through the hangars' roofs
	env.volumetric_fog_albedo = Color(1.0, 0.86, 0.66)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.12
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "desert", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.83, 0.58)
	s.light_energy = 3.4
	s.light_volumetric_fog_energy = 1.1
	s.directional_shadow_max_distance = [110.0, 170.0, 230.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.20
	s.directional_shadow_split_3 = 0.48
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	return s


## (No water here: the plane place_base.gd lays at height 0 stays deep under the ground, and is hidden.)
static func sea_material() -> ShaderMaterial:
	if _sea:
		return _sea
	_sea = (Look.water_material("desert") as ShaderMaterial).duplicate() as ShaderMaterial
	return _sea
