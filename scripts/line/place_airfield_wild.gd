extends Node3D
## The living part of the savanna round the airfield: golden grass near the camera, giraffes and zebras a long way off, and
## the lone mountain on the horizon. Looks only: nothing here can be touched, and nothing of it is made without a screen.

const Kit := preload("res://scripts/line/town_kit.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")
const PlainProps := preload("res://scripts/line/site_props.gd")
const CHUNK := 30.0
const STEP := 2.15

var ground                              # place_airfield_ground.gd
var fence: Array = []
var quality := 1
var _task := -1
var _bits: Array = []                   # [chunk, transforms (12 numbers each)], filled by the worker
var _herds: Array = []                  # {mm, list: [{p, a, v, goal, wait, k}], pasture, speed, scale}
var _t := 0.0


## The trees this place plants by name (place_base.gd asks site_props.gd for them). Main thread.
static func make_trees() -> void:
	var store: Dictionary = PlainProps._tree_mesh
	if store.has("acacia"):
		return
	var r := RandomNumberGenerator.new()
	r.seed = 77
	store["acacia"] = _acacia(r, 7.4, 2.1, [[Vector3(0.3, 6.5, 0), Vector3(5.0, 0.55, 4.5), 150], [Vector3(-1.9, 5.7, 1.5), Vector3(2.5, 0.40, 2.2), 34]])
	store["acacia_tall"] = _acacia(r, 10.5, 3.6, [[Vector3(1.5, 9.2, 0.4), Vector3(4.3, 0.55, 3.9), 116], [Vector3(-2.4, 7.2, -0.8), Vector3(3.1, 0.44, 2.9), 62]])
	store["dead"] = Trees.tree_mesh("desert", 1)
	store["tuft"] = Trees.bush_mesh("desert", 1)
	var m := Kit.Geo.new()                                      # far away: a trunk and a flat crown
	m.tube(Vector3(0, -0.6, 0), Vector3(0.1, 3.4, 0), 0.34, 0.22, 5, Kit.C(Kit.WOOD, 0.26, 0.21, 0.16), false, false)
	for e: Array in [[Vector3(0.2, 6.3, 0), Vector3(4.9, 0.70, 4.3)], [Vector3(-2.0, 5.7, 1.3), Vector3(2.7, 0.50, 2.4)]]:
		m.tube(Vector3(0.1, 3.3, 0), e[0], 0.16, 0.07, 4, Kit.C(Kit.WOOD, 0.26, 0.21, 0.16), false, false)
		m.dome(e[0], e[1], 9, 3, Kit.C(Kit.LEAF, 0.36, 0.35, 0.17), -PI * 0.42)
	m.tube(Vector3(0.1, 3.3, 0), Vector3(3.0, 6.1, -1.0), 0.14, 0.06, 4, Kit.C(Kit.WOOD, 0.26, 0.21, 0.16), false, false)
	store["acacia_far"] = m.mesh(Kit.material())


## A flat-topped tree: a trunk that forks low, long bare limbs, and thin wide layers of small leaves on top.
## layers: [[middle, half size, how many leaf cards], ...]
static func _acacia(rng: RandomNumberGenerator, H: float, fork: float, layers: Array) -> ArrayMesh:
	var bark := Trees.MB.new()
	var leaves = Trees._leaf_mb()
	var top := Vector3(0.12, fork, 0.05)
	Trees.tube(bark, [Vector3(0, -0.4, 0), Vector3(0, 0, 0), Vector3(-0.12, fork * 0.5, 0.08), top], [0.44, 0.35, 0.29, 0.25], 7, H, 2.0)
	for e: Array in layers:
		var cc: Vector3 = e[0]
		var cr: Vector3 = e[1]
		var limbs := 4 if int(e[2]) > 60 else 2
		var turn := rng.randf() * TAU
		for k in limbs:
			var a := turn + k * TAU / limbs + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var tip := cc + Vector3(out.x * cr.x, -0.25, out.z * cr.z) * rng.randf_range(0.5, 0.72)
			tip.y = cc.y - 0.25
			var mid := top.lerp(tip, 0.5) + out * 0.35 - Vector3(0, 0.25, 0)
			Trees.tube(bark, [top, mid, tip], [0.19, 0.12, 0.045], 5, H, 1.0, fork)
			for j in 4:
				var t2 := tip.lerp(cc + Vector3(rng.randf_range(-0.9, 0.9) * cr.x, 0.0, rng.randf_range(-0.9, 0.9) * cr.z), 0.7)
				var s2 := mid.lerp(tip, rng.randf_range(0.25, 0.9))
				Trees.tube(bark, [s2, s2.lerp(t2, 0.55) + Vector3(0, 0.12, 0), t2], [0.05, 0.034, 0.012], 4, H, 1.0, fork)
		for k in int(e[2]):
			var q := Vector2(1, 0).rotated(k * 2.39996) * sqrt((k + rng.randf()) / int(e[2]))      # evenly over the crown
			var pos := cc + Vector3(q.x * cr.x, rng.randf_range(-0.7, 0.7) * cr.y + (1.0 - q.length()) * 0.4, q.y * cr.z)
			var fr: Array = Trees._random_frame(rng, Vector3.UP, 0.34)
			var s := rng.randf_range(1.05, 1.6)
			Trees.card(leaves, pos, fr[0] * s, fr[1] * s, cc - Vector3(0, 1.6, 0), H, clampf(0.55 + 0.4 * q.length() + (pos.y - cc.y) * 0.25, 0.3, 1.0), rng.randf(), Rect2(0, 0, 1, 1), 0.55)
	var lm := Trees.leaf_material("acacia", Color(1.0, 0.97, 0.82), 0.0, 0.5, 0.4).duplicate() as ShaderMaterial      # (thins out later than the woods do: few trees, wide open)
	for e: Array in [["lod_near", 70.0], ["lod_far", 260.0], ["lod_keep", 0.55], ["lod_grow", 1.35], ["shadow_keep", 0.6], ["imp_near", 900.0], ["imp_far", 1000.0], ["alpha_cut", 0.30]]:
		lm.set_shader_parameter(e[0], e[1])
	return Trees._finish(bark, leaves, Trees.bark_material(0, Color(0.42, 0.37, 0.30), Color(0.19, 0.16, 0.13), 0.0, 0.0), lm)


func setup(g, plan: Dictionary, q: int) -> void:
	ground = g
	quality = q
	fence = plan["fence"]["rect"]
	_mountain()
	for h: Dictionary in plan.get("herds", []):
		_herd(h)
	_task = WorkerThreadPool.add_task(_grow, false, "grass")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# ================================================================ grass
func _grow() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var y0 := -60.0
	while y0 < ground.half.y * 2.0 + 60.0:
		var x0 := -60.0
		while x0 < ground.half.x * 2.0 + 60.0:
			var b := PackedFloat32Array()
			var y := y0
			while y < y0 + CHUNK:
				var x := x0
				while x < x0 + CHUNK:
					_clump(b, x + r.randf() * STEP, y + r.randf() * STEP, r)
					x += STEP
				y += STEP
			if not b.is_empty():
				_bits.append([Vector2(x0, y0), b])
			x0 += CHUNK
		y0 += CHUNK


func _clump(b: PackedFloat32Array, x: float, y: float, r: RandomNumberGenerator) -> void:
	var inside: bool = x > float(fence[0]) and x < float(fence[0]) + float(fence[2]) and y > float(fence[1]) and y < float(fence[1]) + float(fence[3])
	var bare: float = ground.bare(x, y)
	var slab: float = ground.to_slab(x, y)
	var s := r.randf_range(0.85, 1.2)
	var up := 1.0
	var patch: float = ground.noise.get_noise_2d(x * 0.9 + 300.0, y * 0.9)
	if slab < 0.15:                                              # weeds in the joints of the concrete
		var j := minf(absf(fposmod(x + 1.0 + 2.5, 5.0) - 2.5), absf(fposmod(y - 0.5 + 2.5, 5.0) - 2.5))
		if j > 0.35 or r.randf() > 0.34:
			return
		s = r.randf_range(0.28, 0.5)
		up = r.randf_range(0.8, 1.3)
	elif bare > 0.30:
		if r.randf() > 0.10 * (1.0 - bare):
			return
		s = r.randf_range(0.35, 0.7)
	else:
		up = clampf(1.05 + patch * 1.7, 0.6, 1.5) if inside else clampf(1.45 + patch * 2.0, 0.8, 2.1)
		if slab < 1.2:
			up *= 0.7
	for h: Array in ground.houses:
		if x > float(h[0]) - 0.7 and x < float(h[2]) + 0.7 and y > float(h[1]) - 0.7 and y < float(h[3]) + 0.7:
			return
	var h: float = ground.ground(x, y)
	if h < ground.bed + 0.75:                                    # almost nothing grows in the river bed
		if r.randf() > 0.06:
			return
		s *= 0.6
	var a := r.randf() * TAU
	var c := cos(a) * s
	var n := sin(a) * s
	b.append_array(PackedFloat32Array([c, 0.0, n, ground.wx(x), 0.0, s * up, 0.0, h - 0.03, -n, 0.0, c, ground.wz(y)]))


const BLADES := """
// Clumps of dry grass: the ground's own colour at that spot (the same sums as place_airfield_ground.gd), paler towards the
// tips, the sun shining through them. They sink into the ground far off and bend in the wind (COLOR.a = how far up).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_disabled, alpha_to_coverage;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 grass_lush : source_color;
uniform vec3 grass_dry : source_color;
uniform vec3 grass_dark : source_color;
uniform float dryness = 0.62;
uniform float fade_start = 34.0;
uniform float fade_end = 60.0;
const mat2 ROT1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 ROT2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28));
const mat2 ROT3 = mat2(vec2(-0.5, 0.866), vec2(-0.866, -0.5));
varying vec3 v_col;
void vertex() {
	vec2 xz = MODEL_MATRIX[3].xz;
	vec4 mA = textureLod(noise_tex, ROT1 * xz / 911.0 + vec2(0.13, 0.71), 0.0);
	vec4 mB = textureLod(noise_tex, ROT2 * xz / 233.0 + vec2(0.37, 0.05), 0.0);
	vec4 mC = textureLod(noise_tex, ROT3 * xz / 61.0 + vec2(0.71, 0.29), 0.0);
	vec4 d3 = textureLod(noise_tex, ROT1 * xz / 19.0 + 0.3, 0.0);
	float macro = mA.r * 0.5 + mB.r * 0.33 + mC.r * 0.17;
	vec3 g = mix(grass_lush, grass_dry, smoothstep(0.22, 0.85, macro + (dryness - 0.5) * 0.7));
	g = mix(g, grass_dark, smoothstep(0.38, 0.72, mB.g * 0.55 + mC.r * 0.45) * 0.55);
	g = mix(g, mix(grass_dry, grass_lush, 0.35) * 1.06, smoothstep(0.55, 0.8, mC.g * 0.6 + d3.g * 0.4) * 0.4);
	float h = fract(sin(dot(xz, vec2(12.9898, 78.233))) * 43758.5453);
	float up = COLOR.a;
	v_col = g * (0.86 + 0.28 * h) * mix(vec3(0.80, 0.79, 0.77), vec3(1.10, 1.07, 1.03), up);
	float k = 1.0 - smoothstep(fade_start, fade_end, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	VERTEX.y *= k;
	VERTEX.xz *= mix(0.5, 1.0, k);
	float ph = dot(xz, vec2(0.21, 0.13));
	float gust = sin(TIME * 0.37 + xz.x * 0.011 + xz.y * 0.007) * 0.5 + 0.5;
	float s = (sin(TIME * 1.7 + ph) * 0.6 + sin(TIME * 2.9 + ph * 1.3) * 0.3 + gust * 0.9) * 1.4;
	vec3 off = vec3(0.92, 0.0, 0.38) * s * up * up * 0.12;
	off.y -= abs(s) * up * up * 0.03;
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * off) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0) + NORMAL * 0.25);
}
void fragment() {
	vec4 t = texture(grass_tex, UV);
	float shade = dot(t.rgb, vec3(0.42));                  // the painted blades' own light and dark, without their green
	ALBEDO = v_col * (0.55 + 0.62 * shade);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ROUGHNESS = 1.0;
	BACKLIGHT = v_col * vec3(0.20, 0.17, 0.11);
	AO = mix(0.70, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
"""


func _plant_grass() -> void:
	var src: Mesh = Trees.grass_mesh("temperate")
	var sh := Shader.new()
	sh.code = BLADES
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("grass_tex", Trees.leaf_texture("grass"))
	mat.set_shader_parameter("noise_tex", Kit.Look.noise_texture())
	for k: String in ground.GRASS:
		mat.set_shader_parameter(k, ground.GRASS[k])
	var far: float = [42.0, 62.0, 78.0][quality]
	mat.set_shader_parameter("fade_start", far * 0.55)
	mat.set_shader_parameter("fade_end", far)
	for e: Array in _bits:
		var b: PackedFloat32Array = e[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src
		mm.instance_count = b.size() / 12
		mm.buffer = b
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = far + CHUNK * 0.75
		add_child(mi)
	_bits.clear()


## Is the grass there yet? (for pictures)
func grown() -> bool:
	return _task < 0


func _process(dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_plant_grass()
	_t += dt
	if _t > 0.045:
		for h: Dictionary in _herds:
			_wander(h, _t)
		_t = 0.0


# ================================================================ the mountain
func _mountain() -> void:
	var m := Kit.Geo.new()
	var o := Vector3(2350.0, -20.0, -1500.0)
	var n := FastNoiseLite.new()
	n.seed = 3
	n.frequency = 0.0019
	n.fractal_octaves = 4
	var sides := 96
	var rings := 26
	var high := 520.0
	var pts := PackedVector3Array()
	for k in rings + 1:
		var t := float(k) / rings
		for q in sides:
			var a := float(q) / sides * TAU
			var r := 1750.0 * pow(t, 1.3)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var gully := absf(n.get_noise_2d(p.x * 1.4 + 900.0, p.z * 1.4))
			var h := high * pow(1.0 - t, 2.3)
			h = minf(h, high * 0.80 + 14.0 * n.get_noise_2d(p.x * 3.0, p.z * 3.0))                       # a broad flat top
			h += (n.get_noise_2d(p.x, p.z) * 0.20 * h - gully * 95.0 * sin(t * PI)) * smoothstep(0.06, 0.25, t)
			pts.append(o + p + Vector3(0, h - 60.0 * smoothstep(0.85, 1.0, t), 0))
	for k in rings + 1:
		for q in sides:
			var p := pts[k * sides + q]
			var du := pts[k * sides + (q + 1) % sides] - pts[k * sides + (q + sides - 1) % sides]
			var dv := pts[mini(k + 1, rings) * sides + q] - pts[maxi(k - 1, 0) * sides + q]
			var nn := dv.cross(du).normalized()
			var hh := p.y - o.y
			var col := Color(0.41, 0.33, 0.24).lerp(Color(0.27, 0.28, 0.20), clampf(1.0 - absf(hh - 170.0) / 140.0, 0.0, 1.0))
			col = col.lerp(Color(0.62, 0.57, 0.50), smoothstep(0.62, 0.80, hh / high))
			m.v.append(p)
			m.n.append(nn if nn.y > 0.0 else -nn)
			m.c.append(Color(col.r, col.g, col.b, Kit.PLAIN / 255.0))
			m.t.append(Vector2(1, 0))
	for k in rings:
		for q in sides:
			var a := k * sides + q
			var b := k * sides + (q + 1) % sides
			var c := a + sides
			var d := b + sides
			for f: Array in [[a, c, d], [a, d, b]]:
				if (m.v[f[2]] - m.v[f[0]]).cross(m.v[f[1]] - m.v[f[0]]).y < 0.0:
					f = [f[0], f[2], f[1]]
				m.i.append_array(PackedInt32Array(f))
	var mi := MeshInstance3D.new()
	mi.name = "Mountain"
	mi.mesh = m.mesh(Kit.material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ================================================================ the animals, far off
const COATS := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform int coat = 0;           // 0 giraffe, 1 zebra
uniform float hip = 1.9;
varying vec3 op;
varying flat int part;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	op = VERTEX;
	part = int(COLOR.a * 255.0 + 0.5);
	float go = INSTANCE_CUSTOM.y;
	float t = TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.x * 6.283;
	if (part >= 1 && part <= 4) {          // legs swing from the hip, two and two
		float an = sin(t + ((part == 2 || part == 3) ? 3.14159 : 0.0)) * 0.34 * go;
		VERTEX.z += sin(an) * (hip - VERTEX.y);
	} else if (part == 5) {                // neck and head nod with every step
		VERTEX.z += sin(t * 2.0) * 0.05 * go * (VERTEX.y - hip);
	}
}
void fragment() {
	vec3 col = COLOR.rgb * COLOR.rgb;
	if (coat == 0) {
		vec2 q = vec2(op.z * 2.3 + op.x * 0.8, op.y * 2.1);
		vec2 id = floor(q);
		float d1 = 9.0;
		float d2 = 9.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 c = id + vec2(float(i), float(j));
				float d = length(q - c - 0.5 - 0.4 * (vec2(h2(c), h2(c + 7.0)) - 0.5) * 2.0);
				if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
			}
		}
		float net = smoothstep(0.10, 0.20, d2 - d1) * step(1.1, op.y);
		col = mix(vec3(0.52, 0.38, 0.20), vec3(0.23, 0.095, 0.035), net);
	} else {
		float s = sin((op.z + abs(op.y - 1.1) * 0.35) * 21.0 + (part >= 1 && part <= 4 ? op.y * 22.0 : 0.0));
		col = mix(vec3(0.60, 0.55, 0.45), vec3(0.03, 0.028, 0.026), smoothstep(-0.15, 0.15, s));
	}
	if (part == 6) { col = vec3(0.05, 0.035, 0.03); }
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""


static func _part(k: int) -> Color:
	return Color(0.5, 0.5, 0.5, k / 255.0)


static func _giraffe() -> Kit.Geo:
	var m := Kit.Geo.new()
	m.dome(Vector3(0, 2.35, 0.1), Vector3(0.42, 0.52, 0.98), 10, 8, _part(0), -PI * 0.5)
	m.dome(Vector3(0, 2.62, -0.55), Vector3(0.36, 0.50, 0.52), 9, 6, _part(0), -PI * 0.5)
	m.tube(Vector3(0, 2.7, -0.75), Vector3(0, 4.55, -1.75), 0.29, 0.13, 8, _part(5), false, false)
	m.dome(Vector3(0, 4.68, -1.92), Vector3(0.15, 0.17, 0.32), 8, 5, _part(5), -PI * 0.5)
	for s: float in [-1.0, 1.0]:
		m.tube(Vector3(s * 0.07, 4.8, -1.82), Vector3(s * 0.08, 5.0, -1.80), 0.02, 0.03, 4, _part(6))
		for z: float in [-0.68, 0.72]:
			var p := (1 if s < 0.0 else 2) + (0 if z < 0.0 else 2)
			m.tube(Vector3(s * 0.22, 2.35, z), Vector3(s * 0.20, 1.15, z), 0.14, 0.075, 6, _part(p), false, false)
			m.tube(Vector3(s * 0.20, 1.15, z), Vector3(s * 0.20, 0.0, z), 0.075, 0.06, 6, _part(p), false, false)
	m.tube(Vector3(0, 2.6, 1.02), Vector3(0, 1.75, 1.16), 0.04, 0.03, 4, _part(6))
	return m


static func _zebra() -> Kit.Geo:
	var m := Kit.Geo.new()
	m.dome(Vector3(0, 1.08, 0.05), Vector3(0.29, 0.33, 0.72), 10, 8, _part(0), -PI * 0.5)
	m.tube(Vector3(0, 1.18, -0.5), Vector3(0, 1.62, -0.92), 0.23, 0.13, 8, _part(5), false, false)
	m.dome(Vector3(0, 1.60, -1.12), Vector3(0.11, 0.12, 0.30), 8, 5, _part(5), -PI * 0.5)
	m.tube(Vector3(0, 1.45, -0.52), Vector3(0, 1.80, -0.92), 0.05, 0.04, 4, _part(6))
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.45, 0.52]:
			var p := (1 if s < 0.0 else 2) + (0 if z < 0.0 else 2)
			m.tube(Vector3(s * 0.15, 1.05, z), Vector3(s * 0.13, 0.5, z), 0.10, 0.055, 6, _part(p), false, false)
			m.tube(Vector3(s * 0.13, 0.5, z), Vector3(s * 0.13, 0.0, z), 0.055, 0.05, 6, _part(p), false, false)
	m.tube(Vector3(0, 1.25, 0.74), Vector3(0, 0.75, 0.84), 0.035, 0.03, 4, _part(6))
	return m


func _herd(h: Dictionary) -> void:
	var giraffe: bool = h["kind"] == "giraffe"
	var sh := Shader.new()
	sh.code = COATS
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("coat", 0 if giraffe else 1)
	mat.set_shader_parameter("hip", 2.3 if giraffe else 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = (_giraffe() if giraffe else _zebra()).mesh(mat)
	mm.instance_count = int(h["n"])
	mm.custom_aabb = AABB(Vector3(-700, -5, -700), Vector3(1400, 80, 1400))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Herd_%s" % h["kind"]
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	var r: Array = h["pasture"]                                  # [x, y, w, d]
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(str(r))
	var list := []
	var mid := Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
	for k in int(h["n"]):
		list.append({"p": mid + Vector2(rg.randf_range(-0.3, 0.3) * float(r[2]), rg.randf_range(-0.3, 0.3) * float(r[3])), "a": rg.randf() * TAU, "v": 0.0, "goal": mid, "wait": rg.randf_range(0.0, 14.0), "k": rg.randf(), "s": rg.randf_range(0.82, 1.08)})
	var d := {"mm": mm, "list": list, "pasture": r, "speed": 1.15 if giraffe else 0.85, "beat": 2.6 if giraffe else 4.4, "rg": rg, "goal": mid}
	_herds.append(d)
	_wander(d, 0.01)


## They drift about their pasture together: a few steps, a pause, a few steps more.
func _wander(h: Dictionary, dt: float) -> void:
	var rg: RandomNumberGenerator = h["rg"]
	var r: Array = h["pasture"]
	if rg.randf() < dt * 0.012:
		h["goal"] = Vector2(rg.randf_range(float(r[0]), float(r[0]) + float(r[2])), rg.randf_range(float(r[1]), float(r[1]) + float(r[3])))
	var k := 0
	for a: Dictionary in h["list"]:
		var want := 0.0
		a["wait"] = float(a["wait"]) - dt
		if float(a["wait"]) < 0.0:
			var to: Vector2 = (a["goal"] as Vector2) - (a["p"] as Vector2)
			if to.length() < 3.0:
				a["wait"] = rg.randf_range(4.0, 22.0)
				a["goal"] = (h["goal"] as Vector2) + Vector2(rg.randf_range(-24, 24), rg.randf_range(-24, 24))
			else:
				want = float(h["speed"])
				var turn := angle_difference(a["a"], atan2(-to.x, to.y))
				a["a"] = float(a["a"]) + clampf(turn, -0.5 * dt, 0.5 * dt)
				if absf(turn) > 1.2:
					want *= 0.35
		a["v"] = move_toward(a["v"], want, dt * 0.6)
		var dir := Vector2(-sin(a["a"]), cos(a["a"]))
		a["p"] = (a["p"] as Vector2) + dir * float(a["v"]) * dt
		var p: Vector2 = a["p"]
		if not a.has("h") or float(a["v"]) > 0.05:
			a["h"] = ground.ground(p.x, p.y)
		var s := float(a["s"])
		h["mm"].set_instance_transform(k, Transform3D(Basis(Vector3.UP, a["a"]).scaled(Vector3(s, s, s)), ground.W(p.x, p.y, a["h"])))
		h["mm"].set_instance_custom_data(k, Color(a["k"], float(a["v"]) / float(h["speed"]), h["beat"], 0.0))
		k += 1
