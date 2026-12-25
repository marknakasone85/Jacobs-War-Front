extends RefCounted
## Half past four in the morning on Scorn's island: a crescent moon in the west-south-west, stars, black water. While you fight your way
## up, the night turns into the biggest sunrise of the game: a line of copper in the east, then rose and gold under the clouds, the
## pink belt over the sea in the west, and at the very end the sun itself, just when the jets come out of it.
##   apply(env, sun, k)     k = 0: half past four ... 1: the sun stands on the sea. place_fortress.gd says when (dawn()).
## The one directional light is the moon at first and the sun later; between the two there's hardly any of it, so nobody sees it move.
## (place_base.gd asks for environment, sun and sea_material.)

const Look := preload("res://scripts/battle/look.gd")
const Stone := preload("res://scripts/line/place_fortress_look.gd")

const SUN_AZ := 75.0             # 0 = from the south, 90 = from the east
const MOON_AZ := -68.0
const MOON_ELEV := 33.0
const TURN := 0.36               # here the light stops being the moon

## what is how at which k; colours are plain light, not paint (they may be brighter than 1)
const KEYS := [0.0, 0.30, 0.55, 0.78, 1.0]
const SKY := {
	"zenith": [Color(0.0065, 0.0125, 0.036), Color(0.013, 0.028, 0.082), Color(0.050, 0.085, 0.205), Color(0.105, 0.165, 0.375), Color(0.140, 0.235, 0.520)],
	"horizon": [Color(0.015, 0.028, 0.058), Color(0.034, 0.054, 0.115), Color(0.125, 0.135, 0.235), Color(0.290, 0.240, 0.350), Color(0.430, 0.330, 0.420)],
	"band": [Color(0.022, 0.044, 0.082), Color(0.105, 0.082, 0.140), Color(0.430, 0.205, 0.255), Color(0.800, 0.350, 0.300), Color(0.860, 0.400, 0.270)],
	"east": [Color(0.085, 0.074, 0.078), Color(0.420, 0.190, 0.110), Color(1.150, 0.430, 0.170), Color(1.500, 0.560, 0.170), Color(1.620, 0.680, 0.200)],
	"west": [Color(0.0, 0.0, 0.0), Color(0.030, 0.026, 0.052), Color(0.215, 0.125, 0.200), Color(0.530, 0.300, 0.370), Color(0.690, 0.430, 0.450)],
	"cloud_lit": [Color(0.026, 0.036, 0.062), Color(0.135, 0.066, 0.080), Color(0.900, 0.270, 0.230), Color(1.550, 0.560, 0.360), Color(1.750, 0.760, 0.470)],
	"cloud_dark": [Color(0.0075, 0.011, 0.021), Color(0.019, 0.023, 0.047), Color(0.090, 0.074, 0.130), Color(0.235, 0.185, 0.280), Color(0.400, 0.320, 0.410)],
	"sun_col": [Color(1.0, 0.30, 0.10), Color(1.0, 0.30, 0.10), Color(1.0, 0.34, 0.12), Color(1.0, 0.44, 0.16), Color(1.0, 0.58, 0.26)],
}
const NUMBERS := {
	"stars": [1.0, 0.75, 0.22, 0.0, 0.0], "moon": [1.0, 0.92, 0.60, 0.30, 0.16], "sun_h": [-9.0, -6.5, -4.0, -1.6, 3.1], "blaze": [0.0, 0.03, 0.22, 0.62, 1.0],
	"exposure": [1.62, 1.50, 1.24, 1.06, 1.0], "saturation": [1.06, 1.10, 1.16, 1.20, 1.22], "contrast": [1.03, 1.04, 1.05, 1.05, 1.06],
	"ambient": [0.86, 0.86, 0.90, 0.98, 1.06], "from_sky": [0.22, 0.28, 0.42, 0.56, 0.62],
	"fog": [0.00055, 0.00060, 0.00080, 0.00085, 0.00072], "scatter": [0.0, 0.0, 0.03, 0.06, 0.08], "aerial": [0.20, 0.25, 0.36, 0.46, 0.50], "threshold": [1.0, 1.05, 1.15, 1.25, 1.35],
}
const ENV := {
	"ambient": [Color(0.33, 0.45, 0.74), Color(0.36, 0.44, 0.72), Color(0.50, 0.48, 0.68), Color(0.64, 0.55, 0.66), Color(0.70, 0.61, 0.66)],
	"fog": [Color(0.045, 0.070, 0.130), Color(0.070, 0.085, 0.150), Color(0.230, 0.180, 0.250), Color(0.480, 0.300, 0.330), Color(0.640, 0.400, 0.370)],
}
## the light: [k, energy, colour, how high it stands, how dark its shadows are, how soft]
const MOON := [[0.0, 0.74, Color(0.56, 0.73, 1.0)], [0.22, 0.52, Color(0.58, 0.72, 1.0)], [TURN, 0.07, Color(0.66, 0.70, 0.95)]]
const DAWN := [[TURN, 0.07, Color(0.95, 0.58, 0.62), 19.0, 0.40, 3.2], [0.55, 0.50, Color(1.0, 0.55, 0.50), 16.0, 0.55, 3.0], [0.78, 1.35, Color(1.0, 0.54, 0.38), 11.5, 0.82, 2.2], [1.0, 3.30, Color(1.0, 0.60, 0.34), 7.6, 1.0, 1.2]]

static var sky_mat: ShaderMaterial


## The way to something in the sky.
static func to_it(az: float, elev: float) -> Vector3:
	var e := deg_to_rad(elev)
	var a := deg_to_rad(az)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))


static func environment(quality: int) -> Environment:
	var q := clampi(quality, 0, 2)
	var env := Look.make_environment("island", q)
	if sky_mat == null:
		var sh := Shader.new()
		sh.code = CODE
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sh
		sky_mat.set_shader_parameter("cloud_tex", Look.cloud_texture())
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.glow_intensity = 0.62
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.0
	env.fog_height = -30.0
	env.fog_height_density = 0.0
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.9
	env.volumetric_fog_enabled = false                    # beams, smoke and steam are drawn (place_fortress_look.gd)
	apply(env, null, 0.0)
	return env


static func sun(quality: int) -> DirectionalLight3D:
	var q := clampi(quality, 0, 2)
	var s := DirectionalLight3D.new()
	Look.setup_sun(s, "island", q)
	s.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	s.light_specular = 0.7
	s.directional_shadow_max_distance = [120.0, 175.0, 230.0][q]
	s.directional_shadow_split_1 = 0.07 if q >= 1 else 0.16
	s.directional_shadow_split_2 = 0.19
	s.directional_shadow_split_3 = 0.46
	s.shadow_bias = 0.035
	s.shadow_normal_bias = 1.4
	apply(null, s, 0.0)
	return s


static func sea_material() -> ShaderMaterial:
	return Stone.sea()


static func _place(k: float) -> Array:                    # [which key, how far to the next one]
	for i in range(1, KEYS.size()):
		if k <= float(KEYS[i]):
			return [i - 1, clampf((k - float(KEYS[i - 1])) / (float(KEYS[i]) - float(KEYS[i - 1])), 0.0, 1.0)]
	return [KEYS.size() - 2, 1.0]


static func _colour(l: Array, p: Array) -> Color:
	return (l[int(p[0])] as Color).lerp(l[int(p[0]) + 1], float(p[1]))


static func _number(l: Array, p: Array) -> float:
	return lerpf(float(l[int(p[0])]), float(l[int(p[0]) + 1]), float(p[1]))


static func apply(env: Environment, light: DirectionalLight3D, k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	var p := _place(k)
	if env:
		for key: String in SKY:
			var c := _colour(SKY[key], p)
			sky_mat.set_shader_parameter(key, Vector3(c.r, c.g, c.b))
		for key: String in ["stars", "moon", "blaze"]:
			sky_mat.set_shader_parameter(key, _number(NUMBERS[key], p))
		sky_mat.set_shader_parameter("to_sun", to_it(SUN_AZ, _number(NUMBERS["sun_h"], p)))
		sky_mat.set_shader_parameter("to_moon", to_it(MOON_AZ, MOON_ELEV - 9.0 * k))
		sky_mat.set_shader_parameter("drift", Vector2(0.62, 0.31) + Vector2(0.020, 0.008) * k)
		env.tonemap_exposure = _number(NUMBERS["exposure"], p)
		env.adjustment_saturation = _number(NUMBERS["saturation"], p)
		env.adjustment_contrast = _number(NUMBERS["contrast"], p)
		env.ambient_light_color = _colour(ENV["ambient"], p)
		env.ambient_light_energy = _number(NUMBERS["ambient"], p)
		env.ambient_light_sky_contribution = _number(NUMBERS["from_sky"], p)
		env.fog_light_color = _colour(ENV["fog"], p)
		env.fog_density = _number(NUMBERS["fog"], p)
		env.fog_sun_scatter = _number(NUMBERS["scatter"], p)
		env.fog_aerial_perspective = _number(NUMBERS["aerial"], p)
		env.glow_hdr_threshold = _number(NUMBERS["threshold"], p)
	if light:
		var l: Array = MOON if k < TURN else DAWN
		var i := 1
		while i < l.size() - 1 and k > float(l[i][0]):
			i += 1
		var a: Array = l[i - 1]
		var b: Array = l[i]
		var t := clampf((k - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
		light.light_energy = lerpf(float(a[1]), float(b[1]), t)
		light.light_specular = 0.7 * pow(0.008, smoothstep(TURN, 0.80, k))          # (more, and the glitter on the sea is one white bar)
		light.light_color = (a[2] as Color).lerp(b[2], t)
		if k < TURN:
			light.rotation = Vector3(-deg_to_rad(MOON_ELEV), deg_to_rad(MOON_AZ), 0.0)
			light.shadow_opacity = 0.80
			light.shadow_blur = 1.8
		else:
			light.rotation = Vector3(-deg_to_rad(lerpf(float(a[3]), float(b[3]), t)), deg_to_rad(SUN_AZ), 0.0)
			light.shadow_opacity = lerpf(float(a[4]), float(b[4]), t)
			light.shadow_blur = lerpf(float(a[5]), float(b[5]), t)


const CODE := """
// Night to sunrise. All colours come from light_fortress.gd apply(); nothing moves by itself, so the reflections cost nothing.
shader_type sky;

uniform vec3 zenith = vec3(0.0065, 0.0125, 0.036);
uniform vec3 horizon = vec3(0.015, 0.028, 0.058);
uniform vec3 band = vec3(0.022, 0.044, 0.082);        // over the place where the sun comes up
uniform vec3 east = vec3(0.085, 0.074, 0.078);        // right on the horizon there
uniform vec3 west = vec3(0.0);                        // the pink belt on the other side
uniform vec3 cloud_lit = vec3(0.026, 0.036, 0.062);
uniform vec3 cloud_dark = vec3(0.0075, 0.011, 0.021);
uniform vec3 sun_col = vec3(1.0, 0.3, 0.1);
uniform vec3 to_sun = vec3(0.95, -0.16, 0.25);
uniform vec3 to_moon = vec3(-0.78, 0.54, 0.31);
uniform float stars = 1.0;
uniform float moon = 1.0;
uniform float blaze = 0.0;                            // how bright the sun is
uniform vec2 drift = vec2(0.62, 0.31);
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;

float sq(float x) { return x * x; }
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

float field(vec2 p) {
	vec4 a = texture(cloud_tex, p);
	vec4 b = texture(cloud_tex, p * 3.1 + vec2(0.37, 0.11));
	vec4 c = texture(cloud_tex, p * 8.7 + vec2(0.71, 0.53));
	return (a.r * 0.5 + a.b * 0.5) * 0.74 + b.g * 0.17 + c.g * 0.09;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec2 flat_ = normalize(d.xz + vec2(1e-5));
	float az = dot(flat_, normalize(to_sun.xz));                // 1 = looking to where the sun is
	float to = clamp(az * 0.5 + 0.5, 0.0, 1.0);               // (a hair over 1, and pow() below gives no number: everything black)
	float cs = dot(d, normalize(to_sun));

	vec3 col = mix(horizon, zenith, pow(up, 0.46));
	float wide = pow(to, 1.7);
	col = mix(col, band, clamp(wide * exp(-up * 3.1) * 1.05, 0.0, 1.0));
	col = mix(col, east, clamp(pow(to, 3.6) * exp(-up * 9.5), 0.0, 1.0));
	col += east * 0.20 * pow(to, 16.0) * exp(-up * 4.2);
	// across from it: the shadow of the earth, blue, and above that the pink belt
	float away = pow(1.0 - to, 1.4);
	float belt = exp(-sq((up - 0.155) / 0.085));
	col = mix(col, west, belt * away * 0.80);
	col = mix(col, horizon * vec3(0.62, 0.74, 1.02), away * exp(-sq(up / 0.055)) * 0.55);

	float cover = 0.0;
	if (d.y > 0.004) {
		// two layers: high ripples, and a few long banks low over the sea
		vec2 p = d.xz / max(d.y, 0.045) * 0.105 + drift;
		float n = field(p * vec2(1.0, 1.55));
		vec2 s = normalize(to_sun.xz) * 0.010;
		float n2 = field((p + s) * vec2(1.0, 1.55));
		float dens = smoothstep(0.46, 0.70, n) * smoothstep(0.02, 0.15, d.y);
		float rim = clamp(0.55 + (n - n2) * 7.0 - dens * 0.35, 0.0, 1.0);
		float near_ = pow(to, 1.3) * 0.75 + 0.25;
		vec3 c = mix(cloud_dark, cloud_lit, clamp(rim * near_ * (0.55 + 0.75 * exp(-up * 1.7)), 0.0, 1.0));
		c += cloud_lit * pow(max(cs, 0.0), 14.0) * (1.0 - dens) * 0.6;
		col = mix(col, c, dens * 0.82);
		cover = dens * 0.82;
		float ang = atan(d.z, d.x);
		float low = field(vec2(ang * 0.42 + drift.x, d.y * 2.6 + 0.3 + 0.03 * sin(ang * 3.0)));
		float bank = smoothstep(0.50, 0.64, low) * exp(-sq((up - 0.085) / 0.050));
		vec3 b = mix(cloud_dark * 0.9, cloud_lit, clamp(pow(to, 2.2) * (0.35 + 0.9 * smoothstep(0.12, 0.05, up)) + 0.10, 0.0, 1.0));
		col = mix(col, b, bank * 0.80);
		cover = max(cover, bank * 0.75);
	}

	// the glow round the sun, then the sun: big and a little flat, as it is down there
	col += sun_col * (0.62 * pow(max(cs, 0.0), 90.0) + 0.07 * pow(max(cs, 0.0), 10.0)) * blaze;
	if (!AT_CUBEMAP_PASS) {
		vec3 q = d - normalize(to_sun);
		q.y *= 1.14;
		float r = length(q);
		float disk = (1.0 - smoothstep(0.0215, 0.0232, r)) * smoothstep(-0.012, 0.0, d.y);
		vec3 face = mix(vec3(1.0, 0.34, 0.09), vec3(1.0, 0.80, 0.44), clamp((d.y - 0.01) * 22.0, 0.0, 1.0));
		col = mix(col, face * 9.0, disk * smoothstep(0.35, 0.75, blaze) * (1.0 - cover * 0.6));

		if (stars > 0.01 && d.y > 0.0) {
			vec3 g = d * 150.0;
			vec3 id = floor(g);
			float h = h3(id);
			vec3 off = vec3(h3(id + 3.1), h3(id + 7.7), h3(id + 11.3)) * 0.6 + 0.2;
			float s = step(0.975, h) * (1.0 - smoothstep(0.03, 0.13, length(fract(g) - off)));
			float bright = 0.25 + 2.2 * pow(h3(id + 5.0), 6.0);
			vec3 tint = mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.86, 0.70), h3(id + 9.0));
			col += tint * s * bright * stars * smoothstep(0.0, 0.16, d.y) * (1.0 - cover);
			// the milky way, faint
			vec3 pole = normalize(vec3(0.55, 0.42, -0.72));
			float mw = exp(-sq(dot(d, pole) / 0.17));
			col += vec3(0.020, 0.026, 0.044) * mw * (0.3 + 1.1 * texture(cloud_tex, vec2(atan(d.x, d.z) * 0.6, d.y * 1.3)).r) * stars * (1.0 - cover);
		}
		vec3 m = normalize(to_moon);
		vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), m));
		vec3 my = cross(m, mx);
		vec2 w = vec2(dot(d, mx), dot(d, my)) / 0.0165;
		if (dot(d, m) > 0.9) {
			float whole = 1.0 - smoothstep(0.94, 1.0, length(w));
			float dark = 1.0 - smoothstep(0.90, 1.02, length(w - vec2(0.40, 0.16)));
			float spots = texture(cloud_tex, w * 0.12 + 0.3).r;
			col += vec3(1.0, 0.96, 0.86) * whole * (1.0 - dark) * (1.5 + 0.9 * spots) * moon * (1.0 - cover * 0.8);
			col += vec3(0.020, 0.026, 0.040) * whole * dark * moon;
			col += vec3(0.30, 0.36, 0.48) * (exp(-dot(w, w) * 0.035) * 0.22 + exp(-length(w) * 0.16) * 0.05) * moon;
		}
	}
	if (d.y < 0.0) {                                            // only a hair of this shows between the sea and the sky
		vec3 far_ = mix(horizon, mix(band, east, 0.6), pow(to, 2.4));
		col = mix(far_, far_ * 0.35, smoothstep(0.0, -0.25, d.y));
	}
	COLOR = clamp(col, vec3(0.0), vec3(40.0));
}
"""
