extends RefCounted
## Four in the afternoon in the monsoon: no sun anywhere, the whole sky is one sheet of wet paper, warm near the horizon, and
## everything under it shines. The lamps have been on since three. Dim, never gloomy: the light comes from all sides.
## (place_base.gd asks for environment, sun and sea_material. The fog while it rains: place_bridge_air.gd.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 47.0
const SUN_AZ := -58.0            # 0 = from the south, 90 = from the east: it's behind the clouds in the south-west

static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("jungle", q)
	var sky := Sky.new()
	var m := (Look.sky_material("jungle") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("zenith_color", Color(0.60, 0.63, 0.64))
	m.set_shader_parameter("horizon_color", Color(0.86, 0.84, 0.76))
	m.set_shader_parameter("haze_color", Color(0.90, 0.87, 0.77))
	m.set_shader_parameter("ground_color", Color(0.30, 0.33, 0.24))
	m.set_shader_parameter("haze", 0.85)
	m.set_shader_parameter("horizon_falloff", 2.4)
	m.set_shader_parameter("mie", 0.05)
	m.set_shader_parameter("sky_energy", 0.98)
	m.set_shader_parameter("cloud_coverage", 0.96)
	m.set_shader_parameter("cloud_softness", 0.62)
	m.set_shader_parameter("cloud_scale", 0.85)
	m.set_shader_parameter("cloud_lit", Color(0.86, 0.85, 0.79))
	m.set_shader_parameter("cloud_dark", Color(0.52, 0.55, 0.56))
	m.set_shader_parameter("cloud_brightness", 1.0)
	m.set_shader_parameter("cloud_opacity", 0.86)
	m.set_shader_parameter("overcast", 0.80)
	m.set_shader_parameter("overcast_color", Color(0.80, 0.80, 0.76))
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_256 if q >= 1 else Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color(0.80, 0.82, 0.76)
	env.ambient_light_energy = 1.12
	env.tonemap_exposure = 1.10
	env.adjustment_saturation = 1.04
	env.adjustment_contrast = 1.14
	env.fog_light_color = Color(0.80, 0.79, 0.715)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0016
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.30
	env.fog_sky_affect = 0.12
	env.fog_height = 3.0
	env.fog_height_density = 0.012                  # mist over the river and in the fields
	env.ssao_radius = 1.3
	env.ssao_intensity = 1.9
	env.glow_hdr_threshold = 1.05                   # the lamps have a halo in the rain
	env.glow_intensity = 0.72
	env.volumetric_fog_enabled = false              # (it costs 2 ms, and there's no sun to show it)
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "jungle", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = Color(1.0, 0.96, 0.86)
	s.light_energy = 0.85
	s.light_specular = 0.15
	s.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	s.directional_shadow_max_distance = [60.0, 80.0, 100.0][q]
	s.directional_shadow_split_1 = 0.10 if q >= 1 else 0.20
	s.directional_shadow_split_2 = 0.26
	s.directional_shadow_split_3 = 0.55
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	s.shadow_blur = 2.6                             # light through clouds has no edges
	s.shadow_opacity = 0.72
	return s


## The river (place_bridge_look.gd): shared, so the bridge's fall can stir it up.
static func sea_material() -> ShaderMaterial:
	if _sea == null:
		_sea = (load("res://scripts/line/place_bridge_look.gd") as GDScript).river_material()
	return _sea
