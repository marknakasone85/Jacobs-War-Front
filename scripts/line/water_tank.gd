extends StaticBody3D
## A water tank on four legs, with a big hatch in its floor (hunt 8: the Ember Queen can't stand water). Shoot it and the hatch drops open:
## everything falls out at once. The blue stripe on its side shows how full it is; pumps fill it up again. Like the bells it has a few fields
## of a fighter, so a bullet counts as a hit on it (shots.gd) and the crosshair can say what it is.
##   setup(game, id)     where() = what to shoot at     full()     dump()  it opens: runs on every computer (the hunt sees to that)
##   signal opens(tank, by)     somebody has shot it open: only on the host's computer

signal opens(tank: Node, by: Node)

const HIGH := 5.0                  # the floor of the tank
const TALL := 2.7
const WIDE := 1.75                 # half
const SPLASH := 7.5                # so far it gets you wet

var game: Node
var uid := 0
var team := 0
var kit_id := "thing"
var kit := {"name": "Water tank: shoot it"}
var alive := true
var downed := false
var call_sign := "Water tank"
var armor := 0.0
var id := ""
var takes := 110.0                 # how much it takes before the hatch opens
var refill := 30.0                 # seconds
var fill := 1.0
var hurt := 0.0
var _open := 0.0
var _hatch: Array = []
var _gauge: MeshInstance3D
var _column: MeshInstance3D
var _fall_t := -1.0
var _puddle: Decal
static var _mats := {}


func setup(g: Node, nm: String) -> void:
	game = g
	id = nm
	uid = g.next_uid()
	collision_layer = 4 | 1024
	collision_mask = 0
	set_meta("surface", "metal")
	_make()
	var cs := CollisionShape3D.new()          # what bullets hit: a bit bigger than it looks
	var c := CylinderShape3D.new()
	c.radius = WIDE + 0.25
	c.height = TALL + 0.6
	cs.shape = c
	cs.position.y = HIGH + TALL * 0.5
	add_child(cs)
	var legs := StaticBody3D.new()            # what you bump into
	legs.collision_layer = 1
	legs.set_meta("surface", "metal")
	add_child(legs)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.3, HIGH, 0.3)
		s.shape = b
		s.position = Vector3(q.x * 1.45, HIGH * 0.5, q.y * 1.45)
		legs.add_child(s)


static func _mat(nm: String, c: Color, rough := 0.6, metal := 0.2, glow := 0.0) -> StandardMaterial3D:
	if not _mats.has(nm):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		_mats[nm] = m
	return _mats[nm]


func _part(mesh: PrimitiveMesh, mat: Material, p: Vector3, to: Node3D = self) -> MeshInstance3D:
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = p
	to.add_child(m)
	return m


func _cyl(r0: float, r1: float, h: float, mat: Material, p: Vector3, segs := 24) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r0
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return _part(c, mat, p)


func _box(s: Vector3, mat: Material, p: Vector3, to: Node3D = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = s
	return _part(b, mat, p, to)


func _make() -> void:
	var white := _mat("white", Color(0.86, 0.88, 0.88), 0.45, 0.1)
	var blue := _mat("blue", Color(0.08, 0.36, 0.74), 0.45, 0.1)
	var steel := _mat("steel", Color(0.30, 0.32, 0.34), 0.5, 0.5)
	var dark := _mat("dark", Color(0.06, 0.07, 0.08), 0.8, 0.1)
	_cyl(WIDE, WIDE, TALL, white, Vector3(0, HIGH + TALL * 0.5, 0))
	for y: float in [0.10, TALL - 0.10]:
		_cyl(WIDE + 0.06, WIDE + 0.06, 0.20, blue, Vector3(0, HIGH + y, 0))
	_cyl(WIDE + 0.22, 0.12, 0.85, blue, Vector3(0, HIGH + TALL + 0.42, 0))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_box(Vector3(0.22, HIGH, 0.22), steel, Vector3(q.x * 1.45, HIGH * 0.5, q.y * 1.45))
	for i in 4:                               # braces crosswise
		var a := PI * 0.5 * i
		for s: float in [-1.0, 1.0]:
			var b := _box(Vector3(0.09, 5.0, 0.09), steel, Vector3(sin(a) * 1.45, HIGH * 0.5, cos(a) * 1.45))
			b.rotation = Vector3(0, a, s * 0.62)
	_cyl(WIDE - 0.1, WIDE - 0.1, 0.12, dark, Vector3(0, HIGH - 0.02, 0))
	for sx: float in [-1.0, 1.0]:             # the hatch: two flaps
		var h := Node3D.new()
		h.position = Vector3(sx * 1.05, HIGH - 0.10, 0)
		add_child(h)
		_box(Vector3(1.05, 0.10, 2.1), blue, Vector3(-sx * 0.53, 0, 0), h)
		_hatch.append([h, sx])
	for i in 4:                               # a drop of water on every side, so everybody can see what's in it
		var a := PI * 0.5 * i + PI * 0.25
		var drop := MeshInstance3D.new()
		drop.mesh = _drop_mesh()
		drop.position = Vector3(sin(a) * (WIDE + 0.03), HIGH + TALL * 0.5 - 0.1, cos(a) * (WIDE + 0.03))
		drop.rotation.y = a
		add_child(drop)
	_gauge = _box(Vector3(0.16, 1.0, 0.16), _mat("gauge", Color(0.15, 0.62, 1.0), 0.2, 0.0, 1.6), Vector3.ZERO)
	_show_fill()


static var _drop: ArrayMesh

static func _drop_mesh() -> ArrayMesh:
	if _drop == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3(0, 0, 1))
		var pts := []
		for i in 25:
			var t := TAU * i / 24.0
			var r := 0.52
			var p := Vector2(sin(t) * r, -cos(t) * r)
			if p.y > 0.0:                         # the upper half runs up to a point
				p = Vector2(p.x * (1.0 - p.y / r * 0.55), p.y * 2.1)
			pts.append(Vector3(p.x, p.y - 0.25, 0))
		for i in 24:
			st.add_vertex(Vector3(0, -0.2, 0))
			st.add_vertex(pts[i])
			st.add_vertex(pts[i + 1])
		_drop = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.10, 0.48, 0.92)
		m.roughness = 0.3
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_drop.surface_set_material(0, m)
	return _drop


func where() -> Vector3:
	return global_position + Vector3(0, HIGH + TALL * 0.45, 0)


func chest() -> Vector3:
	return where()


func eye() -> Vector3:
	return where()


func active() -> bool:
	return false                          # (nobody shoots at it by himself)


func full() -> bool:
	return fill >= 0.999


func _show_fill() -> void:
	var h := (TALL - 0.5) * maxf(0.02, fill)
	_gauge.scale.y = h
	_gauge.position = Vector3(WIDE + 0.06, HIGH + 0.25 + h * 0.5, 0)


## A bullet, a rocket's splinter. Your team only helps when it's told to (`help`: their share).
var help := 0.0

func take_hit(dmg: float, _from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	if game.wire and not game.wire.host:          # (a friend's computer: the host says whether it opens)
		return
	var f: Node = game.by_uid(shooter)
	if f == null or int(f.team) != 1 or not full():
		return
	hurt += dmg * (1.0 if f.is_player else help) * (2.0 if how == "blast" else 1.0)
	if game.near_camera(at, 60.0):
		game.sound("hit/metal", at, 2.0, 0.7)
	if f.is_player:
		game.mission.beast._feels(shooter, 2)
	if hurt >= takes:
		opens.emit(self, f)


## Down it comes.
func dump() -> void:
	hurt = 0.0
	if not full():
		return
	fill = 0.0
	_fall_t = 0.0
	_open = 1.0
	Sfx.play3d("water_fall", global_position + Vector3(0, 3, 0), 3.0)
	game.bank.play("break/metal", where(), 6.0, 0.6)
	game.shake(global_position, 7.0)
	if _column == null and DisplayServer.get_name() != "headless":
		_column = _cyl(1.5, 1.0, 1.0, _water(), Vector3.ZERO, 18)
		_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _water() -> StandardMaterial3D:
	if not _mats.has("water"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.80, 0.98, 0.62)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.emission_enabled = true
		m.emission = Color(0.25, 0.50, 0.75)
		m.emission_energy_multiplier = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["water"] = m
	return _mats["water"]


func _physics_process(dt: float) -> void:
	if fill < 1.0 and _fall_t < 0.0:
		fill = minf(1.0, fill + dt / refill)
		_show_fill()
		if full():
			game.bank.play("hit/metal", where(), 0.0, 1.3)
	_open = move_toward(_open, 1.0 if _fall_t >= 0.0 else 0.0, dt * (5.0 if _fall_t >= 0.0 else 0.8))
	for h in _hatch:
		(h[0] as Node3D).rotation.z = float(h[1]) * 1.45 * _open * (1.0 + 0.12 * sin(_fall_t * 16.0) * exp(-maxf(0.0, _fall_t) * 3.0))
	if _fall_t < 0.0:
		return
	_fall_t += dt
	_show_fill()
	var top := HIGH - 0.1
	if _column:                              # it comes down as one piece, and its tail follows
		var low := maxf(0.05, top - 12.0 * _fall_t * _fall_t * 2.2)
		var high := top if _fall_t < 0.75 else maxf(low + 0.05, top - 12.0 * pow(_fall_t - 0.75, 2.0) * 2.0)
		_column.visible = high > low + 0.06
		_column.scale = Vector3(1.0 + 0.10 * sin(_fall_t * 40.0), high - low, 1.0 + 0.10 * cos(_fall_t * 37.0))
		_column.position = Vector3(0, (high + low) * 0.5, 0)
	if game.fx and _fall_t > 0.40 and _fall_t < 1.35 and game.near_camera(global_position, 110.0):
		for i in 9:
			var a := randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			game.fx._puff(global_position + d * randf_range(0.3, 1.6) + Vector3(0, 0.3, 0), d * randf_range(4.0, 11.0) + Vector3(0, randf_range(1.0, 6.5), 0), Color(0.72, 0.87, 0.98, 0.6), 0.35, randf_range(1.2, 2.6), randf_range(0.5, 1.0), -4.0, 1.2, 0.0, 2.5)
			game.fx._spark(global_position + d * randf_range(0.5, 2.0) + Vector3(0, 0.4, 0), d * randf_range(3.0, 11.0) + Vector3(0, randf_range(3.0, 8.0), 0), randf_range(0.6, 1.1), 0.05, 0.7, Color(0.75, 0.90, 1.0), 1.0, 0.2)
	if _fall_t > 1.6:
		_fall_t = -1.0
		if _column:
			_column.visible = false
