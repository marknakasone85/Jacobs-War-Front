extends RefCounted
## How Sloth Border looks (level 7): a wet carpet of leaves, moss and petals, trodden paths with puddles, grass in the light,
## ploughed-up mud where the bulldozers were, silt by the water; the roof of the forest beyond the map; the earth of the tunnels;
## and the river, the creek and the steam as meshes. The mask of place_jungle_ground.gd says what is where.

const Look := preload("res://scripts/battle/look.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")
const Kit := preload("res://scripts/line/town_kit.gd")

const EARTH := 50                        # a surface kind of its own: walls dug out of the ground (only in tunnel())

static var _litter: ImageTexture
static var _made := {}


# ================================================================ the forest floor
## 2.4 m of forest floor from above, painted leaf by leaf (it repeats without a seam). Kept on disk after the first time.
static func litter() -> ImageTexture:
	if _litter == null:
		_litter = Look.cached_texture("jungle_litter", _paint)
	return _litter


static func _paint() -> Image:
	var sz := 512
	var cv := Trees.Canvas.new(sz, sz, Color(0.10, 0.09, 0.05))
	for k in sz * sz:
		cv.d[k * 4] = 26
		cv.d[k * 4 + 1] = 24
		cv.d[k * 4 + 2] = 13
		cv.d[k * 4 + 3] = 255
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var cols := [Color(0.34, 0.24, 0.11), Color(0.46, 0.33, 0.14), Color(0.26, 0.20, 0.10), Color(0.56, 0.46, 0.16), Color(0.30, 0.38, 0.13), Color(0.24, 0.34, 0.11), Color(0.40, 0.20, 0.10), Color(0.38, 0.46, 0.15), Color(0.50, 0.42, 0.20)]
	var all := []
	for k in 1150:
		var late := float(k) / 1150.0
		all.append([cols[r.randi() % cols.size()] * (0.42 + 0.68 * late) * r.randf_range(0.8, 1.15), r.randf_range(22.0, 58.0), r.randf_range(0.18, 0.34), [0, 0, 1, 4][r.randi() % 4]])
	for k in 46:                                                    # petals fallen from high up: yellow, red, white
		all.append([[Color(0.92, 0.70, 0.10), Color(0.80, 0.16, 0.10), Color(0.90, 0.84, 0.74), Color(0.86, 0.42, 0.60)][r.randi() % 4], r.randf_range(9.0, 15.0), 0.5, 0])
	for e: Array in all:
		var x := r.randf() * sz
		var y := r.randf() * sz
		var a := r.randf() * TAU
		for ox in [-sz, 0, sz]:
			for oy in [-sz, 0, sz]:
				if x + ox > -60 and x + ox < sz + 60 and y + oy > -60 and y + oy < sz + 60:
					cv.leaf(x + ox, y + oy, a, e[1], float(e[1]) * float(e[2]), e[0], e[3], 0.10)
	for k in 20:                                                    # twigs
		var x := r.randf() * sz
		var y := r.randf() * sz
		var a := r.randf() * TAU
		var ln := r.randf_range(40.0, 130.0)
		for ox in [-sz, 0, sz]:
			for oy in [-sz, 0, sz]:
				cv.line(x + ox, y + oy, x + ox + cos(a) * ln, y + oy + sin(a) * ln, 4.0, 1.6, Color(0.22, 0.18, 0.11))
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
	m.set_shader_parameter("leaf_tex", litter())
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(g.mask))
	m.set_shader_parameter("mask_rect", Vector4(g.wx(g.OX), g.wz(g.OY), float(g._mw), float(g._mh)))
	return m


static func far_material() -> ShaderMaterial:
	if not _made.has("far"):
		var sh := Shader.new()
		sh.code = CANOPY
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		m.set_shader_parameter("normal_tex", Look.normal_texture())
		_made["far"] = m
	return _made["far"]


## What's under the ground: town_kit.gd's material with dug earth added and warm lamps.
static func tunnel() -> ShaderMaterial:
	if not _made.has("tunnel"):
		var mark := "\tvec3 bump = normalize("
		var code := Kit.SURFACE_CODE.replace(mark, DUG + mark)
		if not code.contains("kind == 50"):
			push_warning("Sloth Border: town_kit.gd's shader has changed, the tunnels have plain walls")
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		m.set_shader_parameter("normal_tex", Look.normal_texture())
		m.set_shader_parameter("warm", Color(1.0, 0.92, 0.80))
		m.set_shader_parameter("warm_energy", 0.80)
		_made["tunnel"] = m
	return _made["tunnel"]


# ================================================================ water
## A strip of water along a bed (place_jungle_ground.gd at_bed): `lift` above the bed, or level at height 0.
static func water_strip(g, bed: Dictionary, more: float, lift: float) -> ArrayMesh:
	var pts: PackedVector2Array = bed["pts"]
	var hs: PackedFloat32Array = bed["hs"]
	var ws: PackedFloat32Array = bed["ws"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var rows := []
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var m := maxi(1, roundi(a.distance_to(b) / 5.0))
		for q in m + (1 if k == pts.size() - 1 else 0):
			var t := float(q) / m
			rows.append([a.lerp(b, t), lerpf(hs[k - 1], hs[k], t), lerpf(ws[k - 1], ws[k], t)])
	for k in rows.size():
		var c: Vector2 = rows[k][0]
		var d := ((rows[mini(k + 1, rows.size() - 1)][0] as Vector2) - (rows[maxi(k - 1, 0)][0] as Vector2)).normalized()
		var side := Vector2(-d.y, d.x)
		var h: float = rows[k][1]
		var top := 0.0 if lift <= 0.0 else maxf(h + lift, 0.0)
		var hw: float = float(rows[k][2]) * 0.5 + more
		for s: float in [1.0, 0.0, -1.0]:
			var p := c + side * hw * s
			v.append(g.W(p.x, p.y, top))
			n.append(Vector3.UP)
		if k > 0:
			for s in 2:
				var i := (k - 1) * 3 + s
				idx.append_array(PackedInt32Array([i, i + 3, i + 1, i + 1, i + 3, i + 4]))
	for k in range(0, idx.size(), 3):                                # whatever way it winds: seen from above
		var a := v[idx[k]]
		if (v[idx[k + 2]] - a).cross(v[idx[k + 1]] - a).y < 0.0:
			var sw := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = sw
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


const DUG := """
	if (kind == 50) {                      // earth, dug out by hand: marks of spades, stones, roots, damp places
		vec4 a_ = texture(noise_tex, uv / 2.3 + 0.1);
		vec4 b_ = texture(noise_tex, uv / 0.61 + 0.2);
		vec4 c_ = texture(noise_tex, vec2(uv.x / 0.9, uv.y / 2.9) + 0.7);
		col = base * (0.60 + 0.46 * a_.r + 0.36 * (b_.g - 0.5));
		col = mix(col, col * vec3(1.10, 0.96, 0.82), smoothstep(0.45, 0.65, n3.r));
		float st_ = smoothstep(0.86, 0.92, 1.0 - texture(noise_tex, uv / 2.9 + 0.4).b) * smoothstep(0.48, 0.60, n3.g);
		col = mix(col, vec3(0.24, 0.21, 0.17) * (0.6 + 0.8 * b_.r), st_ * 0.85);
		float root_ = (1.0 - smoothstep(0.006, 0.022, c_.a)) * smoothstep(0.45, 0.6, n3.g);
		col = mix(col, vec3(0.10, 0.062, 0.032), root_ * 0.85);
		slope = (texture(normal_tex, uv / 1.9).ba - 0.5) * 1.35 + (b_.rg - 0.5) * 0.45;
		float damp_ = smoothstep(0.52, 0.68, a_.g * 0.5 + n3.g * 0.5);
		col *= 1.0 - 0.40 * damp_;
		rough = 0.96 - 0.25 * damp_;
		spec = 0.12;
		metal = 0.0;
	}
"""

const FLOOR := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // fbm, fine, cells, cell edges
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;  // slopes: fine, rock
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect;

varying vec3 op;
varying vec3 on;

const mat2 ROT1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 ROT2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28));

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

	// wet leaves, two layers turned against each other so nobody sees them repeat
	vec3 la = texture(leaf_tex, uv / 2.4).rgb;
	vec3 lb = texture(leaf_tex, ROT2 * uv / 3.1 + 0.37).rgb;
	vec3 leaf = mix(la, lb, smoothstep(0.42, 0.58, n1.r * 0.5 + n3.g * 0.5));
	leaf *= mix(vec3(0.72, 0.80, 0.62), vec3(1.08, 1.10, 0.86), n3.r) * (0.82 + 0.40 * n4.r);
	float lum = dot(leaf, vec3(0.33));
	vec2 slope = (n2.rg - 0.5) * 0.35 + (texture(normal_tex, uv / 1.7).rg - 0.5) * 0.45;
	float rough = mix(0.62, 0.86, n2.g);                            // the forest drips
	float spec = 0.34;
	float ao = mix(0.70, 1.0, smoothstep(0.02, 0.13, lum));

	// moss and seedlings between them: a lot of it
	vec3 moss = mix(vec3(0.030, 0.080, 0.012), vec3(0.120, 0.215, 0.034), n2.g * 0.7 + n1.g * 0.3) * (0.75 + 0.5 * n1.r);
	float mk = smoothstep(0.42, 0.60, n3.g * 0.45 + n1.r * 0.30 + n4.g * 0.25 + (1.0 - n.y) * 0.8);
	vec3 col = mix(leaf, moss, mk * 0.88);
	rough = mix(rough, 0.92, mk);

	// open ground: fresh low grass
	vec3 lush = mix(vec3(0.052, 0.120, 0.018), vec3(0.175, 0.250, 0.050), n3.r * 0.6 + n1.r * 0.4);
	float blades = texture(noise_tex, vec2(uv.x * 0.62 + uv.y * 0.22, uv.y * 2.1 - uv.x * 0.4)).g;
	lush *= 0.55 + 0.45 * n2.g + 0.45 * blades;
	float ragged = (n1.r - 0.5) * 0.7 + (n2.g - 0.5) * 0.35;
	float open = smoothstep(0.35, 0.65, m.a + ragged * (1.0 - abs(m.a * 2.0 - 1.0) * 0.4));
	col = mix(col, mix(lush, leaf * 0.9, smoothstep(0.56, 0.74, n1.g * 0.6 + n2.r * 0.4) * 0.5), open * 0.92);
	rough = mix(rough, 0.9, open * 0.7);

	// a path of trodden leaves: earth shows through, water stands in the footprints
	float path = smoothstep(0.30, 0.62, m.g + ragged * 0.45);
	vec3 flat_ = mix(leaf * vec3(1.22, 1.12, 0.90) + vec3(0.014, 0.012, 0.004), vec3(0.130, 0.086, 0.048) * (0.7 + 0.6 * n2.g), 0.50);
	col = mix(col, flat_, path * 0.85);
	slope *= mix(1.0, 0.5, path);
	float pud = path * smoothstep(0.62, 0.70, n3.g * 0.55 + n1.g * 0.45) * smoothstep(0.985, 0.996, n.y);

	// bare earth, orange-brown
	float bare = smoothstep(0.34, 0.60, m.r + ragged * 0.75 * (1.0 - abs(m.r * 2.0 - 1.0) * 0.5));
	vec3 mud = mix(vec3(0.185, 0.098, 0.044), vec3(0.345, 0.205, 0.105), n1.r * 0.5 + n3.r * 0.5) * (0.72 + 0.44 * n2.g);
	float peb = smoothstep(0.80, 0.90, 1.0 - texture(noise_tex, uv / 1.15).b) * smoothstep(0.42, 0.62, n3.g) * (1.0 - smoothstep(0.012, 0.05, fw));
	mud = mix(mud, vec3(0.30, 0.26, 0.20) * (0.6 + 0.8 * n2.r), peb * 0.75);
	mud = mix(mud, leaf, smoothstep(0.58, 0.72, n1.g * 0.5 + n2.r * 0.5) * 0.35);
	col = mix(col, mud, bare);
	slope = mix(slope, (texture(normal_tex, uv / 2.6).rg - 0.5) * 0.65, bare);
	rough = mix(rough, 0.88, bare);
	pud = max(pud, bare * smoothstep(0.62, 0.68, n3.r * 0.55 + n4.g * 0.45 - 0.02 * n2.g) * smoothstep(0.985, 0.996, n.y));

	// ploughed up by the bulldozers: ridges of raw red earth, tracks, torn roots
	float till = smoothstep(0.30, 0.62, m.b + ragged * 0.5);
	if (till > 0.0) {
		vec2 q = ROT1 * uv;
		float wob = n3.r * 5.0;
		float bars = abs(fract(q.x / 0.42 + n1.r * 0.3) - 0.5) * 2.0;
		float lane = smoothstep(0.62, 0.78, abs(fract((q.y + wob) / 5.6) - 0.5) * 2.0);
		vec3 raw = mix(vec3(0.240, 0.105, 0.040), vec3(0.440, 0.235, 0.105), n1.r * 0.55 + n2.g * 0.45) * (0.74 + 0.42 * n2.r);
		raw *= mix(1.0, 0.62 + 0.5 * bars, lane * (1.0 - smoothstep(0.05, 0.25, fw)));
		raw = mix(raw, leaf * 0.8, smoothstep(0.60, 0.72, n1.g * 0.6 + n3.g * 0.4) * 0.5);
		col = mix(col, raw, till);
		slope = mix(slope, (texture(normal_tex, uv / 1.9).ba - 0.5) * 1.1 + vec2(bars - 0.5, 0.0) * lane * 0.35, till);
		pud = max(pud * (1.0 - till), till * smoothstep(0.63, 0.69, n4.r * 0.5 + n3.g * 0.5) * smoothstep(0.98, 0.995, n.y));
	}
	ao = mix(ao, 1.0, max(bare, till));

	col = mix(col, col * vec3(0.40, 0.42, 0.36), pud);
	rough = mix(rough, 0.07, pud);
	spec = mix(spec, 0.55, pud);
	slope *= 1.0 - pud * 0.94;

	// steep banks: roots, raw earth, moss; silt and a wet line near the water
	float steep = 1.0 - smoothstep(0.82, 0.93, n.y + (n1.r - 0.5) * 0.10);
	vec3 earth = mix(vec3(0.140, 0.078, 0.036), vec3(0.260, 0.155, 0.080), n1.r) * (0.65 + 0.6 * n2.g);
	col = mix(col, mix(earth, moss, smoothstep(0.42, 0.60, n1.g) * 0.75), steep * 0.85);
	float wet = 1.0 - smoothstep(0.10, 0.62, op.y + (n1.r - 0.5) * 0.5);
	vec3 silt = mix(vec3(0.170, 0.120, 0.066), vec3(0.280, 0.215, 0.130), n1.r) * (0.8 + 0.3 * n2.g);
	col = mix(col, silt, wet * 0.85);
	col *= mix(1.0, 0.60, wet);
	rough = mix(rough, 0.30, wet);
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
// The forest from outside and from above: crowns beside crowns, some of them in flower.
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
	vec3 col = mix(vec3(0.010, 0.040, 0.008), vec3(0.048, 0.115, 0.020), c.b * 0.6 + d.g * 0.4);
	col = mix(col, vec3(0.095, 0.150, 0.026), smoothstep(0.55, 0.8, e.g * 0.5 + c.b * 0.5) * 0.6);
	col = mix(col, vec3(0.520, 0.360, 0.040), smoothstep(0.92, 0.96, c.b) * 0.5 * crown);
	col *= mix(0.35, 1.1, crown) * (0.75 + 0.5 * d.r);
	vec2 s = (texture(normal_tex, op.xz / 92.0).ba - 0.5) * 1.8 + (texture(normal_tex, op.xz / 19.0).rg - 0.5) * 0.9;
	vec3 n = normalize(normalize(on) - vec3(s.x, 0.0, s.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	BACKLIGHT = col * 0.3;
}
"""
