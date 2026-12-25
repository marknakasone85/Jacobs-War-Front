extends RefCounted
## One shader for everything on a soldier (soldier_model.gd): cloth, webbing, skin, leather, painted steel, hair, eyes.
## What a point is made of is in the mesh (soldier_mesh.gd); the material only knows the pattern of the cloth and the
## team's colour, so our whole side is one material and Scorn's another. Folds, threads and stains come from three small
## pictures made once in code; they have mipmaps, so nothing shimmers far away.

const K := preload("res://scripts/battle/models_mats.gd")
const V := preload("res://scripts/line/view_mats.gd")

static var _tex := {}
static var _mats := {}
static var _shader: Shader

const SRC := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fold_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D camo_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit_tex : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 col_a : source_color = vec3(0.70, 0.60, 0.44);
uniform vec3 col_b : source_color = vec3(0.56, 0.45, 0.31);
uniform vec3 col_c : source_color = vec3(0.78, 0.70, 0.55);
uniform vec3 col_d : source_color = vec3(0.70, 0.60, 0.44);
uniform vec3 cover = vec3(0.55, 0.62, 2.0);
uniform vec3 team_col : source_color = vec3(0.10, 0.30, 0.80);
uniform vec3 dust_col : source_color = vec3(0.62, 0.52, 0.37);
uniform float dusty = 1.0;
uniform float dim = 0.80;
instance uniform vec2 gaze = vec2(0.0);       // where the eyes look, in iris widths

varying vec3 opos;
varying vec4 mat;

vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

void vertex() {
	opos = CUSTOM1.xyz;
	mat = CUSTOM0;
}

float blot(float n, float t) {
	float w = max(fwidth(n) * 0.8, 0.012);
	return smoothstep(t - w, t + w, n);
}

void fragment() {
	int kind = int(mat.g * 11.0);
	vec3 base = lin(COLOR.rgb);
	float ao = COLOR.a;
	float rough = mat.r;
	float metal = 0.0;
	float spec = 0.35;
	vec2 uv = UV;
	float px = max(length(dFdx(uv)), length(dFdy(uv)));       // metres of cloth in one pixel
	float near = 1.0 - smoothstep(0.0012, 0.0042, px);
	vec3 N = normalize(NORMAL);
	vec3 T = normalize(TANGENT);
	vec3 B = normalize(BINORMAL);
	vec2 slope = vec2(0.0);
	float stain = texture(camo_tex, opos.xy * 0.9 + opos.z * vec2(0.63, 0.41)).a;
	bool cloth = kind <= 1 || kind == 10;
	if (cloth || kind == 2) {
		// folds: big soft ones where a joint bends, small ones everywhere
		float fs = mat.b;
		vec3 f1 = texture(fold_tex, uv * vec2(2.3, 3.0)).rgb;
		vec3 f2 = texture(fold_tex, uv.yx * vec2(4.6, 3.9) + 0.37).rgb;
		slope += (f1.rg - 0.5) * 2.0 * (0.30 + 0.95 * fs) + (f2.gr - 0.5) * 2.0 * (0.14 + 0.45 * fs);
		float hollow = (0.30 - f1.b) * (0.30 + 0.55 * fs) + (0.30 - f2.b) * (0.12 + 0.30 * fs);
		if (kind == 2) {
			slope *= 0.35;
			hollow *= 0.35;
		}
		if (kind == 0) {
			vec3 cm = texture(camo_tex, uv * 1.55 + COLOR.b * 0.31).rgb;
			vec3 k = col_a;
			k = mix(k, col_b, blot(cm.r, cover.x));
			k = mix(k, col_d, blot(cm.b, cover.z));
			k = mix(k, col_c, blot(cm.g, cover.y));
			base *= mix(vec3(dot(k, vec3(0.3, 0.6, 0.1))), k, 0.9) * dim;
		} else if (kind == 10) {
			base *= team_col * 0.80;
		}
		base *= clamp(1.0 - hollow * 0.62, 0.45, 1.35);
		// threads
		float ts = kind == 2 ? 62.0 : 96.0;
		float th = texture(weave_tex, uv * ts).r;
		float tn = 1.0 - smoothstep(0.10, 0.30, px * ts);
		base *= mix(1.0, 0.80 + 0.36 * th, tn);
		if (kind == 2) {
			// webbing: thick ribs across
			float rb = abs(fract(uv.y / 0.0042) - 0.5) * 2.0;
			base *= mix(1.0, 0.86 + 0.2 * rb, near);
		}
		spec = 0.18;
		rough = clamp(rough + (stain - 0.5) * 0.1, 0.4, 1.0);
	} else if (kind == 3) {
		// skin: pores, small changes of colour
		vec2 g = texture(grit_tex, uv * 14.0).rg;
		float g2 = texture(grit_tex, uv * 3.1).r;
		slope += (vec2(g.r, texture(grit_tex, uv.yx * 15.0 + 0.3).r) - 0.5) * 0.09 * near;
		base *= (0.93 + 0.14 * mix(0.5, g.r, near)) * 0.78;
		base = mix(base, base * vec3(1.06, 0.93, 0.90), smoothstep(0.35, 0.75, g2) * 0.6);
		rough = clamp(rough + (g.r - 0.5) * 0.14 * near, 0.2, 1.0);
		spec = 0.42;
	} else if (kind == 4) {
		float g = texture(grit_tex, uv * 11.0).r;
		vec3 f1 = texture(fold_tex, uv * 5.0).rgb;
		slope += (f1.rg - 0.5) * 2.0 * (0.12 + 0.7 * mat.b);
		base *= (0.84 + 0.32 * g) * clamp(1.0 - (0.5 - f1.b) * 0.5, 0.6, 1.2);
		rough = clamp(rough + (g - 0.5) * 0.25, 0.2, 1.0);
		spec = 0.4;
	} else if (kind == 5 || kind == 6) {
		vec2 g = texture(grit_tex, uv * 23.0).rg;
		float s = texture(grit_tex, uv * 2.1 + 0.3).r;
		metal = kind == 6 ? 0.62 : mat.a * 0.5;
		base *= 0.88 + 0.24 * mix(0.5, g.r, near);
		// here and there the paint is rubbed off
		float worn = smoothstep(0.66, 0.80, g.g * 0.35 + s * 0.65) * 0.4;
		base = mix(base, kind == 6 ? base * 1.7 + 0.03 : base * 1.35 + 0.02, worn);
		rough = clamp(rough + 0.10 + (s - 0.5) * 0.25, 0.12, 1.0);
		spec = 0.45;
	} else if (kind == 7) {
		// hair: strands along the sheet
		float st = texture(grit_tex, vec2(uv.x * 34.0, uv.y * 2.2)).r;
		float s2 = texture(grit_tex, vec2(uv.x * 11.0 + 0.4, uv.y * 1.1)).r;
		base *= 0.55 + 0.75 * st * s2 * 1.6;
		slope.x += (st - 0.5) * 0.9 * near + (s2 - 0.5) * 0.7;
		spec = 0.3;
	} else if (kind == 8) {
		// an eye: uv is the place on the ball, seen from the front, in iris widths
		uv -= gaze;
		float r = length(uv);
		vec3 white = vec3(0.60, 0.56, 0.52) * (1.0 - 0.25 * smoothstep(1.2, 2.4, r));
		float streak = 0.7 + 0.6 * texture(grit_tex, vec2(atan(uv.y, uv.x) * 0.8, r * 0.05)).r;
		vec3 iris = base * mix(0.55, 1.5, smoothstep(0.3, 0.85, r)) * streak;
		iris *= 1.0 - 0.75 * smoothstep(0.80, 1.0, r);
		base = mix(iris, white, smoothstep(0.94, 1.06, r));
		base *= smoothstep(0.34, 0.44, r);
		// the upper lid throws a shadow, and the sky is always in it
		base *= 1.0 - 0.45 * smoothstep(0.2, 1.3, uv.y + gaze.y);
		rough = 0.08;
		spec = 0.6;
		float glint = 1.0 - smoothstep(0.10, 0.17, length(uv - vec2(-0.34, 0.42)));
		EMISSION = vec3(0.55, 0.58, 0.62) * glint * 0.7;
	} else {
		metal = 0.5;
		rough = 0.06;
		spec = 0.9;
	}
	if (kind != 8 && kind != 9) {
		N = normalize(N - T * slope.x - B * slope.y);
		if (!FRONT_FACING) {
			N = -N;
		}
		NORMAL = N;
		// dust: boots and knees first, then what looks up
		float up = max((INV_VIEW_MATRIX * vec4(N, 0.0)).y, 0.0);
		float low = 1.0 - smoothstep(0.02, 0.34, opos.y);
		float d = dusty * (low * 0.45 + up * 0.08) * smoothstep(0.25, 0.70, stain + low * 0.22);
		d *= kind == 3 ? 0.35 : 1.0;
		base = mix(base, dust_col, clamp(d, 0.0, 0.85));
		rough = mix(rough, 0.95, d);
		metal *= 1.0 - d;
		base *= 0.88 + 0.24 * stain;
	}
	ALBEDO = base * mix(0.30, 1.0, ao);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * mix(0.25, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.30;
	if (cloth) {
		RIM = 0.12;
		RIM_TINT = 0.6;
	}
	if (kind == 3) {
		RIM = 0.10;
		RIM_TINT = 0.3;
		BACKLIGHT = base * vec3(0.16, 0.06, 0.04);
	}
}
"""


static func _noise(freq: float, sd: int, oct := 3, ridged := false) -> FastNoiseLite:
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = freq
	f.seed = sd
	f.fractal_octaves = oct
	f.fractal_type = FastNoiseLite.FRACTAL_RIDGED if ridged else FastNoiseLite.FRACTAL_FBM
	return f


static func _grey(f: FastNoiseLite, s: int) -> PackedByteArray:
	var i := f.get_seamless_image(s, s, false, false, 0.12)
	i.convert(Image.FORMAT_L8)
	return i.get_data()


static func tex(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	match id:
		"fold":
			# folds in cloth: single soft creases of different lengths, mostly across, each fading out at its ends, on
			# otherwise smooth cloth
			const S := 128
			var h := PackedFloat32Array()
			h.resize(S * S)
			var rng := RandomNumberGenerator.new()
			rng.seed = 12
			for k in 34:
				var p := Vector2(rng.randf(), rng.randf()) * S
				var a := rng.randfn(0.12, 0.42)
				var turn := rng.randf_range(-0.016, 0.016)
				var steps := int(rng.randf_range(16.0, 58.0))
				var wide := rng.randf_range(2.6, 5.2)
				var tall := rng.randf_range(0.45, 1.0)
				var r := int(ceilf(wide * 2.0))
				for q in steps:
					var fade := sin(PI * (q + 0.5) / steps)
					var w := wide * (0.55 + 0.45 * fade)
					var sx := int(floorf(p.x))
					var sy := int(floorf(p.y))
					for y in range(sy - r, sy + r + 1):
						for z in range(sx - r, sx + r + 1):
							var d := Vector2(z, y).distance_to(p) / w
							if d < 2.0:
								var i := posmod(y, S) * S + posmod(z, S)
								var e := tall * fade * exp(-d * d * 1.3)
								if e > h[i]:
									h[i] = e
					p += Vector2(cos(a), sin(a))
					a += turn
			h = _soft(h, S)
			var o := PackedByteArray()
			o.resize(S * S * 3)
			for y in S:
				for q in S:
					var i := y * S + q
					var dx := h[y * S + (q + 1) % S] - h[y * S + (q - 1 + S) % S]
					var dy := h[((y + 1) % S) * S + q] - h[((y - 1 + S) % S) * S + q]
					o[i * 3] = clampi(int(127.5 + dx * 260.0), 0, 255)
					o[i * 3 + 1] = clampi(int(127.5 + dy * 260.0), 0, 255)
					o[i * 3 + 2] = clampi(int(h[i] * 255.0), 0, 255)
			_tex[id] = _done(Image.create_from_data(S, S, false, Image.FORMAT_RGB8, o))
		"camo":
			const S := 256
			var ch := [_grey(_noise(0.017, 5, 3), S), _grey(_noise(0.021, 15, 3), S), _grey(_noise(0.019, 25, 3), S), _grey(_noise(0.012, 35, 4), S)]
			var o := PackedByteArray()
			o.resize(S * S * 4)
			var c0: PackedByteArray = ch[0]
			var c1: PackedByteArray = ch[1]
			var c2: PackedByteArray = ch[2]
			var c3: PackedByteArray = ch[3]
			for i in S * S:
				o[i * 4] = c0[i]
				o[i * 4 + 1] = c1[i]
				o[i * 4 + 2] = c2[i]
				o[i * 4 + 3] = c3[i]
			_tex[id] = _done(Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, o))
		_:
			return V.tex(id)
	return _tex[id]


static func _soft(h: PackedFloat32Array, s: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(h.size())
	for y in s:
		var u := ((y + 1) % s) * s
		var d := ((y - 1 + s) % s) * s
		for q in s:
			var r := (q + 1) % s
			var l := (q - 1 + s) % s
			o[y * s + q] = (h[y * s + q] * 4.0 + (h[y * s + r] + h[y * s + l] + h[u + q] + h[d + q]) * 2.0 + h[u + r] + h[u + l] + h[d + r] + h[d + l]) / 16.0
	return o


static func _done(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The cloth of a side: camo = an entry of models_mats.gd CAMOS.
static func of(camo: String, team: int) -> ShaderMaterial:
	var key := "%s|%d" % [camo, team]
	if _mats.has(key):
		return _mats[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SRC
	var m := ShaderMaterial.new()
	m.shader = _shader
	for t: String in ["fold", "camo", "weave", "grit"]:
		m.set_shader_parameter(t + "_tex", tex(t))
	var c := K.camo_of(camo)
	for q: String in ["a", "b", "c", "d"]:
		m.set_shader_parameter("col_" + q, c[q])
	m.set_shader_parameter("cover", c["cover"])
	m.set_shader_parameter("team_col", K.team_color(team))
	m.set_shader_parameter("dust_col", c["dirt"])
	m.set_shader_parameter("dusty", 0.5 if camo == "scorn" else 0.75)
	m.set_shader_parameter("dim", 0.60 if camo == "scorn" else 0.80)
	_mats[key] = m
	return m
