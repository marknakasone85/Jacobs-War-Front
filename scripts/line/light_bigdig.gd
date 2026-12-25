extends RefCounted
## Ten to seven in the evening in the Atacama: the last red sun, low in the south-west, shines on every wall that looks that way;
## long blue shadows, dust like gold. (place_base.gd asks for environment, sun and sea_material.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 14.0
const SUN_AZ := -62.0            # 0 = from the south, 90 = from the east, -90 = from the west


## The way to the sun.
static func to_sun() -> Vector3:
	var e := deg_to_rad(SUN_ELEV)
	var a := deg_to_rad(SUN_AZ)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("desert", q)
	var sky := Sky.new()
	var m := (Look.sky_material("desert") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.19, 0.27, 0.54))
	m.set_shader_parameter("horizon_color", Color(0.92, 0.60, 0.47))
	m.set_shader_parameter("haze_color", Color(1.0, 0.62, 0.40))
	m.set_shader_parameter("ground_color", Color(0.46, 0.33, 0.34))
	m.set_shader_parameter("haze", 0.60)
	m.set_shader_parameter("horizon_falloff", 2.9)
	m.set_shader_parameter("mie", 1.0)
	m.set_shader_parameter("sky_energy", 0.95)
	m.set_shader_parameter("cloud_coverage", 0.36)
	m.set_shader_parameter("cloud_softness", 0.42)
	m.set_shader_parameter("cloud_scale", 2.0)
	m.set_shader_parameter("cloud_lit", Color(1.0, 0.70, 0.52))
	m.set_shader_parameter("cloud_dark", Color(0.47, 0.37, 0.50))
	m.set_shader_parameter("cloud_brightness", 1.08)
	m.set_shader_parameter("cloud_opacity", 0.75)
	m.set_shader_parameter("sun_disk_scale", 2.0)
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.70      # the rest: blue from above, a little red from the walls
	env.ambient_light_color = Color(0.68, 0.60, 0.70)
	env.ambient_light_energy = 1.12
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.05
	env.fog_light_color = Color(0.87, 0.62, 0.54)
	env.fog_density = 0.00036
	env.fog_sun_scatter = 0.07
	env.fog_aerial_perspective = 0.65
	env.fog_sky_affect = 0.06
	env.glow_hdr_threshold = 2.6           # the low sun shines straight at everything upright: white wool isn't a lamp
	env.glow_intensity = 0.45
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.volumetric_fog_density = 0.0009            # dust: the sun's beams stand in it
	env.volumetric_fog_albedo = Color(1.0, 0.82, 0.70)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 120.0
	env.volumetric_fog_ambient_inject = 0.10
	env.volumetric_fog_sky_affect = 0.0
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "desert", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.70, 0.45)
	s.light_energy = 2.45
	s.light_volumetric_fog_energy = 0.8
	s.directional_shadow_max_distance = [130.0, 200.0, 270.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.19
	s.directional_shadow_split_3 = 0.46
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	return s


## (No water here: the lake at the bottom of the pit is place_bigdig_far.gd's.)
static func sea_material() -> ShaderMaterial:
	return null
