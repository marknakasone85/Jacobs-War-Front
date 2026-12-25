extends RefCounted
## Five past eleven in the desert: a high white sun, a pale blue sky, light thrown back and forth between red walls until the
## shade itself glows, dust in the air. (place_base.gd asks for environment, sun and sea_material. weather.gd brings the
## sandstorm: it thickens this fog and turns it yellow, so nothing here depends on seeing far.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 56.0
const SUN_AZ := 38.0             # 0 = from the south, 90 = from the east


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("desert", q)
	var sky := Sky.new()
	var m := (Look.sky_material("desert") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.20, 0.40, 0.70))
	m.set_shader_parameter("horizon_color", Color(0.80, 0.80, 0.76))
	m.set_shader_parameter("haze_color", Color(0.93, 0.84, 0.70))
	m.set_shader_parameter("ground_color", Color(0.78, 0.56, 0.38))
	m.set_shader_parameter("haze", 0.55)
	m.set_shader_parameter("horizon_falloff", 3.4)
	m.set_shader_parameter("mie", 0.75)
	m.set_shader_parameter("sky_energy", 1.15)
	m.set_shader_parameter("cloud_coverage", 0.16)
	m.set_shader_parameter("cloud_softness", 0.5)
	m.set_shader_parameter("cloud_scale", 2.0)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.98, 0.94))
	m.set_shader_parameter("cloud_dark", Color(0.80, 0.80, 0.82))
	m.set_shader_parameter("cloud_opacity", 0.4)
	m.set_shader_parameter("sun_disk_scale", 1.3)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.42      # the rest: light the red walls throw at each other
	env.ambient_light_color = Color(0.92, 0.70, 0.54)
	env.ambient_light_energy = 0.90
	env.tonemap_exposure = 0.95
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.07
	env.fog_light_color = Color(0.93, 0.80, 0.63)
	env.fog_density = 0.00065
	env.fog_sun_scatter = 0.10
	env.fog_aerial_perspective = 0.40
	env.fog_sky_affect = 0.08
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.volumetric_fog_density = 0.0019            # dust: the sun's beams stand in the gorge
	env.volumetric_fog_albedo = Color(1.0, 0.82, 0.62)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_ambient_inject = 0.10
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "desert", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.935, 0.83)
	s.light_energy = 3.5
	s.light_volumetric_fog_energy = 1.2
	s.directional_shadow_max_distance = [120.0, 190.0, 240.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.19
	s.directional_shadow_split_3 = 0.46
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	return s


## (No water here.)
static func sea_material() -> ShaderMaterial:
	return null
