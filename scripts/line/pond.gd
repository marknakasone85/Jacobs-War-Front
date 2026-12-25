extends Node3D
## A frozen pond (hunt 3): a sheet of ice on flat ground. It cracks when something very heavy stands on it (`load` 0..1), breaks, lies open
## for a while with its pieces floating, and freezes over again. People can walk on it. Looks only: the ground under it stays what it is.
##   setup(game, radius)     has(p, more)     crack(k)     break_up()     broken

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always;
uniform float cracked = 0.0;
uniform float open = 0.0;
uniform float radius = 8.0;
varying vec3 w;
varying vec2 o;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
float edge(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 g = vec2(float(x), float(y)); vec2 r = g + vec2(h2(i + g), h2(i + g + 7.7)) - f; float d = dot(r, r); if (d < a) { b = a; a = d; } else if (d < b) { b = d; } }
	return sqrt(b) - sqrt(a);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; o = VERTEX.xz; }
void fragment() {
	float r = length(o) / radius;
	float rim = r + 0.10 * (n2(o * 1.1) - 0.5) + 0.05 * (n2(o * 3.7) - 0.5);
	float in_ = 1.0 - smoothstep(0.90, 0.97, rim);
	float snow = smoothstep(0.52, 0.72, n2(w.xz * 0.45) * 0.7 + n2(w.xz * 1.9) * 0.3) * (1.0 - open);
	vec3 ice = mix(vec3(0.30, 0.47, 0.56), vec3(0.52, 0.68, 0.76), n2(w.xz * 0.8 + 4.0));
	float white = 1.0 - smoothstep(0.0, 0.035, edge(w.xz * 0.55));
	ice = mix(ice, vec3(0.80, 0.88, 0.92), white * 0.45);
	float big = 1.0 - smoothstep(0.0, 0.05 + 0.10 * cracked, edge(o * 0.42 + 3.0));
	big *= step(r, cracked * 1.2);
	ice = mix(ice, vec3(0.93, 0.97, 1.0), big * step(0.001, cracked));
	vec3 col = mix(ice, vec3(0.80, 0.85, 0.92), snow);
	float hole = 1.0 - smoothstep(open * 1.02 - 0.06, open * 1.02, rim + 0.08 * (n2(o * 0.9 + 9.0) - 0.5));
	hole *= step(0.001, open);
	vec3 water = vec3(0.012, 0.045, 0.065);
	ALBEDO = mix(col, water, hole);
	ROUGHNESS = mix(mix(0.12, 0.75, snow), 0.05, hole);
	SPECULAR = 0.6;
	float wob = sin(o.x * 2.3 + TIME * 1.6) * cos(o.y * 2.9 - TIME * 1.3);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wob * 0.10 * hole, 0.0, wob * 0.08 * hole, 0.0)).xyz);
	ALPHA = in_;
}
"""
var game: Node
var r := 8.0
var broken := false
var _m: ShaderMaterial
var _open := 0.0
var _want := 0.0
var _crack := 0.0
var _shards: Array = []
var _t := 0.0
static var _shader: Shader


func setup(g: Node, radius: float) -> void:
	game = g
	r = radius
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_m = ShaderMaterial.new()
	_m.shader = _shader
	_m.set_shader_parameter("radius", r)
	var p := PlaneMesh.new()
	p.size = Vector2(r * 2.1, r * 2.1)
	p.subdivide_width = 1
	p.subdivide_depth = 1
	p.material = _m
	var i := MeshInstance3D.new()
	i.mesh = p
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.66, 0.80, 0.86)
	white.roughness = 0.2
	for k in 15:
		var s := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.radial_segments = 5 + k % 3
		c.rings = 1
		var q := randf_range(0.5, 1.5)
		c.top_radius = q
		c.bottom_radius = q * 0.92
		c.height = 0.28
		c.material = white
		s.mesh = c
		var a := TAU * k / 15.0 + randf() * 0.4
		var d := r * randf_range(0.45, 0.9)
		s.position = Vector3(cos(a) * d, -0.4, sin(a) * d)
		s.rotation.y = randf() * TAU
		s.visible = false
		add_child(s)
		_shards.append(s)


func has(p: Vector3, more := 0.0) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < r + more and absf(p.y - global_position.y) < 5.0


## Something heavy is on it: it creaks, and the cracks run out from the middle.
func crack(k: float) -> void:
	if not broken:
		_crack = maxf(_crack, k)


func break_up() -> void:
	broken = true
	_want = 1.0
	_crack = 1.0
	game.bank.play("break/glass_big", global_position, 6.0, 0.55)
	game.bank.play("break/rock", global_position, 5.0, 0.7)
	Sfx.play3d("monster_slam", global_position, 3.0, 1.2)
	game.shake(global_position, 10.0)
	if game.fx:
		for i in 3:
			game.fx.explosion(global_position + Vector3(randf_range(-3, 3), 0.1, randf_range(-3, 3)), Vector3.UP, 2.2, "water")
	for s in _shards:
		s.visible = true


func freeze() -> void:
	broken = false
	_want = 0.0
	_crack = 0.0


func _process(dt: float) -> void:
	_t += dt
	_open = move_toward(_open, _want, dt * (3.0 if _want > _open else 0.35))
	if not broken:
		_crack = maxf(0.0, _crack - dt * 0.12)
	_m.set_shader_parameter("open", _open)
	_m.set_shader_parameter("cracked", _crack)
	for i in _shards.size():
		var s: MeshInstance3D = _shards[i]
		if not s.visible:
			continue
		s.position.y = lerpf(-0.45, 0.02 + 0.05 * sin(_t * 1.3 + i), _open)
		s.rotation.x = 0.10 * sin(_t * 0.9 + i * 2.0)
		s.rotation.z = 0.10 * cos(_t * 1.1 + i)
		if _open < 0.02 and not broken:
			s.visible = false
