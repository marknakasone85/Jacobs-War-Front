extends RefCounted
## The long night of level 12: a small moon low in the south-west, stars, and northern lights over the whole sky: four curtains that
## hang from above, fold, and have rays running along them; green below, violet at the top. They're worked out in the sky's shader
## (half the picture's size, then the stars and the moon in full). place_lightsout_life.gd turns them up when lamps go out:
##   show(power, town)     power: how bright the northern lights are (1 = as at the start); town: how much the base's lamps spoil it
## (place_base.gd asks for environment, sun and sea_material. weather.gd adds the snow.)

const Look := preload("res://scripts/battle/look.gd")

const SUN_ELEV := 34.0
const SUN_AZ := -48.0            # 0 = from the south, 90 = from the east, -90 = from the west
const AMBIENT := 0.25             # with all the lamps on; darker when they go (place_lightsout_life.gd)
const FOG := Color(0.16, 0.36, 0.60)      # (weather.gd whitens it while it snows; place_lightsout_life.gd keeps it blue)
const FOG_THICK := 0.0009
const MOONLIGHT := Color(0.60, 0.84, 0.98)

static var sky_mat: ShaderMaterial
static var _sea: ShaderMaterial


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("snow", q)
	var sky := Sky.new()
	if sky_mat == null:
		var sh := Shader.new()
		sh.code = SKY
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sh
	show(1.0, 1.0)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL          # the ice mirrors the lights a little late, and that costs next to nothing
	env.sky = sky
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_color = Color(0.34, 0.52, 0.72)
	env.ambient_light_energy = AMBIENT
	env.tonemap_exposure = 1.12
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.06
	env.fog_light_color = FOG
	env.fog_light_energy = 0.10
	env.fog_density = FOG_THICK
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0
	env.fog_height = -40.0
	env.fog_height_density = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.62
	env.ssao_radius = 1.3
	env.ssao_intensity = 1.6
	env.volumetric_fog_enabled = false                       # the searchlights' beams are drawn (place_lightsout_life.gd)
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "snow", q)
	s.rotation = Vector3(-deg_to_rad(SUN_ELEV), deg_to_rad(SUN_AZ), 0.0)
	s.light_color = MOONLIGHT
	s.light_energy = 0.30
	s.light_specular = 0.6
	s.shadow_blur = 1.8
	s.shadow_opacity = 0.80
	s.directional_shadow_max_distance = [90.0, 130.0, 170.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.20
	s.directional_shadow_split_3 = 0.48
	s.shadow_bias = 0.03
	s.shadow_normal_bias = 1.3
	return s


static func show(power: float, town: float) -> void:
	if sky_mat:
		sky_mat.set_shader_parameter("power", power)
		sky_mat.set_shader_parameter("town", town)


## Black water with the sky in it.
static func sea_material() -> ShaderMaterial:
	if _sea:
		return _sea
	_sea = (Look.water_material("snow") as ShaderMaterial).duplicate() as ShaderMaterial
	_sea.set_shader_parameter("deep_color", Color(0.010, 0.030, 0.045))
	_sea.set_shader_parameter("absorption", Vector3(0.60, 0.28, 0.20))
	_sea.set_shader_parameter("murk", 0.0)
	_sea.set_shader_parameter("ripple_strength", 0.16)
	_sea.set_shader_parameter("wave_strength", 0.10)
	_sea.set_shader_parameter("wave_speed", 0.7)
	_sea.set_shader_parameter("foam_amount", 0.0)
	_sea.set_shader_parameter("ice", 0.0)
	return _sea


const SKY := """
shader_type sky;
render_mode use_half_res_pass;

uniform float power = 1.0;          // how bright the northern lights are
uniform float town = 1.0;           // the base's lamps make the night a little less dark

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

float n1(float x) {
	float i = floor(x);
	float f = x - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i), h1(i + 1.0), f);
}

// where a curtain hangs: z for every x. Everything up there is measured in heights of its lower edge.
float hang(float x, float s, float t) {
	float q = x * x;
	float f1 = 1.0 / (1.0 + 0.008 * q);
	float f2 = 1.0 / (1.0 + 0.035 * q);
	float f3 = 1.0 / (1.0 + 0.11 * q);
	return 0.95 * sin(x * 0.62 + s * 1.7 + t * 0.05) * f1 + 0.42 * sin(x * 1.75 - s + t * 0.085) * f2
		+ (0.20 * sin(x * 4.1 + s * 2.3 - t * 0.13) + 0.09 * sin(x * 8.3 - s * 1.1 + t * 0.21)) * f3;
}

// one curtain: walk along the look until it goes through the cloth, as often as it does
vec3 curtain(vec3 d, float t, float z0, float turn, float bright, float id, int steps) {
	float ca = cos(turn);
	float sa = sin(turn);
	float dx = d.x * ca - d.z * sa;
	float dz = d.x * sa + d.z * ca;
	float s0 = 1.0 / d.y;
	float s1 = 2.9 / d.y;
	float seed = id * 2.4;
	float last = 0.0;
	float ls = s0;
	vec3 sum = vec3(0.0);
	for (int i = 0; i <= steps; i++) {
		float s = s0 * pow(s1 / s0, float(i) / float(steps));
		float f = s * dz - (z0 + hang(s * dx, seed, t));
		if (i > 0 && f * last < 0.0) {
			float r = mix(ls, s, last / (last - f));
			float fm = r * dz - (z0 + hang(r * dx, seed, t));
			r = fm * last < 0.0 ? mix(ls, r, last / (last - fm)) : mix(r, s, fm / (fm - f));
			float x = r * dx;
			float h = r * d.y - 1.0;
			float g = (hang(x + 0.02, seed, t) - hang(x - 0.02, seed, t)) / 0.04;
			float face = abs(dz - g * dx) / sqrt(1.0 + g * g);
			float thick = smoothstep(0.08, 0.50, face) / (face + 0.28);
			float sm = clamp(1.5 / (1.0 + 0.012 * r * r), 0.0, 1.0);          // far away the rays run together
			float arc = x + hang(x, seed, t) * 0.35;
			float ray = n1(arc * 15.0 + t * 0.35 + id * 9.0) * 0.55 + n1(arc * 41.0 - t * 0.6) * 0.45;
			ray = mix(0.5, ray, sm);
			float big = smoothstep(0.26, 0.74, n1(arc * 0.75 + id * 31.0 - t * 0.06) * 0.65 + n1(arc * 2.1 + t * 0.09) * 0.35);
			float tall = mix(0.16, 0.75, ray * 0.6 + big * 0.4);
			float v = smoothstep(-0.01, 0.05, h) * exp(-h / tall) * (0.35 + 1.3 * ray * ray + 0.25 * ray) * (0.14 + big) * (1.0 - smoothstep(1.1, 1.85, h));
			vec3 c = mix(mix(vec3(0.10, 0.95, 0.36), vec3(0.09, 0.62, 0.62), smoothstep(0.12, 0.50, h)), vec3(0.22, 0.20, 0.85), smoothstep(0.35, 1.15, h));
			sum += c * v * thick * bright;
		}
		last = f;
		ls = s;
	}
	return sum;
}

vec3 aurora(vec3 d, float t, int steps) {
	if (d.y < 0.012) {
		return vec3(0.0);
	}
	vec3 c = curtain(d, t, -2.6, 0.16, 0.95, 0.0, steps) + curtain(d, t, -0.5, -0.34, 0.85, 1.0, steps)
		+ curtain(d, t, 2.1, 0.30, 1.05, 2.0, steps) + curtain(d, t, 5.6, -0.10, 1.10, 3.0, steps);
	c *= smoothstep(0.012, 0.10, d.y) * 0.62;
	// a soft light in the air between them
	vec2 p = d.xz / (d.y + 0.22);
	float a = 0.5 + 0.5 * sin(p.x * 0.9 + 1.3 * sin(p.y * 0.8 + t * 0.03) + t * 0.04);
	float b = 0.5 + 0.5 * sin(p.y * 1.3 + 1.1 * sin(p.x * 0.6 - t * 0.02) + 2.0);
	c += mix(vec3(0.004, 0.040, 0.022), vec3(0.008, 0.009, 0.036), b * b) * a * b * smoothstep(0.0, 0.25, d.y);
	return c;
}

float star(vec3 d, float k, float few, float size, float t) {
	vec3 p = d * k;
	vec3 i = floor(p + 0.5);
	float a = h3(i);
	if (a < few) {
		return 0.0;
	}
	vec3 j = vec3(h3(i.yzx + 7.0), h3(i.zxy + 3.0), h3(i.xzy + 5.0)) - 0.5;
	float r = length(p - i - j * 0.6);
	float b = h3(i.zyx + 1.0);
	return (1.0 - smoothstep(0.0, size, r)) * (0.15 + 1.6 * b * b * b * b) * (0.8 + 0.2 * sin(t * (1.5 + 2.0 * b) + a * 900.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = aurora(d, TIME, AT_CUBEMAP_PASS ? 10 : 26);
		ALPHA = 1.0;
	} else {
		float up = max(d.y, 0.0);
		float hor = pow(1.0 - up, 5.0);
		vec3 col = mix(vec3(0.0018, 0.0040, 0.0130), vec3(0.0060, 0.0200, 0.0340), hor);
		col += town * vec3(0.0090, 0.0100, 0.0100) * (0.3 + 0.7 * hor);
		vec3 lights = HALF_RES_COLOR.rgb * power;
		if (d.y < 0.0) {
			col = mix(vec3(0.006, 0.020, 0.034), vec3(0.020, 0.040, 0.055), smoothstep(0.0, -0.2, d.y));
			lights = vec3(0.0);
		} else if (!AT_CUBEMAP_PASS) {
			float clear_ = smoothstep(0.02, 0.2, d.y) * (1.0 - 0.7 * clamp((lights.r + lights.g + lights.b) * 0.8, 0.0, 1.0)) * (1.0 - 0.45 * town);
			float far_ = 0.5 + 0.5 * sin(d.x * 3.0 + d.z * 2.0 + 2.0 * sin(d.y * 3.0));          // more of them along a pale band
			col += vec3(0.80, 0.90, 1.0) * (star(d, 70.0, 0.945, 0.13, TIME) + star(d, 150.0, 0.965 - 0.03 * far_, 0.20, TIME) * 0.8) * clear_ * 0.75;
			// the moon: half of it, with a ring of light round it
			if (LIGHT0_ENABLED) {
				vec3 m = normalize(LIGHT0_DIRECTION);
				vec3 mx = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
				vec3 my = cross(mx, m);
				vec2 q = vec2(dot(d, mx), dot(d, my)) / 0.021;
				float r = length(q);
				float in_front = step(0.0, dot(d, m));
				float disk = (1.0 - smoothstep(0.93, 1.0, r)) * in_front;
				float lit = smoothstep(-0.10, 0.25, q.x * 0.9 + q.y * 0.3 + sqrt(max(0.0, 1.0 - r * r)) * 0.25);
				float spots = 0.80 + 0.20 * sin(q.x * 5.0 + 2.0 * sin(q.y * 4.0)) * sin(q.y * 6.0 + 1.0);
				col = mix(col, vec3(0.92, 0.96, 0.92) * (0.04 + 1.5 * lit * spots), disk);
				lights *= 1.0 - disk;
				col += vec3(0.10, 0.15, 0.17) * exp(-r * 0.42) * in_front * (1.0 - disk) + vec3(0.012, 0.020, 0.026) * exp(-r * 0.06) * in_front;
			}
		}
		COLOR = col + lights;
	}
}
"""
