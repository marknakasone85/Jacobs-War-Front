extends RefCounted
## How Gorilla Country's ground looks (level 5): a carpet of fallen leaves with moss and roots, paths where the leaves are
## pressed flat, red mud with ruts and puddles, trodden earth and old paving in the fortress, wet banks. One shader; the mask
## of place_gorilla_ground.gd says what is where. And the top of the forest, for what you see beyond the map.

const Look := preload("res://scripts/battle/look.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")

static var _leaves: ImageTexture
static var _far: ShaderMaterial


## 2.4 m of forest floor from above, painted leaf by leaf (it repeats without a seam). Kept on disk after the first time.
static func leaves() -> ImageTexture:
	if _leaves == null:
		_leaves = Look.cached_texture("gorilla_leaves", _paint)
	return _leaves


static func _paint() -> Image:
	var sz := 512
	var cv := Trees.Canvas.new(sz, sz, Color(0.12, 0.09, 0.06))
	for k in sz * sz:
		cv.d[k * 4] = 30
		cv.d[k * 4 + 1] = 23
		cv.d[k * 4 + 2] = 15
		cv.d[k * 4 + 3] = 255
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var cols := [Color(0.42, 0.27, 0.13), Color(0.53, 0.36, 0.17), Color(0.30, 0.20, 0.11), Color(0.61, 0.46, 0.22), Color(0.36, 0.33, 0.15), Color(0.46, 0.24, 0.12), Color(0.25, 0.18, 0.11), Color(0.33, 0.38, 0.14)]
	for k in 1250:
		var late := float(k) / 1250.0
		var c: Color = cols[r.randi() % cols.size()] * (0.45 + 0.65 * late) * r.randf_range(0.8, 1.15)      # the lower ones lie in the shade
		var x := r.randf() * sz
		var y := r.randf() * sz
		var a := r.randf() * TAU
		var ln := r.randf_range(20.0, 50.0)
		var wd := ln * r.randf_range(0.15, 0.26)
		var sh := [0, 0, 1, 4][r.randi() % 4] as int
		for ox in [-sz, 0, sz]:
			for oy in [-sz, 0, sz]:
				if x + ox > -52 and x + ox < sz + 52 and y + oy > -52 and y + oy < sz + 52:
					cv.leaf(x + ox, y + oy, a, ln, wd, c, sh, 0.10)
	for k in 26:                                                    # twigs
		var x := r.randf() * sz
		var y := r.randf() * sz
		var a := r.randf() * TAU
		var ln := r.randf_range(40.0, 120.0)
		for ox in [-sz, 0, sz]:
			for oy in [-sz, 0, sz]:
				cv.line(x + ox, y + oy, x + ox + cos(a) * ln, y + oy + sin(a) * ln, 4.0, 1.6, Color(0.26, 0.20, 0.14))
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, cv.d)
	img.generate_mipmaps()
	return img


static func floor_material(g) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = FLOOR
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	m.set_shader_parameter("leaf_tex", leaves())
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(g.mask))
	m.set_shader_parameter("mask_rect", Vector4(g.wx(g.OX), g.wz(g.OY), float(g._mw), float(g._mh)))
	m.set_shader_parameter("fort", Vector3(g.wx(g.mid.x), g.wz(g.mid.y), g.r3))
	return m


static func far_material() -> ShaderMaterial:
	if _far == null:
		var sh := Shader.new()
		sh.code = CANOPY
		_far = ShaderMaterial.new()
		_far.shader = sh
		_far.set_shader_parameter("noise_tex", Look.noise_texture())
		_far.set_shader_parameter("normal_tex", Look.normal_texture())
	return _far


const FLOOR := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // fbm, fine, cells, cell edges
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // slopes: fine, rock
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect;
uniform vec3 fort;

varying vec3 op;
varying vec3 on;

const mat2 ROT1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 ROT2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28));

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 n = normalize(on);
	vec2 uv = op.xz;
	float fw = max(length(vec2(dFdx(uv.x), dFdy(uv.x))), length(vec2(dFdx(uv.y), dFdy(uv.y))));
	vec4 n1 = texture(noise_tex, uv / 3.7);
	vec4 n2 = texture(noise_tex, uv / 0.83 + 0.3);
	vec4 n3 = texture(noise_tex, uv / 13.0 + 0.6);
	vec4 n4 = texture(noise_tex, ROT1 * uv / 41.0 + 0.2);
	vec4 m = texture(mask_tex, vec2((uv.x - mask_rect.x) / mask_rect.z, (mask_rect.y - uv.y) / mask_rect.w));

	// fallen leaves, two layers turned against each other so nobody sees them repeat
	vec3 la = texture(leaf_tex, uv / 2.4).rgb;
	vec3 lb = texture(leaf_tex, ROT2 * uv / 3.1 + 0.37).rgb;
	vec3 leaf = mix(la, lb, smoothstep(0.42, 0.58, n1.r * 0.5 + n3.g * 0.5));
	leaf *= mix(vec3(0.80, 0.74, 0.66), vec3(1.18, 1.10, 0.92), n3.r) * (0.80 + 0.40 * n4.r);
	float lum = dot(leaf, vec3(0.33));
	vec2 slope = (n2.rg - 0.5) * 0.35 + (texture(normal_tex, uv / 1.7).rg - 0.5) * 0.45;
	float rough = 0.92;
	float spec = 0.30;
	float ao = mix(0.72, 1.0, smoothstep(0.02, 0.14, lum));

	// moss and seedlings between them
	vec3 moss = mix(vec3(0.030, 0.058, 0.012), vec3(0.085, 0.130, 0.026), n2.g * 0.7 + n1.g * 0.3) * (0.75 + 0.5 * n1.r);
	float mk = smoothstep(0.50, 0.66, n3.g * 0.45 + n1.r * 0.30 + n4.g * 0.25 + (1.0 - n.y) * 0.8);
	vec3 col = mix(leaf, moss, mk * 0.82);

	// open ground: low grass
	vec3 lush = mix(vec3(0.058, 0.098, 0.022), vec3(0.160, 0.180, 0.052), n3.r * 0.6 + n1.r * 0.4);
	float blades = texture(noise_tex, vec2(uv.x * 0.62 + uv.y * 0.22, uv.y * 2.1 - uv.x * 0.4)).g;
	lush *= 0.55 + 0.45 * n2.g + 0.45 * blades;
	float ragged = (n1.r - 0.5) * 0.7 + (n2.g - 0.5) * 0.35;
	float open = smoothstep(0.35, 0.65, m.a + ragged * (1.0 - abs(m.a * 2.0 - 1.0) * 0.4));
	col = mix(col, mix(lush, leaf * 0.9, smoothstep(0.52, 0.70, n1.g * 0.6 + n2.r * 0.4) * 0.6), open * 0.92);

	// a path of flattened leaves: paler, smooth, a little shiny
	float path = smoothstep(0.30, 0.62, m.g + ragged * 0.45);
	vec3 flat_ = mix(leaf * vec3(1.35, 1.28, 1.05) + vec3(0.018, 0.016, 0.006), vec3(0.135, 0.098, 0.060) * (0.7 + 0.6 * n2.g), 0.42);
	col = mix(col, flat_, path * 0.85);
	slope *= mix(1.0, 0.45, path);

	// bare earth: red-brown mud, ruts and footprints, puddles in the low spots
	float bare = smoothstep(0.34, 0.60, m.r + ragged * 0.75 * (1.0 - abs(m.r * 2.0 - 1.0) * 0.5));
	vec3 mud = mix(vec3(0.150, 0.080, 0.042), vec3(0.290, 0.175, 0.098), n1.r * 0.5 + n3.r * 0.5) * (0.72 + 0.44 * n2.g);
	float up = smoothstep(3.2, 5.5, op.y);                                                      // drier and paler on the hill
	mud = mix(mud, mix(vec3(0.220, 0.150, 0.092), vec3(0.360, 0.268, 0.170), n1.r * 0.45 + n3.g * 0.55) * (0.74 + 0.40 * n2.g), up);
	float peb = smoothstep(0.80, 0.90, 1.0 - texture(noise_tex, uv / 1.15).b) * smoothstep(0.42, 0.62, n3.g) * (1.0 - smoothstep(0.012, 0.05, fw));
	mud = mix(mud, vec3(0.30, 0.27, 0.22) * (0.6 + 0.8 * n2.r), peb * 0.75);
	mud = mix(mud, leaf, smoothstep(0.56, 0.70, n1.g * 0.5 + n2.r * 0.5) * 0.45 * (1.0 - up * 0.6));
	col = mix(col, mud, bare);
	slope = mix(slope, (texture(normal_tex, uv / 2.6).rg - 0.5) * 0.65, bare);
	float pud = bare * smoothstep(0.60, 0.67, n3.r * 0.55 + n4.g * 0.45 - 0.02 * n2.g) * smoothstep(0.985, 0.996, n.y);
	col = mix(col, col * 0.42, pud);
	rough = mix(rough, 0.10, pud);
	spec = mix(spec, 0.55, pud);
	slope *= 1.0 - pud * 0.92;
	ao = mix(ao, 1.0, bare);

	// the old fort's paving, sunk in places, grass in its joints
	float pave = smoothstep(0.40, 0.60, m.b + (n1.r - 0.5) * 0.15) * smoothstep(0.30, 0.40, n3.g * 0.4 + n4.r * 0.35 + n1.g * 0.25 + 0.04);
	if (pave > 0.0) {
		vec2 q0 = uv - fort.xy;
		float rr = length(q0);
		vec2 q = vec2(rr / 0.62, atan(q0.y, q0.x));
		float row = floor(q.x);
		float cnt = max(floor(6.2832 * (row + 0.5) * 0.62 / 0.86), 6.0);                        // stones laid in circles round the middle
		float across = q.y / 6.2832 * cnt + h2(vec2(row, 3.0));
		vec2 f = vec2(fract(q.x), fract(across));
		vec2 id = vec2(row, mod(floor(across), cnt));
		float aa = 1.0 - smoothstep(0.06, 0.28, fw);
		float d = min(min(f.x, 1.0 - f.x) * 0.62, min(f.y, 1.0 - f.y) * 0.86) + (n2.g - 0.5) * 0.035;
		float joint = (1.0 - smoothstep(0.022, 0.065, d)) * aa;
		vec3 st = mix(vec3(0.235, 0.205, 0.150), vec3(0.390, 0.350, 0.265), h2(id)) * (0.72 + 0.42 * n2.g) * (0.82 + 0.34 * n1.r);
		st = mix(vec3(0.30, 0.268, 0.20) * (0.8 + 0.3 * n1.r), st, aa);
		vec3 jc = mix(vec3(0.090, 0.066, 0.040), moss * 1.3, smoothstep(0.42, 0.58, n3.r));
		st = mix(st, jc, joint * 0.9);
		st = mix(st, mud * 0.9, smoothstep(0.52, 0.72, n1.g * 0.45 + n3.g * 0.55) * 0.55);
		col = mix(col, st, pave);
		slope = mix(slope, (texture(normal_tex, uv / 1.6).ba - 0.5) * 0.5 + (vec2(h2(id + 2.0), h2(id + 5.0)) - 0.5) * 0.12 * aa, pave);
		rough = mix(rough, 0.80, pave);
		ao = mix(ao, mix(1.0, 0.65, joint), pave);
	}

	// steep banks: roots and raw earth; everything wet near the water
	float steep = 1.0 - smoothstep(0.82, 0.93, n.y + (n1.r - 0.5) * 0.10);
	vec3 earth = mix(vec3(0.120, 0.074, 0.042), vec3(0.210, 0.138, 0.082), n1.r) * (0.65 + 0.6 * n2.g);
	col = mix(col, mix(earth, moss, smoothstep(0.45, 0.62, n1.g) * 0.55), steep * 0.85);
	float wet = 1.0 - smoothstep(0.10, 0.75, op.y + (n1.r - 0.5) * 0.5);
	vec3 silt = mix(vec3(0.150, 0.108, 0.066), vec3(0.235, 0.180, 0.118), n1.r) * (0.8 + 0.3 * n2.g);
	col = mix(col, silt, wet * 0.85);
	col *= mix(1.0, 0.58, wet);
	rough = mix(rough, 0.34, wet);
	slope *= mix(1.0, 0.5, wet);

	vec3 bump = normalize(n - vec3(slope.x, 0.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.15;
}
"""

const CANOPY := """
// The forest from outside and from above: crowns beside crowns.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec4 c = texture(noise_tex, op.xz / 92.0);
	vec4 d = texture(noise_tex, op.xz / 23.0 + 0.3);
	vec4 e = texture(noise_tex, op.xz / 310.0 + 0.1);
	float crown = smoothstep(0.0, 0.22, c.a);
	vec3 col = mix(vec3(0.020, 0.040, 0.012), vec3(0.070, 0.110, 0.028), c.b * 0.6 + d.g * 0.4);
	col = mix(col, vec3(0.135, 0.150, 0.045), smoothstep(0.55, 0.8, e.g * 0.5 + c.b * 0.5) * 0.6);
	col *= mix(0.35, 1.1, crown) * (0.75 + 0.5 * d.r);
	vec2 s = (texture(normal_tex, op.xz / 92.0).ba - 0.5) * 1.8 + (texture(normal_tex, op.xz / 19.0).rg - 0.5) * 0.9;
	vec3 n = normalize(normalize(on) - vec3(s.x, 0.0, s.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = col * 0.3;
}
"""
