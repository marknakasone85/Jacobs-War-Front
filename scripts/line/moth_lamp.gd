extends Node3D
## A big floodlight under a high-voltage line (hunt 6): two masts, three wires between them, and the lamp right underneath. Hold E and it's
## on; whatever comes flying to it is in the wires. Then the fuse has gone, and it takes a while.
##   setup(game, id)     switch_on()     zap()  sparks, dark, a new fuse in `wait` seconds     blow_out()  a gust: off, you can switch it on again
##   state: "off", "on", "dead"         wires(): the middle of them

const HIGH := 6.6
const WIDE := 9.0
const LAMP := 2.7

var game: Node
var id := ""
var state := "off"
var t := 0.0
var _glass: StandardMaterial3D
var _led: StandardMaterial3D
var _light: OmniLight3D
var _k := 0.0
var _flash := 0.0
var _wires: StandardMaterial3D
var _beam: ShaderMaterial
var _halo: ShaderMaterial
static var _beam_sh: Shader
static var _halo_sh: Shader
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
varying float up;
varying vec3 n;
varying vec3 v;
void vertex() { up = UV.y; n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); v = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	float soft = pow(abs(dot(normalize(n), normalize(v))), 1.6);
	ALBEDO = vec3(1.0, 0.86, 0.58) * k * 0.55 * soft * pow(up, 1.7);
}
"""
const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float k = 0.0;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.84, 0.55) * k * (pow(max(0.0, 1.0 - d), 3.0) * 1.6 + 0.6 * smoothstep(0.16, 0.0, d));
}
"""


func setup(g: Node, nm: String) -> void:
	game = g
	id = nm
	var iron := _mat(Color(0.23, 0.26, 0.29), 0.5, 0.5)
	var wood := _mat(Color(0.25, 0.17, 0.11), 0.9)
	var white := _mat(Color(0.82, 0.86, 0.88), 0.25)
	_wires = _mat(Color(0.06, 0.06, 0.07), 0.6)
	_wires.emission_enabled = true
	_wires.emission = Color(0.55, 0.75, 1.0)
	_wires.emission_energy_multiplier = 0.0
	_glass = _mat(Color(0.65, 0.68, 0.66), 0.1)
	_glass.emission_enabled = true
	_glass.emission = Color(1.0, 0.86, 0.56)
	_glass.emission_energy_multiplier = 0.0
	_led = _mat(Color(0.1, 0.1, 0.1), 0.3)
	_led.emission_enabled = true
	_led.emission = Color(1.0, 0.12, 0.05)
	_led.emission_energy_multiplier = 1.5
	for s: float in [-1.0, 1.0]:
		_cyl(wood, 0.13, 0.17, HIGH + 1.2, Vector3(s * WIDE * 0.5, (HIGH + 1.2) * 0.5 - 0.3, 0))
		_box(wood, Vector3(0.14, 0.14, 2.3), Vector3(s * WIDE * 0.5, HIGH + 0.55, 0))
		for k in 3:
			_cyl(white, 0.07, 0.10, 0.34, Vector3(s * WIDE * 0.5, HIGH + 0.78, (k - 1) * 0.95))
		_box(_mat(Color(0.95, 0.75, 0.08), 0.6), Vector3(0.03, 0.42, 0.42), Vector3(s * (WIDE * 0.5 - 0.18), 1.75, 0), PI * 0.25)          # a yellow warning plate
		_solid(Vector3(0.36, HIGH, 0.36), Vector3(s * WIDE * 0.5, HIGH * 0.5, 0))
	for k in 3:                                    # the wires hang down a little in the middle
		var z := (k - 1) * 0.95
		var last := Vector3(-WIDE * 0.5, HIGH + 0.95, z)
		for i in range(1, 11):
			var x := lerpf(-WIDE * 0.5, WIDE * 0.5, i / 10.0)
			var p := Vector3(x, HIGH + 0.95 - 0.75 * (1.0 - pow(absf(i / 5.0 - 1.0), 2.0)), z)
			_rod(_wires, last, p, 0.028)
			last = p
	for i in 3:                                    # the lamp on its three legs, looking up
		var a := TAU * i / 3.0 + 0.5
		_rod(iron, Vector3(cos(a) * 0.95, 0, sin(a) * 0.95), Vector3(0, LAMP - 0.5, 0), 0.045)
	_cyl(iron, 0.62, 0.34, 0.62, Vector3(0, LAMP - 0.2, 0))
	_cyl(_glass, 0.56, 0.56, 0.06, Vector3(0, LAMP + 0.13, 0))
	_box(iron, Vector3(0.42, 0.6, 0.24), Vector3(0.95, 1.05, 0.55))
	_box(_led, Vector3(0.09, 0.09, 0.03), Vector3(0.95, 1.22, 0.68))
	_rod(iron, Vector3(0.95, 0, 0.55), Vector3(0.95, 0.8, 0.55), 0.04)
	_solid(Vector3(0.9, LAMP, 0.9), Vector3(0, LAMP * 0.5, 0))
	if _beam_sh == null:
		_beam_sh = Shader.new()
		_beam_sh.code = BEAM
		_halo_sh = Shader.new()
		_halo_sh.code = HALO
	_beam = ShaderMaterial.new()
	_beam.shader = _beam_sh
	var cone := CylinderMesh.new()             # its beam, straight up through the wires
	cone.top_radius = 4.6
	cone.bottom_radius = 0.5
	cone.height = 19.0
	cone.radial_segments = 28
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false
	_put(cone, _beam, Vector3(0, LAMP + 9.6, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo = ShaderMaterial.new()
	_halo.shader = _halo_sh
	var quad := QuadMesh.new()
	quad.size = Vector2(9.0, 9.0)
	_put(quad, _halo, Vector3(0, LAMP + 0.5, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.86, 0.60)
	_light.omni_range = 32.0
	_light.omni_attenuation = 1.1
	_light.light_energy = 0.0
	_light.position = Vector3(0, LAMP + 1.3, 0)
	_light.visible = false
	add_child(_light)
	game.blocks.append([self, 1.0, 1.0])


func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _put(mesh: PrimitiveMesh, mat: Material, p: Vector3) -> MeshInstance3D:
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = p
	add_child(m)
	return m


func _cyl(mat: Material, top: float, bottom: float, h: float, p: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 12
	_put(c, mat, p)


func _box(mat: Material, size: Vector3, p: Vector3, turn := 0.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	_put(b, mat, p).rotation.x = turn


func _rod(mat: Material, a: Vector3, b: Vector3, r: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 6
	c.rings = 1
	var m := _put(c, mat, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	m.basis = Basis(x, y, x.cross(y))


func _solid(size: Vector3, p: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = p
	b.add_child(cs)
	add_child(b)


func wires() -> Vector3:
	return global_position + Vector3(0, HIGH + 0.2, 0)


func switch_on() -> void:
	if state != "off":
		return
	state = "on"
	t = 0.0
	game.bank.play("reload/pistol", global_position, 8.0, 0.6)


func blow_out() -> void:
	if state == "on":
		state = "off"


func zap(wait: float) -> void:
	state = "dead"
	t = wait
	_flash = 1.0
	game.bank.play("boom/bang", wires(), 2.0, 1.7)
	game.bank.play("break/glass", global_position, 2.0, 1.4)
	if game.fx:
		for i in 46:
			var p := wires() + Vector3(randf_range(-3.5, 3.5), randf_range(-0.6, 0.6), randf_range(-1.2, 1.2))
			game.fx._spark(p, Vector3(randf_range(-7, 7), randf_range(-1, 9), randf_range(-7, 7)), randf_range(0.6, 1.5), 0.06, 9.0, Color(0.65, 0.85, 1.0) if i % 2 else Color(1.0, 0.85, 0.4), 0.9, 0.35)


func _process(dt: float) -> void:
	if state == "dead":
		t -= dt
		if t <= 0.0:
			state = "off"
	elif state == "on":
		t += dt
	_flash = maxf(0.0, _flash - dt * 1.6)
	_k = move_toward(_k, 1.0 if state == "on" else 0.0, dt * 4.0)
	var fl := _k * (0.92 + 0.08 * sin(game.clock * 23.0))
	_glass.emission_energy_multiplier = 9.0 * fl
	_light.visible = _k > 0.01 or _flash > 0.01
	_light.light_energy = 15.0 * fl + 22.0 * _flash * (0.5 + 0.5 * signf(sin(game.clock * 70.0)))
	_light.light_color = Color(1.0, 0.86, 0.60).lerp(Color(0.6, 0.8, 1.0), minf(1.0, _flash * 2.0))
	_wires.emission_energy_multiplier = 9.0 * _flash
	_beam.set_shader_parameter("k", fl)
	_halo.set_shader_parameter("k", fl + 2.0 * _flash)
	_led.emission = {"off": Color(1.0, 0.6, 0.05), "on": Color(0.1, 1.0, 0.25), "dead": Color(1.0, 0.08, 0.04)}[state]
	_led.emission_energy_multiplier = 2.5 if state != "dead" or fposmod(game.clock, 0.6) < 0.3 else 0.2
