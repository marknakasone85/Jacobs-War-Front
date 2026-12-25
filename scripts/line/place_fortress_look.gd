extends RefCounted
## How the island and the fortress look: town_kit.gd's one shader with kinds of its own, and what glows, smokes and shines.
##   solid()     everything solid. More kinds than the kit has (by name in the plan's "surfaces": KINDS):
##       44 basalt    black rock that broke into columns         45 ash      the open ground: COLOR.r a road is near, .g how far beside its
##       46 cast      concrete cast in panels, stained                       middle (0.5 = on it, 8 m each way), .b beach
##       47 plate     steel plates with rivets                   48 slab     dark polished stone: Scorn's own floors
##       49 tread     steel you walk on                          50 pad      the landing pad with its painted marks ("pad_mid")
##       51 hazard    yellow and black
##   lava()      a stream of it: UV.x = metres down the stream, UV.y = -1 .. 1 across       glow(c)   a soft light round something far away
##   smoke()     the volcano's smoke, lit from below at night and by the sun later          steam()   white steam from pipes and cracks
##   beam()      a searchlight's beam          birds()  terns          screens()  the pictures in the control room
##   day(k)      0 = half past four in the night, 1 = the sun is up: tells all of them
## UV.x is how much sky a spot sees, UV.y how much light the lamps throw on it.

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")

const KINDS := {"basalt": 44, "ash": 45, "cast": 46, "plate": 47, "slab": 48, "tread": 49, "pad": 50, "hazard": 51}
const ASH := 45.0
const ROCK := Color(0.50, 0.50, 0.50, 44 / 255.0)
const CAST := Color(0.36, 0.36, 0.37, 46 / 255.0)
const CAST_DARK := Color(0.25, 0.25, 0.265, 46 / 255.0)
const PLATE := Color(0.27, 0.29, 0.31, 47 / 255.0)
const PLATE_DARK := Color(0.16, 0.17, 0.185, 47 / 255.0)
const SLAB := Color(0.17, 0.165, 0.175, 48 / 255.0)
const TREAD := Color(0.30, 0.31, 0.32, 49 / 255.0)
const HAZARD := Color(0.80, 0.58, 0.08, 51 / 255.0)
const AMBER := Color(1.0, 0.66, 0.33)

static var _made := {}


static func solid() -> ShaderMaterial:
	if _made.has("solid"):
		return _made["solid"]
	var mark := "\tvec3 bump = normalize("
	var code := Kit.SURFACE_CODE.replace(mark, OWN_KINDS + mark).replace("void fragment() {", HELP + "void fragment() {").replace("uniform float glow_energy", "uniform vec2 pad_mid = vec2(0.0);\nuniform float glow_energy")
	if not code.contains("uniform vec2 pad_mid") or not code.contains("float isle") or not code.contains("vec3 pillars("):
		push_warning("The Fortress: town_kit.gd's shader has changed, its rock and concrete are missing")
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	m.set_shader_parameter("warm", AMBER)
	m.set_shader_parameter("warm_energy", 1.5)
	_made["solid"] = m
	return m


static func _own(key: String, code: String) -> ShaderMaterial:
	if not _made.has(key):
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		if code.contains("noise_tex"):
			m.set_shader_parameter("noise_tex", Look.noise_texture())
		_made[key] = m
	return _made[key]


static func lava() -> ShaderMaterial:
	return _own("lava", LAVA)


static func smoke() -> ShaderMaterial:
	return _own("smoke", SMOKE)


static func steam() -> ShaderMaterial:
	return _own("steam", STEAM)


static func beam() -> ShaderMaterial:
	return _own("beam", BEAM)


static func screens() -> ShaderMaterial:
	return _own("screens", SCREENS)


static func birds() -> ShaderMaterial:
	return _own("birds", BIRDS)


static func glow(c: Color) -> ShaderMaterial:
	var key := "glow" + c.to_html()
	if not _made.has(key):
		var m := _own("glow", GLOW).duplicate() as ShaderMaterial
		m.set_shader_parameter("colour", c)
		_made[key] = m
	return _made[key]


## Black water with whatever the sky is doing in it.
static func sea() -> ShaderMaterial:
	if not _made.has("sea"):
		# the game's own water, a little rougher far out and with small waves there too: a low sun makes a road of glitter, not a white bar
		var base := Look.water_material("island") as ShaderMaterial
		var sh := Shader.new()
		sh.code = base.shader.code.replace("	float rough = mix(0.035, 0.11, far)", "	float rough = mix(0.045, 0.21, far)").replace("	// ------------------------------------------------ what lies below", """	float out_ = smoothstep(40.0, 260.0, dist);
	slope += (slope_of(texture(wave_tex, ROT1 * xz / 19.0 + wd * t * 0.03, -2.5).rg) + slope_of(texture(wave_tex, ROT2 * xz / 47.0 - wd * t * 0.02, -2.0).rg)) * 0.085 * out_;

	// ------------------------------------------------ what lies below""")
		var m := ShaderMaterial.new()
		m.shader = sh
		for u: Dictionary in sh.get_shader_uniform_list():
			var had: Variant = base.get_shader_parameter(str(u["name"]))
			if had != null:
				m.set_shader_parameter(str(u["name"]), had)
		m.set_shader_parameter("deep_color", Color(0.012, 0.045, 0.070))
		m.set_shader_parameter("absorption", Vector3(0.62, 0.30, 0.22))
		m.set_shader_parameter("ripple_strength", 0.30)
		m.set_shader_parameter("wave_strength", 0.26)
		m.set_shader_parameter("wave_speed", 0.9)
		m.set_shader_parameter("foam_amount", 0.9)
		m.set_shader_parameter("foam_color", Color(0.36, 0.42, 0.50))
		_made["sea"] = m
	return _made["sea"]


static func day(k: float) -> void:
	var up := smoothstep(0.45, 1.0, k)
	for key: String in ["lava", "smoke", "steam", "beam"]:
		if _made.has(key):
			(_made[key] as ShaderMaterial).set_shader_parameter("dawn", k)
	if _made.has("solid"):
		(_made["solid"] as ShaderMaterial).set_shader_parameter("warm_energy", lerpf(1.5, 0.75, up))
	if _made.has("sea"):
		(_made["sea"] as ShaderMaterial).set_shader_parameter("deep_color", Color(0.012, 0.045, 0.070).lerp(Color(0.030, 0.120, 0.165), up))
		(_made["sea"] as ShaderMaterial).set_shader_parameter("foam_color", Color(0.36, 0.42, 0.50).lerp(Color(0.95, 0.82, 0.76), up))


# ================================================================ rock, concrete, steel
const HELP := """
// Basalt: it cooled into columns as thick as a child. x, y, z = colour; sl = its bumps.
vec3 pillars(vec3 p, vec3 n, float fw, sampler2D no, sampler2D nt, out vec2 sl) {
	float s = abs(n.x) > abs(n.z) ? p.z : p.x;
	vec4 w = texture(no, vec2(s / 17.0, p.y / 29.0) + 0.11);
	float lean = (w.r - 0.5) * 2.2 + p.y * 0.05;
	float q = (s + lean) / 0.66;
	float id = floor(q);
	float f = fract(q);
	float r = fract(sin(id * 91.7) * 4375.85);
	float cut = fract(p.y / (1.3 + r * 1.9) + r * 7.0);              // they break across, each at its own height
	float aa = 1.0 - smoothstep(0.05, 0.24, fw);
	float seam = (1.0 - smoothstep(0.02, 0.13, min(f, 1.0 - f))) * aa;
	float crack = (1.0 - smoothstep(0.0, 0.055, min(cut, 1.0 - cut))) * aa;
	vec4 g = texture(no, vec2(s, p.y) / 2.3);
	vec4 h = texture(no, vec2(s, p.y * 0.6) / 0.53);
	vec4 b = texture(no, vec2(s, p.y) / 21.0 + 0.4);
	vec3 c = mix(vec3(0.030, 0.030, 0.034), vec3(0.094, 0.090, 0.090), g.r * 0.6 + r * 0.4);
	c = mix(c, vec3(0.125, 0.070, 0.045), smoothstep(0.56, 0.72, b.r * 0.6 + g.g * 0.4) * 0.55);      // rust
	c *= 0.74 + 0.5 * h.g;
	c *= 1.0 - 0.62 * max(seam, crack * 0.8);
	sl = vec2((f - 0.5) * -1.25 * aa, (cut - 0.5) * 0.12 * aa) + (texture(nt, vec2(s, p.y) / 1.7).ba - 0.5) * 0.7;
	return c;
}

"""

const OWN_KINDS := """
	float isle = 0.0;
	if (kind == 44) {
		isle = 1.0;
		vec2 sl;
		vec3 side_ = pillars(op, n, fw, noise_tex, normal_tex, sl);
		vec4 t1 = texture(noise_tex, op.xz / 1.9);
		vec4 t2 = texture(noise_tex, op.xz / 0.47 + 0.3);
		vec3 top_ = mix(vec3(0.034, 0.033, 0.036), vec3(0.098, 0.092, 0.090), t1.r) * (0.75 + 0.5 * t2.g);
		float up_ = smoothstep(0.55, 0.82, n.y);
		col = mix(side_, top_, up_) * (base / 0.214);
		slope = mix(sl, (texture(normal_tex, op.xz / 1.3).ba - 0.5) * 0.9, up_);
		float wet = 1.0 - smoothstep(0.1, 1.3, op.y + (t1.r - 0.5) * 0.9);
		col *= mix(1.0, 0.55, wet);
		rough = mix(0.86, 0.28, wet);
		spec = 0.45;
	} else if (kind == 45) {
		isle = 1.0;
		vec2 u = op.xz;
		vec4 a = texture(noise_tex, u / 21.0);
		vec4 b = texture(noise_tex, u / 4.7 + 0.2);
		vec4 c = texture(noise_tex, u / 0.73 + 0.6);
		vec4 e = texture(noise_tex, u / 0.24 + 0.1);
		float close_ = 1.0 - smoothstep(0.004, 0.030, fw);
		col = mix(vec3(0.026, 0.025, 0.027), vec3(0.078, 0.071, 0.068), a.g * 0.45 + b.r * 0.55);                 // cinders and ash
		col = mix(col, vec3(0.150, 0.082, 0.055), smoothstep(0.53, 0.70, a.r * 0.62 + b.g * 0.38) * 0.60);             // rusty, where it was hottest
		col = mix(col, vec3(0.230, 0.205, 0.075), smoothstep(0.60, 0.72, texture(noise_tex, u / 47.0 + 0.7).g * 0.55 + b.g * 0.45) * 0.30);   // a breath of sulphur
		col *= 0.74 + 0.34 * c.g + 0.24 * (e.g - 0.4) * close_;
		float bead = smoothstep(0.76, 0.87, 1.0 - c.b) * close_;
		col = mix(col, vec3(0.135, 0.128, 0.124) * (0.6 + 0.7 * e.r), bead * 0.55);
		slope = (texture(normal_tex, u / 2.6).rg - 0.5) * 0.62 + (texture(normal_tex, u / 0.61).ba - 0.5) * 0.55 * close_;
		rough = 0.94;
		spec = 0.30;
		// rock wherever it's too steep for ash to lie
		vec2 sl;
		vec3 wall_ = pillars(op, n, fw, noise_tex, normal_tex, sl);
		float steep = 1.0 - smoothstep(0.62, 0.84, n.y + (b.r - 0.5) * 0.26 + (a.r - 0.5) * 0.12);
		col = mix(col, wall_, steep);
		slope = mix(slope, sl, steep);
		// a road: rolled cinders, two ruts, pale dust at its edges
		float l = (COLOR.g - 0.5) * 16.0;
		float near_ = smoothstep(0.55, 1.0, COLOR.r);
		float on_ = (1.0 - smoothstep(3.55, 4.25, abs(l) + (b.r - 0.5) * 0.9)) * near_;
		vec3 rolled = mix(vec3(0.100, 0.094, 0.092), vec3(0.165, 0.154, 0.146), b.r * 0.6 + a.g * 0.4) * (0.82 + 0.34 * c.g);
		col = mix(col, rolled, on_ * 0.88);
		float rut = 0.0;
		for (int k = 0; k < 2; k++) {
			float m = (float(k) - 0.5) * 3.4 + (a.r - 0.5) * 0.8;
			float rq = (abs(l - m) - 0.92) / 0.24;
			rut += exp(-rq * rq);
		}
		rut = clamp(rut, 0.0, 1.0) * on_ * (0.35 + 0.7 * b.g);
		col *= 1.0 - 0.34 * rut;
		slope *= 1.0 - 0.45 * on_;
		float line_ = (1.0 - smoothstep(0.05, 0.11, abs(abs(l) - 3.55))) * near_ * smoothstep(0.30, 0.55, b.g + 0.1);                     // what's left of a white line
		col = mix(col, vec3(0.42, 0.41, 0.38), line_ * 0.45);
		// the beach: black sand, wet and shining at the water's edge
		float shore = COLOR.b;
		if (shore > 0.01) {
			float rip = texture(noise_tex, vec2(u.x / 11.0, u.y / 2.1)).r;
			vec3 sand_ = mix(vec3(0.019, 0.018, 0.020), vec3(0.052, 0.047, 0.044), b.r * 0.6 + rip * 0.4) * (0.80 + 0.32 * c.g);
			sand_ = mix(sand_, vec3(0.100, 0.092, 0.086) * (0.6 + 0.7 * e.r), bead * smoothstep(0.45, 0.62, a.r) * 0.7);
			float glint = step(0.9965, h2(floor(u * 140.0))) * close_;
			sand_ += vec3(0.30, 0.32, 0.36) * glint;
			float wet = 1.0 - smoothstep(0.10, 0.75, op.y + (b.r - 0.5) * 0.45);
			sand_ *= mix(1.0, 0.45, wet);
			col = mix(col, sand_, shore * (1.0 - steep));
			slope = mix(slope, (texture(normal_tex, u / 2.4).rg - 0.5) * 0.34 * (1.0 - wet) + vec2(0.0, (rip - 0.5) * 0.30) * (1.0 - wet), shore * (1.0 - steep));
			rough = mix(rough, mix(0.90, 0.16, wet), shore * (1.0 - steep));
			spec = mix(spec, 0.5, wet * shore);
		}
	} else if (kind == 46 || kind == 50) {
		isle = 1.0;
		vec2 size = flat_up ? vec2(3.0, 3.0) : vec2(2.4, 1.3);
		vec2 q = uv / size;
		if (!flat_up) { q.x += 0.5 * mod(floor(q.y), 2.0); }
		vec2 id = floor(q);
		vec2 f = fract(q);
		float aa = 1.0 - smoothstep(0.03, 0.16, fw);
		vec2 e2 = min(f, 1.0 - f) * size;
		float joint = (1.0 - smoothstep(0.012, 0.036, min(e2.x, e2.y))) * aa;
		float r1 = h2(id);
		vec4 fine = texture(noise_tex, uv / 0.37 + 0.2);
		col *= mix(1.0, 0.86 + 0.26 * r1, 0.8) * (0.76 + 0.24 * n1.r + 0.20 * n2.g + 0.16 * (fine.g - 0.5));
		if (flat_up) {
			float oil = smoothstep(0.57, 0.74, n3.r * 0.6 + n1.g * 0.4);
			col *= mix(vec3(1.0), vec3(0.50, 0.47, 0.45), oil * 0.75);
			rough = mix(0.88, 0.42, oil);
			float crack = 1.0 - smoothstep(0.0, 0.014, texture(noise_tex, uv / 6.1 + 0.4).a);
			col *= 1.0 - crack * 0.5 * aa;
		} else {
			vec2 tie = abs(f - 0.5) * size;                          // the holes the bolts of the formwork left
			float hole = 1.0 - smoothstep(0.022, 0.036, length(tie - vec2(0.62, 0.32)));
			float board = texture(noise_tex, vec2(uv.x / 9.0, uv.y * 6.5 + r1)).g;
			col *= 0.90 + 0.20 * board;
			float rain = texture(noise_tex, vec2(uv.x / 1.7, uv.y / 23.0) + 0.21).r;
			float rain2 = texture(noise_tex, vec2(uv.x / 0.6, uv.y / 13.0) + 0.7).r;
			col *= mix(vec3(1.0), vec3(0.42, 0.40, 0.40), smoothstep(0.48, 0.72, rain * 0.7 + rain2 * 0.3) * 0.62);
			col = mix(col, vec3(0.150, 0.066, 0.030), smoothstep(0.62, 0.78, rain2 * 0.6 + n3.g * 0.4) * 0.42);     // rust runs down from the steel in it
			col *= 1.0 - hole * 0.75 * aa * (1.0 - smoothstep(0.006, 0.02, fw));
			rough = 0.90;
		}
		col *= 1.0 - joint * 0.55;
		ao = 1.0 - joint * 0.3;
		slope = (texture(normal_tex, uv / 0.9).rg - 0.5) * 0.34 + (n2.rg - 0.5) * 0.08;
		spec = 0.35;
		if (kind == 50 && flat_up) {                                    // a ring, an H, a dashed yellow square round them
			vec2 m = op.xz - pad_mid;
			float r = length(m);
			float w = max(fwidth(r), 0.004);
			float ring = 1.0 - smoothstep(0.24 - w, 0.24 + w, abs(r - 7.6));
			vec2 h_ = abs(m);
			float bars = (1.0 - smoothstep(0.34 - w, 0.34 + w, abs(h_.x - 1.75))) * (1.0 - smoothstep(2.8 - w, 2.8 + w, h_.y));
			float cross_ = (1.0 - smoothstep(0.34 - w, 0.34 + w, h_.y)) * (1.0 - smoothstep(1.7 - w, 1.7 + w, h_.x));
			float sq = max(h_.x, h_.y);
			float dash = (1.0 - smoothstep(0.16 - w, 0.16 + w, abs(sq - 10.6))) * step(0.42, fract((h_.x > h_.y ? m.y : m.x) / 2.2));
			float worn = smoothstep(0.30, 0.52, n2.g * 0.5 + n1.r * 0.5 + 0.10);
			col = mix(col, vec3(0.62, 0.61, 0.57), max(ring, max(bars, cross_)) * worn * 0.92);
			col = mix(col, vec3(0.66, 0.38, 0.03), dash * worn * 0.90);
			rough = mix(rough, 0.6, max(ring, max(bars, max(cross_, dash))) * worn);
		}
	} else if (kind == 47) {
		isle = 1.0;
		vec2 size = vec2(1.9, 0.95);
		vec2 q = uv / size;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q);
		vec2 f = fract(q);
		float aa = 1.0 - smoothstep(0.02, 0.12, fw);
		vec2 e2 = min(f, 1.0 - f) * size;
		float d = min(e2.x, e2.y);
		float joint = (1.0 - smoothstep(0.006, 0.020, d)) * aa;
		float r1 = h2(id + 3.0);
		vec2 rv = vec2(abs(fract(uv.x / 0.19) - 0.5) * 0.19, abs(fract(uv.y / 0.19) - 0.5) * 0.19);
		float band_ = 1.0 - smoothstep(0.030, 0.036, abs(d - 0.065));
		float rivet = (1.0 - smoothstep(0.016, 0.028, e2.x < e2.y ? length(vec2(d - 0.065, rv.y)) : length(vec2(rv.x, d - 0.065)))) * band_ * (1.0 - smoothstep(0.004, 0.018, fw));
		float rain = texture(noise_tex, vec2(uv.x / 1.3, uv.y / 15.0) + 0.21).r;
		float rust = smoothstep(0.55, 0.74, n1.r * 0.35 + n2.g * 0.25 + rain * 0.40 + joint * 0.12) * wall;
		col *= (0.80 + 0.30 * r1) * (0.86 + 0.24 * n1.g);
		col = mix(col, vec3(0.130, 0.058, 0.030) * (0.7 + 0.7 * n2.r), rust * 0.80);
		col *= 1.0 - joint * 0.6;
		col = mix(col, col * 1.5, rivet);
		metal = mix(0.55, 0.08, rust);
		rough = mix(0.40 + 0.18 * n2.r, 0.86, rust);
		slope = (vec2(r1, h2(id + 8.0)) - 0.5) * 0.05 * aa + (n2.rg - 0.5) * 0.10 * rust;
		ao = 1.0 - joint * 0.3;
	} else if (kind == 48) {
		isle = 1.0;
		vec2 q = uv / vec2(1.2, flat_up ? 1.2 : 0.8);
		vec2 id = floor(q);
		vec2 f = fract(q);
		float aa = 1.0 - smoothstep(0.02, 0.12, fw);
		float e2 = min(min(f.x, 1.0 - f.x) * 1.2, min(f.y, 1.0 - f.y) * (flat_up ? 1.2 : 0.8));
		float joint = (1.0 - smoothstep(0.004, 0.014, e2)) * aa;
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(texture(noise_tex, uv / 2.7 + h2(id) * 3.0).r - 0.5));
		col *= (0.80 + 0.32 * h2(id + 5.0)) * (0.88 + 0.2 * n1.r);
		col = mix(col, vec3(0.16, 0.13, 0.10), vein * 0.30);
		col = mix(col, vec3(0.34, 0.22, 0.07), joint * 0.55);                 // brass between the slabs
		rough = mix(0.20 + 0.20 * n1.g, 0.45, joint) + 0.25 * smoothstep(0.55, 0.75, n3.g);
		spec = 0.55;
		slope = (n2.rg - 0.5) * 0.02;
	} else if (kind == 49) {
		isle = 1.0;
		vec2 q = uv / vec2(1.25, 2.5);
		vec2 f = fract(q);
		float aa = 1.0 - smoothstep(0.02, 0.12, fw);
		vec2 e2 = min(f, 1.0 - f) * vec2(1.25, 2.5);
		float joint = (1.0 - smoothstep(0.006, 0.020, min(e2.x, e2.y))) * aa;
		vec2 t = uv / 0.085;                                                // raised bars, this way and that way
		vec2 ti = floor(t);
		vec2 tf = fract(t) - 0.5;
		float turn = mod(ti.x + ti.y, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 td = vec2(tf.x + tf.y * turn, tf.y - tf.x * turn) * 0.7071;
		float bar = (1.0 - smoothstep(0.08, 0.14, abs(td.x))) * (1.0 - smoothstep(0.30, 0.38, abs(td.y))) * (1.0 - smoothstep(0.004, 0.022, fw));
		float worn = smoothstep(0.42, 0.66, n3.r * 0.5 + n1.r * 0.5);
		col *= (0.80 + 0.26 * n1.g) * (0.90 + 0.18 * h2(floor(q)));
		col = mix(col, vec3(0.120, 0.060, 0.034), smoothstep(0.58, 0.76, n1.r * 0.5 + n2.g * 0.5) * 0.55);
		col *= 1.0 + 0.55 * bar * worn;
		col *= 1.0 - joint * 0.6;
		metal = 0.45;
		rough = mix(0.62, 0.36, bar * worn);
		slope = vec2(td.x, td.y) * bar * 0.4;
	} else if (kind == 51) {
		isle = 1.0;
		float s = fract((uv.x + uv.y) / 0.62);
		float w = fwidth((uv.x + uv.y) / 0.62) + 0.01;
		float yellow = smoothstep(0.5 - w, 0.5 + w, abs(s * 2.0 - 1.0));
		float chip = smoothstep(0.60, 0.70, n2.g * 0.5 + n1.r * 0.5);
		col = mix(vec3(0.018, 0.018, 0.020), col, yellow) * (0.78 + 0.3 * n1.r);
		col = mix(col, vec3(0.120, 0.064, 0.038), chip * 0.7);
		rough = 0.62;
		metal = 0.15;
	}
"""


# ================================================================ what glows
const LAVA := """
// A thin stream of lava a long way off. UV.x = metres down the stream, UV.y = -1 .. 1 across. It creeps; dark crust floats on it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float dawn = 0.0;
void fragment() {
	float s = UV.x / 34.0 - TIME * 0.011;
	vec4 a = texture(noise_tex, vec2(UV.y * 0.16, s));
	vec4 b = texture(noise_tex, vec2(UV.y * 0.42 + 0.3, s * 2.7 + 0.4));
	float edge = 1.0 - smoothstep(0.35, 1.0, abs(UV.y) + (a.r - 0.5) * 0.8);
	float hot = smoothstep(0.30, 0.72, a.g * 0.6 + b.r * 0.4 + edge * 0.18);
	vec3 c = mix(vec3(0.42, 0.030, 0.004), vec3(3.4, 0.86, 0.10), hot);
	c = mix(c, vec3(5.6, 2.6, 0.60), smoothstep(0.62, 0.86, b.r * edge));
	float pulse = 0.88 + 0.12 * sin(TIME * 0.7 + UV.x * 0.03);
	ALBEDO = c * edge * pulse * mix(1.0, 0.62, dawn);
	ALPHA = clamp(edge * 1.6, 0.0, 1.0);
}
"""

const GLOW := """
// Light hanging round something bright and far away: a card that always faces you.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec3 colour : source_color = vec3(1.0, 0.4, 0.1);
uniform float power = 1.0;
void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	v.xy += VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	VERTEX = v.xyz;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = exp(-r * r * 5.0) * 0.6 + exp(-r * r * 34.0) * 0.6;
	ALBEDO = colour * a * max(0.0, 1.0 - r) * power;
}
"""

const SMOKE := """
// The volcano's smoke: big cards in a row, drifting. Red from below at night, pink and grey once the sun gets to it.
// INSTANCE_CUSTOM = [where in the row it is 0..1, how big, a number of its own, how thick]
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float dawn = 0.0;
uniform vec3 way = vec3(0.86, 0.36, 0.36);        // where the wind takes it
uniform vec3 to_sun = vec3(0.96, 0.1, 0.26);
varying vec4 k;
varying float t;
varying vec3 look;
void vertex() {
	k = INSTANCE_CUSTOM;
	t = fract(k.x + TIME * 0.0042);
	vec3 o = MODEL_MATRIX[3].xyz + vec3(way.x * t * 330.0, 26.0 + 150.0 * pow(t, 0.72), way.z * t * 330.0);
	o += vec3(sin(k.z * 31.0 + t * 5.0), 0.4 * sin(k.z * 17.0 + t * 4.0), cos(k.z * 23.0 + t * 6.0)) * 26.0 * t;
	vec4 v = VIEW_MATRIX * vec4(o, 1.0);
	float size = k.y * mix(24.0, 118.0, sqrt(t));
	float a = k.z * 6.2832 + t * 0.7;
	v.xy += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
	VERTEX = v.xyz;
	look = normalize(o - CAMERA_POSITION_WORLD);
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.33 + k.z * 7.0).r * 0.62 + texture(noise_tex, UV * 1.1 + k.z * 3.0).g * 0.38;
	float a = smoothstep(1.0, 0.20, length(c) + (n - 0.5) * 1.1);
	a *= smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.55, 1.0, t)) * k.w;
	float below = exp(-t * 7.5);
	vec3 night = vec3(0.016, 0.018, 0.028) + vec3(1.10, 0.20, 0.035) * below * (0.35 + 0.9 * n);
	float sunny = clamp(0.5 + 0.5 * dot(look, normalize(to_sun)), 0.0, 1.0);
	vec3 lit = mix(vec3(0.20, 0.17, 0.23), vec3(1.05, 0.50, 0.36), clamp(0.30 + 0.75 * n - c.y * 0.12, 0.0, 1.0)) * (0.55 + 0.5 * sunny) + vec3(0.55, 0.10, 0.02) * below;
	ALBEDO = mix(night, lit, smoothstep(0.25, 0.95, dawn));
	ALPHA = clamp(a * 0.62, 0.0, 0.9);
}
"""

const STEAM := """
// Steam from pipes and cracks: cards that rise, grow and are gone. INSTANCE_CUSTOM = [when, how big, how fast, lamp light on it 0..1]
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float dawn = 0.0;
varying float a;
varying float lamp;
varying vec2 seed;
varying float deep;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = fract(TIME * c.z + c.x);
	float size = c.y * mix(0.45, 2.9, sqrt(t));
	vec3 o = MODEL_MATRIX[3].xyz + vec3(0.86 * t * t * 5.0, c.y * (0.4 + t * 6.5), 0.30 * t * t * 5.0) + vec3(sin(c.x * 50.0 + t * 5.0), 0.0, cos(c.x * 70.0 + t * 4.0)) * 0.30 * c.y * t;
	vec4 v = VIEW_MATRIX * vec4(o, 1.0);
	float r = c.x * 20.0 + t * 0.8;
	v.xy += mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy * size;
	VERTEX = v.xyz;
	deep = v.z;
	a = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.30, 1.0, t));
	lamp = c.w * (1.0 - 0.6 * t);
	seed = vec2(c.x * 7.0, c.x * 13.0);
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.32 + seed).r;
	float r = smoothstep(1.0, 0.15, length(c) + (n - 0.5) * 0.9);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((deep - v.z / v.w) / 1.4, 0.0, 1.0) * smoothstep(0.8, 3.5, -deep);
	vec3 night = vec3(0.050, 0.062, 0.088) + vec3(0.62, 0.34, 0.15) * lamp;
	vec3 light_ = vec3(0.78, 0.56, 0.52) + vec3(0.15, 0.08, 0.03) * lamp;
	ALBEDO = mix(night, light_, smoothstep(0.30, 1.0, dawn)) * (0.75 + 0.5 * n);
	ALPHA = r * a * soft * 0.36;
}
"""

const BEAM := """
// A searchlight's beam: a cone, UV.y = 0 at the lamp, 1 at its far end. It fades as the sky gets light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float dawn = 0.0;
uniform vec3 colour : source_color = vec3(0.80, 0.92, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = pow(face, 1.7) * (1.0 - smoothstep(0.20, 1.0, UV.y)) * mix(1.0, 0.22, smoothstep(0.0, 0.5, UV.y));
	float mist = texture(noise_tex, vec2(wp.x + wp.z, wp.y * 1.6) / 11.0 + vec2(TIME * 0.05, TIME * 0.012)).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) / 2.5, 0.0, 1.0);
	float close_ = smoothstep(0.6, 6.0, length(VERTEX));
	ALBEDO = colour * a * (0.55 + 0.9 * mist) * soft * close_ * 0.22 * (1.0 - smoothstep(0.35, 0.70, dawn));
}
"""

const SCREENS := """
// Screens: UV = 0..1 across the picture, UV2.x = which one. 0 the world with strings that meet in one place, 1 a radar, 2 the island from
// above, 3 lists that scroll, 4 curves, 5 rows of dots: his army.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
void fragment() {
	vec2 u = UV;
	int kind = int(UV2.x + 0.5);
	vec3 ink = vec3(0.10, 0.75, 0.62);
	vec3 c = vec3(0.006, 0.022, 0.026);
	float w = max(fwidth(u.y), 0.002);
	vec2 gr = abs(fract(u * vec2(12.0, 7.0)) - 0.5);
	c += ink * 0.05 * (1.0 - smoothstep(0.0, 0.05, 0.5 - max(gr.x, gr.y)));
	if (kind == 0) {
		float land = smoothstep(0.53, 0.55, texture(noise_tex, u * vec2(0.55, 0.34) + 0.13).r * 0.8 + texture(noise_tex, u * 1.7).g * 0.2);
		c += ink * land * 0.22;
		vec2 to = vec2(0.61, 0.30);
		vec2 pins[5] = { vec2(0.42, 0.30), vec2(0.46, 0.66), vec2(0.56, 0.52), vec2(0.20, 0.60), vec2(0.86, 0.56) };
		for (int k = 0; k < 5; k++) {
			float d = seg(u, pins[k], to);
			c += vec3(1.0, 0.16, 0.06) * (1.0 - smoothstep(0.0, 0.005 + w, d)) * 0.9;
			c += vec3(1.0, 0.30, 0.10) * (1.0 - smoothstep(0.006, 0.012 + w, length((u - pins[k]) * vec2(1.6, 1.0))));
		}
		float ping = fract(TIME * 0.5);
		c += vec3(1.0, 0.40, 0.12) * (1.0 - smoothstep(0.004, 0.010 + w, abs(length((u - to) * vec2(1.6, 1.0)) - ping * 0.12))) * (1.0 - ping);
	} else if (kind == 1) {
		vec2 p = (u - 0.5) * vec2(1.6, 1.0);
		float r = length(p);
		float a = atan(p.y, p.x);
		float sweep = fract(a / 6.2832 - TIME * 0.22);
		float rings = 1.0 - smoothstep(0.0, 0.006 + w, abs(fract(r * 6.0) - 0.5) / 6.0);
		c += ink * (rings * 0.25 + pow(sweep, 7.0) * 0.55) * step(r, 0.46);
		for (int k = 0; k < 6; k++) {
			vec2 b = vec2(h1(vec2(float(k), 2.0)) - 0.5, h1(vec2(float(k), 5.0)) - 0.5) * 0.8;
			b += vec2(sin(TIME * 0.05 + float(k)), cos(TIME * 0.04 + float(k) * 2.0)) * 0.03;
			c += vec3(1.0, 0.45, 0.10) * (1.0 - smoothstep(0.008, 0.016 + w, length(p - b))) * (0.3 + 0.7 * sweep * sweep);
		}
	} else if (kind == 2) {
		float h = texture(noise_tex, u * 0.7 + 0.3).r * 0.5 + (1.0 - length((u - vec2(0.42, 0.62)) * vec2(1.5, 1.0)) * 1.6) * 0.8;
		float lines = 1.0 - smoothstep(0.0, 0.10, abs(fract(h * 11.0) - 0.5) / max(fwidth(h * 11.0), 0.02) * 0.10);
		c += ink * lines * 0.5 * smoothstep(0.10, 0.14, h);
		c += vec3(1.0, 0.22, 0.08) * (1.0 - smoothstep(0.012, 0.020 + w, length((u - vec2(0.44, 0.40)) * vec2(1.6, 1.0)))) * (0.6 + 0.4 * sin(TIME * 4.0));
	} else if (kind == 3) {
		vec2 q = vec2(u.x, u.y + floor(TIME * 1.5) / 18.0) * vec2(34.0, 18.0);
		float ln = h1(vec2(floor(q.y), 3.0));
		float on = step(0.35, h1(floor(q))) * step(q.x / 34.0, 0.25 + 0.7 * ln) * step(0.25, fract(q.y)) * step(0.2, fract(q.x));
		c += (ln > 0.85 ? vec3(1.0, 0.34, 0.10) : ink) * on * 0.6;
	} else if (kind == 4) {
		for (int k = 0; k < 3; k++) {
			float f = float(k);
			float y = 0.25 + 0.25 * f + 0.10 * sin(u.x * (9.0 + 4.0 * f) + TIME * (1.0 + 0.4 * f)) * sin(u.x * 3.0 - TIME * 0.6 + f);
			c += mix(ink, vec3(1.0, 0.5, 0.12), f * 0.5) * (1.0 - smoothstep(0.004, 0.012 + w, abs(u.y - y)));
		}
	} else {
		vec2 q = u * vec2(26.0, 14.0);
		vec2 id = floor(q);
		float on = 1.0 - smoothstep(0.24, 0.34, length(fract(q) - 0.5));
		float busy = step(h1(id), 0.72 + 0.2 * sin(TIME * 0.3 + id.y));
		c += mix(ink * 0.25, vec3(1.0, 0.18, 0.06), busy) * on * 0.7;
	}
	c *= 0.90 + 0.10 * sin(UV.y * 420.0);
	float rim = min(min(u.x, 1.0 - u.x) * 1.6, min(u.y, 1.0 - u.y));
	c *= smoothstep(0.0, 0.02, rim);
	ALBEDO = c * 1.9;
}
"""

const BIRDS := """
// Terns round their cliffs: each flies its own ring, flaps for a while and glides for a while. INSTANCE_CUSTOM = four numbers of its own.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled, skip_vertex_transform;
varying vec3 c;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	float r = 9.0 + 26.0 * k.x;
	float v = (0.16 + 0.12 * k.y) * (k.z > 0.5 ? 1.0 : -1.0);
	float t = TIME * v + k.w * 6.2832;
	vec3 at = vec3(cos(t) * r, 3.0 * sin(t * 1.7 + k.x * 9.0), sin(t) * r * (0.6 + 0.5 * k.y));
	vec3 to = normalize(vec3(-sin(t) * r, 0.0, cos(t) * r * (0.6 + 0.5 * k.y)) * sign(v));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 up = cross(to, side);
	float lean = 0.45 * sign(v);
	vec3 s2 = side * cos(lean) + up * sin(lean);
	vec3 u2 = up * cos(lean) - side * sin(lean);
	vec3 p = VERTEX;
	float beat = smoothstep(-0.2, 0.5, sin(TIME * 0.6 + k.x * 40.0));
	p.y += abs(p.x) * (0.18 + 0.75 * beat * sin(TIME * (13.0 + 4.0 * k.y) + k.z * 30.0));
	mat3 turn = mat3(s2, u2, -to);
	vec3 w = MODEL_MATRIX[3].xyz + at + turn * p;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(turn * NORMAL, 0.0)).xyz);
	c = COLOR.rgb;
}
void fragment() {
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""
