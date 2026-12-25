extends RefCounted
## The materials only level 11 has. Everything solid uses the snowy version of the kit's shader (place_avalanche_look.gd outdoor()).
##   paper(lit)     windows: a lattice of paper above, glass below; warm light behind the paper (instance uniform `floors`: where the
##                  house's floors are, so the paper starts at the same height on each)
##   peaks()        the mountains all round: blue shade, the first pink sun on top. No fog on them: `haze` 0..1 says how far they fade
##   streaks()      snow that streams past the train (a MultiMesh; uniforms gone, speed, eye, strong, dark)
##   puff(c)        soft clouds of steam and smoke for particles            spring()   the hot spring's water

const Look := preload("res://scripts/battle/look.gd")
const SUN := Vector3(0.865, 0.19, 0.465)         # where the sun stands (light_train.gd): low in the east-south-east

static var _made := {}


static func _shader(key: String, code: String) -> ShaderMaterial:
	if not _made.has(key):
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		if code.contains("noise_tex"):
			m.set_shader_parameter("noise_tex", Look.noise_texture())
		_made[key] = m
	return _made[key]


static func paper(lit: bool) -> ShaderMaterial:
	if not _made.has("paper_lit"):
		_made["paper_lit"] = _shader("paper", PAPER_CODE).duplicate()
		(_made["paper_lit"] as ShaderMaterial).set_shader_parameter("lit", 1.0)
	return _made["paper_lit"] if lit else _shader("paper", PAPER_CODE)


static func peaks() -> ShaderMaterial:
	return _shader("peaks", PEAK_CODE)


static func streaks() -> ShaderMaterial:
	return _shader("streaks", STREAK_CODE)


static func spring() -> ShaderMaterial:
	return _shader("spring", SPRING_CODE)


static func puff(c: Color, near := 0.6) -> StandardMaterial3D:
	var key := "puff%s" % c.to_html()
	if not _made.has(key):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = c
		m.albedo_texture = t
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.disable_receive_shadows = true
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = near
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # never a white wall right in front of your eyes
		m.distance_fade_min_distance = 0.4
		m.distance_fade_max_distance = 3.0
		_made[key] = m
	return _made[key]


## A cloud that keeps rising from a spot: how many puffs, how long they live, where they go, how big they get.
static func steam(n: int, life: float, box: Vector3, v: Vector3, size: float, c: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.direction = v.normalized() if v.length() > 0.001 else Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = v.length() * 0.75
	m.initial_velocity_max = v.length() * 1.25
	m.gravity = Vector3.ZERO
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.7
	m.scale_max = 1.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	m.scale_curve = st
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = puff(c)
	p.draw_pass_1 = q
	var r := life * v.length() * 1.3 + size + box.length()
	p.visibility_aabb = AABB(Vector3(-r, -size, -r), Vector3(r * 2.0, r + size * 2.0, r * 2.0))
	return p


const PAPER_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float lit = 0.0;
instance uniform vec2 floors = vec2(0.0, 2.9);
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float h = mod(op.y - floors.x, floors.y);
	float u = op.x + op.z;
	vec4 a = texture(noise_tex, vec2(u, op.y) / 0.9);
	vec4 b = texture(noise_tex, vec2(u, op.y) / 3.1);
	float fw = fwidth(u) + fwidth(op.y);
	float paper = smoothstep(1.44 - fw, 1.44 + fw, h);
	vec2 q = abs(fract(vec2(u / 0.27, (h - 1.44) / 0.255)) - 0.5);
	float bar = max(smoothstep(0.455 - fw * 2.0, 0.465 + fw * 2.0, q.x), smoothstep(0.45 - fw * 2.0, 0.46 + fw * 2.0, q.y)) * paper * (1.0 - smoothstep(0.03, 0.10, fw));
	float rail = (1.0 - smoothstep(0.022, 0.028 + fw, abs(h - 1.44)));
	bar = max(bar, rail);
	float frost = smoothstep(0.52, 0.80, a.r * 0.45 + a.b * 0.25 + b.r * 0.35) * (1.0 - paper);
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	float far = smoothstep(18.0, 60.0, length(VERTEX)) * (FRONT_FACING ? 1.0 : 0.0);
	vec3 sheet = vec3(0.70, 0.64, 0.53) * (0.90 + 0.16 * a.g);
	vec3 col = mix(mix(vec3(0.09, 0.12, 0.14), vec3(0.72, 0.78, 0.84), frost * 0.8), sheet, paper);
	ALBEDO = mix(col, vec3(0.045, 0.030, 0.020), bar);
	ROUGHNESS = mix(0.06 + 0.5 * frost, 0.95, max(paper, bar));
	SPECULAR = mix(0.6, 0.2, paper);
	vec3 warm = vec3(1.0, 0.54, 0.21) * lit * (FRONT_FACING ? 1.0 : 0.16);
	EMISSION = warm * (1.0 - bar) * (paper * (0.62 + 0.30 * b.g + 0.35 * far) + (1.0 - paper) * (0.10 + 0.55 * far));
	ALPHA = clamp(max(max(paper * 0.97, bar), 0.12 + 0.45 * frost + 0.5 * f + 0.75 * far), 0.0, 1.0);
}
"""

const PEAK_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, fog_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun = vec3(0.865, 0.19, 0.465);
uniform vec3 pink : source_color = vec3(1.0, 0.63, 0.52);
uniform vec3 shade : source_color = vec3(0.36, 0.47, 0.71);
uniform vec3 far_away : source_color = vec3(0.80, 0.77, 0.82);
uniform float haze = 0.25;
uniform float foot = -60.0;           // below this height everything lies in the mist
uniform float top = 620.0;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	vec4 a = texture(noise_tex, vec2(op.x + op.z * 0.6, op.y + op.z * 0.5) / 310.0);
	vec4 b = texture(noise_tex, vec2(op.x - op.z * 0.4, op.y * 1.4 + op.x * 0.3) / 74.0);
	vec4 c = texture(noise_tex, vec2(op.z - op.x * 0.7, op.y * 1.7) / 131.0);
	n = normalize(n + vec3(a.r - 0.5, 0.0, a.g - 0.5) * 0.45 + vec3(b.r - 0.5, 0.0, b.g - 0.5) * 0.22);
	float snow = smoothstep(0.42, 0.62, n.y + (a.b - 0.5) * 0.5 + (b.r - 0.5) * 0.4);
	float up = smoothstep(foot, top, op.y);
	float day = smoothstep(0.0, 0.62, dot(n, normalize(sun)) + (c.r - 0.5) * 0.12) * smoothstep(0.08, 0.50, up + (a.g - 0.5) * 0.16);
	vec3 lit_ = mix(vec3(0.42, 0.24, 0.22), pink, 0.35 + 0.65 * snow);
	vec3 dim_ = mix(shade * 0.42, shade, 0.30 + 0.70 * snow);
	vec3 col = mix(dim_, lit_, day);
	float mist = clamp(haze + (1.0 - smoothstep(0.0, 0.48, up)) * (0.50 + 0.35 * haze), 0.0, 1.0);
	ALBEDO = mix(col, far_away, mist);
}
"""

const STREAK_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float gone = 0.0;             // how many metres of the world have gone by
uniform float speed = 0.0;
uniform vec3 eye = vec3(0.0);         // the camera, seen from the middle of the train
uniform float strong = 1.0;
uniform vec4 dark = vec4(9999.0);     // two tunnels: from z to z, from z to z
uniform vec4 open_ = vec4(9999.0);    // the two wagons without a roof
uniform float roof = 4.12;
varying float a;
const vec3 BOX = vec3(34.0, 15.0, 64.0);
void vertex() {
	vec3 q = INSTANCE_CUSTOM.xyz;
	float r = INSTANCE_CUSTOM.w;
	vec3 p = q * BOX;
	p.z += gone * (0.94 + 0.10 * r);
	p.y -= TIME * (1.1 + r);
	p.x += sin(TIME * (0.6 + r) + q.z * 40.0) * 0.6;
	p = mod(p - eye + BOX * 0.5, BOX) - BOX * 0.5 + eye;
	vec3 to = p - eye;
	float d = length(to);
	vec3 dir = normalize(vec3(0.0, -(1.1 + r), speed + 0.01));
	vec3 side = normalize(cross(dir, to));
	float len = clamp(speed * 0.030, 0.012, 0.62) * (0.6 + 0.8 * r);
	float w = (0.010 + 0.010 * r) * (1.0 + d * 0.05);
	VERTEX = p + side * VERTEX.x * w + dir * VERTEX.y * max(len, w);
	a = strong * smoothstep(31.0, 12.0, d) * smoothstep(0.9, 2.4, d) * (0.35 + 0.45 * r);
	bool gap = (p.z > open_.x && p.z < open_.y) || (p.z > open_.z && p.z < open_.w);
	if (abs(p.x) < 1.72 && p.y < roof && p.y > 0.3 && !gap) { a = 0.0; }
	if ((p.z > dark.x && p.z < dark.y) || (p.z > dark.z && p.z < dark.w)) { a = 0.0; }
	if (a < 0.004) { VERTEX = vec3(0.0, -400.0, 0.0); }
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.90, 0.92, 0.97);
	ALPHA = a * (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
}
"""

const SPRING_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec2 t = vec2(TIME * 0.021, TIME * 0.013);
	vec4 a = texture(noise_tex, op.xz / 3.1 + t);
	vec4 b = texture(noise_tex, op.xz / 1.3 - t * 1.7);
	vec4 c = texture(noise_tex, op.xz / 9.0 + 0.4);
	ALBEDO = mix(vec3(0.075, 0.215, 0.230), vec3(0.25, 0.44, 0.44), c.r * 0.6 + a.r * 0.3);
	vec3 n = normalize(vec3((a.g - 0.5) * 0.22 + (b.r - 0.5) * 0.16, 1.0, (a.r - 0.5) * 0.22 + (b.g - 0.5) * 0.16));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.07;
	SPECULAR = 0.55;
}
"""
