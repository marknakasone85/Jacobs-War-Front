extends RefCounted
## A quarter to eight on a clear winter morning high in the mountains: the sun has just come over the ridge in the east-south-east,
## so the snow is blue in the shade and pink where the light gets to, shadows are very long, paper lamps still burn.
## (place_base.gd asks for environment, sun and sea_material. weather.gd adds the falling snow and thickens this fog.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 11.0
const SUN_AZ := 61.7             # 0 = from the south, 90 = from the east


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("snow", q)
	var sky := Sky.new()
	var m := (Look.sky_material("snow") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.30, 0.43, 0.68))
	m.set_shader_parameter("horizon_color", Color(0.88, 0.74, 0.72))
	m.set_shader_parameter("haze_color", Color(0.95, 0.78, 0.70))
	m.set_shader_parameter("ground_color", Color(0.66, 0.70, 0.80))
	m.set_shader_parameter("haze", 0.55)
	m.set_shader_parameter("horizon_falloff", 3.4)
	m.set_shader_parameter("mie", 0.75)
	m.set_shader_parameter("sun_disk_energy", 6.0)
	m.set_shader_parameter("sky_energy", 1.05)
	m.set_shader_parameter("cloud_coverage", 0.46)
	m.set_shader_parameter("cloud_softness", 0.40)
	m.set_shader_parameter("cloud_scale", 0.9)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.80, 0.74))
	m.set_shader_parameter("cloud_dark", Color(0.52, 0.55, 0.70))
	m.set_shader_parameter("cloud_brightness", 1.0)
	m.set_shader_parameter("cloud_opacity", 0.70)
	m.set_shader_parameter("overcast", 0.12)
	m.set_shader_parameter("overcast_color", Color(0.74, 0.74, 0.82))
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.40
	env.ambient_light_color = Color(0.56, 0.66, 0.88)            # blue shade
	env.ambient_light_energy = 0.95
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	env.fog_light_color = Color(0.80, 0.77, 0.83)
	env.fog_light_energy = 0.95
	env.fog_density = 0.0010
	env.fog_sun_scatter = 0.12
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.22
	env.fog_height = -20.0
	env.fog_height_density = 0.0                                   # (the train stands a hundred and fifty metres higher than the village)
	env.glow_hdr_threshold = 1.35
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.8
	env.volumetric_fog_density = 0.0012
	env.volumetric_fog_albedo = Color(0.98, 0.92, 0.92)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "snow", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.74, 0.58)
	s.light_energy = 2.3
	s.light_volumetric_fog_energy = 0.7
	s.light_specular = 0.6
	s.light_angular_distance = 1.2 if q >= 2 else 0.0             # soft edges
	s.shadow_blur = 1.4
	s.shadow_opacity = 0.90
	s.directional_shadow_max_distance = [110.0, 150.0, 190.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.20
	s.directional_shadow_split_3 = 0.48
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.2
	return s


static func sea_material() -> ShaderMaterial:
	return Look.water_material("snow")
