extends CanvasLayer
## Night eyes (N): your own, the green ones that make a little light a lot, and thermal, where warm things glow white, through
## smoke and bushes too. Each is worse at something: green is blinded by fire and searchlights, thermal can't tell doors
## from walls. Only in levels that hand them out (`have` = true).

const NAMES := ["Your own eyes", "Green night vision", "Thermal"]
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;
uniform float gain = 1.0;
uniform float t = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(screen, uv, 0.0).rgb;
	vec3 glow = textureLod(screen, uv, 3.5).rgb;
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	float g = dot(glow, vec3(0.30, 0.59, 0.11));
	float n = hash(floor(uv * vec2(960.0, 600.0)) + fract(t) * 61.0);
	vec2 d = (uv - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float ring = 1.0 - smoothstep(0.50, 0.72, length(d));
	if (mode == 1) {
		float v = pow(clamp(l * gain, 0.0, 6.0), 0.62) + g * gain * 0.35;
		v += (n - 0.5) * 0.13;
		v *= 0.94 + 0.06 * sin(uv.y * 900.0);
		COLOR = vec4(vec3(0.16, 1.0, 0.30) * v * ring + vec3(0.6, 0.9, 0.6) * max(0.0, v - 1.1) * ring, 1.0);
	} else {
		float v = pow(clamp(l * gain * 0.35, 0.0, 1.0), 0.8) * 0.34 + 0.05;
		v += (n - 0.5) * 0.04;
		// warm things wear magenta (night.gd _coat): nothing else is that colour
		float hot = smoothstep(0.06, 0.34, min(c.r, c.b) - c.g);
		float halo = smoothstep(0.05, 0.5, min(glow.r, glow.b) - glow.g);
		v = mix(v, 1.0 - n * 0.06, hot) + halo * 0.18;
		COLOR = vec4(mix(vec3(0.80, 0.88, 1.0), vec3(1.0, 0.98, 0.94), hot) * v * (0.4 + 0.6 * ring), 1.0);
	}
}
"""

var game: Node
var have := false
var mode := 0
var _rect: ColorRect
var _mat: ShaderMaterial
var _hot: Control                    # warm things, drawn over the cold picture
var _warm: StandardMaterial3D
var _worn: Array = []                # meshes that carry the warm coat now


func setup(g: Node) -> void:
	game = g
	layer = 5                          # under the HUD (10)
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var s := Shader.new()
	s.code = SHADER
	_mat.shader = s
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	_warm = StandardMaterial3D.new()
	_warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warm.albedo_color = Color(1.0, 0.0, 1.0, 0.98)
	_warm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warm.render_priority = 100          # drawn after smoke and snow: warmth shows through them, but not through walls
	_warm.disable_fog = true


func next() -> void:
	if not have:
		return
	mode = (mode + 1) % 3
	_mat.set_shader_parameter("mode", mode)
	_rect.visible = mode > 0
	_coat(mode == 2)
	game.bank.play_flat("reload/pistol", -4.0, 1.6)
	game.hud.note(NAMES[mode])


## Everybody warm (people, engines, fires) gets a white coat while thermal is on.
func _coat(on: bool) -> void:
	for m in _worn:
		if is_instance_valid(m):
			m.material_overlay = null
	_worn.clear()
	if not on:
		return
	for u in game.fighters:
		if u.alive and u.model:
			for m in u.model.find_children("*", "MeshInstance3D", true, false):
				m.material_overlay = _warm
				_worn.append(m)


var _coat_t := 0.0

func _process(dt: float) -> void:
	if mode == 0:
		return
	_mat.set_shader_parameter("t", game.clock)
	# green: the tube turns itself down when something bright is near
	var flash := 0.0
	for h in game.hulls:
		if is_instance_valid(h) and not h.alive and game.near_camera(h.global_position, 25.0) and game.cam.is_position_in_frustum(h.global_position):
			flash += 0.5
	_mat.set_shader_parameter("gain", (9.0 if mode == 1 else 3.0) / (1.0 + flash))
	if mode == 2:
		_coat_t -= dt
		if _coat_t <= 0.0:
			_coat_t = 0.7
			_coat(true)
