extends RefCounted
## How the Big Dig looks: town_kit.gd's one shader with four kinds more.
##   44 rock: the layers a copper mine cuts through: rust, orange, gold, violet, and the turquoise of the ore
##   46 the ground of the terraces: COLOR.r a road, .g how far beside its middle (0.5 = on it, 8 m each way), .b close to a wall
##   47 loose rock: banks along the edges, scree at the foot of the walls
##   48 the far side of the pit: like 44, but COLOR.r says how much of the sun still gets there
##   49 the volcanoes: brown rock in gullies, snow on top
## UV.x is how much sky a spot sees, UV.y how much light the sunlit walls (or a lamp) throw on it.

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")

const DUST_KIND := 46.0
const ROCK := Color(0.5, 0.5, 0.5, 44 / 255.0)
const RUBBLE := Color(0.5, 0.5, 0.5, 47 / 255.0)
const SCREE_COL := Color(0.42, 0.42, 0.42, 47 / 255.0)
const FAR_KIND := 48.0
const PEAK_KIND := 49.0
const RUST := Color(0.42, 0.24, 0.14)

static var _made := {}


static func solid() -> ShaderMaterial:
	if _made.has("solid"):
		return _made["solid"]
	var mark := "\tvec3 bump = normalize("
	var code := Kit.SURFACE_CODE.replace(mark, STONE_CODE + mark).replace("void fragment() {", LAYER_CODE + "void fragment() {")
	if not code.contains("float dig") or not code.contains("vec3 layer"):
		push_warning("The Big Dig: town_kit.gd's shader has changed, the rock has lost its stripes")
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	m.set_shader_parameter("warm", Color(1.0, 0.66, 0.38))
	m.set_shader_parameter("warm_energy", 1.0)
	_made["solid"] = m
	return m


const LAYER_CODE := """
float lod_(float ft, float k) { return max(0.0, log2(max(ft * k * 512.0, 0.001))); }

// The colour of the layer at t (metres up through the layers). ft = how many metres of it one pixel covers.
vec3 layer(float t, float ft, sampler2D no) {
	float a = textureLod(no, vec2(t * 0.0125, 0.31), max(1.0, lod_(ft, 0.0125))).r;
	float b = textureLod(no, vec2(t * 0.0310, 0.77), max(1.0, lod_(ft, 0.0310))).r;
	float e = textureLod(no, vec2(t * 0.0475, 0.09), max(1.0, lod_(ft, 0.0475))).r;
	float d = textureLod(no, vec2(t * 0.1100, 0.53), lod_(ft, 0.1100)).r;
	float c = textureLod(no, vec2(t * 0.52, 0.13), lod_(ft, 0.52)).g;
	vec3 k = mix(vec3(0.345, 0.095, 0.042), vec3(0.580, 0.235, 0.068), smoothstep(0.38, 0.60, a));       // rust to orange
	k = mix(k, vec3(0.710, 0.445, 0.130), smoothstep(0.52, 0.62, b) * 0.92);                              // gold
	k = mix(k, vec3(0.265, 0.095, 0.175), smoothstep(0.46, 0.37, b) * 0.90);                              // violet
	k = mix(k, vec3(0.095, 0.385, 0.345), smoothstep(0.590, 0.640, e) * 0.88);                            // turquoise: copper
	k = mix(k, vec3(0.700, 0.540, 0.390), smoothstep(0.60, 0.68, d) * 0.55);                              // pale seams
	k = mix(k, vec3(0.150, 0.050, 0.050), smoothstep(0.37, 0.30, d) * 0.60);                              // dark seams
	k = mix(vec3(dot(k, vec3(0.30, 0.55, 0.15))), k, 1.16);                                               // (the sun bleaches it: a little more colour)
	return max(k, vec3(0.0)) * (0.62 + 0.33 * c);
}

// How far up through the layers a spot is: they lie a little askew, and wave a little.
float fold(vec3 p, sampler2D no) {
	float w1 = textureLod(no, p.xz / 430.0 + 0.2, 3.0).r;
	float w2 = textureLod(no, vec2(p.x * 0.66 + p.z * 0.75, p.y * 0.12) / 74.0, 3.0).r;
	float w3 = textureLod(no, vec2(p.x + p.z * 0.9, p.y * 0.5) / 11.0 + 0.8, 1.5).r;
	return p.y + p.x * 0.050 - p.z * 0.045 + (w1 - 0.5) * 17.0 + (w2 - 0.5) * 3.4 + (w3 - 0.5) * 0.55;
}

"""

const STONE_CODE := """
	float dig = 0.0;
	if (kind == 44 || kind == 48 || kind == 15) {
		dig = 1.0;
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		float t = fold(op, noise_tex);
		col = layer(t, max(fw, fwidth(t)), noise_tex);
		float near_ = 1.0 - smoothstep(0.015, 0.10, fw);
		vec4 da = texture(noise_tex, vec2(op.z / 3.1, op.y / 1.7));
		vec4 db = texture(noise_tex, vec2(op.x / 3.1, op.y / 1.7));
		vec4 dc = texture(noise_tex, op.xz / 2.3);
		vec4 dd = da * w.x + db * w.z + dc * w.y;
		col *= 0.62 + 0.50 * dd.r + 0.26 * dd.g;
		vec2 crack = vec2(texture(noise_tex, vec2(op.z / 5.2, op.y / 3.4) + 0.4).a, texture(noise_tex, vec2(op.x / 5.2, op.y / 3.4) + 0.4).a);
		col *= 1.0 - 0.60 * (1.0 - smoothstep(0.0, 0.07, crack.x * w.x + crack.y * w.z + w.y)) * near_;
		// the teeth of the machines have left long scratches down the walls
		float drill = texture(noise_tex, vec2((op.x * w.z + op.z * w.x) / 1.15, op.y / 19.0) + 0.3).g;
		col *= mix(1.0, 0.76 + 0.44 * drill, (1.0 - w.y) * near_);
		vec2 s1 = (texture(normal_tex, vec2(op.z / 3.9, op.y / 2.6)).ba - 0.5) * w.x + (texture(normal_tex, vec2(op.x / 3.9, op.y / 2.6)).ba - 0.5) * w.z;
		vec2 s2 = (texture(normal_tex, vec2(op.z / 0.95, op.y / 0.8)).ba - 0.5) * w.x + (texture(normal_tex, vec2(op.x / 0.95, op.y / 0.8)).ba - 0.5) * w.z;
		slope = s1 * 1.5 + s2 * 0.9 * (1.0 - smoothstep(0.004, 0.03, fw)) + (texture(normal_tex, op.xz / 1.9).ba - 0.5) * w.y;
		// dust on whatever is level
		float dust = smoothstep(0.60, 0.88, n.y + (dd.r - 0.5) * 0.3);
		col = mix(col, mix(vec3(0.400, 0.235, 0.140), col, 0.35) * (0.85 + 0.3 * dc.g), dust * 0.8);
		if (kind == 48) {
			float bright = clamp(COLOR.r, 0.0, 1.0);
			vec3 dusk = max(mix(vec3(dot(col, vec3(0.33))), col, 1.55), vec3(0.0)) * vec3(0.66, 0.62, 0.80);
			col = mix(dusk, col, bright);
			slope *= 0.6;
		} else if (kind == 15) {
			col *= base / 0.20;
		}
		rough = 0.93;
		spec = 0.22;
	} else if (kind == 46) {
		dig = 1.0;
		vec2 u = op.xz;
		vec4 a = texture(noise_tex, u / 17.0);
		vec4 b = texture(noise_tex, u / 3.7 + 0.2);
		vec4 c = texture(noise_tex, u / 0.63 + 0.6);
		vec4 w = texture(noise_tex, u / 71.0 + 0.4);
		col = mix(vec3(0.385, 0.235, 0.145), vec3(0.545, 0.375, 0.245), a.g * 0.45 + b.r * 0.55);
		col = mix(col, vec3(0.430, 0.150, 0.075), smoothstep(0.52, 0.70, w.r * 0.7 + a.r * 0.3) * 0.50);          // rust, violet and a little green trodden into it
		col = mix(col, vec3(0.330, 0.165, 0.200), smoothstep(0.46, 0.32, w.r * 0.7 + a.g * 0.3) * 0.45);
		col = mix(col, vec3(0.230, 0.370, 0.310), smoothstep(0.60, 0.72, w.g * 0.55 + a.r * 0.45) * 0.38);
		col *= 0.80 + 0.30 * b.g + 0.22 * (c.g - 0.5) + 0.12 * (c.r - 0.5);
		float road = clamp(COLOR.r, 0.0, 1.0);
		float foot = clamp(COLOR.b, 0.0, 1.0);
		float l = (COLOR.g - 0.5) * 16.0;
		vec3 packed = mix(vec3(0.470, 0.315, 0.205), vec3(0.575, 0.420, 0.295), b.r) * (0.90 + 0.18 * a.r);
		float on_ = smoothstep(0.15, 0.75, road + (b.r - 0.5) * 0.5);
		col = mix(col, packed, on_ * 0.72);
		float rut = 0.0;                                                     // wide tyres, over and over the same line
		for (int k = 0; k < 3; k++) {
			float m = (float(k) - 1.0) * 2.7 + (a.r - 0.5) * 1.3;
			rut += exp(-pow((abs(l - m) - 1.15) / 0.27, 2.0));
		}
		rut = clamp(rut, 0.0, 1.0) * on_ * (0.25 + 0.8 * b.r);
		col *= 1.0 - 0.24 * rut;
		float tread = step(0.5, fract((u.x + u.y) * 2.2 + l * 1.4)) * rut * (1.0 - smoothstep(0.01, 0.05, fw));
		slope = (texture(normal_tex, u / 2.4).rg - 0.5) * 0.50 + (c.rg - 0.5) * 0.12 + vec2(0.10, 0.06) * tread;
		// close by: grit, cracks where it dried, small stones
		float close_ = 1.0 - smoothstep(0.004, 0.030, fw);
		vec4 g1 = texture(noise_tex, u / 0.31 + 0.15);
		vec4 g2 = texture(noise_tex, u / 0.83 + 0.55);
		vec4 g3 = texture(noise_tex, u / 2.1 + 0.35);
		float few = smoothstep(0.40, 0.62, b.g * 0.6 + a.b * 0.4);
		float chip = smoothstep(0.76, 0.84, 1.0 - g2.b) * few;
		float chip2 = smoothstep(0.80, 0.86, 1.0 - g1.b) * smoothstep(0.45, 0.60, g3.r);
		col *= mix(1.0, 0.72 + 0.44 * g1.g + 0.30 * (g3.g - 0.35), close_);
		col *= 1.0 - 0.30 * close_ * (1.0 - smoothstep(0.0, 0.035, g3.a)) * smoothstep(0.50, 0.62, a.r) * (1.0 - on_ * 0.6);
		col = mix(col, mix(vec3(0.30, 0.17, 0.11), vec3(0.66, 0.50, 0.37), step(0.5, fract(g3.r * 9.0))) * (0.7 + 0.6 * g1.r), max(chip, chip2 * 0.8) * close_ * 0.85);
		slope += (texture(normal_tex, u / 0.35).rg - 0.5) * 0.55 * close_ + (texture(normal_tex, u / 0.83 + 0.55).ba - 0.5) * 1.0 * chip * close_;
		// gravel, thick at the foot of the walls
		vec4 pb = texture(noise_tex, u / 1.5 + b.rg * 0.08);
		float peb = smoothstep(0.74, 0.86, 1.0 - pb.b) * smoothstep(0.42, 0.62, a.b * 0.35 + foot * 0.65 + b.g * 0.3) * (1.0 - smoothstep(0.015, 0.06, fw)) * (1.0 - on_ * 0.7);
		col = mix(col, layer(floor(u.x * 1.3) * 7.1 + floor(u.y * 1.3) * 3.3, 0.01, noise_tex) * 0.85, peb * 0.8);
		col *= 1.0 - 0.16 * foot;
		rough = 0.96;
		spec = 0.2;
	} else if (kind == 49) {
		dig = 1.0;
		vec2 u = vec2(op.x + op.z * 0.6, op.z - op.x * 0.5);
		vec4 m1 = texture(noise_tex, u / 640.0);
		vec4 m2 = texture(noise_tex, u / 170.0 + 0.3);
		vec4 m3 = texture(noise_tex, u / 52.0 + 0.6);
		col = mix(vec3(0.200, 0.095, 0.080), vec3(0.400, 0.225, 0.165), m1.r * 0.4 + m2.r * 0.6) * (0.70 + 0.45 * m3.g + 0.25 * (m2.g - 0.5));
		float up_ = op.y + (m2.r - 0.5) * 260.0 + (m3.r - 0.5) * 120.0 + (n.y - 0.75) * 160.0;
		col = mix(col, vec3(0.80, 0.76, 0.78) * (0.85 + 0.2 * m3.g), smoothstep(440.0, 520.0, up_));
		slope = (texture(normal_tex, u / 210.0).ba - 0.5) * 1.5 + (texture(normal_tex, u / 64.0).ba - 0.5) * 0.9;
		rough = 0.95;
		spec = 0.15;
	} else if (kind == 47) {
		dig = 1.0;
		vec2 u = abs(n.y) > 0.75 ? op.xz : (abs(n.x) > abs(n.z) ? vec2(op.z, op.y + op.x * 0.6) : vec2(op.x, op.y + op.z * 0.6));
		vec4 s1 = texture(noise_tex, u / 4.3);
		vec4 s2 = texture(noise_tex, u / 1.5 + 0.3);
		vec4 s3 = texture(noise_tex, u / 7.9 + 0.7);
		vec3 own = layer(op.y * 0.7 + op.x * 0.19 - op.z * 0.15, 2.0 + fw * 3.0, noise_tex);
		vec3 grit = mix(vec3(0.360, 0.200, 0.120), vec3(0.520, 0.345, 0.220), s1.r * 0.6 + s3.r * 0.4);
		float near_ = 1.0 - smoothstep(0.02, 0.12, fw);
		vec4 s4 = texture(noise_tex, u / 0.37 + 0.1);
		float close_ = 1.0 - smoothstep(0.003, 0.02, fw);
		float big = smoothstep(0.70, 0.12, s1.b + (s4.r - 0.5) * 0.25);        // stones, big and small, dark between them
		float small_ = smoothstep(0.72, 0.14, s2.b + (s4.g - 0.5) * 0.35);
		col = mix(grit, own, 0.46) * (base / 0.214);
		col *= mix(0.86, 0.52 + 0.30 * big * smoothstep(0.40, 0.55, s3.g) + 0.36 * small_, near_) + 0.24 * (s2.g - 0.5) + 0.30 * (s4.g - 0.5) * close_;
		slope = (texture(normal_tex, u / 2.1).ba - 0.5) * 0.9 + (texture(normal_tex, u / 0.8 + 0.3).ba - 0.5) * 1.0 * near_ + (texture(normal_tex, u / 0.33).rg - 0.5) * 0.7 * close_;
		rough = 0.97;
		spec = 0.2;
	}
"""


# ================================================================ a conveyor's belt, with ore riding on it
static func belt() -> ShaderMaterial:                               # UV.x = metres along it, UV.y = -1 .. 1 across; "run" is moved by place_bigdig.gd
	if not _made.has("belt"):
		var sh := Shader.new()
		sh.code = BELT
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		_made["belt"] = m
	return _made["belt"]


const BELT := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float run = 0.0;
void fragment() {
	float s = UV.x - run;
	vec4 a = texture(noise_tex, vec2(s / 2.3, UV.y * 0.4));
	vec4 b = texture(noise_tex, vec2(s / 0.7, UV.y * 0.9) + 0.3);
	float ore = smoothstep(0.62, 0.40, abs(UV.y) + (a.r - 0.5) * 0.5);
	vec3 stone = mix(vec3(0.33, 0.16, 0.08), vec3(0.12, 0.36, 0.32), smoothstep(0.55, 0.65, texture(noise_tex, vec2(s / 5.0, 0.2)).r)) * (0.5 + 1.0 * b.b);
	ALBEDO = mix(vec3(0.035), stone, ore);
	ROUGHNESS = 0.95;
}
"""


# ================================================================ dust hanging in the last sun
static func dust() -> ShaderMaterial:
	if not _made.has("dust"):
		var sh := Shader.new()
		sh.code = DUST
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		_made["dust"] = m
	return _made["dust"]


const DUST := """
// Big soft sheets that always face you. COLOR.rgb the dust, COLOR.a how thick; they fade where they touch something, and close by.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 to_sun = vec3(0.0, 0.2, 1.0);
uniform vec3 lit : source_color = vec3(1.0, 0.62, 0.34);
varying float seed_;
void vertex() {
	seed_ = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.071);
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 look = normalize(CAMERA_POSITION_WORLD - c);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	vec3 up = normalize(cross(look, side));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(c + side * VERTEX.x * s.x + up * VERTEX.y * s.y, 1.0));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q * vec2(1.0, 1.25));
	float a1 = texture(noise_tex, UV * vec2(0.55, 0.35) + vec2(TIME * 0.0022 + seed_, seed_ * 3.0)).r;
	float a2 = texture(noise_tex, UV * vec2(1.6, 1.0) + vec2(TIME * 0.0060 + seed_ * 2.0, -TIME * 0.0015)).r;
	float a = smoothstep(1.0, 0.10, r) * smoothstep(0.34, 0.78, a1 * 0.65 + a2 * 0.35);
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec4 me = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, FRAGCOORD.z, 1.0);
	float mine = -me.z / me.w;
	float gap = -v.z / v.w - mine;
	a *= smoothstep(0.0, 9.0, gap) * smoothstep(6.0, 34.0, mine);
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(me.xyz / me.w, 0.0)).xyz);
	float into = pow(max(dot(dir, normalize(to_sun)), 0.0), 5.0);
	ALBEDO = COLOR.rgb * (0.50 + 0.25 * into) + lit * into * 1.1;
	ALPHA = clamp(a * COLOR.a * (0.7 + 0.9 * into), 0.0, 0.85);
}
"""
