extends RefCounted
## A grey-white morning high in the mountains: the sun is a pale patch behind the clouds, shadows are soft and blue, the snow
## throws the light back from below, windows glow. (place_base.gd asks for environment, sun and sea_material. weather.gd adds
## the falling snow and thickens this fog.)

const Look := preload("res://scripts/battle/look.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")

const SUN_ELEV := 31.0
const SUN_AZ := 38.0             # 0 = from the south, 90 = from the east


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("snow", q)
	var sky := Sky.new()
	var m := (Look.sky_material("snow") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.56, 0.62, 0.70))
	m.set_shader_parameter("horizon_color", Color(0.74, 0.78, 0.83))
	m.set_shader_parameter("haze_color", Color(0.80, 0.83, 0.87))
	m.set_shader_parameter("ground_color", Color(0.78, 0.81, 0.86))
	m.set_shader_parameter("haze", 0.75)
	m.set_shader_parameter("horizon_falloff", 3.0)
	m.set_shader_parameter("mie", 0.35)
	m.set_shader_parameter("sun_disk_energy", 1.5)
	m.set_shader_parameter("sky_energy", 1.15)
	m.set_shader_parameter("cloud_coverage", 0.80)
	m.set_shader_parameter("cloud_softness", 0.42)
	m.set_shader_parameter("cloud_scale", 1.3)
	m.set_shader_parameter("cloud_lit", Color(0.86, 0.88, 0.91))
	m.set_shader_parameter("cloud_dark", Color(0.56, 0.61, 0.69))
	m.set_shader_parameter("cloud_brightness", 1.05)
	m.set_shader_parameter("cloud_opacity", 0.85)
	m.set_shader_parameter("overcast", 0.80)
	m.set_shader_parameter("overcast_color", Color(0.76, 0.795, 0.84))
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_color = Color(0.66, 0.74, 0.86)            # the shade is cool
	env.ambient_light_energy = 0.92
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.08
	env.fog_light_color = Color(0.77, 0.81, 0.86)
	env.fog_light_energy = 0.92
	env.fog_density = 0.0011
	env.fog_sun_scatter = 0.04
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.30
	env.fog_height = -20.0
	env.fog_height_density = 0.010                                 # the valley fills up with cloud
	env.glow_hdr_threshold = 1.5
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.9
	env.volumetric_fog_density = 0.0008
	env.volumetric_fog_albedo = Color(0.94, 0.96, 1.0)
	env.volumetric_fog_anisotropy = 0.3
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_ambient_inject = 0.3
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "snow", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.945, 0.87)
	s.light_energy = 1.7
	s.light_volumetric_fog_energy = 0.4
	s.light_specular = 0.5
	s.light_angular_distance = 3.0 if q >= 2 else 0.0             # soft edges
	s.shadow_blur = 2.2
	s.shadow_opacity = 0.82
	s.directional_shadow_max_distance = [110.0, 160.0, 200.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.20
	s.directional_shadow_split_3 = 0.48
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.2
	s.light_cull_mask = 0xFFFFF & ~(1 << 10)                       # not on the walls inside the mountain (place_avalanche.gd UNDER)
	return s


static func sea_material() -> ShaderMaterial:
	return Snow.lake()
