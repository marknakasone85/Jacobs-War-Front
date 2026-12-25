extends StaticBody3D
## A big brass bell on an iron post (tram stops, the school, the harbour). Shoot it or hold E beside it and it rings. Hunt 2: Thunderback
## can't stand it. It has a few fields of a fighter, so a bullet counts as a hit on it (shots.gd) and the crosshair can say what it is.
##   setup(game, id)     signal rung(bell)     ring(secs)     smash()  a heap of scrap, until mend()

signal rung(bell: Node)

var game: Node
var uid := 0
var team := 0
var kit_id := "thing"
var kit := {"name": "Bell: shoot it"}
var alive := true
var downed := false
var call_sign := "Bell"
var armor := 0.0
var id := ""
var broken := false
var ringing := 0.0
var rest := 0.0                   # so long it only goes "clonk": it has just been rung
var _swing: Node3D
var _post: Node3D
var _t := 0.0
var _p: AudioStreamPlayer3D
static var _ding: AudioStreamWAV
static var _brass: StandardMaterial3D
static var _iron: StandardMaterial3D


func setup(g: Node, nm: String) -> void:
	game = g
	id = nm
	uid = g.next_uid()
	collision_layer = 4 | 1024
	collision_mask = 0
	if _brass == null:
		_brass = StandardMaterial3D.new()
		_brass.albedo_color = Color(0.86, 0.62, 0.22)
		_brass.metallic = 0.75
		_brass.roughness = 0.28
		_brass.emission_enabled = true
		_brass.emission = Color(0.9, 0.6, 0.15)
		_brass.emission_energy_multiplier = 0.22
		_brass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_iron = StandardMaterial3D.new()
		_iron.albedo_color = Color(0.09, 0.14, 0.12)
		_iron.roughness = 0.5
		_iron.metallic = 0.4
	_post = Node3D.new()
	add_child(_post)
	_cyl(_post, 0.075, 0.11, 3.9, Vector3(0, 1.95, 0))
	_cyl(_post, 0.20, 0.30, 0.35, Vector3(0, 0.17, 0))
	var arm := _cyl(_post, 0.05, 0.05, 1.25, Vector3(0.55, 3.8, 0))
	arm.rotation.z = PI * 0.5
	var strut := _cyl(_post, 0.03, 0.03, 0.95, Vector3(0.36, 3.45, 0))
	strut.rotation.z = -0.85
	_swing = Node3D.new()
	_swing.position = Vector3(1.05, 3.72, 0)
	_post.add_child(_swing)
	var m := MeshInstance3D.new()
	m.mesh = _bell_mesh()
	m.material_override = _brass
	_swing.add_child(m)
	var clap := _cyl(_swing, 0.03, 0.03, 0.75, Vector3(0, -0.6, 0))
	clap.name = "Clap"
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.78                   # (a bit bigger than it looks: it's for children)
	cs.shape = s
	cs.position = Vector3(1.05, 3.2, 0)
	add_child(cs)
	_p = AudioStreamPlayer3D.new()
	if _ding == null:
		_ding = _make_ding()
	_p.stream = _ding
	_p.unit_size = 26.0
	_p.max_db = 6.0
	_p.position = Vector3(1.05, 3.2, 0)
	if AudioServer.get_bus_index(&"SFX") >= 0:
		_p.bus = &"SFX"
	add_child(_p)


func _cyl(to: Node3D, top: float, bottom: float, h: float, p: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 14
	c.material = _iron
	m.mesh = c
	m.position = p
	to.add_child(m)
	return m


static func _bell_mesh() -> ArrayMesh:
	var prof := [[0.0, 0.06], [-0.02, 0.17], [-0.10, 0.26], [-0.28, 0.31], [-0.52, 0.36], [-0.72, 0.45], [-0.84, 0.58], [-0.90, 0.60], [-0.88, 0.52]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in prof.size() - 1:
		for k in 28:
			var a := TAU * k / 28.0
			var b := TAU * (k + 1) / 28.0
			var p := [Vector3(cos(a) * prof[i][1], prof[i][0], sin(a) * prof[i][1]), Vector3(cos(b) * prof[i][1], prof[i][0], sin(b) * prof[i][1]),
				Vector3(cos(b) * prof[i + 1][1], prof[i + 1][0], sin(b) * prof[i + 1][1]), Vector3(cos(a) * prof[i + 1][1], prof[i + 1][0], sin(a) * prof[i + 1][1])]
			for v in [p[0], p[1], p[2], p[0], p[2], p[3]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Struck brass: a handful of tones that don't quite fit, each dying away in its own time.
static func _make_ding() -> AudioStreamWAV:
	const RATE := 22050
	var n := int(RATE * 1.6)
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for q in [[523.0, 0.34, 1.6], [1046.0, 0.30, 2.6], [1250.0, 0.22, 3.4], [1570.0, 0.20, 4.2], [2110.0, 0.16, 6.0], [2870.0, 0.10, 9.0], [3950.0, 0.08, 16.0]]:
			v += sin(TAU * float(q[0]) * t) * float(q[1]) * exp(-t * float(q[2]))
		v *= minf(1.0, t * 900.0)
		d.encode_s16(i * 2, int(clampf(v * 0.8, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	return s


## A bullet, a rocket's splinter.
func take_hit(_dmg: float, _from: Vector3, shooter: int, _at: Vector3, _how: String) -> void:
	if game.wire and not game.wire.host:          # (a friend's computer: the host says whether it rings)
		return
	if not broken and by_somebody(shooter):
		strike()


## People ring bells. A stray bullet of your own team doesn't: it would use up the trick when you don't want it.
func by_somebody(u: int) -> bool:
	var f: Node = game.by_uid(u)
	return f != null and int(f.team) == 1 and (f.is_player or f.brain == null)


func strike() -> void:
	if broken:
		return
	if rest > 0.0:
		if not _p.playing:
			_p.volume_db = -14.0
			_p.pitch_scale = 0.7
			_p.play()
		return
	rung.emit(self)
	if ringing <= 0.0:                 # nobody took any notice: one ding
		ring(1.4)


func ring(secs: float) -> void:
	ringing = secs
	rest = secs + 1.5


func where() -> Vector3:
	return to_global(Vector3(1.05, 3.2, 0))


func smash() -> void:
	broken = true
	ringing = 0.0
	(get_child(1) as CollisionShape3D).disabled = true
	_post.rotation = Vector3(1.45, 0.4, 0.0)
	_post.position = Vector3(0, 0.12, 0)
	if game.fx:
		for i in 10:
			game.fx._spark(where(), Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4)), 0.8, 0.04, 6.0, Color(1.0, 0.8, 0.4))
	game.bank.play("break/metal", global_position, 6.0, 0.8)


func mend() -> void:
	broken = false
	rest = 0.0
	(get_child(1) as CollisionShape3D).disabled = false
	_post.rotation = Vector3.ZERO
	_post.position = Vector3.ZERO
	_p.volume_db = -8.0
	_p.pitch_scale = 1.2
	_p.play()


func _physics_process(dt: float) -> void:
	rest = maxf(0.0, rest - dt)
	if ringing > 0.0:
		ringing -= dt
		_t += dt
		_swing.rotation.x = sin(_t * 9.0) * 0.75 * minf(1.0, ringing * 1.5)
		if fposmod(_t, 0.349) < dt:
			_p.volume_db = 2.0
			_p.pitch_scale = randf_range(0.98, 1.02)
			_p.play()
	elif not broken:
		_swing.rotation.x = lerpf(_swing.rotation.x, 0.0, minf(1.0, dt * 3.0))
