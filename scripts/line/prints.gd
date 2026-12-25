extends MultiMeshInstance3D
## Boot prints. Deep in snow (they stay the whole level), soft in sand and gravel; and what sticks to your boots comes along: wet
## prints on stone after wading, melted snow on a wooden floor, dust after sand. Everybody leaves them, so you can follow somebody
## through the snow. All of them are one mesh, drawn once; the oldest are used again.   step(who, ground) from fighter._footsteps

const LOOK := {                       # how deep, how many seconds it stays, how many steps it sticks to your boots
	"snow": [1.0, 900.0, 9], "sand": [0.85, 150.0, 5], "gravel": [0.38, 60.0, 0], "scrub": [0.26, 50.0, 0], "mud": [0.85, 240.0, 8]}
const HARD := ["stone", "concrete", "paving", "wood", "metal"]
const DUST := {"sand": Color(0.78, 0.66, 0.48, 0.26), "snow": Color(0.95, 0.97, 1.0, 0.34), "gravel": Color(0.58, 0.52, 0.45, 0.22), "scrub": Color(0.60, 0.53, 0.42, 0.18)}
const CODE := """
shader_type spatial;
// a flat box round each print: whatever is drawn inside it gets the print (the ground you see is finer than the one you walk on)
render_mode unshaded, blend_mul, fog_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, cull_front;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float now = 0.0;
uniform vec3 sun = vec3(0.4, 0.8, 0.4);
varying flat vec4 c;
varying flat vec3 bx;
varying flat vec3 by;
varying flat vec3 bz;
varying flat vec3 mid;
varying flat vec2 lit;
varying float far;
void vertex() {
	c = INSTANCE_CUSTOM;
	bx = MODEL_MATRIX[0].xyz;
	by = MODEL_MATRIX[1].xyz;
	bz = MODEL_MATRIX[2].xyz;
	mid = MODEL_MATRIX[3].xyz;
	vec3 s = transpose(mat3(MODEL_MATRIX)) * sun;
	lit = normalize(s.xz + vec2(1e-4)) * vec2(sign(c.z), 1.0) * clamp(length(s.xz) * 1.6, 0.25, 1.0);
	far = distance(CAMERA_POSITION_WORLD, mid);
	if (far > 31.0 || now - c.x > c.y) { VERTEX = vec3(0.0); }
}
float boot(vec2 q) {                   // 1 inside, 0 outside, soft at the edge
	float a = length((q - vec2(0.004, -0.055)) / vec2(0.050, 0.092)) - 1.0;
	float b = length((q - vec2(-0.002, 0.098)) / vec2(0.038, 0.046)) - 1.0;
	float k = clamp(0.5 + 0.5 * (b - a) / 0.5, 0.0, 1.0);
	float d = mix(b, a, k) - 0.10 * k * (1.0 - k);
	float tread = 0.16 * step(0.45, fract(q.y * 42.0 + abs(q.x) * 14.0));
	return (1.0 - smoothstep(-0.16, 0.16, d)) * (1.0 - tread);
}
void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz - mid;
	vec2 p = vec2(dot(w, bx) * sign(c.z), dot(w, bz));
	if (abs(dot(w, by)) > 0.11 || abs(p.x) > 0.075 || abs(p.y) > 0.17) { discard; }
	float h = boot(p);
	float age = now - c.x;
	float keep = clamp((c.y - age) / (c.y * 0.35), 0.0, 1.0) * (1.0 - smoothstep(20.0, 30.0, far)) * abs(c.z);
	if (keep < 0.01) { discard; }
	vec3 m = vec3(1.0);
	if (c.w < 0.5 || c.w > 2.5) {      // pressed in: dark inside, the wall towards the sun in shadow, the other one bright
		vec2 g = vec2(boot(p + vec2(0.008, 0.0)) - boot(p - vec2(0.008, 0.0)), boot(p + vec2(0.0, 0.008)) - boot(p - vec2(0.0, 0.008)));
		float edge = dot(g, lit);
		m = mix(vec3(1.0), c.w > 2.5 ? vec3(0.60, 0.69, 0.85) : vec3(0.58, 0.55, 0.52), h) * (1.0 - edge * 0.50);
	} else if (c.w < 1.5) {            // wet
		m = mix(vec3(1.0), vec3(0.50, 0.51, 0.54), h);
	} else {                           // dusty
		m = mix(vec3(1.0), vec3(1.16, 1.11, 1.02), h);
	}
	ALBEDO = mix(vec3(1.0), m, keep);
	ALPHA = 1.0;
}
"""

var game: Node
var _mat: ShaderMaterial
var _i := 0
var _t := 0.0
var _n := 0
var laid := 0


func setup(g: Node) -> void:
	game = g
	if DisplayServer.get_name() == "headless":
		return
	var q := BoxMesh.new()
	q.size = Vector3(0.15, 0.22, 0.34)
	var sh := Shader.new()
	sh.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.render_priority = -10
	q.material = _mat
	_n = [300, 700, 1200][Settings.quality]
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = _n
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-600, -100, -600), Vector3(1200, 300, 1200))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for l in g.find_children("*", "DirectionalLight3D", true, false):
		if (l as DirectionalLight3D).visible:
			_mat.set_shader_parameter("sun", (l as DirectionalLight3D).global_basis.z)
			break


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0 and _mat:
		_t = 0.25
		_mat.set_shader_parameter("now", game.clock)


## Somebody has put a foot down. `s` = game.ground_under(): what's below.
func step(u: Node3D, s: Dictionary, wet: bool) -> void:
	if _mat == null or s.is_empty():
		return
	var ground := str(s.get("surface", "stone"))
	var deep := ground == "snow"
	if not game.near_camera(u.global_position, 80.0 if deep else 45.0):
		return
	var v: Vector3 = u.velocity
	v.y = 0.0
	if v.length() < 0.5:
		return
	var f := v.normalized()
	var kind := 0.0
	var strong := 0.0
	var life := 60.0
	if wet:
		u.set_meta("soles", ["wet", 14])
		if not LOOK.has(ground):
			return
	if LOOK.has(ground):
		strong = LOOK[ground][0]
		life = LOOK[ground][1]
		kind = 3.0 if deep else 0.0
		if int(LOOK[ground][2]) > 0 and not wet:
			u.set_meta("soles", ["wet" if deep else "dust", int(LOOK[ground][2])])
	elif ground in HARD and u.has_meta("soles"):
		var q: Array = u.get_meta("soles")
		if int(q[1]) <= 0:
			return
		q[1] = int(q[1]) - 1
		kind = 1.0 if q[0] == "wet" else 2.0
		strong = clampf(int(q[1]) / 9.0, 0.12, 0.9)
		life = 26.0 if q[0] == "wet" else 50.0
	else:
		return
	var stride := 0.95 if u.sprinting else 0.72
	_lay(s["position"], s["normal"], f, 0.10, strong, life, kind)
	var b: Vector3 = u.global_position - f * stride
	var back: Dictionary = game.ground_under(b)
	if not back.is_empty() and str(back.get("surface", "stone")) == ground:
		_lay(back["position"], back["normal"], f, -0.10, strong, life, kind)
	if u.sprinting and DUST.has(ground) and game.fx and Settings.quality > 0 and game.near_camera(u.global_position, 32.0):
		for i in 2:
			game.fx._puff(s["position"] + Vector3(randf_range(-0.12, 0.12), 0.05, randf_range(-0.12, 0.12)), -f * 0.5 + Vector3(randf_range(-0.3, 0.3), randf_range(0.25, 0.6), randf_range(-0.3, 0.3)),
				DUST[ground], 0.12, randf_range(0.45, 0.8), randf_range(0.5, 0.9), 0.15, 2.4, 0.0, 2.0)


func _lay(p: Vector3, n: Vector3, f: Vector3, side: float, strong: float, life: float, kind: float) -> void:
	var up := n.normalized()
	if up.y < 0.6:
		return
	var z := -(f - up * f.dot(up)).normalized()          # the toes point to -Z
	z = z.rotated(up, -signf(side) * 0.12)
	var x := up.cross(z).normalized()
	multimesh.set_instance_transform(_i, Transform3D(Basis(x, up, z), p + x * side))
	multimesh.set_instance_custom_data(_i, Color(game.clock, life, strong * signf(side), kind))
	_i = (_i + 1) % _n
	laid += 1
	multimesh.visible_instance_count = mini(laid, _n)
