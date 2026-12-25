extends RefCounted
## The materials only Avalanche Station has. All of them grow out of town_kit.gd's one shader:
##   outdoor()   the same shader with snow lying on everything that looks up at the open sky (UV.x = 1: full daylight), and
##               three more kinds: 40 the ground (COLOR.r trodden, .g ice, .b swept bare by the wind; rock where it's steep),
##               41 icicles, 42 a thick layer of snow (roofs, banks). Draw with day = CLEAR what somebody keeps swept.
##   rock(c)     inside the mountain: no snow; the "warm" lamp channel shines in the colour c (white lamps, red lamps)
##   panes(lit)  windows: frost in the corners, and when lit a warm glow that you see from far away
##   peaks(), lake()   far mountains, the frozen lake

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")

const GROUND := 40
const ICICLE := 41
const SNOW := 42
const CLEAR := Vector2(0.95, 0.0)
const WHITE := Color(0.88, 0.91, 0.95, 42 / 255.0)
const ICE := Color(0.72, 0.84, 0.90, 41 / 255.0)

static var _made := {}


static func outdoor() -> ShaderMaterial:
	if not _made.has("outdoor"):
		var m := _kit_like()
		m.set_shader_parameter("snow_cover", 1.0)
		_made["outdoor"] = m
	return _made["outdoor"]


static func rock(c: Color) -> ShaderMaterial:
	var key := "rock" + c.to_html()
	if not _made.has(key):
		var m := _kit_like()
		m.set_shader_parameter("snow_cover", 0.0)
		m.set_shader_parameter("warm", c)
		m.set_shader_parameter("warm_energy", 1.15)
		_made[key] = m
	return _made[key]


static func _kit_like() -> ShaderMaterial:
	if not _made.has("shader"):
		var mark := "\tvec3 bump = normalize("
		var code := Kit.SURFACE_CODE.replace(mark, SNOW_CODE + mark).replace("void fragment() {", ROCK_CODE + "void fragment() {").replace("uniform float glow_energy", "uniform float snow_cover = 1.0;\nuniform float glow_energy")
		if not code.contains("snow_cover = 1.0") or not code.contains("float lies"):
			push_warning("Avalanche Station: town_kit.gd's shader has changed, there's no snow on things")
		var sh := Shader.new()
		sh.code = code
		_made["shader"] = sh
	var m := ShaderMaterial.new()
	m.shader = _made["shader"]
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	return m


static func panes(lit: bool) -> ShaderMaterial:
	var key := "panes%s" % lit
	if not _made.has(key):
		var m := ShaderMaterial.new()
		if not _made.has("panes"):
			var sh := Shader.new()
			sh.code = PANE_CODE
			_made["panes"] = sh
		m.shader = _made["panes"]
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		m.set_shader_parameter("lit", 1.0 if lit else 0.0)
		_made[key] = m
	return _made[key]


static func peaks() -> ShaderMaterial:
	return _own("peaks", PEAK_CODE)


static func lake() -> ShaderMaterial:
	return _own("lake", LAKE_CODE)


static func _own(key: String, code: String) -> ShaderMaterial:
	if not _made.has(key):
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		_made[key] = m
	return _made[key]


## Layers of rock, leaning a little, looked at from the side it faces most: x = pale or dark, y = how bright; and its bumps.
const ROCK_CODE := """
vec4 stone_side(vec2 p, sampler2D nt, sampler2D no, out vec2 sl) {
	vec4 r1 = texture(no, vec2(p.x / 9.0, p.y / 4.2));
	vec4 r2 = texture(no, vec2(p.x / 1.9, p.y / 1.15) + 0.3);
	vec4 r3 = texture(no, vec2(p.x / 38.0, p.y / 5.5) + 0.7);
	vec4 r4 = texture(no, vec2(p.x / 0.47, p.y / 0.36) + 0.15);
	sl = (r4.rg - 0.5) * 0.40 + (texture(nt, vec2(p.x / 1.15, p.y / 0.80)).ba - 0.5) * 0.55 + (texture(nt, vec2(p.x / 6.1, p.y / 3.4)).rg - 0.5) * 1.35 + (texture(nt, p / 11.0).ba - 0.5) * 0.7 + (r2.rg - 0.5) * 0.35;
	return vec4(smoothstep(0.30, 0.70, r1.r * 0.6 + r3.r * 0.4), (0.70 + 0.56 * r2.r) * (0.86 + 0.26 * smoothstep(0.35, 0.65, r3.b)) * (0.84 + 0.32 * r4.g), 0.0, 0.0);
}

vec4 stone_at(vec3 p, vec3 n, sampler2D nt, sampler2D no, out vec2 sl) {
	float lay = p.y + p.x * 0.15 - p.z * 0.06;
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 s1;
	vec2 s2;
	vec2 s3;
	vec4 a = stone_side(vec2(p.z, lay), nt, no, s1);
	vec4 b = stone_side(p.xz, nt, no, s2);
	vec4 c = stone_side(vec2(p.x, lay), nt, no, s3);
	sl = s1 * w.x + s2 * w.y + s3 * w.z;
	return a * w.x + b * w.y + c * w.z;
}

"""

const SNOW_CODE := """
	float lies = 0.0;                      // how much snow lies here
	vec2 rock_slope = vec2(0.0);
	vec2 su = kind >= 40 ? op.xz + op.y * vec2(0.53, 0.41) : uv;      // (the kit's own uv swims where a surface is round)
	float trod = 0.0;
	float icy = 0.0;
	if (kind == 40) {                      // the mountain: rock, and snow wherever it can hold on
		trod = COLOR.r;
		icy = smoothstep(0.30, 0.55, COLOR.g + (n1.r - 0.5) * 0.35);
		vec4 rk = stone_at(op, n, normal_tex, noise_tex, rock_slope);
		col = mix(vec3(0.098, 0.102, 0.114), vec3(0.262, 0.258, 0.254), rk.x) * rk.y;
		slope = rock_slope;
		rough = 0.92;
		n1 = texture(noise_tex, su / 3.7);
		n2 = texture(noise_tex, su / 0.83 + 0.3);
		n3 = texture(noise_tex, su / 13.0 + 0.6);
		float lean = n.y + (n1.r - 0.5) * 0.22 + (n3.r - 0.5) * 0.26 + (n2.r - 0.5) * 0.09;
		lies = smoothstep(0.60, 0.70, lean);
		lies *= 1.0 - COLOR.b * smoothstep(0.52, 0.60, n3.r * 0.52 + n1.r * 0.40 + n2.r * 0.10);
	} else if (kind == 15) {               // boulders, bare tunnel walls
		vec4 rk = stone_at(op, n, normal_tex, noise_tex, rock_slope);
		col = mix(vec3(0.140, 0.142, 0.150), vec3(0.330, 0.322, 0.310), rk.x) * rk.y * (base / 0.171) * mix(vec3(1.0), vec3(0.74, 0.78, 0.84), snow_cover);
		slope = rock_slope * 0.8;
		rough = 0.93;
	} else if (kind == 5) {                // concrete, straight out of its shuttering
		float runs = smoothstep(0.50, 0.78, texture(noise_tex, vec2(uv.x / 2.3, uv.y / 11.0) + 0.4).r);
		col = base * (0.86 + 0.20 * n1.r + 0.08 * (n2.g - 0.5));
		col *= 1.0 - 0.24 * runs * wall - 0.18 * smoothstep(0.48, 0.74, n3.r) * (1.0 - wall);
		vec2 pn = wall > 0.5 ? vec2(2.4, 1.2) : vec2(3.0, 3.0);
		vec2 pf = pn * 0.5 - abs(fract(uv / pn) - 0.5) * pn;
		float seam = (1.0 - smoothstep(0.004, 0.012 + fw, min(pf.x, pf.y))) * (1.0 - smoothstep(0.02, 0.09, fw));
		col *= 1.0 - 0.34 * seam;
		slope = (texture(normal_tex, uv / 0.8).rg - 0.5) * 0.30;
		rough = 0.90;
	}
	if (kind == 42) {
		lies = 1.0;
	} else if (kind == 41) {               // icicles
		col = base * (0.85 + 0.2 * n2.r);
		rough = 0.12;
		spec = 0.75;
		glow = base * 0.10;
	} else if (kind != 40 && snow_cover > 0.0 && kind != 13) {
		float open_ = smoothstep(0.96, 0.985, UV.x) * (1.0 - step(0.02, UV.y));
		lies = open_ * smoothstep(0.42, 0.62, n.y + (n1.r - 0.5) * 0.22);
		float blown = smoothstep(0.59, 0.74, n1.r * 0.62 + n2.r * 0.38) * wall;                    // what the west wind stuck to the walls
		lies = max(lies, open_ * blown * 0.62 * smoothstep(0.25, 0.85, dot(n, vec3(-0.86, 0.0, -0.50))));
		lies *= snow_cover;
	}
	if (lies > 0.004) {
		vec4 s1 = texture(noise_tex, su / 5.3 + 0.17);
		vec4 s2 = texture(noise_tex, su / 0.62 + 0.4);
		vec4 s3 = texture(noise_tex, su / 1.9 + 0.8);
		vec3 sc = vec3(0.735, 0.775, 0.840) * (0.93 + 0.12 * s1.r);
		vec2 ss = (texture(normal_tex, su / 4.7).rg - 0.5) * 0.42 + (texture(normal_tex, su / 1.3).rg - 0.5) * 0.12;
		float t = trod * smoothstep(0.18, 0.55, 0.35 + s1.g * 0.5 + (s3.r - 0.5) * 0.7);
		sc = mix(sc, vec3(0.500, 0.525, 0.575) * (0.80 + 0.36 * s2.g), t * 0.72);
		ss += ((s2.rg - 0.5) * 0.42 + (texture(normal_tex, su / 1.05).rg - 0.5) * 0.85) * t;                 // steps on steps
		float sr = 0.80;
		float sp = 0.35;
		vec4 c1 = texture(noise_tex, su / 2.7 + 0.5);
		vec3 ic = mix(vec3(0.200, 0.330, 0.420), vec3(0.420, 0.560, 0.640), c1.r) + vec3(0.25) * (1.0 - smoothstep(0.0, 0.03, c1.a));
		sc = mix(sc, ic, icy * 0.92);
		sr = mix(sr, 0.10 + 0.12 * c1.g, icy);
		sp = mix(sp, 0.7, icy);
		ss *= 1.0 - 0.85 * icy;
		col = mix(col, sc, lies);
		rough = mix(rough, sr, lies);
		spec = mix(spec, sp, lies);
		metal *= 1.0 - lies;
		slope = mix(slope, ss, lies);
		ao = mix(ao, 1.0, lies);
	}
"""

const PANE_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float lit = 0.0;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec4 a = texture(noise_tex, vec2(op.x + op.z, op.y) / 0.9);
	vec4 b = texture(noise_tex, vec2(op.x + op.z, op.y) / 3.1);
	float frost = smoothstep(0.52, 0.80, a.r * 0.45 + a.b * 0.25 + b.r * 0.35);
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	float far = smoothstep(22.0, 70.0, length(VERTEX)) * (FRONT_FACING ? 1.0 : 0.0);
	ALBEDO = mix(vec3(0.09, 0.12, 0.14), vec3(0.72, 0.78, 0.84), frost * 0.8);
	ROUGHNESS = 0.06 + 0.5 * frost;
	SPECULAR = 0.6;
	vec3 warm = vec3(1.0, 0.56, 0.23) * lit * (FRONT_FACING ? 1.0 : 0.0);
	EMISSION = warm * (0.10 + 0.16 * frost + 0.62 * far * (0.75 + 0.4 * b.g));
	ALPHA = clamp(0.13 + 0.50 * frost + 0.5 * f + 0.75 * far, 0.0, 0.94);
}
"""

const PEAK_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	vec4 a = texture(noise_tex, vec2(op.x + op.z * 0.6, op.y + op.z * 0.5) / 310.0);
	vec4 b = texture(noise_tex, vec2(op.x - op.z * 0.4, op.y * 1.4 + op.x * 0.3) / 74.0);
	float s = smoothstep(0.50, 0.70, n.y + (a.r - 0.5) * 0.5 + (b.r - 0.5) * 0.35);
	vec3 rock = mix(vec3(0.10, 0.105, 0.12), vec3(0.24, 0.24, 0.25), b.r) * (0.7 + 0.5 * a.g);
	ALBEDO = mix(rock, vec3(0.74, 0.78, 0.84), s);
	ROUGHNESS = 0.95;
}
"""

const LAKE_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(noise_tex, wp.xz / 240.0);
	vec4 b = texture(noise_tex, wp.xz / 61.0 + 0.3);
	float s = smoothstep(0.42, 0.62, a.r * 0.65 + b.r * 0.35);
	vec3 ice = mix(vec3(0.16, 0.27, 0.35), vec3(0.34, 0.46, 0.54), b.r);
	ice += vec3(0.22) * (1.0 - smoothstep(0.0, 0.02, b.a));
	ALBEDO = mix(ice, vec3(0.74, 0.78, 0.84), s);
	ROUGHNESS = mix(0.18, 0.9, s);
	SPECULAR = 0.5;
}
"""


# ================================================================ building with snow
## A smooth skin through rows of points (all rows the same length). It's drawn from the side `toward` looks at it from.
static func skin(m: Kit.Geo, rows: Array, col: Color, toward: Vector3) -> void:
	var nr := rows.size()
	var nc: int = (rows[0] as PackedVector3Array).size()
	var ns := []
	var sum := Vector3.ZERO
	for r in nr:
		var line := PackedVector3Array()
		for c in nc:
			var a: Vector3 = rows[mini(r + 1, nr - 1)][c] - rows[maxi(r - 1, 0)][c]
			var b: Vector3 = rows[r][mini(c + 1, nc - 1)] - rows[r][maxi(c - 1, 0)]
			var n := a.cross(b).normalized()
			line.append(n)
			sum += n
		ns.append(line)
	var s := 1.0 if sum.dot(toward) > 0.0 else -1.0
	var base := m.v.size()
	for r in nr:
		for c in nc:
			var p: Vector3 = rows[r][c]
			m.v.append(p)
			m.n.append((ns[r][c] as Vector3) * s)
			m.c.append(col)
			m.t.append(m.day if m.lit == null else m.lit.light_at(p))
	for r in nr - 1:
		for c in nc - 1:
			var a := base + r * nc + c
			if s < 0.0:
				m.i.append_array(PackedInt32Array([a, a + nc, a + nc + 1, a, a + nc + 1, a + 1]))
			else:
				m.i.append_array(PackedInt32Array([a, a + nc + 1, a + nc, a, a + 1, a + nc + 1]))


## Icicles hanging from the line a - b.
static func icicles(m: Kit.Geo, a: Vector3, b: Vector3, rng: RandomNumberGenerator, much := 1.0) -> void:
	var ln := a.distance_to(b)
	var s := rng.randf() * 0.4
	while s < ln:
		var p := a.lerp(b, s / ln)
		var l := rng.randf_range(0.10, 0.34) if rng.randf() < 0.72 else rng.randf_range(0.35, 0.85)
		m.tube(p + Vector3(0, 0.03, 0), p - Vector3(0, l, 0), 0.012 + l * 0.045, 0.002, 5, ICE, false, false)
		s += rng.randf_range(0.10, 0.55) / much


## A long heap of snow along the middle line `pts` (feet), `w` wide and `h` high, with a rounded top. Returns nothing solid.
static func heap(m: Kit.Geo, pts: PackedVector3Array, w: float, h: float, rng: RandomNumberGenerator, col := WHITE) -> void:
	var rows := []
	var n := pts.size()
	for k in n:
		var d := (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var side := Vector3(-d.z, 0, d.x).normalized()
		var end := 0.0 if k == 0 or k == n - 1 else 1.0
		var hh := h * rng.randf_range(0.86, 1.10) * lerpf(0.12, 1.0, end)
		var ww := w * rng.randf_range(0.92, 1.12) * lerpf(0.55, 1.0, end)
		var off := rng.randf_range(-0.06, 0.06)
		var row := PackedVector3Array()
		for e: Vector2 in [Vector2(-0.62, -0.12), Vector2(-0.50, 0.30), Vector2(-0.40, 0.72), Vector2(-0.20, 0.97), Vector2(0.06, 1.0), Vector2(0.28, 0.90), Vector2(0.43, 0.62), Vector2(0.51, 0.26), Vector2(0.62, -0.12)]:
			row.append(pts[k] + side * (e.x * ww + off) + Vector3(0, e.y * hh + rng.randf_range(-0.03, 0.03) * h, 0))
		rows.append(row)
	skin(m, rows, col, Vector3.UP)
