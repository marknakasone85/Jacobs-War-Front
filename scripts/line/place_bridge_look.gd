extends RefCounted
## How Monsoon Bridge looks (level 10): ground that has been rained on for a week, rice fields like mirrors with rings in them,
## a fast brown river, curtains of water off every roof, green hills behind sheets of mist. The mask of place_bridge_ground.gd says
## what is where.

const Look := preload("res://scripts/battle/look.gd")
const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/place_bridge_ground.gd")

static var _made := {}


static func _shader(key: String, code: String) -> Shader:
	if not _made.has(key):
		var sh := Shader.new()
		sh.code = code
		_made[key] = sh
	return _made[key]


static func floor_material(g: Ground) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("floor", FLOOR.replace("//RINGS", RINGS))
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(g.mask))
	m.set_shader_parameter("mask_rect", Vector4(g.wx(g.OX), g.wz(g.OY), float(g._mw), float(g._mh)))
	m.set_shader_parameter("flat_part", Ground.FLAT)
	return m


static func far_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("far", HILLS)
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	return m


static func river_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("river", RIVER.replace("//RINGS", RINGS))
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	return m


static func drip_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("drip", DRIPS)
	return m


static func mist_material(thick: float, seed_: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader("mist", MIST)
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("thick", thick)
	m.set_shader_parameter("seed", seed_)
	return m


## The river as a net: UV.x = -1 .. 1 from bank to bank, UV.y = metres downstream, COLOR.r = how white it is here.
static func river_mesh(g: Ground) -> ArrayMesh:
	var bed: Dictionary = g.river
	var pts: PackedVector2Array = bed["pts"]
	var hs: PackedFloat32Array = bed["hs"]
	var ws: PackedFloat32Array = bed["ws"]
	var rows := []                                                   # [middle, bed's height, width, metres downstream]
	var s := 0.0
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var near := maxf(a.y, b.y) > -50.0 and minf(a.y, b.y) < 260.0
		var m := maxi(1, roundi(a.distance_to(b) / (2.4 if near else 14.0)))
		for q in m + (1 if k == pts.size() - 1 else 0):
			var t := float(q) / m
			rows.append([a.lerp(b, t), lerpf(hs[k - 1], hs[k], t), lerpf(ws[k - 1], ws[k], t), s + a.distance_to(b) * t])
		s += a.distance_to(b)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var cols := 20
	for k in rows.size():
		var d := ((rows[mini(k + 1, rows.size() - 1)][0] as Vector2) - (rows[maxi(k - 1, 0)][0] as Vector2)).normalized()
		var side := Vector2(-d.y, d.x)
		var h: float = rows[k][1]
		var hw: float = float(rows[k][2]) * 0.5 - h / float(bed["side"]) + 2.6
		var white := clampf((h + 2.2) / 1.6, 0.0, 1.0)
		for q in cols + 1:
			var u := q * 2.0 / cols - 1.0
			var p: Vector2 = (rows[k][0] as Vector2) + side * hw * u
			v.append(g.W(p.x, p.y, 0.0))
			uv.append(Vector2(u, rows[k][3]))
			c.append(Color(white, 0, 0, 1))
		if k > 0:
			for q in cols:
				var i := (k - 1) * (cols + 1) + q
				idx.append_array(PackedInt32Array([i, i + cols + 1, i + 1, i + 1, i + cols + 1, i + cols + 2]))
	if (v[idx[2]] - v[idx[0]]).cross(v[idx[1]] - v[idx[0]]).y < 0.0:      # seen from above, whatever way it winds
		for k in range(0, idx.size(), 3):
			var sw := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = sw
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## Water running off the edges of roofs: list = [[a, b, how far it falls], ...] (a to b: the edge).
static func drip_mesh(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for e: Array in list:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var dn := Vector3(0, -float(e[2]), 0)
		var i := v.size()
		var x0 := a.x * 3.1 + a.z * 1.7
		v.append_array(PackedVector3Array([a, b, b + dn, a + dn]))
		uv.append_array(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + a.distance_to(b), 0), Vector2(x0 + a.distance_to(b), e[2]), Vector2(x0, e[2])]))
		idx.append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	if not idx.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## Rings where drops fall (slopes for the normal).
const RINGS := """
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 rings(vec2 uv, float t0) {
	vec2 ring = vec2(0.0);
	for (int l = 0; l < 2; l++) {
		vec2 q = uv * (2.4 + 1.5 * float(l)) + float(l) * 7.3;
		vec2 id = floor(q);
		float t = fract(t0 * (0.8 + 0.35 * h2(id + 2.0)) + h2(id));
		vec2 c = fract(q) - 0.5 - (vec2(h2(id + 4.0), h2(id + 9.0)) - 0.5) * 0.4;
		float r = length(c);
		float w = sin((r - t * 0.42) * 70.0) * smoothstep(0.09, 0.0, abs(r - t * 0.42)) * (1.0 - t);
		ring += c / max(r, 0.001) * w;
	}
	return ring;
}
"""

const FLOOR := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // fbm, fine, cells, cell edges
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // slopes: fine, rock
uniform sampler2D mask_tex : filter_linear, repeat_disable;                      // bare, trodden, rice, open
uniform vec4 mask_rect;
uniform float flat_part = 0.7;

varying vec3 op;
varying vec3 on;
varying float terrace;
//RINGS

void vertex() {
	op = VERTEX;
	on = NORMAL;
	terrace = UV.x;
}

void fragment() {
	vec3 n = normalize(on);
	vec2 uv = op.xz;
	float fw = max(length(vec2(dFdx(uv.x), dFdy(uv.x))), length(vec2(dFdx(uv.y), dFdy(uv.y))));
	vec4 n1 = texture(noise_tex, uv / 3.7);
	vec4 n2 = texture(noise_tex, uv / 0.83 + 0.3);
	vec4 n3 = texture(noise_tex, uv / 13.0 + 0.6);
	vec4 n4 = texture(noise_tex, uv / 43.0 + 0.2);
	vec4 m = texture(mask_tex, vec2((uv.x - mask_rect.x) / mask_rect.z, (mask_rect.y - uv.y) / mask_rect.w));
	float ragged = (n1.r - 0.5) * 0.7 + (n2.g - 0.5) * 0.35;

	// grass that has never been so green
	float blades = texture(noise_tex, vec2(uv.x * 0.62 + uv.y * 0.22, uv.y * 2.1 - uv.x * 0.4)).g;
	vec3 lush = mix(vec3(0.050, 0.110, 0.016), vec3(0.150, 0.235, 0.040), n3.r * 0.55 + n1.r * 0.25 + n4.r * 0.2);
	lush *= 0.55 + 0.45 * n2.g + 0.45 * blades;
	vec3 col = lush;
	vec2 slope = (n2.rg - 0.5) * 0.32 + (texture(normal_tex, uv / 1.7).rg - 0.5) * 0.4;
	float rough = 0.72;
	float spec = 0.35;
	float ao = 1.0;
	float pud = 0.0;
	vec3 earth = mix(vec3(0.120, 0.070, 0.036), vec3(0.235, 0.148, 0.080), n1.r * 0.5 + n3.r * 0.5) * (0.70 + 0.5 * n2.g);
	col = mix(col, earth * 0.9, smoothstep(0.60, 0.74, n1.g * 0.5 + n3.g * 0.5) * 0.6);

	// under the trees: dark wet leaves
	float wood = 1.0 - smoothstep(0.35, 0.65, m.a + ragged * 0.6);
	vec3 litter = mix(vec3(0.040, 0.036, 0.012), vec3(0.130, 0.105, 0.036), n2.g * 0.6 + n1.g * 0.4) * (0.7 + 0.5 * n1.r);
	col = mix(col, mix(litter, lush * 0.55, smoothstep(0.42, 0.62, n3.g)), wood * 0.9);

	// a trodden path
	float path = smoothstep(0.30, 0.62, m.g + ragged * 0.4);
	col = mix(col, earth * 1.08, path * 0.92);
	// roads and yards: mud with the marks of wheels and feet
	float bare = smoothstep(0.34, 0.60, m.r + ragged * 0.6 * (1.0 - abs(m.r * 2.0 - 1.0) * 0.5));
	vec3 mud = mix(vec3(0.125, 0.076, 0.042), vec3(0.250, 0.165, 0.098), n1.r * 0.5 + n3.r * 0.5) * (0.70 + 0.46 * n2.g);
	float peb = smoothstep(0.80, 0.90, 1.0 - texture(noise_tex, uv / 1.15).b) * smoothstep(0.42, 0.60, n3.g) * (1.0 - smoothstep(0.012, 0.05, fw));
	mud = mix(mud, vec3(0.24, 0.21, 0.17) * (0.6 + 0.8 * n2.r), peb * 0.75);
	col = mix(col, mud, bare);
	float mudd = max(bare, path * 0.9);
	slope = mix(slope, (texture(normal_tex, uv / 2.4).rg - 0.5) * 0.62 + (texture(normal_tex, uv / 3.1 + 0.2).ba - 0.5) * 0.20 * (1.0 - smoothstep(0.004, 0.02, fw)), mudd);
	rough = mix(rough, 0.42, mudd);
	spec = mix(spec, 0.5, mudd);
	float level = smoothstep(0.975, 0.993, n.y);
	float low = n3.r * 0.50 + texture(noise_tex, uv / 5.1 + 0.77).r * 0.38 + n2.r * 0.12;
	pud = mudd * smoothstep(0.475, 0.535, low) * level;
	pud = max(pud, (1.0 - wood) * smoothstep(0.60, 0.66, low) * level * 0.9);      // and in the grass
	vec3 pool = mix(vec3(0.070, 0.052, 0.034), vec3(0.105, 0.080, 0.052), n3.g);

	// steep banks: earth, roots, grass hanging over; silt where the river has been
	float steep = 1.0 - smoothstep(0.76, 0.90, n.y + (n1.r - 0.5) * 0.12);
	col = mix(col, mix(earth, lush * 0.9, smoothstep(0.40, 0.58, n1.g * 0.6 + n3.g * 0.4)), steep * 0.85);
	float wet = 1.0 - smoothstep(0.15, 1.0, op.y + (n1.r - 0.5) * 0.8);
	vec3 silt = mix(vec3(0.130, 0.090, 0.050), vec3(0.215, 0.155, 0.092), n1.r) * (0.8 + 0.3 * n2.g);
	col = mix(col, silt, wet * 0.9);
	rough = mix(rough, 0.26, wet);
	slope *= mix(1.0, 0.5, wet);
	pud *= 1.0 - wet;

	// rice: water like a mirror, a bank with grass on it up to the next field
	float rice = smoothstep(0.45, 0.72, m.b);
	float mirror = 1.0;
	if (rice > 0.0) {
		float t = fract(terrace);
		float px = max(fwidth(terrace), 0.0001);
		px = px > 0.4 ? 0.02 : px;
		float bank = smoothstep(flat_part - 0.075 - px, flat_part - 0.045 + px, t + (n2.g - 0.5) * 0.025);
		float dike = 1.0 - smoothstep(0.035 - px, 0.060 + px, t + (n2.g - 0.5) * 0.02);
		float dry = max(bank, dike);
		vec3 side_ = mix(earth * 0.85, lush * 1.12, smoothstep(0.34, 0.50, n1.g * 0.4 + n2.g * 0.25 + 0.55 * smoothstep(flat_part, 1.0, t) + 0.5 * dike));
		vec3 deep = mix(vec3(0.052, 0.050, 0.028), vec3(0.105, 0.088, 0.050), n3.r * 0.6 + n1.g * 0.4);
		float away = smoothstep(24.0, 52.0, length(VERTEX)) * (0.35 + 0.45 * n1.g);      // further off you see the rice, not the water it stands in
		deep = mix(deep, vec3(0.105, 0.190, 0.034) * (0.7 + 0.5 * n2.g), away);
		col = mix(col, mix(deep, side_, dry), rice);
		rough = mix(rough, mix(mix(0.05, 0.34, away), 0.60, dry), rice);
		spec = mix(spec, mix(0.62, 0.35, dry), rice);
		slope = mix(slope, slope * dry, rice);
		pud = mix(pud, 1.0 - dry, rice);
		pool = mix(pool, deep, rice);
		mirror = mix(1.0, 1.0 - away * 0.6, rice);
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), rice * (1.0 - dry)));
	}

	// all the standing water
	vec2 ring = vec2(0.0);
	if (pud > 0.02 && fw < 0.035) {
		ring = rings(uv, TIME) * (1.0 - smoothstep(0.012, 0.035, fw)) * 0.42;
	}
	vec2 shiver = (texture(normal_tex, uv / 1.3 + vec2(TIME * 0.05, TIME * 0.03)).rg - 0.5) * 0.09;
	col = mix(col, pool, pud * 0.85);
	rough = mix(rough, max(0.05 + 0.10 * smoothstep(0.02, 0.2, fw), 0.34 * (1.0 - mirror)), pud);
	spec = mix(spec, 0.65, pud);
	slope = mix(slope, ring + shiver, pud);

	vec3 bump = normalize(n - vec3(slope.x, 0.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
}
"""

const HILLS := """
// Green hills far off: forest, and rice terraces like contour lines with the sky in them.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n0 = normalize(on);
	float cliff = 1.0 - smoothstep(0.35, 0.60, n0.y);
	vec4 r1 = texture(noise_tex, vec2((op.x + op.z) / 34.0, op.y / 150.0));          // streaks where the rain runs down
	vec4 r2 = texture(noise_tex, vec2((op.x - op.z) / 60.0, op.y / 34.0) + 0.4);     // ledges
	vec4 c = texture(noise_tex, op.xz / 71.0);
	vec4 d = texture(noise_tex, op.xz / 19.0 + 0.3);
	vec4 e = texture(noise_tex, op.xz / 260.0 + 0.1);
	float crown = smoothstep(0.0, 0.22, c.a);
	vec3 forest = mix(vec3(0.014, 0.045, 0.012), vec3(0.060, 0.125, 0.026), c.b * 0.6 + d.g * 0.4) * mix(0.4, 1.1, crown) * (0.75 + 0.5 * d.r);
	float t = op.y / 2.4 + (c.r - 0.5) * 0.7;
	float f = fract(t);
	float px = clamp(fwidth(t), 0.001, 0.5);
	float field = smoothstep(0.42, 0.56, e.g * 0.6 + d.r * 0.4) * smoothstep(0.62, 0.80, n0.y) * (1.0 - smoothstep(34.0, 60.0, op.y));
	float water = smoothstep(0.08, 0.08 + px, f) * (1.0 - smoothstep(0.55, 0.55 + px, f));
	vec3 rice = mix(vec3(0.075, 0.165, 0.030), vec3(0.330, 0.360, 0.300), water * 0.75);
	vec3 col = mix(forest, rice, field);
	vec3 rock = mix(vec3(0.155, 0.152, 0.132), vec3(0.300, 0.290, 0.255), r1.r * 0.7 + r2.g * 0.3);      // the limestone towers: pale walls, green wherever something can hold on
	rock = mix(rock, vec3(0.045, 0.092, 0.024) * (0.6 + 0.8 * r2.r), smoothstep(0.44, 0.60, r2.r * 0.62 + r1.g * 0.38) * 0.9);
	col = mix(col, rock, cliff);
	vec2 s = (texture(normal_tex, op.xz / 71.0).ba - 0.5) * 1.6 * (1.0 - field);
	vec3 n = normalize(n0 - vec3(s.x, 0.0, s.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = col * 0.25;
}
"""

const RIVER := """
// A river in flood: brown, fast, with streaks of foam, boils and eddies behind the pillars, and rain on all of it.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float speed = 3.4;
uniform vec4 pillars[3];              // x, z, half across the river, half along it
uniform float broken = 0.0;           // how white it is where the bridge came down
uniform vec4 line_ = vec4(-9.0, -31.0, 31.0, 9.0);      // that place: from x, to x at z = w
uniform vec2 surge = vec2(-999.0, 0.0);       // a wave on its way: how far from the bridge (z), how high
varying vec3 op;
//RINGS

void vertex() {
	float a = UV.y * 0.55 - TIME * speed * 0.55;
	VERTEX.y += (sin(a + UV.x * 3.0) * 0.045 + sin(a * 2.3 - UV.x * 5.0) * 0.022) * (1.0 - abs(UV.x) * 0.6);
	float d = abs(VERTEX.z - line_.w);
	float w = (d - surge.x) / 2.6;
	VERTEX.y += surge.y * exp(-w * w) * (1.0 - 0.5 * abs(UV.x));
	op = VERTEX;
}

void fragment() {
	vec2 q = vec2(UV.x * 23.0, UV.y);                 // metres across, metres downstream
	float t = TIME * speed * mix(1.0, 0.62, UV.x * UV.x);
	float fw = max(length(vec2(dFdx(op.x), dFdy(op.x))), length(vec2(dFdx(op.z), dFdy(op.z))));
	vec2 bend = (texture(noise_tex, vec2(q.x / 17.0, (q.y - TIME * speed * 0.8) / 31.0)).rg - 0.5) * 5.0;
	vec2 a = vec2(q.x + bend.x, q.y - t);
	vec4 n1 = texture(noise_tex, vec2(a.x / 5.0, a.y / 17.0));
	vec4 n2 = texture(noise_tex, vec2(a.x / 2.1, (q.y - t * 1.18) / 7.0) + 0.4);
	vec4 n3 = texture(noise_tex, vec2(q.x / 21.0, (q.y - TIME * speed * 0.7) / 47.0) + 0.7);
	vec3 col = mix(vec3(0.098, 0.057, 0.027), vec3(0.205, 0.130, 0.068), n1.r * 0.45 + n3.r * 0.55);
	col *= 0.86 + 0.28 * n2.g;
	vec2 slope = (texture(normal_tex, vec2(a.x / 4.3, a.y / 7.0)).rg - 0.5) * 0.80
		+ (texture(normal_tex, vec2(a.x / 1.4, (q.y - t * 1.3) / 2.2)).rg - 0.5) * 0.42
		+ (texture(normal_tex, vec2(q.x / 11.0, (q.y - TIME * speed * 0.75) / 19.0)).ba - 0.5) * 0.55;
	// foam: long streaks, a rim along the banks, white over the ford, a collar and a tail at every pillar
	float streak = smoothstep(0.60, 0.74, n1.g * 0.55 + n2.r * 0.45) * smoothstep(0.44, 0.62, n3.g);
	float rim = smoothstep(0.80, 0.97, abs(UV.x)) * smoothstep(0.36, 0.60, n2.g * 0.6 + n1.r * 0.4);
	float ford = COLOR.r * smoothstep(0.34, 0.62, n2.r * 0.5 + n1.g * 0.5);
	float foam = streak * 0.50 + rim * 0.7 + ford * 0.95;
	for (int k = 0; k < 3; k++) {
		vec2 p = vec2(op.x - pillars[k].x, op.z - pillars[k].y);
		vec2 e = max(abs(p) - pillars[k].zw, 0.0);
		float near = 1.0 - smoothstep(0.15, 1.5, length(e) + (n2.g - 0.5) * 0.8);
		float tail = smoothstep(0.0, 2.0, p.y - pillars[k].w) * (1.0 - smoothstep(6.0, 26.0, p.y - pillars[k].w));
		float wide = pillars[k].z + 0.5 + max(p.y - pillars[k].w, 0.0) * 0.13;
		tail *= (1.0 - smoothstep(wide * 0.55, wide * 1.15, abs(p.x))) * smoothstep(0.40, 0.62, n2.r * 0.55 + n1.r * 0.45);
		foam += near * 0.95 + tail * 0.75;
	}
	float there = smoothstep(16.0, 2.0, abs(op.z - line_.w - 4.0)) * smoothstep(34.0, 24.0, abs(op.x - (line_.y + line_.z) * 0.5));
	foam += broken * there * smoothstep(0.30, 0.58, n2.r * 0.5 + n1.g * 0.5);
	foam += surge.y * 0.7 * exp(-pow((abs(op.z - line_.w) - surge.x) / 2.2, 2.0));
	foam = clamp(foam, 0.0, 1.0);
	vec3 white = vec3(0.56, 0.48, 0.38) * (0.75 + 0.4 * n2.g);
	col = mix(col, white, foam * 0.85);
	if (fw < 0.05) {
		slope += rings(op.xz * 0.9, TIME) * 0.6 * (1.0 - smoothstep(0.015, 0.05, fw)) * (1.0 - foam);
	}
	slope += (texture(normal_tex, op.xz / 0.7 + vec2(h2(vec2(floor(TIME * 9.0), 1.0)), h2(vec2(floor(TIME * 9.0), 2.0)))).rg - 0.5) * 0.12;      // the rain beats on it
	slope = mix(slope, slope * 0.6, smoothstep(0.05, 0.4, fw));
	vec3 bump = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(0.16 + 0.12 * smoothstep(0.03, 0.4, fw), 0.80, foam);
	SPECULAR = 0.5;
}
"""

const DRIPS := """
// Rain running off a roof: strings of drops, each at its own speed.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
float h1(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void fragment() {
	float x = UV.x / 0.105;
	float id = floor(x);
	float r = h1(id);
	float on = step(0.30, h1(id + 77.0));
	float across = 1.0 - smoothstep(0.02, 0.10, abs(fract(x) - 0.5));
	float v = UV.y * 0.78 / (0.35 + UV.y * 0.25) - TIME * (1.5 + 0.7 * r) + r * 9.0;
	float drop = smoothstep(0.62, 1.0, fract(v)) * (0.45 + 0.55 * h1(floor(v) + id));
	float gust = 0.55 + 0.45 * sin(UV.x * 0.9 + TIME * 0.8);
	ALBEDO = vec3(0.74, 0.76, 0.74);
	ALPHA = across * drop * on * gust * 0.50 * smoothstep(0.7, 3.0, length(VERTEX));
}
"""

const MIST := """
// A sheet of mist that hangs between two hills and drifts.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 colour : source_color = vec3(0.80, 0.81, 0.77);
uniform float thick = 0.8;
uniform float seed = 0.0;
void fragment() {
	vec2 q = vec2(UV.x * 1.7 + TIME * 0.0016 + seed, UV.y * 0.55 + seed * 0.37);
	float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * 2.3 + 0.4).r * 0.4;
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.86, UV.y);
	ALBEDO = colour;
	ALPHA = clamp(smoothstep(0.18, 0.92, n) * edge * thick, 0.0, 0.8);
}
"""
