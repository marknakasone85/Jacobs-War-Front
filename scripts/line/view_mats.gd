extends RefCounted
## Materials for the first-person hands and guns (viewmodel.gd). Every shader here ends its vertex step the same way:
##  - its own field of view (FOV), so the gun looks the same size whatever the player's camera does,
##  - its own depth range right in front of the camera (nearer than 10 cm in the depth buffer), so the gun never
##    pokes into a wall and the camera's near plane can't cut it. Light and shadow still use the real position.
## This is what BaseMaterial3D's fov_override and z_clip_scale do, except that scaling would pull the parts close
## to the eye through the near plane; writing the depth keeps them.
##  - shadows are looked up a hand's breadth from the eye (LIGHT_VERTEX), inside the space the player's body keeps free,
##    so a barrel that reaches into a wall doesn't go dark.
## Fine detail (grit, scratches, cloth) comes from small tiling textures made once in code: they have mipmaps, so
## they don't shimmer the way noise worked out per pixel does.

const FOV := 54.0

static var _tex := {}
static var _mats := {}

const PROJECT := """
	{
		float flip_y = sign(PROJECTION_MATRIX[1][1]);
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float f = flip_y / tan(radians(vm_fov) * 0.5);
		mat4 pm = PROJECTION_MATRIX;
		pm[0][0] = f / aspect;
		pm[1][1] = f;
		vec4 cp = pm * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
		cp.z = cp.w * 0.5 + 0.004;
		POSITION = cp;
	}
"""

const COMMON := """
uniform float vm_fov = 54.0;
uniform sampler2D grit_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D scuff_tex : hint_default_black, repeat_enable, filter_linear_mipmap_anisotropic;

vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}
// bump mapping from heights at the pixel and one pixel right and down (no tangents needed)
vec3 bump(vec3 nrm, vec3 px, vec3 py, float h, float hx, float hy, float amount) {
	vec3 r1 = cross(py, nrm);
	vec3 r2 = cross(nrm, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * ((hx - h) * r1 + (hy - h) * r2);
	return normalize(abs(det) * nrm - amount * g + nrm * 1e-12);
}
"""

const GUN := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%COMMON%
varying vec3 opos;
varying vec3 onrm;
varying vec4 mat;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	mat = CUSTOM0;
%PROJECT%
}

vec2 plane(vec3 p, int ax) {
	return ax == 0 ? p.zy : (ax == 1 ? p.xz : p.xy);
}

void fragment() {
	vec3 an = abs(onrm);
	int ax = an.x > an.y && an.x > an.z ? 0 : (an.y > an.z ? 1 : 2);
	vec2 uv = plane(opos, ax);
	vec2 dx = plane(dFdx(opos), ax);
	vec2 dy = plane(dFdy(opos), ax);
	vec3 base = lin(COLOR.rgb);
	float rough = mat.r;
	float metal = mat.g;
	// grit: a fine cast or moulded surface
	float gs = 25.0;
	float h = textureGrad(grit_tex, uv * gs, dx * gs, dy * gs).r;
	float hx = textureGrad(grit_tex, (uv + dx) * gs, dx * gs, dy * gs).r;
	float hy = textureGrad(grit_tex, (uv + dy) * gs, dx * gs, dy * gs).r;
	NORMAL = bump(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), h, hx, hy, 0.000075 * mat.a);
	base *= mix(1.0, 0.82 + 0.36 * h, mat.a);
	// handling: smudges, thin scratches, and paint worn off the edges
	float smudge = textureGrad(scuff_tex, uv * 5.3 + 0.37, dx * 5.3, dy * 5.3).r;
	float sc = textureGrad(scuff_tex, uv * 13.0, dx * 13.0, dy * 13.0).g;
	float sb = textureGrad(scuff_tex, uv * 8.5 + 0.61, dx * 8.5, dy * 8.5).r;
	rough = clamp(rough + (smudge - 0.5) * 0.22, 0.05, 1.0);
	base *= 0.9 + 0.2 * smudge;
	float e = mat.b;
	float worn = smoothstep(0.30, 0.95, e * (0.10 + 0.80 * sb + 0.25 * h));
	worn = max(worn, sc * 0.4 * step(0.02, mat.a) * smoothstep(0.45, 0.7, smudge));
	vec3 under = metal > 0.3 ? max(base * 1.5, vec3(0.2, 0.2, 0.205)) : base * 1.7 + 0.012;
	base = mix(base, under, worn);
	rough = mix(rough, metal > 0.3 ? 0.34 : max(rough - 0.12, 0.2), worn);
	metal = mix(metal, metal > 0.3 ? 0.9 : metal, worn);
	float ao = COLOR.a;
	ALBEDO = base * mix(0.35, 1.0, ao);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5 * mix(0.3, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	LIGHT_VERTEX = VERTEX * 0.34;
}
"""

## Gloves and sleeves (skinned). CUSTOM0: roughness, cloth kind (0 knit, 0.33 leather, 0.67 rubber, 1 camouflage
## cloth), near a joint, spare. CUSTOM1: rest position. UV: along the limb in metres, -1 palm .. 1 back (gloves) or
## once round (sleeves). UV2: the rest normal's x and y.
const CLOTH := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%COMMON%
uniform sampler2D weave_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 col_a : source_color = vec3(0.27, 0.32, 0.19);
uniform vec3 col_b : source_color = vec3(0.31, 0.25, 0.17);
uniform vec3 col_c : source_color = vec3(0.075, 0.075, 0.065);
uniform vec3 col_d : source_color = vec3(0.3, 0.33, 0.21);
uniform vec3 cover = vec3(0.5, 0.6, 2.0);
uniform float cloth_dim = 0.86;          // cloth right in front of the eye looks brighter than on a soldier far off
uniform vec3 palm_col : source_color = vec3(0.25, 0.22, 0.18);
uniform vec3 stitch_col : source_color = vec3(0.5, 0.48, 0.42);
varying vec3 opos;
varying vec3 onrm;
varying vec4 mat;

void vertex() {
	opos = CUSTOM1.xyz;
	onrm = vec3(UV2, sqrt(max(0.0, 1.0 - dot(UV2, UV2))));
	mat = CUSTOM0;
%PROJECT%
}

vec2 plane(vec3 p, int ax) {
	return ax == 0 ? p.zy : (ax == 1 ? p.xz : p.xy);
}

float blot(float n, float t) {
	float w = max(fwidth(n) * 0.75, 0.012);
	return smoothstep(t - w, t + w, n);
}

void fragment() {
	vec3 an = abs(onrm);
	int ax = an.x > an.y && an.x > an.z ? 0 : (an.y > an.z ? 1 : 2);
	bool camo = mat.g > 0.85;
	bool rubber = mat.g > 0.5 && !camo;
	bool leather = mat.g > 0.17 && mat.g < 0.5;
	// gloves: leather on the palm side, up to a sewn seam along every finger
	bool glove = mat.g < 0.1;
	float seam = UV.y + 0.10;
	if (glove && seam < 0.0) {
		leather = true;
	}
	vec2 uv = plane(opos, ax);
	vec2 dx = plane(dFdx(opos), ax);
	vec2 dy = plane(dFdy(opos), ax);
	if (camo) {
		uv = vec2(UV.y * 0.32, UV.x);
		vec2 q = uv;
		dx = dFdx(q);
		dy = dFdy(q);
	}
	vec3 base = lin(COLOR.rgb);
	float rough = mat.r;
	if (glove) {
		if (leather) {
			base = palm_col;
			rough = 0.72;
		}
		float fine = 1.0 - smoothstep(0.02, 0.06, fwidth(seam));
		base *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.05, abs(seam))) * fine;
		float dash = smoothstep(0.25, 0.35, abs(fract(UV.x * 330.0) - 0.5) * 2.0);
		float st1 = (1.0 - smoothstep(0.025, 0.045, abs(seam + 0.13))) * dash * fine;
		base = mix(base, stitch_col, st1 * 0.6);
	}
	float h;
	float hx;
	float hy;
	float amt;
	if (rubber || leather) {
		float s = leather ? 11.0 : 19.0;
		h = textureGrad(grit_tex, uv * s, dx * s, dy * s).r;
		hx = textureGrad(grit_tex, (uv + dx) * s, dx * s, dy * s).r;
		hy = textureGrad(grit_tex, (uv + dy) * s, dx * s, dy * s).r;
		amt = leather ? 0.00015 : 0.00008;
		base *= leather ? 0.93 + 0.14 * h : 0.85 + 0.3 * h;
	} else {
		float s = camo ? 170.0 : 135.0;
		h = textureGrad(weave_tex, uv * s, dx * s, dy * s).r;
		hx = textureGrad(weave_tex, (uv + dx) * s, dx * s, dy * s).r;
		hy = textureGrad(weave_tex, (uv + dy) * s, dx * s, dy * s).r;
		amt = camo ? 0.00011 : 0.00015;
		base *= 0.8 + 0.36 * h;
	}
	// creases: soft folds everywhere on cloth, deeper across the joints
	float cs = camo ? 6.0 : 15.0;
	vec2 st = camo ? vec2(0.7, 1.5) : vec2(1.0);
	float cr = 1.0 + 2.2 * mat.b;
	float c0 = textureGrad(scuff_tex, uv * st * cs, dx * st * cs, dy * st * cs).b;
	float c1 = textureGrad(scuff_tex, (uv + dx) * st * cs, dx * st * cs, dy * st * cs).b;
	float c2 = textureGrad(scuff_tex, (uv + dy) * st * cs, dx * st * cs, dy * st * cs).b;
	float camt = rubber ? 0.0 : (camo ? 0.0017 : 0.0003 * cr);
	vec3 nrm = normalize(NORMAL);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	nrm = bump(nrm, px, py, c0, c1, c2, camt);
	nrm = bump(nrm, px, py, h, hx, hy, amt);
	NORMAL = nrm;
	base *= mix(1.0, 0.8 + 0.4 * c0, rubber ? 0.0 : (camo ? 0.8 : 0.3));
	if (camo && COLOR.r > 0.35 && COLOR.g > 0.35 && COLOR.b > 0.35) {
		vec2 cuv = vec2(UV.y, UV.x * 3.1);
		float n1 = texture(scuff_tex, cuv * 0.82 + vec2(0.13, 0.07)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.3, 0.4)).r * 0.25;
		float n2 = texture(scuff_tex, cuv * vec2(1.0, 0.9) + vec2(0.57, 0.71)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.8, 0.1)).r * 0.25;
		float n3 = texture(scuff_tex, cuv * vec2(1.0, 0.8) + vec2(0.31, 0.29)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.1, 0.9)).r * 0.25;
		vec3 k = col_a;
		k = mix(k, col_b, blot(n1, cover.x));
		k = mix(k, col_d, blot(n3, cover.z));
		k = mix(k, col_c, blot(n2, cover.y));
		base *= mix(vec3(dot(k, vec3(0.3, 0.6, 0.1))), k, 0.85) * cloth_dim;
	}
	// dirt rubbed into the cloth
	float smudge = textureGrad(scuff_tex, uv * 3.7 + 0.2, dx * 3.7, dy * 3.7).r;
	base *= 0.84 + 0.3 * smudge;
	float ao = COLOR.a;
	ALBEDO = base * mix(0.3, 1.0, ao);
	ROUGHNESS = clamp(rough + (smudge - 0.5) * (rubber ? 0.25 : 0.1), 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = (rubber ? 0.5 : (leather ? 0.4 : 0.22)) * mix(0.3, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	LIGHT_VERTEX = VERTEX * 0.34;
	if (!rubber && !leather) {
		RIM = 0.16;
		RIM_TINT = 0.7;
	}
}
"""

const GLASS := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform float vm_fov = 54.0;
uniform vec4 tint : source_color = vec4(0.35, 0.5, 0.55, 0.1);
void vertex() {
%PROJECT%
}
void fragment() {
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = tint.rgb * 0.4;
	ALPHA = clamp(tint.a + fr * 0.45, 0.0, 1.0);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	METALLIC = 0.1;
}
"""

## A sight's glowing mark, set at infinity like a real one: it shows where the line from the eye through the glass
## runs parallel to the barrel, so it stays on target when the gun sways, and leaves the glass when it points away.
const RETICLE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform float vm_fov = 54.0;
uniform vec3 glow : source_color = vec3(1.0, 0.12, 0.05);
uniform float power = 2.6;
uniform int style = 0;
varying vec3 lpos;
varying vec3 eye;
void vertex() {
	lpos = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
%PROJECT%
}
float ring(float r, float at, float w, float px) {
	return 1.0 - smoothstep(w, w + px, abs(r - at));
}
void fragment() {
	vec2 a = (lpos.xy - eye.xy) / max(eye.z - lpos.z, 0.01);
	float r = length(a);
	float px = max(fwidth(a.x), fwidth(a.y)) * 1.1;
	float d = 1.0 - smoothstep(0.0040, 0.0040 + px, r);
	float halo = exp(-r * 420.0) * 0.25;
	float k = d + halo;
	if (style == 1) {
		k += ring(r, 0.026, 0.0011, px) * 0.75;
		vec2 q = abs(a);
		k += (1.0 - smoothstep(0.0009, 0.0009 + px, min(q.x, q.y))) * step(0.026, r) * step(r, 0.034) * 0.75;
	} else if (style == 2) {
		vec2 q = abs(a);
		k += (1.0 - smoothstep(0.0007, 0.0007 + px, q.x)) * step(a.y, -0.008) * step(-0.075, a.y) * 0.7;
		for (int i = 1; i <= 4; i++) {
			float y = -0.017 * float(i);
			k += (1.0 - smoothstep(0.0007, 0.0007 + px, abs(a.y - y))) * step(q.x, 0.020 - 0.0032 * float(i)) * 0.7;
		}
		k += ring(r, 0.034, 0.0008, px) * step(-0.004, a.y) * 0.5;
	}
	// a dark rim round the dot, so it shows against a bright sky too
	float lit = clamp(k, 0.0, 1.0);
	float rim = (1.0 - smoothstep(0.0058, 0.0058 + px, r)) * 0.55;
	ALPHA = max(lit, rim);
	ALBEDO = glow * power * (lit / max(ALPHA, 0.001));
}
"""


# ---------------------------------------------------------------- textures
static func _noise(kind: int, freq: float, seed_: int, oct := 3) -> FastNoiseLite:
	var f := FastNoiseLite.new()
	f.noise_type = kind as FastNoiseLite.NoiseType
	f.frequency = freq
	f.seed = seed_
	f.fractal_octaves = oct
	return f


static func _done(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## grit: fine surface grain. scuff: R soft smudges, G thin scratches, B folds. weave: one tile of cloth.
static func tex(id: String) -> ImageTexture:
	if _tex.has(id):
		return _tex[id]
	match id:
		"grit":
			var a := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.11, 3, 3).get_seamless_image(256, 256, false, false, 0.12)
			a.convert(Image.FORMAT_L8)
			_tex[id] = _done(a)
		"scuff":
			var s := 256
			var r := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.021, 11, 4).get_seamless_image(s, s, false, false, 0.15)
			r.convert(Image.FORMAT_L8)
			var bn := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.026, 23, 3)
			bn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
			var bi := bn.get_seamless_image(s, s, false, false, 0.15)
			bi.convert(Image.FORMAT_L8)
			var rd := r.get_data()
			var bd := bi.get_data()
			var out := PackedByteArray()
			out.resize(s * s * 3)
			for i in s * s:
				out[i * 3] = rd[i]
				out[i * 3 + 2] = bd[i]
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for k in 70:
				var p := Vector2(rng.randf() * s, rng.randf() * s)
				var a := rng.randf_range(-0.5, 0.5) + (PI * 0.5 if rng.randf() < 0.25 else 0.0)
				var d := Vector2(cos(a), sin(a))
				var L := rng.randi_range(8, 70)
				var br := rng.randf_range(0.35, 1.0)
				for q in L:
					var t := 1.0 - absf(2.0 * q / L - 1.0)
					var xx := posmod(int(p.x), s)
					var yy := posmod(int(p.y), s)
					var at := (yy * s + xx) * 3 + 1
					out[at] = maxi(out[at], int(255.0 * br * minf(t * 2.0, 1.0)))
					p += d
			_tex[id] = _done(Image.create_from_data(s, s, false, Image.FORMAT_RGB8, out))
		"weave":
			# plain weave, 8 x 8 threads: over one, under one
			var s := 64
			var out := PackedByteArray()
			out.resize(s * s)
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			var jit := PackedFloat32Array()
			for i in 64:
				jit.append(rng.randf_range(0.78, 1.0))
			for y in s:
				for xx in s:
					var cx := xx / 8
					var cy := y / 8
					var u := (xx % 8 + 0.5) / 8.0
					var w := (y % 8 + 0.5) / 8.0
					var over := (cx + cy) % 2 == 0
					var across := u if over else w
					var alongt := w if over else u
					var hh := sqrt(maxf(sin(PI * across), 0.0)) * (0.45 + 0.55 * sin(PI * alongt))
					out[y * s + xx] = int(255.0 * clampf(hh * jit[cy * 8 + cx], 0.0, 1.0))
			_tex[id] = _done(Image.create_from_data(s, s, false, Image.FORMAT_L8, out))
	return _tex[id]


static func _make(src: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = src.replace("%COMMON%", COMMON).replace("%PROJECT%", PROJECT)
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("vm_fov", FOV)
	return m


static func gun() -> ShaderMaterial:
	if not _mats.has("gun"):
		var m := _make(GUN)
		m.set_shader_parameter("grit_tex", tex("grit"))
		m.set_shader_parameter("scuff_tex", tex("scuff"))
		_mats["gun"] = m
	return _mats["gun"]


## camo: a CAMOS entry of models_mats.gd.
static func cloth(id: String, camo: Dictionary) -> ShaderMaterial:
	var key := "cloth|" + id
	if not _mats.has(key):
		var m := _make(CLOTH)
		m.set_shader_parameter("grit_tex", tex("grit"))
		m.set_shader_parameter("scuff_tex", tex("scuff"))
		m.set_shader_parameter("weave_tex", tex("weave"))
		m.set_shader_parameter("col_a", camo["a"])
		m.set_shader_parameter("col_b", camo["b"])
		m.set_shader_parameter("col_c", camo["c"])
		m.set_shader_parameter("col_d", camo["d"])
		m.set_shader_parameter("cover", camo["cover"])
		_mats[key] = m
	return _mats[key]


static func glass() -> ShaderMaterial:
	if not _mats.has("glass"):
		_mats["glass"] = _make(GLASS)
	return _mats["glass"]


static func reticle(style: int, glow := Color(1.0, 0.12, 0.05)) -> ShaderMaterial:
	var key := "ret|%d|%s" % [style, glow]
	if not _mats.has(key):
		var m := _make(RETICLE)
		m.set_shader_parameter("style", style)
		m.set_shader_parameter("glow", glow)
		m.render_priority = 2
		_mats[key] = m
	return _mats[key]
