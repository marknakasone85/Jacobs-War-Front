extends RefCounted
## How the container port looks: painted letters (flat triangles, sharp from any distance, part of whatever mesh they're put in),
## drawings for the boxes' sides, and the materials: ribbed steel boxes, the far shore, the gulls.
## start() belongs to the main thread, once, before anything is built; the rest is safe on worker threads.

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")

## Kinds of the box material (COLOR.a = kind / 255). UV = daylight, how old this box is (0..1).
const SIDE := 0            # ribbed wall
const FLAT := 1            # smooth painted steel: frames, doors
const TOP_X := 2           # a roof whose ribs lie across x
const PRINT := 3           # paint on a ribbed wall
const RUBBER := 4
const TOP_Y := 5           # a roof whose ribs lie across y (the plan's north)
const PLY := 6             # the wooden floor inside

const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-&!'?/%"

static var _glyph := {}            # letter -> [PackedVector2Array (triangles, 1 = the height of a capital), width]
static var _pics := {}             # name -> PackedVector2Array (triangles, inside -0.5..0.5)
static var _box: ShaderMaterial
static var _far: ShaderMaterial
static var _gull: ShaderMaterial


static func start() -> void:
	if not _glyph.is_empty():
		return
	var f := ThemeDB.fallback_font
	var tm := TextMesh.new()
	tm.font_size = 64
	tm.pixel_size = 1.0 / 64.0
	tm.depth = 0.0
	tm.curve_step = 13.0
	var cap := 0.703
	for c in CHARS:
		tm.text = c
		var a := tm.get_mesh_arrays()
		var out := PackedVector2Array()
		if a.size() > 0 and a[0] != null:
			var v: PackedVector3Array = a[0]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for k in ix:
				out.append(Vector2(v[k].x, v[k].y + 0.390625) / cap)
		_glyph[c] = [out, f.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 / cap]
	_glyph[" "] = [PackedVector2Array(), 0.36]
	_draw_pics()


static func _poly(nm: String, list: Array) -> void:
	var out: PackedVector2Array = _pics.get(nm, PackedVector2Array())
	for p: PackedVector2Array in list:
		for k in Geometry2D.triangulate_polygon(p):
			out.append(p[k])
	_pics[nm] = out


static func _ring(c: Vector2, r: Vector2, n: int, a0: float = 0.0, a1: float = TAU) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in (n if a1 - a0 > 6.28 else n + 1):
		var a := lerpf(a0, a1, float(k) / n)
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


static func _draw_pics() -> void:
	_poly("sun", [_ring(Vector2.ZERO, Vector2(0.24, 0.24), 16)])
	for k in 10:
		var a := TAU * k / 10.0
		var d := Vector2(cos(a), sin(a))
		_poly("sun", [PackedVector2Array([d * 0.29 + d.orthogonal() * 0.065, d * 0.5, d * 0.29 - d.orthogonal() * 0.065])])
	var moon := _ring(Vector2.ZERO, Vector2(0.46, 0.46), 14, 0.9, TAU - 0.9)
	var bite := _ring(Vector2(0.26, 0), Vector2(0.36, 0.38), 12, 1.25, TAU - 1.25)
	bite.reverse()
	moon.append_array(bite)
	_poly("moon", [moon])
	var star := PackedVector2Array()
	for k in 10:
		star.append(Vector2(sin(k * PI / 5.0), cos(k * PI / 5.0)) * (0.5 if k % 2 == 0 else 0.21))
	_poly("star", [star])
	for q in 3:
		var w := PackedVector2Array()
		for k in 13:
			w.append(Vector2(-0.5 + k / 12.0, 0.30 - q * 0.30 + sin(k / 12.0 * TAU * 1.5) * 0.085))
		for k in 13:
			w.append(Vector2(0.5 - k / 12.0, 0.18 - q * 0.30 + sin((12 - k) / 12.0 * TAU * 1.5) * 0.085))
		_poly("wave", [w])
	var ban := _ring(Vector2(0, 0.42), Vector2(0.62, 0.80), 12, PI + 0.62, TAU - 0.62)
	var ban2 := _ring(Vector2(0, 0.62), Vector2(0.52, 0.72), 12, PI + 0.62, TAU - 0.62)
	ban2.reverse()
	ban.append_array(ban2)
	_poly("banana", [ban])
	_poly("banana", [PackedVector2Array([Vector2(-0.53, 0.0), Vector2(-0.43, -0.05), Vector2(-0.44, 0.17), Vector2(-0.52, 0.17)])])
	_poly("dots", [_ring(Vector2(-0.28, 0.24), Vector2(0.19, 0.19), 12), _ring(Vector2(0.26, 0.28), Vector2(0.14, 0.14), 12), _ring(Vector2(0.16, -0.16), Vector2(0.24, 0.24), 14), _ring(Vector2(-0.30, -0.26), Vector2(0.13, 0.13), 12)])
	_poly("fish", [_ring(Vector2(0.08, 0), Vector2(0.38, 0.23), 16), PackedVector2Array([Vector2(-0.24, 0), Vector2(-0.5, 0.25), Vector2(-0.42, 0), Vector2(-0.5, -0.25)])])
	_poly("fish", [PackedVector2Array([Vector2(-0.02, 0.2), Vector2(0.2, 0.2), Vector2(-0.06, 0.38)])])
	_poly("koala", [_ring(Vector2(0, -0.08), Vector2(0.30, 0.34), 18), _ring(Vector2(-0.33, 0.22), Vector2(0.17, 0.18), 12), _ring(Vector2(0.33, 0.22), Vector2(0.17, 0.18), 12)])
	_poly("koala_face", [_ring(Vector2(0, -0.10), Vector2(0.075, 0.13), 10), _ring(Vector2(-0.14, 0.04), Vector2(0.038, 0.038), 8), _ring(Vector2(0.14, 0.04), Vector2(0.038, 0.038), 8)])
	_poly("croc", [PackedVector2Array([Vector2(-0.5, -0.06), Vector2(-0.1, -0.12), Vector2(0.28, -0.12), Vector2(0.5, 0.02), Vector2(0.24, 0.10), Vector2(0.06, 0.12), Vector2(-0.04, 0.22), Vector2(-0.14, 0.11), Vector2(-0.46, 0.05)])])
	for k in 6:
		_poly("croc", [PackedVector2Array([Vector2(-0.44 + k * 0.066, -0.075), Vector2(-0.38 + k * 0.066, -0.08), Vector2(-0.41 + k * 0.066, -0.17)])])
	_poly("arrow", [PackedVector2Array([Vector2(-0.5, -0.14), Vector2(0.06, -0.14), Vector2(0.06, -0.36), Vector2(0.5, 0), Vector2(0.06, 0.36), Vector2(0.06, 0.14), Vector2(-0.5, 0.14)])])
	_poly("diamond", [PackedVector2Array([Vector2(0, 0.5), Vector2(0.42, 0), Vector2(0, -0.5), Vector2(-0.42, 0)])])
	_poly("anchor", [PackedVector2Array([Vector2(-0.05, 0.22), Vector2(0.05, 0.22), Vector2(0.05, -0.34), Vector2(-0.05, -0.34)]), PackedVector2Array([Vector2(-0.2, 0.10), Vector2(0.2, 0.10), Vector2(0.2, 0.17), Vector2(-0.2, 0.17)])])
	var ring_o := _ring(Vector2(0, 0.33), Vector2(0.13, 0.13), 12, 0.0, TAU - 0.01)
	var ring_i := _ring(Vector2(0, 0.33), Vector2(0.065, 0.065), 12, 0.0, TAU - 0.01)
	ring_i.reverse()
	ring_o.append_array(ring_i)
	_poly("anchor", [ring_o])
	var hook := _ring(Vector2(0, -0.02), Vector2(0.44, 0.46), 12, PI + 0.25, TAU - 0.25)
	var hook2 := _ring(Vector2(0, 0.02), Vector2(0.32, 0.36), 12, PI + 0.25, TAU - 0.25)
	hook2.reverse()
	hook.append_array(hook2)
	_poly("anchor", [hook])
	_poly("glass", [PackedVector2Array([Vector2(-0.24, 0.5), Vector2(0.24, 0.5), Vector2(0.18, 0.06), Vector2(0.05, -0.04), Vector2(0.05, -0.36), Vector2(0.2, -0.44), Vector2(0.2, -0.5), Vector2(-0.2, -0.5), Vector2(-0.2, -0.44), Vector2(-0.05, -0.36), Vector2(-0.05, -0.04), Vector2(-0.18, 0.06)])])
	_poly("disc", [_ring(Vector2.ZERO, Vector2(0.5, 0.5), 32)])
	_poly("gull", [PackedVector2Array([Vector2(-0.5, 0.10), Vector2(-0.24, 0.24), Vector2(0.0, 0.02), Vector2(0.24, 0.24), Vector2(0.5, 0.10), Vector2(0.22, 0.13), Vector2(0.0, -0.10), Vector2(-0.22, 0.13)])])


static func width(s: String, size: float, stretch: float = 1.0) -> float:
	var x := 0.0
	for c in s:
		x += float((_glyph.get(c, _glyph[" "]) as Array)[1])
	return x * size * stretch


## Letters `size` high lying in the plane of `xf` (x = along, y = up, z = out of it), their middle at its origin.
static func text(m: Kit.Geo, xf: Transform3D, s: String, size: float, col: Color, stretch: float = 1.0, lean: float = 0.0, uv: Vector2 = Vector2(1.0, 0.0)) -> void:
	var x := -width(s, size, stretch) * 0.5
	for c in s:
		var g: Array = _glyph.get(c, _glyph[" "])
		var adv := float(g[1]) * size * stretch
		_flat(m, xf * Transform3D(Basis(Vector3(size * stretch, 0, 0), Vector3(size * lean, size, 0), Vector3(0, 0, 1)), Vector3(x + adv * 0.5, -size * 0.5, 0)), g[0], col, uv)
		x += adv


static func picture(m: Kit.Geo, xf: Transform3D, nm: String, w: float, h: float, col: Color, uv: Vector2 = Vector2(1.0, 0.0)) -> void:
	_flat(m, xf * Transform3D(Basis(Vector3(w, 0, 0), Vector3(0, h, 0), Vector3(0, 0, 1)), Vector3.ZERO), _pics[nm], col, uv)


static func _flat(m: Kit.Geo, xf: Transform3D, tris: PackedVector2Array, col: Color, uv: Vector2) -> void:
	var n := xf.basis.x.cross(xf.basis.y).normalized()
	var k := m.v.size()
	for q in range(0, tris.size(), 3):
		var a := tris[q]
		var b := tris[q + 1]
		var c := tris[q + 2]
		if (b - a).cross(c - a) > 0.0:                                 # Godot wants them clockwise seen from the front
			var t := b
			b = c
			c = t
		for p: Vector2 in [a, b, c]:
			m.v.append(xf * Vector3(p.x, p.y, 0.0))
			m.n.append(n)
			m.c.append(col)
			m.t.append(uv)
			m.i.append(k)
			k += 1


## A frame for something painted on a wall: `at` its middle, `n` straight out of the wall.
static func on_wall(at: Vector3, n: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), at)


## The same on the ground, to be read by somebody walking towards `ahead`.
static func on_ground(at: Vector3, ahead: Vector3) -> Transform3D:
	return Transform3D(Basis(ahead.cross(Vector3.UP), ahead, Vector3.UP), at)


# ================================================================ materials
static func boxes() -> ShaderMaterial:
	if _box == null:
		var sh := Shader.new()
		sh.code = BOX
		_box = ShaderMaterial.new()
		_box.shader = sh
		_box.set_shader_parameter("noise_tex", Look.noise_texture())
	return _box


static func far() -> ShaderMaterial:
	if _far == null:
		var sh := Shader.new()
		sh.code = FAR
		_far = ShaderMaterial.new()
		_far.shader = sh
	return _far


static func gulls() -> ShaderMaterial:
	if _gull == null:
		var sh := Shader.new()
		sh.code = GULL
		_gull = ShaderMaterial.new()
		_gull.shader = sh
	return _gull


const BOX := """
// Shipping containers: pressed ribs, sun-bleached paint, rust that runs down from the edges.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
varying flat int kind;
varying flat vec3 base;
varying flat float age;
void vertex() {
	op = VERTEX;
	on = NORMAL;
	kind = int(COLOR.a * 255.0 + 0.5);
	base = pow(COLOR.rgb, vec3(2.2));
	age = UV.y;
}
void fragment() {
	vec3 n = normalize(on);
	bool lying = abs(n.y) > 0.7;
	vec3 T = lying ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 B = lying ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	if (kind == 5) { T = vec3(0.0, 0.0, 1.0); B = vec3(1.0, 0.0, 0.0); }
	vec2 uv = vec2(dot(op, T), dot(op, B));
	vec2 id = vec2(age * 37.0, age * 91.0);
	float fw = length(vec2(dFdx(uv.x), dFdy(uv.x)));
	vec4 n1 = texture(noise_tex, uv / 3.1 + id);
	vec4 n2 = texture(noise_tex, uv / 0.71 + id * 1.7);
	vec4 streak = texture(noise_tex, vec2(uv.x / 0.9, uv.y / 11.0) + id);
	vec3 col = base;
	float rough = 0.56;
	float ao = 1.0;
	float tilt = 0.0;
	bool ribbed = kind == 0 || kind == 2 || kind == 3 || kind == 5;
	if (ribbed) {
		float p = fract(uv.x / 0.278);
		float aa = 1.0 - smoothstep(0.05, 0.16, fw);
		float in_ = smoothstep(0.36, 0.48, p) * (1.0 - smoothstep(0.88, 1.0, p));
		tilt = ((step(0.36, p) - step(0.48, p)) - step(0.88, p)) * 0.72 * aa;
		ao = 1.0 - 0.34 * in_ * aa - 0.10 * (1.0 - aa);
		if (kind == 2 || kind == 5) { tilt *= 0.45; ao = mix(1.0, ao, 0.6); }
	}
	if (kind == 6) {
		float g = texture(noise_tex, vec2(uv.x * 2.1, uv.y * 0.14)).g;
		col *= 0.70 + 0.55 * g;
		col *= 1.0 - 0.35 * smoothstep(0.5, 0.75, n1.r);
		rough = 0.85;
	} else if (kind == 4) {
		col *= 0.8 + 0.4 * n2.r;
		rough = 0.9;
	} else {
		col *= 0.93 + 0.10 * n1.r + 0.05 * (n2.g - 0.5);
		float pale = lying ? 0.17 : 0.08;                                    // the sun has been at the roofs for years
		float where = texture(noise_tex, uv / 8.0 + id).r;
		col = mix(col, vec3(dot(col, vec3(0.34))) * 0.6 + 0.24, pale * (0.35 + 0.65 * age) * smoothstep(0.30, 0.62, where));
		float grime = smoothstep(0.52, 0.80, streak.r * 0.62 + n1.b * 0.38);
		col *= 1.0 - 0.26 * grime * (lying ? 0.8 : 1.0);
		float th = mix(0.86, 0.66, age);
		float rust = smoothstep(th, th + 0.05, n1.r * 0.42 + n2.g * 0.30 + streak.g * 0.34);
		vec3 rc = mix(vec3(0.20, 0.075, 0.028), vec3(0.34, 0.15, 0.05), n2.r);
		col = mix(col, rc, rust * 0.85);
		rough = mix(0.50 + 0.12 * n1.r, 0.9, rust);
	}
	vec3 bump = normalize(n + T * tilt + (T * (n2.r - 0.5) + B * (n2.g - 0.5)) * 0.05);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.42;
	AO = ao * UV.x;
	AO_LIGHT_AFFECT = 0.0;
	ALBEDO *= mix(1.0, ao, 0.55);
}
"""


const FAR := """
// The other side of the harbour: hills, houses, towers of glass, the great bridge. COLOR.a: 0 plain, 1 glass tower, 2 leaves, 3 house.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;
varying vec3 op;
varying vec3 on;
varying flat int kind;
varying flat vec3 base;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	op = VERTEX;
	on = NORMAL;
	kind = int(COLOR.a * 255.0 + 0.5);
	base = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 n = normalize(on);
	vec3 col = base;
	float rough = 0.8;
	float spec = 0.4;
	if (kind == 1 && abs(n.y) < 0.5) {
		vec2 uv = vec2(dot(op, normalize(vec3(n.z, 0.0, -n.x))), op.y) / vec2(3.6, 3.8);
		float fw = max(fwidth(uv.x), fwidth(uv.y));
		float aa = 1.0 - smoothstep(0.35, 1.0, fw);
		vec2 f = fract(uv);
		float line = max(step(f.x, 0.14), step(f.y, 0.24));
		float r = h2(floor(uv));
		col = mix(col, mix(col * (0.55 + 0.5 * r), vec3(0.72, 0.76, 0.78), line), aa * 0.75);
		rough = 0.22;
		spec = 0.7;
	} else if (kind == 3 && abs(n.y) < 0.5) {
		vec2 uv = vec2(dot(op, normalize(vec3(n.z, 0.0, -n.x))), op.y) / vec2(2.9, 3.1);
		float fw = max(fwidth(uv.x), fwidth(uv.y));
		vec2 f = abs(fract(uv) - 0.5);
		float w = step(f.x, 0.22) * step(f.y, 0.24) * (1.0 - smoothstep(0.3, 0.9, fw));
		col = mix(col, vec3(0.05, 0.08, 0.10), w * 0.85);
	} else if (kind == 2) {
		vec2 q = floor(op.xz / 7.0 + op.y / 5.0);
		col *= 0.66 + 0.62 * h2(q) + 0.20 * (h2(floor(op.xz / 21.0)) - 0.5);
		rough = 1.0;
		spec = 0.1;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
}
"""


const GULL := """
// Gulls: each flies its own round over the harbour, flaps now and then and glides in between. No script: only the clock.
// Instance colour: r = how wide its circle is, g = where on it, b = how fast, a = which way round.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
varying vec3 tint;
void vertex() {
	vec4 w = INSTANCE_CUSTOM;
	float way = w.a > 0.5 ? 1.0 : -1.0;
	float r = 8.0 + w.r * 34.0;
	float a = w.g * 6.2832 + TIME * way * (0.10 + 0.22 * w.b);
	float beat = smoothstep(-0.1, 0.5, sin(TIME * (0.35 + 0.3 * w.b) + w.g * 40.0));
	float up = sin(TIME * (5.0 + 3.0 * w.r) + w.g * 90.0) * 0.55 * beat + 0.16;
	vec3 v = VERTEX;
	float s = abs(v.x);
	v.y += s * up - s * s * 0.35 * (up - 0.05);
	v.x *= 1.0 - 0.12 * abs(up);
	float bank = -0.45 * way;
	v.xy = vec2(v.x * cos(bank) - v.y * sin(bank), v.x * sin(bank) + v.y * cos(bank));
	float yaw = a;
	vec3 fwd = vec3(-sin(yaw), 0.0, cos(yaw)) * way;                     // along the circle
	vec3 side = vec3(cos(yaw), 0.0, sin(yaw)) * way;
	vec3 c = vec3(cos(a) * r, sin(TIME * 0.31 + w.g * 20.0) * 2.2, sin(a) * r);
	VERTEX = c + side * v.x + vec3(0.0, 1.0, 0.0) * v.y - fwd * v.z;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + side * -sign(v.x) * up);
	tint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	BACKLIGHT = tint * 0.35;
}
"""
