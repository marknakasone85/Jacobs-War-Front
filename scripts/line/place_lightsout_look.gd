extends RefCounted
## The materials only Lights Out has. The solid ones grow out of Avalanche Station's snow (place_avalanche_look.gd), which grows out of
## town_kit.gd's one shader; new here is the night: northern lights that wander over the snow, snow that glitters, sea ice instead of rock
## by the water, and lamps that can go out third by third.
##   outdoor()            everything out of doors that no generator feeds (GLOW things shine for ever: they have batteries)
##   shell(i), room(i)    houses of the i-th third, outside (with snow) and inside (without); 3 = the lab: white light, on the last third
##   panes(i)             their windows: warm (the lab's: white), and seen from far away
##   lamps(i)             lamps out of doors on that generator
##   battery()            things indoors that go on shining when everything else is dark (strips on the floor, tanks, screens)
##   level(i, v)          how bright third i is: 1 as at the start, 0 = lights out
##   lights(power)        how bright the northern lights lie on the snow
##   water(), glass_box(), peaks(), beam(), steam(), halo(), fish(), bubbles() ... see below
## Thermal eyes (night.gd) take anything pink for something warm: nothing here has much more red and blue than green.

const Kit := preload("res://scripts/line/town_kit.gd")
const Look := preload("res://scripts/battle/look.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")

const THIRDS := 3
const GROUND := 40                      # the kinds only Avalanche Station's shader knows
const ICICLE := 41
const SNOW := 42
const CLEAR := Vector2(0.95, 0.0)       # daylight value of a thing without snow on it
const WHITE := Color(0.88, 0.91, 0.95, 42 / 255.0)
const ICE := Color(0.50, 0.70, 0.80, 41 / 255.0)
const ICE2 := Color(0.30, 0.54, 0.68, 41 / 255.0)
const WARM := Color(1.0, 0.66, 0.34)
const COOL := Color(0.80, 0.93, 1.0)    # the lab
const AQUA := Color(0.30, 0.86, 0.90)
const PAINT_GLOW := Color(0.10, 0.52, 0.38, 13 / 255.0)      # luminous paint round doors: you find them in the dark

static var _made := {}
static var _outside: Array = []         # materials the northern lights lie on
static var _fed: Array = []             # per third: [[material, uniform, value at full power], ...]


static func _begin() -> void:
	if _fed.is_empty():
		for i in THIRDS:
			_fed.append([])


# ================================================================ solid things
static func _night_like(snow: float) -> ShaderMaterial:
	if not _made.has("shader"):
		var code: String = (Snow._kit_like().shader as Shader).code
		var end := "\tEMISSION = glow + col * warm * UV.y * warm_energy;"
		var lies := "\tif (lies > 0.004) {"
		if not code.contains(end) or not code.contains(lies) or not code.contains("uniform float glow_energy"):
			push_warning("Lights Out: town_kit.gd's shader has changed, there are no northern lights on the snow")
		code = code.replace("uniform float glow_energy", UNIFORMS + "uniform float glow_energy").replace(lies, SEA_ICE + lies).replace(end, NIGHT).replace("open_ * blown * 0.62", "open_ * blown * 0.24")
		var sh := Shader.new()
		sh.code = code
		_made["shader"] = sh
	var m := ShaderMaterial.new()
	m.shader = _made["shader"]
	m.set_shader_parameter("noise_tex", Look.noise_texture())
	m.set_shader_parameter("normal_tex", Look.normal_texture())
	m.set_shader_parameter("snow_cover", snow)
	m.set_shader_parameter("warm", WARM)
	return m


static func outdoor() -> ShaderMaterial:
	if not _made.has("outdoor"):
		var m := _night_like(1.0)
		m.set_shader_parameter("glow_energy", 1.5)
		_made["outdoor"] = m
		_outside.append(m)
	return _made["outdoor"]


static func shell(i: int) -> ShaderMaterial:
	_begin()
	var key := "shell%d" % i
	if not _made.has(key):
		var m := _night_like(1.0)
		if i > 2:
			m.set_shader_parameter("warm", COOL)
		_feed(i, m, "glow_energy", 2.6)
		_feed(i, m, "warm_energy", 1.0)
		_made[key] = m
		_outside.append(m)
	return _made[key]


static func room(i: int) -> ShaderMaterial:
	_begin()
	var key := "room%d" % i
	if not _made.has(key):
		var m := _night_like(0.0)
		if i > 2:
			m.set_shader_parameter("warm", COOL)
		_feed(i, m, "glow_energy", 2.2)
		_feed(i, m, "warm_energy", 1.05)
		_feed(i, m, "lamps_on", 1.0)
		_made[key] = m
	return _made[key]


static func lamps(i: int) -> ShaderMaterial:
	_begin()
	var key := "lamps%d" % i
	if not _made.has(key):
		var m := _night_like(0.0)
		_feed(i, m, "glow_energy", 3.4)
		_made[key] = m
	return _made[key]


static func battery() -> ShaderMaterial:
	if not _made.has("battery"):
		var m := _night_like(0.0)
		m.set_shader_parameter("glow_energy", 1.35)
		m.set_shader_parameter("lamps_on", 0.0)
		_made["battery"] = m
	return _made["battery"]


## What stands in the water of a tank: lit by the tank's own lamp.
static func wet() -> ShaderMaterial:
	if not _made.has("wet"):
		var m := _night_like(0.0)
		m.set_shader_parameter("warm", AQUA)
		m.set_shader_parameter("warm_energy", 0.75)
		m.set_shader_parameter("glow_energy", 1.35)
		_made["wet"] = m
	return _made["wet"]


static func panes(i: int) -> ShaderMaterial:
	_begin()
	var key := "panes%d" % i
	if not _made.has(key):
		var m := ShaderMaterial.new()
		if not _made.has("pane"):
			var sh := Shader.new()
			sh.code = (Snow.panes(true).shader as Shader).code.replace("uniform float lit = 0.0;", "uniform float lit = 0.0;\nuniform vec3 inside : source_color = vec3(1.0, 0.76, 0.52);").replace("vec3 warm = vec3(1.0, 0.56, 0.23)", "vec3 warm = inside * inside * vec3(1.0, 0.96, 0.92)")
			_made["pane"] = sh
		m.shader = _made["pane"]
		if i > 2:
			m.set_shader_parameter("inside", Color(0.84, 0.94, 1.0))
		m.set_shader_parameter("noise_tex", Look.noise_texture())
		_feed(i, m, "lit", 1.35)
		_made[key] = m
	return _made[key]


static func _feed(i: int, m: ShaderMaterial, what: String, full: float) -> void:
	m.set_shader_parameter(what, full)
	_fed[mini(i, THIRDS - 1)].append([m, what, full])


static func level(i: int, v: float) -> void:
	_begin()
	for e: Array in _fed[i]:
		(e[0] as ShaderMaterial).set_shader_parameter(e[1], float(e[2]) * v)


static func lights(power: float) -> void:
	for m: ShaderMaterial in _outside:
		m.set_shader_parameter("aurora", power)
	for key: String in ["peaks"]:
		if _made.has(key):
			(_made[key] as ShaderMaterial).set_shader_parameter("aurora", power)


## Cloth in the wind: the same wind as the kit's own material gets.
static func breeze(to: Vector2, how: float) -> void:
	var d := to.normalized() if to.length() > 0.01 else Vector2(0.8, 0.6)
	for m: ShaderMaterial in _outside:
		m.set_shader_parameter("breeze", Vector3(d.x, d.y, how))


const UNIFORMS := """uniform float aurora = 1.0;          // how bright the northern lights lie on the snow
uniform float lamps_on = 1.0;        // 0: eyes get used to the dark, there's always a little blue left to see by
"""

const SEA_ICE := """	if (kind == 40) {                      // there's no rock in the frozen sea: its edges are blue
		float sea = 1.0 - smoothstep(0.30, 1.10, op.y);
		vec4 e1 = texture(noise_tex, vec2(op.x + op.z, op.y * 2.0) / 2.9);
		col = mix(col, mix(vec3(0.055, 0.150, 0.205), vec3(0.200, 0.400, 0.480), e1.r) * (0.75 + 0.5 * e1.g), sea);
		rough = mix(rough, 0.16, sea);
		spec = mix(spec, 0.7, sea);
	}
"""

const NIGHT := """	float open_sky = smoothstep(0.80, 0.97, UV.x);
	vec3 shine = vec3(0.0);
	if (open_sky > 0.01 && aurora > 0.0) {
		vec2 aq = vec2(op.x * 0.94 + op.z * 0.34, op.z * 0.94 - op.x * 0.34);
		float b1 = textureLod(noise_tex, vec2(aq.x / 230.0, aq.y / 96.0) + vec2(TIME * 0.0050, TIME * 0.0021), 1.5).r;
		float b2 = textureLod(noise_tex, vec2(aq.x / 128.0, aq.y / 61.0) - vec2(TIME * 0.0042, TIME * 0.0013), 1.5).r;
		float band = smoothstep(0.38, 0.70, b1 * 0.55 + b2 * 0.45 + 0.05 * sin(TIME * 0.31 + aq.x * 0.025));
		shine = mix(vec3(0.010, 0.122, 0.062), vec3(0.032, 0.040, 0.160), smoothstep(0.46, 0.66, b2)) * (0.08 + 0.95 * band);
		shine *= aurora * open_sky * (0.30 + 0.70 * max(n.y, 0.0));
	}
	vec3 dark_eyes = mix(vec3(0.040, 0.076, 0.102), vec3(0.018, 0.018, 0.018), lamps_on) * (1.0 - open_sky) * (0.75 + 0.35 * n.y);
	EMISSION = glow + col * (warm * UV.y * warm_energy + shine + dark_eyes);
	if (lies > 0.5 && open_sky > 0.5) {    // snow glitters: single crystals, only close by, and other ones with every step you take
		float near_ = 1.0 - smoothstep(5.0, 17.0, length(VERTEX));
		if (near_ > 0.01) {
			vec2 cell = floor((n.y > 0.5 ? op.xz : vec2(op.x + op.z, op.y)) * 62.0);
			float g1 = h2(cell);
			float tw = step(0.9945, g1) * smoothstep(0.55, 1.0, sin(dot(VIEW, vec3(71.0, 53.0, 37.0)) + g1 * 9000.0));
			EMISSION += mix(vec3(0.42, 0.95, 0.74), vec3(0.70, 0.86, 1.0), h2(cell + 5.0)) * tw * near_ * (0.35 + 0.35 * aurora);
		}
	}
"""


# ================================================================ water and glass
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


## The water in a tank, seen through its glass: dim blue-green with light dancing in it; darker the deeper you look into it.
static func glass_box() -> ShaderMaterial:
	return _own("glass_box", TANK)


## The same, for the small tanks: clear enough to see every fish.
static func small_tank() -> ShaderMaterial:
	if not _made.has("small_tank"):
		var m := glass_box().duplicate() as ShaderMaterial
		m.set_shader_parameter("thick", 0.30)
		m.set_shader_parameter("glow", 0.42)
		m.set_shader_parameter("high", 2.6)
		_made["small_tank"] = m
	return _made["small_tank"]


## The top of the water in tanks and pools, and what runs out over the floor. "wide" 0..1: how far it has spread.
static func surface() -> ShaderMaterial:
	return _own("surface", SURFACE)


static func puddle() -> ShaderMaterial:
	return _own("puddle", PUDDLE)


const TANK := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float thick = 0.68;          // how much of what's inside the water hides
uniform float glow = 0.26;
uniform float foot = 2.7;             // where the water starts, and how deep it is
uniform float high = 6.2;
varying vec3 op;
varying vec3 on;
void vertex() { op = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; on = NORMAL; }
void fragment() {
	vec2 uv = abs(on.y) > 0.5 ? op.xz : vec2(op.x * on.z + op.z * on.x, op.y);
	float w1 = texture(noise_tex, uv / 3.1 + vec2(TIME * 0.021, TIME * 0.013)).a;
	float w2 = texture(noise_tex, uv / 2.3 - vec2(TIME * 0.017, -TIME * 0.019) + 0.4).a;
	float dance = 1.0 - smoothstep(0.0, 0.16, w1 + w2 * 0.7);
	float mist = texture(noise_tex, uv / 6.0 + vec2(0.0, TIME * 0.008)).r;
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	float up = clamp((op.y - foot) / high, 0.0, 1.0);
	vec3 deep = mix(vec3(0.010, 0.075, 0.120), vec3(0.060, 0.400, 0.440), up);
	ALBEDO = vec3(0.01, 0.03, 0.04);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
	EMISSION = (deep * (0.75 + 0.5 * mist) + vec3(0.10, 0.36, 0.36) * dance * (0.25 + 0.75 * up)) * glow * 1.6;
	ALPHA = clamp(thick * (0.62 + 0.30 * mist) + 0.45 * f, 0.0, 0.96);
}
"""

const SURFACE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(noise_tex, wp.xz / 1.7 + vec2(TIME * 0.05, TIME * 0.02));
	vec4 b = texture(noise_tex, wp.xz / 0.9 - vec2(TIME * 0.03, TIME * 0.06));
	vec2 s = (a.rg + b.gr - 1.0) * 0.16;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = vec3(0.03, 0.14, 0.17);
	EMISSION = vec3(0.02, 0.17, 0.19) * (0.5 + 0.8 * (1.0 - smoothstep(0.0, 0.2, a.a + b.a)));
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	ALPHA = 0.62;
}
"""

const PUDDLE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wide = 0.0;
uniform float run = 1.0;             // 1 it's still running, 0 it lies still
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float edge = texture(noise_tex, wp.xz / 7.0).r * 0.55 + texture(noise_tex, wp.xz / 1.9 + 0.3).r * 0.18;
	float d = max(length(c), max(abs(c.x), abs(c.y)) * 0.94) + (edge - 0.36) * 0.55;
	float a = 1.0 - smoothstep(wide - 0.05, wide, d);
	vec4 w = texture(noise_tex, wp.xz / 1.3 + vec2(-TIME * 0.35, TIME * 0.04) * run);
	vec2 s = (w.rg - 0.5) * (0.05 + 0.55 * run);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
	float foam = smoothstep(0.55, 0.75, w.g) * run * smoothstep(wide - 0.45, wide, d);
	ALBEDO = mix(vec3(0.02, 0.08, 0.10), vec3(0.75, 0.85, 0.88), foam);
	EMISSION = vec3(0.01, 0.07, 0.08) * (0.4 + run);
	ROUGHNESS = mix(0.04, 0.6, foam);
	SPECULAR = 0.7;
	ALPHA = a * mix(0.60, 0.9, foam);
}
"""


# ================================================================ far away, light, breath
## Mountains across the fjord: dark blue against the lights, a little green on the snow that looks up at them.
static func peaks() -> ShaderMaterial:
	return _own("peaks", PEAKS)


## A searchlight's beam. The mesh is a cone with UV.y = 0 at the lamp, 1 at its far end. "on" 0..1.
static func beam_shader() -> Shader:
	return _own("beam", BEAM).shader


## Warm breath from chimneys and vents: billboards that rise, grow and vanish. One MultiMesh; INSTANCE_CUSTOM = when, how big,
## which third feeds it, how fast.
static func steam() -> ShaderMaterial:
	return _own("steam", STEAM)


## The ring of light round a street lamp in icy air. INSTANCE_CUSTOM = its third, how wide, white (1) or warm (0).
static func halo() -> ShaderMaterial:
	return _own("halo", HALO)


## Fish: each one swims its own way round, tail wagging. INSTANCE_CUSTOM = [when, how fast, how far round, up and down].
static func fish() -> ShaderMaterial:
	return _own("fish", FISH)


## Bubbles in the big tank.
static func bubbles() -> ShaderMaterial:
	return _own("bubbles", BUBBLES)


static func fed(v: Vector3) -> void:          # how much power each third has: for what draws all three in one go
	for key: String in ["steam", "halo"]:
		if _made.has(key):
			(_made[key] as ShaderMaterial).set_shader_parameter("fed", v)


const PEAKS := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, fog_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float aurora = 1.0;
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 n = normalize(on);
	vec4 a = texture(noise_tex, vec2(op.x + op.z * 0.6, op.y + op.z * 0.5) / 260.0);
	vec4 b = texture(noise_tex, vec2(op.x - op.z * 0.4, op.y * 1.4 + op.x * 0.3) / 62.0);
	float s = smoothstep(0.46, 0.68, n.y + (a.r - 0.5) * 0.55 + (b.r - 0.5) * 0.40);
	vec3 rock = mix(vec3(0.0016, 0.0036, 0.0080), vec3(0.0040, 0.0075, 0.0140), b.r);
	vec3 snow = vec3(0.0085, 0.0200, 0.0360) * (0.65 + 0.7 * a.g);
	float moon = max(dot(n, normalize(vec3(-0.62, 0.56, 0.55))), 0.0);
	float wander = 0.55 + 0.45 * sin(op.x * 0.006 + op.z * 0.004 + TIME * 0.12 + 2.0 * a.r);
	snow += vec3(0.0120, 0.0210, 0.0300) * moon + mix(vec3(0.003, 0.030, 0.016), vec3(0.007, 0.009, 0.034), a.b) * wander * aurora * max(n.y, 0.0);
	float haze = exp(-max(op.y, 0.0) / 46.0) * 0.55;
	ALBEDO = mix(mix(rock, snow, s), vec3(0.0050, 0.0150, 0.0260), haze);
}
"""

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float on = 1.0;
uniform vec3 colour : source_color = vec3(0.86, 0.95, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float along = UV.y;
	float a = pow(face, 1.8) * (1.0 - smoothstep(0.25, 1.0, along)) * mix(1.0, 0.24, smoothstep(0.0, 0.5, along));
	float mist = texture(noise_tex, vec2(wp.x + wp.z, wp.y * 1.6) / 9.0 + vec2(TIME * 0.05, TIME * 0.012)).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((VERTEX.z - v.z / v.w) / 2.5, 0.0, 1.0);
	float close_ = smoothstep(0.6, 5.0, length(VERTEX));
	ALBEDO = colour * a * (0.55 + 0.9 * mist) * soft * close_ * on * 0.20;
}
"""

const STEAM := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 fed = vec3(1.0);
uniform vec2 wind = vec2(0.9, 0.25);
varying float a;
varying vec2 seed;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = fract(TIME * c.w + c.x);
	float on = c.z < 0.5 ? fed.x : (c.z < 1.5 ? fed.y : fed.z);
	float size = c.y * mix(0.35, 2.6, sqrt(t));
	vec3 o = MODEL_MATRIX[3].xyz + vec3(wind.x * t * t * 5.0, c.y * (1.0 + t * 7.0), wind.y * t * t * 5.0) + vec3(sin(c.x * 50.0 + t * 5.0), 0.0, cos(c.x * 70.0 + t * 4.0)) * 0.22 * c.y * t;
	vec4 v = VIEW_MATRIX * vec4(o, 1.0);
	float turn = c.x * 20.0 + t * 0.8;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	v.xy += q;
	VERTEX = v.xyz;
	a = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.30, 1.0, t)) * on;
	seed = vec2(c.x * 7.0, c.x * 13.0);
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 0.32 + seed).r;
	float r = smoothstep(1.0, 0.15, length(c) + (n - 0.5) * 0.9);
	ALBEDO = vec3(0.115, 0.165, 0.200);
	ALPHA = r * a * 0.34;
}
"""

const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
uniform vec3 fed = vec3(1.0);
uniform vec3 colour : source_color = vec3(1.0, 0.66, 0.34);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying float on;
varying float deep;
varying float cool;
void vertex() {
	cool = INSTANCE_CUSTOM.z;
	float c = INSTANCE_CUSTOM.x;
	on = c < 0.5 ? fed.x : (c < 1.5 ? fed.y : fed.z);
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	v.xy += VERTEX.xy * INSTANCE_CUSTOM.y;
	deep = v.z;
	VERTEX = v.xyz;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float soft = clamp((deep - v.z / v.w) / 1.2 + 0.3, 0.0, 1.0);
	float ring = exp(-r * r * 9.0) * 0.55 + exp(-r * r * 70.0) * 0.9 + 0.05 * smoothstep(0.10, 0.0, abs(r - 0.62)) * (1.0 - r);
	ALBEDO = mix(colour, vec3(0.60, 0.86, 1.0), cool) * ring * max(0.0, 1.0 - r) * on * soft * 0.42;
}
"""

const FISH := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, shadows_disabled, skip_vertex_transform;
varying vec3 c;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;                        // when, how fast, how far round (x), how far round (z)
	float t = TIME * k.y + k.x * 6.2832;
	vec3 at = vec3(cos(t) * k.z, 0.10 * sin(t * 1.7 + k.x * 9.0), sin(t) * k.w);
	vec3 to = normalize(vec3(-sin(t) * k.z, 0.17 * cos(t * 1.7 + k.x * 9.0) * 0.5, cos(t) * k.w) * sign(k.y));
	vec3 side = normalize(cross(to, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, to);
	vec3 v = VERTEX;                                  // its nose points to -Z
	v.x += sin(TIME * (7.0 + 5.0 * k.x) + v.z * 11.0 + k.x * 30.0) * 0.09 * smoothstep(-0.05, 0.32, v.z);
	mat3 turn = mat3(side, up, -to);
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 w = MODEL_MATRIX[3].xyz + at + turn * v * s;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(turn * NORMAL, 0.0)).xyz);
	c = COLOR.rgb;
}
void fragment() {
	ALBEDO = c;
	ROUGHNESS = 0.3;
	EMISSION = c * 0.38;
}
"""

const BUBBLES := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float high = 5.6;
varying float a;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;                        // when, size, speed, sway
	float t = fract(TIME * k.z + k.x);
	vec3 o = MODEL_MATRIX[3].xyz + vec3(sin(t * 16.0 + k.x * 40.0) * k.w, t * high, cos(t * 13.0 + k.x * 60.0) * k.w);
	vec4 v = VIEW_MATRIX * vec4(o, 1.0);
	v.xy += VERTEX.xy * k.y * (0.6 + 0.6 * t);
	VERTEX = v.xyz;
	a = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.94, 1.0, t));
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float ring = smoothstep(1.0, 0.86, r) * (0.18 + 0.82 * smoothstep(0.55, 0.92, r)) + 0.8 * smoothstep(0.30, 0.0, length(c - vec2(-0.35, 0.38)));
	ALBEDO = vec3(0.20, 0.56, 0.58) * ring * a * 0.55;
}
"""


# ================================================================ building with snow and ice (place_avalanche_look.gd has more)
static func skin(m: Kit.Geo, rows: Array, col: Color, toward: Vector3) -> void:
	Snow.skin(m, rows, col, toward)


static func heap(m: Kit.Geo, pts: PackedVector3Array, w: float, h: float, rng: RandomNumberGenerator, col := WHITE) -> void:
	Snow.heap(m, pts, w, h, rng, col)


## A slab of sea ice pushed up on its edge: a thick crooked plate. xf: its middle; size: wide, thick, long.
static func slab(m: Kit.Geo, xf: Transform3D, size: Vector3, rng: RandomNumberGenerator, snowy := true) -> void:
	var n := 6
	var top := []
	var low := []
	for k in n:
		var a := TAU * (k + rng.randf_range(-0.28, 0.28)) / n
		var r := rng.randf_range(0.86, 1.08)
		var p := Vector3(cos(a) * size.x * 0.5 * r, 0, sin(a) * size.z * 0.5 * r)
		top.append(xf * (p + Vector3(0, size.y * 0.5, 0)))
		low.append(xf * (p * rng.randf_range(0.90, 0.98) - Vector3(0, size.y * 0.5, 0)))
	var c := xf * Vector3(0, size.y * 0.5, 0)
	var d := xf * Vector3(0, -size.y * 0.5, 0)
	var up := xf.basis.y.normalized()
	for k in n:
		var q := (k + 1) % n
		m.tri(top[k], top[q], c, up, WHITE if snowy and up.y > 0.35 else ICE)
		m.tri(low[k], low[q], d, -up, ICE2)
		var out := ((top[k] as Vector3) + (top[q] as Vector3)) * 0.5 - c
		m.face(top[k], top[q], low[q], low[k], ICE if k % 2 else ICE2, out)
