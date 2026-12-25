extends RefCounted
## The materials only Canyon Road has. They grow out of town_kit.gd's one shader and add four kinds:
##   44 the canyon's rock: swirling layers of red, pink and gold, dark streaks where the rain runs down
##   45 the same stone carved smooth: the cliff's front, pillars, rooms
##   46 sand: COLOR.r bare rock, .g how far beside the middle of the road (0.5 = on it, 8 m each way), .b close to a wall
## and boulders (kind 15) are made of the same rock.
##   outdoor()   everything under the sky
##   inside(c)   rooms in the rock: the lamps (UV.y) shine in the colour c
## UV.x is how much sky a spot sees, UV.y how much light the sunlit walls throw back at it (outdoor) or its lamps give (inside).

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")

const ROCK := Color(0.5, 0.5, 0.5, 44 / 255.0)
const CARVED := Color(0.5, 0.5, 0.5, 45 / 255.0)
const PALE := Color(0.62, 0.60, 0.58, 45 / 255.0)
const DEEP := Color(0.40, 0.37, 0.36, 45 / 255.0)

static var _made := {}


static func outdoor() -> ShaderMaterial:
	if not _made.has("outdoor"):
		var m := _kit_like()
		m.set_shader_parameter("warm", Color(1.0, 0.60, 0.36))
		m.set_shader_parameter("warm_energy", 1.15)
		_made["outdoor"] = m
	return _made["outdoor"]


## The wind the game gives the kit's own material blows here too: awnings and rugs on their lines move with the rest, and
## flap when the storm comes (place_canyon.gd asks for it now and then).
static func same_wind() -> void:
	var b: Variant = Kit.material().get_shader_parameter("breeze")
	if b is Vector3:
		outdoor().set_shader_parameter("breeze", b)


static func inside(c: Color) -> ShaderMaterial:
	var key := "inside" + c.to_html()
	if not _made.has(key):
		var m := _kit_like()
		m.set_shader_parameter("warm", c)
		m.set_shader_parameter("warm_energy", 1.10)
		m.set_shader_parameter("indoors", 1.0)
		_made[key] = m
	return _made[key]


static func _kit_like() -> ShaderMaterial:
	if not _made.has("shader"):
		var mark := "\tvec3 bump = normalize("
		var code := Kit.SURFACE_CODE.replace(mark, STONE_CODE + mark).replace("void fragment() {", LAYER_CODE + "void fragment() {").replace("uniform float glow_energy", "uniform float indoors = 0.0;\nuniform float glow_energy")
		if not code.contains("indoors = 0.0") or not code.contains("float canyon"):
			push_warning("Canyon Road: town_kit.gd's shader has changed, the rock has lost its layers")
		var sh := Shader.new()
		sh.code = code
		_made["shader"] = sh
	var m := ShaderMaterial.new()
	m.shader = _made["shader"]
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	return m


const LAYER_CODE := """
// The colour of the layer at t (metres up through the layers).
vec3 layer(float t, sampler2D no) {
	float a = texture(no, vec2(t * 0.027, 0.31)).r;
	float b = texture(no, vec2(t * 0.092, 0.77)).r;
	float c = texture(no, vec2(t * 0.62, 0.13)).g;
	float d = texture(no, vec2(t * 0.24, 0.53)).r;
	vec3 k = mix(vec3(0.330, 0.105, 0.058), vec3(0.500, 0.215, 0.130), smoothstep(0.34, 0.62, a));
	k = mix(k, vec3(0.565, 0.305, 0.140), smoothstep(0.50, 0.66, b) * 0.85);
	k = mix(k, vec3(0.610, 0.420, 0.275), smoothstep(0.60, 0.70, d) * 0.62);
	k = mix(k, vec3(0.210, 0.070, 0.055), smoothstep(0.38, 0.30, d) * 0.55);
	return k * (0.80 + 0.40 * c);
}

// How far up through the layers a spot is: they wave, fold and swirl.
float fold(vec3 p, sampler2D no) {
	float w1 = textureLod(no, p.xz / 97.0 + 0.2, 3.0).r;                    // (blurred: long, soft folds, no blots)
	float w2 = textureLod(no, vec2(p.x * 0.66 + p.z * 0.75, p.y * 0.22) / 39.0, 2.6).r;
	float w3 = textureLod(no, vec2(p.x * 0.8 - p.z * 0.6, p.y * 0.45) / 10.5 + 0.5, 2.0).r;
	float w4 = texture(no, vec2(p.x + p.z * 0.9, p.y * 1.6) / 3.1 + 0.8).r;
	return p.y + p.x * 0.07 - p.z * 0.04 + (w1 - 0.5) * 15.0 + (w2 - 0.5) * 5.0 + (w3 - 0.5) * 1.5 + (w4 - 0.5) * 0.30;
}

"""

const STONE_CODE := """
	float canyon = 0.0;
	if (kind == 44 || kind == 15) {
		canyon = 1.0;
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		float t = fold(op, noise_tex);
		col = layer(t, noise_tex);
		vec2 pa = vec2(op.z, t);
		vec2 pb = vec2(op.x, t);
		vec4 da = texture(noise_tex, vec2(pa.x / 2.7, pa.y / 1.05));
		vec4 db = texture(noise_tex, vec2(pb.x / 2.7, pb.y / 1.05));
		vec4 dc = texture(noise_tex, op.xz / 2.1);
		vec4 d = da * w.x + db * w.z + dc * w.y;
		col *= 0.66 + 0.46 * d.r + 0.26 * d.g;
		vec2 ledge = vec2(texture(noise_tex, vec2(pa.x / 9.0, pa.y / 1.9) + 0.4).a, texture(noise_tex, vec2(pb.x / 9.0, pb.y / 1.9) + 0.4).a);
		col *= 1.0 - 0.52 * (1.0 - smoothstep(0.0, 0.055, ledge.x * w.x + ledge.y * w.z + w.y)) * (1.0 - smoothstep(0.03, 0.12, fw));      // cracks between the layers
		vec2 s1 = (texture(normal_tex, vec2(pa.x / 3.7, pa.y / 1.25)).ba - 0.5) * w.x + (texture(normal_tex, vec2(pb.x / 3.7, pb.y / 1.25)).ba - 0.5) * w.z;
		vec2 s2 = (texture(normal_tex, vec2(pa.x / 0.92, pa.y / 0.47)).ba - 0.5) * w.x + (texture(normal_tex, vec2(pb.x / 0.92, pb.y / 0.47)).ba - 0.5) * w.z;
		vec2 s3 = (texture(normal_tex, op.xz / 1.7).ba - 0.5) * w.y;
		float near_ = 1.0 - smoothstep(0.004, 0.03, fw);
		slope = s1 * 1.45 + s2 * 1.0 * near_ + s3 * 0.9;
		// hollows the wind has eaten out, here and there
		float pit = smoothstep(0.66, 0.80, 1.0 - (da.b * w.x + db.b * w.z)) * smoothstep(0.52, 0.66, texture(noise_tex, vec2(op.x + op.z, op.y) / 19.0 + 0.1).g) * (1.0 - w.y);
		col *= 1.0 - 0.45 * pit;
		// the rain's dark streaks come down from the top
		float run = textureLod(noise_tex, vec2(op.x / 11.0 + op.y * 0.006, op.y / 90.0), 2.2).r * w.z + textureLod(noise_tex, vec2(op.z / 11.0 - op.y * 0.006, op.y / 90.0) + 0.4, 2.2).r * w.x;
		run = smoothstep(0.50, 0.70, run + (UV.x - 0.75) * 0.20) * smoothstep(0.45, 0.95, UV.x) * (1.0 - w.y);
		col = mix(col, col * vec3(0.36, 0.30, 0.30), run * 0.70);
		// sand lies on whatever is level enough
		float dust = smoothstep(0.55, 0.85, n.y + (d.r - 0.5) * 0.3);
		col = mix(col, vec3(0.430, 0.240, 0.128) * (0.85 + 0.3 * dc.g), dust * 0.75);
		if (kind == 15) {
			col *= base / 0.20;
			col = mix(col, vec3(0.400, 0.205, 0.128) * (0.72 + 0.5 * d.r), indoors * 0.55);              // (a room full of it would make you dizzy)
		}
		rough = 0.94;
		spec = 0.22;
	} else if (kind == 45) {
		canyon = 1.0;
		float t = fold(op, noise_tex);
		vec3 lay = layer(t, noise_tex);
		col = mix(vec3(0.470, 0.250, 0.155), lay, mix(0.42, 0.26, indoors)) * (base / 0.214);
		vec4 m1 = texture(noise_tex, uv / 1.9);
		vec4 m2 = texture(noise_tex, uv / 0.43 + 0.3);
		col *= 0.80 + 0.26 * m1.r + 0.16 * m2.g;
		float near_ = 1.0 - smoothstep(0.003, 0.014, fw);
		float cut = sin((uv.x * 0.8 + uv.y) * 95.0 + (m1.r - 0.5) * 22.0) * smoothstep(0.35, 0.6, m1.g);      // the chisel's marks
		slope = vec2(cut * 0.10, cut * 0.12) * near_ + (texture(normal_tex, uv / 1.5).ba - 0.5) * 0.55 + (texture(normal_tex, uv / 5.0).rg - 0.5) * 0.35;
		float wornaway = smoothstep(0.60, 0.72, n3.r * 0.6 + m1.r * 0.4);
		col = mix(col, lay * 0.9, wornaway * mix(0.55, 0.25, indoors));
		slope += (texture(normal_tex, uv / 0.8).ba - 0.5) * wornaway * 0.8;
		float run = textureLod(noise_tex, vec2(uv.x / 8.0, uv.y / 60.0) + 0.21, 1.8).r;
		col *= 1.0 - 0.30 * smoothstep(0.52, 0.76, run) * wall * (1.0 - indoors);
		rough = 0.90;
		spec = 0.25;
	} else if (kind == 46) {
		canyon = 1.0;
		vec2 u = op.xz;
		vec4 a = texture(noise_tex, u / 13.0);
		vec4 b = texture(noise_tex, u / 2.9 + 0.2);
		vec4 c = texture(noise_tex, u / 0.52 + 0.6);
		col = mix(vec3(0.365, 0.182, 0.092), vec3(0.490, 0.290, 0.158), a.r * 0.65 + b.r * 0.35) * (0.86 + 0.20 * b.g + 0.12 * (c.g - 0.5));
		float bare = clamp(COLOR.r, 0.0, 1.0);
		float foot = clamp(COLOR.b, 0.0, 1.0);
		float lay_on = smoothstep(0.44, 0.60, b.r * 0.45 + a.g * 0.35 + texture(noise_tex, u / 6.3 + 0.7).r * 0.25 + foot * 0.25 - bare * 0.05);
		float sandy = mix(1.0, lay_on, bare);
		float rp = (u.x * 0.55 + u.y * 0.83) * 8.5 + (a.g - 0.5) * 26.0 + (b.r - 0.5) * 5.0;
		float quiet = smoothstep(0.42, 0.62, texture(noise_tex, u / 21.0 + 0.4).r) * (1.0 - smoothstep(0.02, 0.09, fw));
		float l = (COLOR.g - 0.5) * 16.0;
		float on_ = 1.0 - smoothstep(4.0, 6.5, abs(l));
		float rut = exp(-pow((abs(l) - 0.95) / 0.27, 2.0)) * on_ * (0.55 + 0.6 * b.r);
		quiet *= 1.0 - on_ * 0.85;
		slope = vec2(cos(rp) * 0.18, cos(rp) * 0.27) * quiet + (texture(normal_tex, u / 1.9).rg - 0.5) * 0.42 + (c.rg - 0.5) * 0.10;
		slope += (texture(normal_tex, u / 0.6).rg - 0.5) * 0.5 * rut;
		col *= 1.0 + sin(rp) * 0.05 * quiet;
		col *= 1.0 - 0.26 * rut;
		float peb = smoothstep(0.83, 0.91, 1.0 - texture(noise_tex, u / 1.35 + b.rg * 0.1).b) * smoothstep(0.40, 0.60, a.b * 0.4 + foot * 0.45 + b.g * 0.3) * (1.0 - smoothstep(0.012, 0.05, fw));
		col = mix(col, layer(op.x * 1.7 + op.z * 2.3, noise_tex) * 0.75, peb * 0.75);
		vec3 slab = layer(op.y * 1.0 + (texture(noise_tex, u / 47.0).r - 0.5) * 52.0 + (b.r - 0.5) * 3.0, noise_tex) * (0.74 + 0.36 * b.g + 0.16 * c.r);
		slab = mix(slab, vec3(0.430, 0.225, 0.130) * (0.74 + 0.4 * b.g + 0.16 * c.r), 0.58);
		slab = mix(slab, slab * 0.5, (1.0 - smoothstep(0.0, 0.022, texture(noise_tex, u / 5.7 + 0.35).a)) * 0.8);
		float steep = 1.0 - smoothstep(0.62, 0.86, n.y);                    // a bank of rock
		sandy *= 1.0 - steep;
		slab = mix(slab, layer(fold(op, noise_tex), noise_tex) * (0.70 + 0.5 * b.g), steep);
		col = mix(slab * 0.86, col, sandy);
		slope = mix((texture(normal_tex, u / 2.6).ba - 0.5) * 1.1 + (texture(normal_tex, u / 0.8).ba - 0.5) * 0.4, slope, sandy);
		rough = 0.96;
		spec = 0.2;
	} else if (kind == 5 && indoors > 0.5) {
		col = base * (0.80 + 0.26 * n1.r + 0.14 * (n2.g - 0.5)) * vec3(1.42, 1.02, 0.72);
		vec2 fl = abs(fract(uv / 1.6) - 0.5) * 1.6;                          // slabs, and sand trodden in from outside
		float seam = (1.0 - smoothstep(0.004, 0.014 + fw, 0.8 - max(fl.x, fl.y))) * (1.0 - smoothstep(0.02, 0.09, fw)) * step(0.7, n.y);
		col *= 1.0 - 0.42 * seam;
		col = mix(col, vec3(0.420, 0.240, 0.132), smoothstep(0.36, 0.72, textureLod(noise_tex, uv / 9.0 + 0.3, 1.5).r * 0.75 + n1.r * 0.25) * step(0.7, n.y) * 0.42);
		slope = (texture(normal_tex, uv / 0.8).rg - 0.5) * 0.30;
		rough = 0.88;
	}
"""
