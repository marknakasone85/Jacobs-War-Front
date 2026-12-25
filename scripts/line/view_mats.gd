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
## The muzzle flash lights gloves and gun inside these shaders (flash(), set by view_fx.gd): a lamp alone would leave
## everything that faces you black. What view_fx.gd draws (flames, smoke, empty cases) has its shaders here too.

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

uniform vec4 fl_at = vec4(0.0);          // the muzzle flash: where (in front of the eye), how bright
uniform vec3 fl_col = vec3(1.0, 0.62, 0.28);
// light from the muzzle flash. It comes from a ball of fire and off the smoke, so it reaches round corners a little.
vec3 flash(vec3 p, vec3 n, vec3 v, vec3 base, float rough, float metal, float ao) {
	vec3 l = fl_at.xyz - p;
	float d2 = dot(l, l);
	l /= sqrt(d2);
	float wrap = max((dot(n, l) + 0.55) / 1.55, 0.0);
	float shine = pow(max(dot(n, normalize(l + v)), 0.0), mix(90.0, 8.0, rough)) * mix(2.6, 0.25, rough);
	vec3 spec = mix(vec3(0.12), base * 1.6 + 0.12, metal) * shine;
	return fl_col * fl_at.w * ao / (0.035 + d2) * (base * (1.0 - 0.6 * metal) * wrap * wrap + spec);
}
"""

const GUN := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%COMMON%
uniform float dusty = 0.30;
uniform vec4 hot = vec4(0.0, 0.0, 0.0, 0.0);    // glowing barrel: height, how far forward, how long, how hot 0..1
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
	float ao = COLOR.a;
	bool met = metal > 0.3;
	// grit: a fine cast surface on metal, coarser pebbles on polymer
	float gs = met ? 27.0 : 19.0;
	float h = textureGrad(grit_tex, uv * gs, dx * gs, dy * gs).r;
	float hx = textureGrad(grit_tex, (uv + dx) * gs, dx * gs, dy * gs).r;
	float hy = textureGrad(grit_tex, (uv + dy) * gs, dx * gs, dy * gs).r;
	NORMAL = bump(normalize(NORMAL), dFdx(VERTEX), dFdy(VERTEX), h, hx, hy, (met ? 0.000060 : 0.000125) * mat.a);
	base *= mix(1.0, 0.80 + 0.40 * h, mat.a);
	// handling: smudges, a film of oil on metal, polish on polymer
	float smudge = textureLod(scuff_tex, uv * 2.9 + 0.37, 3.0).r;          // broad and soft: fine ones look like camouflage
	float sb = textureGrad(scuff_tex, uv * 8.5 + 0.61, dx * 8.5, dy * 8.5).r;
	float oil = met ? smoothstep(0.35, 0.75, smudge) : 0.0;
	rough = clamp(rough + (smudge - 0.5) * 0.16 - oil * 0.12 + (h - 0.5) * 0.10, 0.05, 1.0);
	base *= 0.93 + 0.14 * smudge;
	// worn edges: polished to a thin bright line, and here and there the finish has chipped off
	float e = mat.b;
	float chip = textureGrad(grit_tex, uv * 24.0 + 0.2, dx * 24.0, dy * 24.0).g;
	float k = e * (0.56 + 2.0 * (sb - 0.5)) - mix(0.05, 1.05, chip);
	float worn = max(smoothstep(-0.12, 0.16, k) * 0.85, e * 0.40 * smoothstep(0.25, 0.7, smudge)) * step(0.001, e);
	// a few hairline scratches where hands and pouches rub
	float sc = textureGrad(scuff_tex, uv * 13.0, dx * 13.0, dy * 13.0).g;
	float hair = sc * 0.55 * step(0.02, mat.a) * smoothstep(0.53, 0.72, sb) * (met ? 1.0 : 0.45);
	vec3 under = met ? (metal > 0.62 ? vec3(0.120, 0.117, 0.112) : vec3(0.150, 0.149, 0.146)) : base * 1.6 + 0.008;
	under = max(under, base * 1.4);
	float show = max(worn * (met ? 0.92 : 0.6), hair);
	base = mix(base, under, show);
	rough = mix(rough, met ? 0.33 + 0.1 * h : max(rough - 0.16, 0.2), show);
	metal = mix(metal, met ? 0.95 : metal, show);
	// dust: settled in the corners and on top
	float up = max((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0);
	float dust = dusty * step(0.02, mat.a) * (smoothstep(0.80, 0.30, ao) * 0.55 + up * up * 0.34) * (0.45 + 0.55 * smoothstep(0.25, 0.75, smudge * 0.5 + h * 0.5)) * (1.0 - show);
	base = mix(base, vec3(0.25, 0.20, 0.145), dust);
	rough = mix(rough, 0.95, dust);
	metal *= 1.0 - dust;
	ALBEDO = base * mix(0.32, 1.0, ao);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5 * mix(0.3, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	LIGHT_VERTEX = VERTEX * 0.34;
	if (fl_at.w > 0.0) {
		EMISSION = flash(VERTEX, NORMAL, VIEW, ALBEDO, rough, metal, ao);
	}
	if (hot.w > 0.0) {
		// red heat creeps back from the muzzle
		float g = hot.w * smoothstep(hot.y - hot.z, hot.y, -opos.z) * smoothstep(0.034, 0.022, abs(opos.y - hot.x)) * step(abs(opos.x), 0.03);
		g *= 0.75 + 0.5 * h;
		EMISSION += vec3(1.0, 0.07 + 0.06 * g, 0.010) * g * g * 0.85;
	}
}
"""

## Gloves and sleeves (skinned). CUSTOM0: roughness, cloth kind (0 knit, 0.33 leather, 0.67 rubber, 1 camouflage
## cloth), near a joint, near a fingertip. CUSTOM1: rest position, and which finger (1-5, 0 none). UV: along the limb in
## metres, -1 palm .. 1 back (gloves) or once round (sleeves). UV2: the rest normal's x and y.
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
uniform vec3 band_col : source_color = vec3(0.12, 0.25, 0.52);
uniform vec2 band_at = vec2(0.1165, 0.1405);
instance uniform vec4 bend = vec4(0.4);  // how far each finger is bent, 0 .. 1
instance uniform float bend_thumb = 0.3;
varying vec3 opos;
varying vec3 onrm;
varying vec4 mat;
varying float bent;

void vertex() {
	opos = CUSTOM1.xyz;
	onrm = vec3(UV2, sqrt(max(0.0, 1.0 - dot(UV2, UV2))));
	mat = CUSTOM0;
	int f = int(CUSTOM1.w + 0.5);
	bent = f == 0 ? 0.0 : (f == 5 ? bend_thumb : bend[f - 1]);
%PROJECT%
}

vec2 plane(vec3 p, int ax) {
	return ax == 0 ? p.zy : (ax == 1 ? p.xz : p.xy);
}

float blot(float n, float t) {
	float w = max(fwidth(n) * 0.75, 0.012);
	return smoothstep(t - w, t + w, n);
}

// a row of stitches along a line: d = how far from the line, l = along it (metres)
float stitch(float d, float l, float px) {
	float dash = smoothstep(0.30, 0.42, abs(fract(l / 0.0031) - 0.5) * 2.0);
	return (1.0 - smoothstep(0.00035, 0.00035 + px, abs(d))) * dash * (1.0 - smoothstep(0.0008, 0.0018, px));
}

// Knuckles have a ribbed stretch panel on the back, which opens as the finger bends; on the palm side the leather
// lies in creases, which deepen.
float ribs(vec2 u, float joint, float n) {
	float r = abs(fract(u.x / 0.0026 + n * 0.12) - 0.5) * 2.0;
	float c = abs(fract(u.x / 0.0037 + n * 0.75) - 0.5) * 2.0;
	float back = smoothstep(0.24, 0.42, u.y) * r * (1.0 - 0.5 * bent);
	float palm = smoothstep(-0.05, -0.35, u.y) * smoothstep(0.0, 0.42, c) * (0.30 + 1.15 * bent);
	return smoothstep(0.15, 0.55, joint) * (back + palm);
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
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 nrm = normalize(NORMAL);
	vec3 base = lin(COLOR.rgb);
	float rough = mat.r;
	float smudge = textureGrad(scuff_tex, uv * 3.7 + 0.2, dx * 3.7, dy * 3.7).r;
	float grime = textureGrad(scuff_tex, uv * 9.1 + 0.6, dx * 9.1, dy * 9.1).r;
	float sew = 0.0;                     // a pulled-in line of stitching
	if (glove) {
		float mm = 0.011;                // UV.y runs 0 .. 1 over about this many metres on a finger
		float pw = fwidth(seam) * mm;
		float fine = 1.0 - smoothstep(0.02, 0.09, fwidth(seam));
		if (leather) {
			base = palm_col * (0.80 + 0.45 * grime);
			rough = 0.66;
			// fingertips and the pads of the palm are rubbed pale and smooth
			float rub = smoothstep(0.15, 0.9, mat.a) * smoothstep(0.25, 0.6, grime);
			base = mix(base, base * 1.75 + 0.014, rub * 0.8);
			rough = mix(rough, 0.46, rub);
		} else {
			float rub = smoothstep(0.35, 1.0, mat.a) * smoothstep(0.35, 0.65, grime);
			base = mix(base, base * 1.35 + 0.012, rub * 0.6);
		}
		sew = (1.0 - smoothstep(0.0, 0.07, abs(seam))) * fine;
		base *= 1.0 - 0.62 * sew;
		float st1 = stitch((seam + 0.14) * mm, UV.x, pw) + stitch((seam - 0.13) * mm, UV.x + 0.0011, pw) * step(0.0, UV.x) * 0.8;
		base = mix(base, stitch_col * 0.8, clamp(st1, 0.0, 1.0) * fine * 0.75);
		// the ribbed panel and the creases
		float rn = grime - 0.5;
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float sharp = 1.0 - smoothstep(0.22, 0.60, fwidth(UV.x) / 0.0026);
		float h0 = ribs(UV, mat.b, rn);
		nrm = bump(nrm, px, py, h0, ribs(UV + ux, mat.b, rn), ribs(UV + uy, mat.b, rn), 0.00042 * sharp);
		float on = smoothstep(0.15, 0.55, mat.b) * step(0.24, UV.y);
		base *= 1.0 - (on * 0.45 * (1.0 - h0) + 0.30 * smoothstep(0.15, 0.55, mat.b) * smoothstep(-0.05, -0.35, UV.y) * bent * (1.0 - clamp(h0, 0.0, 1.0))) * sharp;
		base = mix(base, base * 0.62, on * 0.55);
	}
	float h;
	float hx;
	float hy;
	float amt;
	if (rubber || leather) {
		float s = leather ? 21.0 : 24.0;
		h = textureGrad(grit_tex, uv * s, dx * s, dy * s).r;
		hx = textureGrad(grit_tex, (uv + dx) * s, dx * s, dy * s).r;
		hy = textureGrad(grit_tex, (uv + dy) * s, dx * s, dy * s).r;
		amt = leather ? 0.000085 : 0.000050;
		base *= leather ? 0.90 + 0.20 * h : 0.85 + 0.3 * h;
	} else {
		float s = camo ? 150.0 : 135.0;
		h = textureGrad(weave_tex, uv * s, dx * s, dy * s).r;
		hx = textureGrad(weave_tex, (uv + dx) * s, dx * s, dy * s).r;
		hy = textureGrad(weave_tex, (uv + dy) * s, dx * s, dy * s).r;
		// threads narrower than a few pixels only make ripples on the screen: let them go
		float thread = smoothstep(1.8, 3.4, 1.0 / max(8.0 * s * max(length(dx), length(dy)), 0.0001));
		h = mix(0.43, h, thread);
		amt = (camo ? 0.00008 : 0.00012) * thread;
		base *= 0.80 + 0.36 * h;
	}
	// soft wrinkles between the big folds (looked up blurred: cloth has no sharp edges)
	float cs = camo ? 4.2 : 9.0;
	vec2 st = camo ? vec2(0.8, 1.25) : vec2(1.0);
	vec2 bx = dx * st * cs * 3.0;
	vec2 by = dy * st * cs * 3.0;
	bx += normalize(bx + 1e-9) * 0.022;
	by += normalize(by + 1e-9) * 0.022;
	float c0 = textureGrad(scuff_tex, uv * st * cs, bx, by).b;
	float c1 = textureGrad(scuff_tex, (uv + dx) * st * cs, bx, by).b;
	float c2 = textureGrad(scuff_tex, (uv + dy) * st * cs, bx, by).b;
	nrm = bump(nrm, px, py, c0, c1, c2, rubber ? 0.0 : (camo ? 0.0030 : 0.0009));
	nrm = bump(nrm, px, py, h, hx, hy, amt);
	NORMAL = nrm;
	base *= mix(1.0, 0.80 + 0.40 * c0, rubber ? 0.0 : (camo ? 0.55 : 0.3));
	if (camo) {
		float l = UV.x;
		float pw = fwidth(l);
		float rnd = UV.y * 0.30;
		float pr = fwidth(rnd);
		// ripstop: a grid of thicker threads
		vec2 g = abs(fract(vec2(l, rnd) / 0.0058) - 0.5) * 0.0058;
		float grid = max(1.0 - smoothstep(0.00025, 0.00025 + pw, g.x), 1.0 - smoothstep(0.00025, 0.00025 + pr, g.y)) * (1.0 - smoothstep(0.0009, 0.0020, max(pw, pr)));
		bool band = l > band_at.x && l < band_at.y;
		if (band) {
			// our side's colour: webbing, sewn on along both edges
			base = band_col * (0.62 + 0.75 * h) * (0.82 + 0.3 * grime);
			float ed = min(l - band_at.x, band_at.y - l);
			base *= 0.45 + 0.55 * smoothstep(0.0, 0.0012, ed);
			base = mix(base, vec3(0.42, 0.45, 0.50), stitch(ed - 0.0026, rnd, pw) * 0.75);
			rough = 0.8;
		} else {
			vec2 cuv = vec2(UV.y, UV.x * 3.1);
			float n1 = texture(scuff_tex, cuv * 0.82 + vec2(0.13, 0.07)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.3, 0.4)).r * 0.25;
			float n2 = texture(scuff_tex, cuv * vec2(1.0, 0.9) + vec2(0.57, 0.71)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.8, 0.1)).r * 0.25;
			float n3 = texture(scuff_tex, cuv * vec2(1.0, 0.8) + vec2(0.31, 0.29)).r * 0.75 + texture(scuff_tex, cuv * 2.0 + vec2(0.1, 0.9)).r * 0.25;
			vec3 k = col_a;
			k = mix(k, col_b, blot(n1, cover.x));
			k = mix(k, col_d, blot(n3, cover.z));
			k = mix(k, col_c, blot(n2, cover.y));
			base *= mix(vec3(dot(k, vec3(0.3, 0.6, 0.1))), k, 0.85) * cloth_dim;
			base *= 1.0 + 0.16 * grid;
			// the band throws a little shadow on the cloth
			float near = min(abs(l - band_at.x), abs(l - band_at.y));
			base *= 0.55 + 0.45 * smoothstep(0.0, 0.0016, near);
			// a sewn seam down the arm, and the cuff's hem
			float sd = (UV.y - 0.665) * 0.30;
			sew = (1.0 - smoothstep(0.0004, 0.0004 + pr, abs(sd))) * step(0.058, l);
			float s2 = stitch(sd - 0.0024, l, pr) + stitch(sd + 0.0024, l + 0.001, pr);
			sew = max(sew, 1.0 - smoothstep(0.0004, 0.0004 + pw, abs(l - 0.0598)));
			s2 = s2 * step(0.060, l) + stitch(l - 0.0362, rnd, pw) + stitch(l - 0.0556, rnd, pw) + stitch(l - 0.0532, rnd + 0.001, pw);
			base *= 1.0 - 0.55 * sew;
			base = mix(base, base * 0.35 + col_d * 0.35, clamp(s2, 0.0, 1.0) * 0.8);
		}
	}
	// dirt rubbed into the cloth
	base *= 0.84 + 0.3 * smudge;
	float ao = COLOR.a;
	ALBEDO = base * mix(0.3, 1.0, ao);
	ROUGHNESS = clamp(rough + (smudge - 0.5) * (rubber ? 0.25 : 0.1), 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = (rubber ? 0.5 : (leather ? 0.42 : 0.20)) * mix(0.3, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	LIGHT_VERTEX = VERTEX * 0.34;
	if (!rubber && !leather) {
		RIM = 0.16;
		RIM_TINT = 0.7;
	}
	if (fl_at.w > 0.0) {
		EMISSION = flash(VERTEX, NORMAL, VIEW, ALBEDO, 0.85, 0.0, ao);
	}
}
"""

const GLASS := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform float vm_fov = 54.0;
uniform vec4 tint : source_color = vec4(0.35, 0.5, 0.55, 0.07);
varying vec2 g;
void vertex() {
	g = UV * 2.0 - 1.0;
%PROJECT%
}
void fragment() {
	// a coated lens: clear straight through, violet and amber where it catches the sky at an angle
	float c = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fr = pow(1.0 - c, 3.0);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL * sign(dot(NORMAL, VIEW))), 0.0)).xyz;
	float band = 0.5 + 0.5 * sin(9.0 * c + 2.4 * g.x - 1.7 * g.y + r.y * 3.0);
	vec3 coat = mix(vec3(0.42, 0.20, 0.62), vec3(0.72, 0.42, 0.16), band);
	// a soft streak of light across the top corner, and grime along the rim
	float s = g.x * 0.55 + g.y;
	float streak = smoothstep(0.50, 0.80, s) * smoothstep(1.35, 0.95, s) * 0.10;
	float rim = smoothstep(0.72, 1.0, max(abs(g.x), abs(g.y)));
	ALBEDO = tint.rgb * 0.3;
	EMISSION = coat * (0.035 + 0.55 * fr) + vec3(0.75, 0.82, 1.0) * streak * (0.35 + 0.65 * (1.0 - c)) * 0.8;
	ALPHA = clamp(tint.a + fr * 0.40 + rim * 0.12 + streak * 0.35, 0.0, 0.85);
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
	METALLIC = 0.0;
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


## The flames of one shot (view_fx.gd builds the cards). NORMAL: which way a jet blows; CUSTOM0: length (or, for a ball,
## its size), width, number, kind (0 jet, 1 ball). Jets turn round their own axis to face you. Every shot gets its own seed.
const FLASH := """
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float vm_fov = 54.0;
uniform sampler2D flame_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float seed = 0.0;
uniform float age = 0.0;                 // 0 .. 1 over the flash's short life
uniform float power = 1.0;
uniform float size = 1.0;
uniform float aim = 0.0;                 // looking down the sights: leaves the middle of the picture free
varying vec4 k;
varying vec3 rnd;

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 7.31, n + 19.7) * vec3(12.9898, 78.233, 37.719)) * 43758.5453);
}

void vertex() {
	rnd = hash3(seed * 91.7 + CUSTOM0.z * 3.17);
	vec3 a = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float grow = size * mix(0.72, 1.0, smoothstep(0.0, 0.35, age));
	vec3 p;
	if (CUSTOM0.w < 0.5) {
		vec3 d = NORMAL + (rnd - 0.5) * 0.34;
		d = normalize((MODELVIEW_MATRIX * vec4(d, 0.0)).xyz);
		// some jets are long, some hardly there: no two shots look the same
		float l = CUSTOM0.x * grow * mix(0.45, 1.35, rnd.x * rnd.x * 0.6 + rnd.y * 0.4);
		vec3 side = cross(d, normalize(a + d * l * 0.5));
		float sl = length(side);
		side /= max(sl, 0.001);
		float w = CUSTOM0.y * grow * mix(0.8, 1.25, rnd.z);
		p = a + d * l * UV.x + side * w * (UV.y * 2.0 - 1.0);
		k = vec4(UV.x, UV.y * 2.0 - 1.0, 0.0, l / max(w, 0.001));
	} else {
		float t = rnd.x * 6.2831;
		vec2 q = UV * 2.0 - 1.0;
		vec2 o = vec2(q.x * cos(t) - q.y * sin(t), q.x * sin(t) + q.y * cos(t)) * CUSTOM0.x * grow * mix(0.85, 1.2, rnd.y);
		p = a + vec3(o, 0.0);
		k = vec4(q, CUSTOM0.w, 1.0);
	}
	VERTEX = p;
	float flip_y = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip_y / tan(radians(vm_fov) * 0.5);
	mat4 pm = PROJECTION_MATRIX;
	pm[0][0] = f / aspect;
	pm[1][1] = f;
	vec4 cp = pm * vec4(p, 1.0);
	cp.z = cp.w * 0.5 + 0.004;
	POSITION = cp;
}

void fragment() {
	float body;
	float temp;
	vec2 off = rnd.xy * 3.0;
	if (k.z < 0.5) {
		// a jet: thin where it leaves the steel, swelling, torn into tongues at its end
		float u = k.x;
		vec2 n = texture(flame_tex, vec2(u * 0.30 - age * 0.25, k.y * 0.20) + off).rg - 0.5;
		float v = k.y + n.x * 1.7 * u;
		float w = mix(0.16, 0.80, smoothstep(0.0, 0.50, u)) * sqrt(max(1.0 - pow(u, 2.2), 0.0));
		float d = clamp(1.0 - abs(v) / max(w, 0.02), 0.0, 1.0);
		float tear = u + n.y * 1.3 + age * 0.30;
		body = d * d * (3.0 - 2.0 * d) * (1.0 - smoothstep(0.40, 1.0, tear)) * smoothstep(1.0, 0.80, abs(k.y));
		temp = body * (1.10 - 0.55 * u);
	} else {
		// the ball in the middle: lumpy, soft at the rim, with a small white heart
		float r = length(k.xy);
		vec2 n = texture(flame_tex, k.xy * 0.22 + off - age * 0.12).rg - 0.5;
		float q = r + n.x * 1.10 + n.y * 0.35 + age * 0.22;
		body = pow(smoothstep(0.95, 0.05, q), 1.5) * smoothstep(1.0, 0.75, r);
		temp = body * 0.60 + smoothstep(0.38, 0.0, r + n.x * 0.5) * 0.55;
		if (k.z > 1.5) {
			// only a glow in the air
			body = pow(max(1.0 - r, 0.0), 2.6) * 0.34;
			temp = 0.16;
		}
	}
	float fade = 1.0 - smoothstep(0.45, 1.0, age);
	body *= fade;
	temp *= mix(1.0, 0.70, age);
	vec3 c = mix(vec3(0.90, 0.15, 0.02), vec3(1.0, 0.36, 0.06), smoothstep(0.02, 0.35, temp));
	c = mix(c, vec3(1.0, 0.62, 0.20), smoothstep(0.30, 0.75, temp));
	c = mix(c, vec3(1.0, 0.88, 0.62), smoothstep(0.75, 1.10, temp));
	float bright = mix(1.2, 4.2, smoothstep(0.1, 1.1, temp)) * power;
	// looking down the sights, what you aim at stays in view
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	q.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	body *= mix(1.0, smoothstep(0.05, 0.26, length(q)) * 0.75, aim);
	ALBEDO = c * bright * body;
	ALPHA = clamp(body * (k.z > 1.5 ? 0.0 : 0.72), 0.0, 1.0);
}
"""

## Puffs of smoke and dust, and sparks, all in one MultiMesh in the world. Everything about a puff is packed into its
## transform when it's born and worked out here from then on: columns = speed; first size, last size, kind (0 powder
## smoke, 1 dust, 2 spark, 3 a wisp from an empty case); birth, life, chance.
const PUFF := """
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
uniform sampler2D flame_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float now = 0.0;
uniform float aim = 0.0;
uniform vec3 dust_col : source_color = vec3(0.66, 0.54, 0.40);
varying flat vec4 info;                  // kind, share of its life gone, chance, how far from the eye
varying vec2 q;
varying float up;                        // height over the ground it came from (dust)

void vertex() {
	up = 1.0;
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 sz = MODEL_MATRIX[1].xyz;
	vec3 tm = MODEL_MATRIX[2].xyz;
	float t = now - tm.x;
	float a = t / max(tm.y, 0.001);
	q = UV * 2.0 - 1.0;
	if (a < 0.0 || a >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 1000.0);
		info = vec4(0.0);
	} else {
		vec3 p = MODEL_MATRIX[3].xyz;
		float r = tm.z * 6.2831;
		vec3 vp;
		if (sz.z > 1.5 && sz.z < 2.5) {
			p += vel * t * (1.0 - 0.35 * a) + vec3(0.0, -4.9 * t * t, 0.0);
			vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
			vec3 d = (VIEW_MATRIX * vec4(vel + vec3(0.0, -9.8 * t, 0.0), 0.0)).xyz;
			vec3 dn = normalize(d);
			vec3 s = normalize(cross(dn, normalize(c)) + vec3(1e-5));
			vp = c + dn * q.y * (sz.y + length(d) * 0.006) + s * q.x * sz.x;
		} else {
			float drag = sz.z > 2.5 ? 5.0 : 4.2;
			p += vel * (1.0 - exp(-drag * t)) / drag + vec3(0.22, sz.z > 0.5 && sz.z < 1.5 ? 0.10 : 0.34, 0.10) * t;
			float s = mix(sz.x, sz.y, 1.0 - exp(-3.2 * a)) * 1.05;
			float w = r + t * (tm.z - 0.5) * 2.2;
			vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
			vp = c + vec3(q.x * cos(w) - q.y * sin(w), q.x * sin(w) + q.y * cos(w), 0.0) * s;
			if (sz.z > 0.5 && sz.z < 1.5) {
				up = (INV_VIEW_MATRIX * vec4(vp, 1.0)).y - MODEL_MATRIX[3].y + 0.05;
			}
		}
		VERTEX = vp;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(q * 0.5, 0.6));
		info = vec4(sz.z, a, tm.z, -vp.z);
	}
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float r = length(q);
	float a = info.y;
	if (info.x > 1.5 && info.x < 2.5) {
		float s = smoothstep(1.0, 0.1, r) * (1.0 - a * a);
		ALBEDO = vec3(0.0);
		EMISSION = mix(vec3(1.0, 0.75, 0.40), vec3(1.0, 0.30, 0.06), a) * s * 9.0;
		ALPHA = 0.0;
	} else {
		vec2 n = texture(flame_tex, q * 0.17 + info.z * 7.0 + a * 0.10).rg - 0.5;
		float d = smoothstep(1.0, 0.05, r + n.x * 0.95 + n.y * 0.5) * smoothstep(1.0, 0.75, r);
		bool dust = info.x > 0.5 && info.x < 1.5;
		float op = dust ? 0.60 * smoothstep(0.0, 0.16, up) : (info.x > 2.5 ? 0.16 : 0.26);
		op *= smoothstep(0.0, 0.06, a) * pow(1.0 - a, 1.6) * smoothstep(0.12, 0.45, info.w);
		vec2 s = SCREEN_UV * 2.0 - 1.0;
		s.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		op *= mix(1.0, 0.15 + 0.35 * smoothstep(0.10, 0.40, length(s)), aim);
		ALPHA = d * op;
		ALBEDO = (dust ? dust_col : vec3(0.60, 0.585, 0.57)) * (0.85 + 0.3 * n.y);
		// powder smoke still glows for a moment
		EMISSION = info.x < 0.5 ? vec3(1.0, 0.42, 0.12) * exp(-a * 26.0) * 2.2 : vec3(0.0);
		// (premultiplied: the lit colour has to carry the alpha itself)
		PREMUL_ALPHA_FACTOR = ALPHA;
	}
}
"""

## The thread of smoke that climbs from a hot muzzle: a ribbon through points view_fx.gd moves with the air.
const THREAD := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled, skip_vertex_transform;
const int N = 30;
uniform sampler2D flame_tex : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 pts[30];                    // the newest first; w = how thick the smoke was there
uniform float used = 0.0;                // how many points there are
uniform float slide = 0.0;               // the newest point's age, in steps
uniform float aim = 0.0;
varying vec2 st;
varying float dens;

void vertex() {
	int i = int(VERTEX.x + 0.5);
	int last = max(int(used) - 1, 0);
	i = min(i, last);
	vec3 p = (VIEW_MATRIX * vec4(pts[i].xyz, 1.0)).xyz;
	vec3 a = (VIEW_MATRIX * vec4(pts[max(i - 1, 0)].xyz, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(pts[min(i + 1, last)].xyz, 1.0)).xyz;
	vec3 t = b - a;
	vec3 s = cross(length(t) > 1e-5 ? normalize(t) : vec3(0.0, 1.0, 0.0), normalize(p));
	s /= max(length(s), 0.001);
	float g = (float(i) + slide) / float(N);
	p += s * VERTEX.y * (0.0035 + 0.070 * g * (1.3 - 0.3 * g));
	st = vec2(g, VERTEX.y);
	dens = pts[i].w * smoothstep(1.0, 0.45, g) * smoothstep(0.0, 0.05, g) * step(1.5, used) * smoothstep(0.12, 0.4, -p.z);
	VERTEX = p;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.7));
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float n = texture(flame_tex, vec2(st.x * 1.7 - slide * 0.02, st.y * 0.10)).r - 0.5;
	// two strands that wind round each other and spread
	float w = st.x * 15.0 + n * 4.5;
	float sp = 0.22 + 0.34 * st.x;
	float wd = mix(0.42, 0.24, st.x);
	float a = exp(-pow((st.y - sin(w) * sp) / wd, 2.0)) + 0.7 * exp(-pow((st.y - sin(w * 0.7 + 2.4) * sp) / wd, 2.0));
	a = a * 0.55 + 0.22 * smoothstep(1.0, 0.0, abs(st.y) + n * 0.5);
	vec2 s = SCREEN_UV * 2.0 - 1.0;
	s.x *= VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	ALPHA = clamp(a * dens * smoothstep(1.0, 0.7, abs(st.y)) * mix(1.0, 0.12 + 0.35 * smoothstep(0.10, 0.4, length(s)), aim), 0.0, 1.0) * 0.55;
	ALBEDO = vec3(0.70, 0.69, 0.68);
}
"""

## The watch on the left wrist: dial, marks and hands from the time of day (seconds since midnight).
const WATCH := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
%COMMON%
uniform float clock = 36000.0;
varying vec2 q;
void vertex() {
	q = UV * 2.0 - 1.0;
%PROJECT%
}
float hand(vec2 p, float turn, float from, float to, float w, float aa) {
	float a = turn * 6.2831853;
	vec2 d = vec2(sin(a), cos(a));
	float l = dot(p, d);
	float s = abs(p.x * d.y - p.y * d.x);
	return smoothstep(w + aa, w - aa, s) * smoothstep(from - aa, from + aa, l) * smoothstep(to + aa, to - aa, l);
}
void fragment() {
	float r = length(q);
	float aa = max(fwidth(q.x), fwidth(q.y)) * 0.8;
	float an = atan(q.x, q.y) / 6.2831853;
	float m60 = abs(fract(an * 60.0 + 0.5) - 0.5) / 60.0 * 6.2831853 * r;
	float m12 = abs(fract(an * 12.0 + 0.5) - 0.5) / 12.0 * 6.2831853 * r;
	vec3 c = vec3(0.012, 0.014, 0.016) * (1.0 + 0.6 * (1.0 - r));
	float ring = smoothstep(0.97 + aa, 0.97 - aa, r);
	float t1 = smoothstep(0.012 + aa, 0.012 - aa, m60) * step(0.86, r) * step(r, 0.95) * 0.35;
	float big = m12 < 0.2 && fract(an * 4.0 + 0.5) > 0.49 && fract(an * 4.0 + 0.5) < 0.51 ? 0.050 : 0.030;
	float t2 = smoothstep(big + aa, big - aa, m12) * smoothstep(0.66 - aa, 0.66 + aa, r) * smoothstep(0.90 + aa, 0.90 - aa, r);
	float hr = hand(q, clock / 43200.0, -0.10, 0.48, 0.055, aa);
	float mi = hand(q, clock / 3600.0, -0.14, 0.76, 0.038, aa);
	float se = hand(q, floor(clock) / 60.0, -0.22, 0.84, 0.014, aa);
	vec3 lume = vec3(0.62, 0.80, 0.62);
	c = mix(c, vec3(0.6), t1);
	c = mix(c, lume, t2);
	c *= mix(1.0, 0.5, max(hand(q - vec2(0.03, -0.04), clock / 43200.0, -0.1, 0.48, 0.07, 0.05), hand(q - vec2(0.03, -0.04), clock / 3600.0, -0.14, 0.76, 0.05, 0.05)));
	c = mix(c, lume, max(hr, mi));
	c = mix(c, vec3(0.85, 0.16, 0.05), se);
	c = mix(c, vec3(0.3), smoothstep(0.06 + aa, 0.06 - aa, r));
	ALBEDO = c * ring;
	ROUGHNESS = 0.05;                    // the crystal over it
	SPECULAR = 0.6;
	EMISSION = lume * max(max(hr, mi), t2) * 0.03;
	LIGHT_VERTEX = VERTEX * 0.34;
	if (fl_at.w > 0.0) {
		EMISSION += flash(VERTEX, NORMAL, VIEW, ALBEDO, 0.2, 0.0, 1.0);
	}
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


## Two grey pictures as the red and green of one.
static func _pair(a: Image, b: Image) -> ImageTexture:
	var ad := a.get_data()
	var bd := b.get_data()
	var o := PackedByteArray()
	o.resize(ad.size() * 2)
	for i in ad.size():
		o[i * 2] = ad[i]
		o[i * 2 + 1] = bd[i]
	return _done(Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RG8, o))


## grit: R fine surface grain, G chips. scuff: R soft smudges, G thin scratches, B folds. weave: one tile of cloth.
static func tex(id: String) -> ImageTexture:
	if _tex.has(id):
		return _tex[id]
	match id:
		"grit":
			var a := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.11, 3, 3).get_seamless_image(256, 256, false, false, 0.12)
			a.convert(Image.FORMAT_L8)
			# second channel: where paint flakes off
			var c := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.055, 31, 3).get_seamless_image(256, 256, false, false, 0.12)
			c.convert(Image.FORMAT_L8)
			_tex[id] = _pair(a, c)
		"flame":
			# torn, streaky noise for flames and smoke, two kinds
			var a := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.021, 41, 2).get_seamless_image(128, 128, false, false, 0.15)
			var c := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.045, 43, 2).get_seamless_image(128, 128, false, false, 0.15)
			a.convert(Image.FORMAT_L8)
			c.convert(Image.FORMAT_L8)
			_tex[id] = _pair(a, c)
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


## The same surface for things lying in the world (empty cases): no depth or field of view of their own.
static func loose() -> ShaderMaterial:
	if not _mats.has("loose"):
		var m := ShaderMaterial.new()
		var s := Shader.new()
		s.code = GUN.replace("%COMMON%", COMMON).replace("%PROJECT%", "").replace("	LIGHT_VERTEX = VERTEX * 0.34;\n", "")
		m.shader = s
		m.set_shader_parameter("grit_tex", tex("grit"))
		m.set_shader_parameter("scuff_tex", tex("scuff"))
		m.set_shader_parameter("dusty", 0.0)
		_mats["loose"] = m
	return _mats["loose"]


static func effect(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		var m := _make({"flash": FLASH, "puff": PUFF, "thread": THREAD, "watch": WATCH}[id])
		m.set_shader_parameter("grit_tex" if id == "watch" else "flame_tex", tex("grit" if id == "watch" else "flame"))
		m.render_priority = {"flash": 4, "puff": 3, "thread": 3, "watch": 0}[id]
		_mats[id] = m
	return _mats[id]


## The muzzle flash lights the gun, gloves and watch: where it is in front of the eye, how bright, and its colour.
static func light_up(at: Vector3, power: float, col: Vector3) -> void:
	for k: String in _mats:
		if k == "gun" or k == "watch" or k.begins_with("cloth"):
			var m: ShaderMaterial = _mats[k]
			m.set_shader_parameter("fl_at", Vector4(at.x, at.y, at.z, power))
			m.set_shader_parameter("fl_col", col)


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
