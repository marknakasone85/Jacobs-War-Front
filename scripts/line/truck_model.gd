extends RefCounted
## Scorn's troop truck: a bonneted 6x6 with a canvas cover on hoops, open at the back, benches inside.
##   const Truck := preload("res://scripts/line/truck_model.gd")
##   var t := Truck.build()                    # origin on the ground under the middle, faces -Z, metres
##   Truck.animate(t, speed, dt)               # m/s, + = forward: wheels turn, the body rocks a little
##   Truck.set_wrecked(t)                      # burnt out: charred, bare hoops and rags, no glass, burnt tyres
## Same mesh builder and paint as the armoured car (models_mats.gd). The meshes are made once and shared by every truck.
## Nodes: Body (rocks on its springs) with Hull, Canvas, Rags (only when wrecked) and the markers Seat0..Seat7 (bench
## places, -Z towards the middle), EngineFire, BedFire, Exhaust; Wheel0..Wheel5 (front, middle, back; even = left).

const K := preload("res://scripts/battle/models_mats.gd")
const G := preload("res://scripts/battle/models_ground.gd")
const MB = K.MB

const WHEEL_R := 0.55
const WHEEL_X := 0.98
const AXLES := [-2.5, 1.34, 2.56]
const FLOOR := 1.24                      # top of the cargo floor
const BED0 := -0.34                      # the bed's front and back
const BED1 := 3.36
const HOOPS := [-0.26, 0.63, 1.52, 2.41, 3.28]
const CLOTH := Color(0.215, 0.22, 0.222)
const WOOD := Color(0.30, 0.255, 0.20)
const PALE := Color(0.76, 0.775, 0.785)  # the colour of their sign (as on the soldiers' shoulder plates)
## The canvas seen from behind: half of it, from the lower edge up and over to the middle.
const ARCH := [Vector2(1.222, 1.60), Vector2(1.218, 1.80), Vector2(1.21, 2.02), Vector2(1.198, 2.24), Vector2(1.165, 2.43), Vector2(1.09, 2.59),
	Vector2(0.96, 2.71), Vector2(0.76, 2.795), Vector2(0.52, 2.85), Vector2(0.26, 2.88), Vector2(0.0, 2.89)]

static var _mesh := {}


# ---------------------------------------------------------------- the three functions
static func build() -> Node3D:
	if _mesh.is_empty():
		_mesh = {"hull": _hull(), "canvas": _canvas(), "rags": _rags(), "wheel": _wheel()}
	var root := Node3D.new()
	root.name = "truck"
	var body := K.node(root, "Body")
	_dressed(body, "Hull", _mesh["hull"])
	_dressed(body, "Canvas", _mesh["canvas"])
	var rags := _dressed(body, "Rags", _mesh["rags"])
	rags.visible = false
	for i in 8:
		var left := i % 2 == 0
		K.marker(body, "Seat%d" % i, Vector3(-0.94 if left else 0.94, FLOOR + 0.45, 0.25 + 0.86 * (i >> 1)), K.facing(Vector3.RIGHT if left else Vector3.LEFT))
	K.marker(body, "EngineFire", Vector3(0, 1.6, -2.6))
	K.marker(body, "BedFire", Vector3(0, FLOOR + 0.1, 1.5))
	K.marker(body, "Exhaust", Vector3(0.86, 2.62, -0.56), K.facing(Vector3(0, 1, 0.3)))
	var wheels: Array[Node3D] = []
	for i in 6:
		var left := i % 2 == 0
		var w := _dressed(root, "Wheel%d" % i, _mesh["wheel"])
		w.transform = Transform3D(_spin(0.0, left), Vector3(-WHEEL_X if left else WHEEL_X, WHEEL_R, AXLES[i >> 1]))
		wheels.append(w)
	root.set_meta("truck", {"body": body, "wheels": wheels, "angle": 0.0, "way": randf() * 40.0, "last": 0.0, "nod": 0.0, "wrecked": false})
	return root


static func animate(model: Node3D, speed: float, dt: float) -> void:
	if not is_instance_valid(model) or dt <= 0.0:
		return
	var a: Dictionary = model.get_meta("truck", {})
	if a.is_empty() or a["wrecked"]:
		return
	a["angle"] = wrapf(float(a["angle"]) - speed / WHEEL_R * dt, -PI, PI)
	var wheels: Array[Node3D] = a["wheels"]
	for i in wheels.size():
		wheels[i].basis = _spin(a["angle"], i % 2 == 0)
	# the body: rocking with the road (by distance, so it stops when the truck stops), nodding when it brakes or pulls away
	a["way"] = fmod(float(a["way"]) + absf(speed) * dt, 10000.0)
	var push := clampf((speed - float(a["last"])) / dt, -7.0, 7.0)
	a["last"] = speed
	a["nod"] = lerpf(a["nod"], push * 0.0045, 1.0 - exp(-dt * 5.0))
	var s: float = a["way"]
	var k := clampf(absf(speed) / 7.0, 0.0, 1.0)
	var idle := sin(Time.get_ticks_msec() * 0.075) * 0.0012
	var body: Node3D = a["body"]
	body.position.y = idle + k * (sin(s * 1.9) * 0.011 + sin(s * 4.7 + 1.0) * 0.006)
	body.rotation = Vector3(float(a["nod"]) + k * sin(s * 1.3 + 2.0) * 0.005, 0.0, k * (sin(s * 0.9) * 0.008 + sin(s * 3.1) * 0.003))


static func set_wrecked(model: Node3D) -> void:
	if not is_instance_valid(model):
		return
	var a: Dictionary = model.get_meta("truck", {})
	if a.is_empty() or a["wrecked"]:
		return
	a["wrecked"] = true
	var body: Node3D = a["body"]
	(body.get_node("Canvas") as Node3D).visible = false
	(body.get_node("Rags") as Node3D).visible = true
	_char(body.get_node("Hull"))
	_char(body.get_node("Rags"))
	# the tyres have burnt: every wheel sits lower, the front left one is down to its rim
	var flat := [0.70, 0.86, 0.84, 0.88, 0.82, 0.87]
	var lean := [0.10, -0.05, 0.03, -0.02, 0.05, -0.04]
	var wheels: Array[Node3D] = a["wheels"]
	for i in wheels.size():
		_char(wheels[i])
		var f: float = flat[i]
		wheels[i].basis = Basis(Vector3.BACK, lean[i]) * Basis.from_scale(Vector3(1.04, f, lerpf(f, 1.0, 0.35))) * _spin(a["angle"], i % 2 == 0)
		wheels[i].position.y = WHEEL_R * f
	body.position = Vector3(0, -0.13, 0)
	body.rotation = Vector3(-0.028, 0.0, 0.034)


# ---------------------------------------------------------------- nodes and materials
static func _spin(angle: float, left: bool) -> Basis:
	return Basis(Vector3.RIGHT, angle) * (Basis(Vector3.UP, PI) if left else Basis.IDENTITY)


static func _dressed(parent: Node, n: String, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := K.mesh_node(parent, n, mesh)
	var kinds: PackedStringArray = mesh.get_meta("kinds")
	for i in kinds.size():
		mi.set_surface_override_material(i, K.for_kind(kinds[i], "black", 0, "ground"))
	return mi


static func _char(n: Node) -> void:
	var mi := n as MeshInstance3D
	var kinds: PackedStringArray = mi.mesh.get_meta("kinds")
	for i in kinds.size():
		mi.set_surface_override_material(i, K.simple("hidden" if kinds[i] == "glass" else "char"))


# ---------------------------------------------------------------- shapes
## A round tube through the points of a path.
static func _tube(b, path: PackedVector3Array, r: float, segs := 6, caps := true) -> void:
	var rings := []
	var n := path.size()
	var side := Vector3.ZERO
	for i in n:
		var d := (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK)
		side = (side - d * side.dot(d)).normalized()
		var up := side.cross(d)
		var ring := PackedVector3Array()
		for j in segs:
			var t := TAU * j / segs
			ring.append(path[i] + side * cos(t) * r + up * sin(t) * r)
		rings.append(ring)
	b.loft(rings, caps, caps, true)


## The whole arch, left lower edge to right lower edge, moved in by `inn`.
static func _arch(inn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in ARCH:
		out.append(Vector2(-p.x, p.y))
	for i in range(ARCH.size() - 2, -1, -1):
		out.append(ARCH[i])
	if inn == 0.0:
		return out
	var moved := PackedVector2Array()
	for i in out.size():
		var d := (out[mini(i + 1, out.size() - 1)] - out[maxi(i - 1, 0)]).normalized()
		moved.append(out[i] + Vector2(d.y, -d.x) * inn)
	return moved


## A cloth with two sides over a grid of points (rows x columns); `mid` is a point on its inside.
static func _cloth(b, grid: Array, mid: Vector3, tint: Callable) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as PackedVector3Array).size()
	var nrm := []
	for i in rows:
		var row := PackedVector3Array()
		var here: PackedVector3Array = grid[i]
		for j in cols:
			var dz: Vector3 = (grid[mini(i + 1, rows - 1)] as PackedVector3Array)[j] - (grid[maxi(i - 1, 0)] as PackedVector3Array)[j]
			var n := (here[mini(j + 1, cols - 1)] - here[maxi(j - 1, 0)]).cross(dz).normalized()
			row.append(n if n.dot(here[j] - Vector3(mid.x, mid.y, here[j].z)) > 0.0 else -n)
		nrm.append(row)
	for i in rows - 1:
		var p0: PackedVector3Array = grid[i]
		var p1: PackedVector3Array = grid[i + 1]
		var n0: PackedVector3Array = nrm[i]
		var n1: PackedVector3Array = nrm[i + 1]
		for j in cols - 1:
			var q := [p0[j], p0[j + 1], p1[j + 1], p1[j]]
			var m := [n0[j], n0[j + 1], n1[j + 1], n1[j]]
			var k: float = tint.call(i, j)
			for face in 2:
				var s := 1.0 if face == 0 else -1.0
				b.raw((CLOTH if face == 0 else CLOTH.darkened(0.3)) * k, 0.95)
				var o := 0.0 if face == 0 else 0.012
				b.tri_s(q[0] - m[0] * o, q[1] - m[1] * o, q[2] - m[2] * o, m[0] * s, m[1] * s, m[2] * s)
				b.tri_s(q[0] - m[0] * o, q[2] - m[2] * o, q[3] - m[3] * o, m[0] * s, m[2] * s, m[3] * s)


## Their sign on a door: a plain circle with one straight line through it.
static func _sign(b, c: Vector3, sx: float, r: float) -> void:
	b.raw(PALE, 0.75, 0.0, 0.004)
	var out := Vector3(sx, 0, 0)
	for i in 30:
		var a0 := TAU * i / 30.0
		var a1 := TAU * (i + 1) / 30.0
		var d0 := Vector3(0, sin(a0), cos(a0))
		var d1 := Vector3(0, sin(a1), cos(a1))
		b.quad(c + d0 * r * 0.7, c + d0 * r, c + d1 * r, c + d1 * r * 0.7, out)
	var o := out * 0.001
	var w := r * 0.15
	b.quad(c + o + Vector3(0, -r * 1.36, -w), c + o + Vector3(0, -r * 1.36, w), c + o + Vector3(0, r * 1.3, w), c + o + Vector3(0, r * 1.3, -w), out)


## A cross-section of the bonnet with softened shoulders.
static func _nose(z: float, w: float, y0: float, y1: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-w, y0, z), Vector3(w, y0, z), Vector3(w, y1 - 0.13, z), Vector3(w - 0.035, y1 - 0.05, z), Vector3(w - 0.12, y1 - 0.008, z), Vector3(w * 0.4, y1 + 0.012, z),
		Vector3(-w * 0.4, y1 + 0.012, z), Vector3(-w + 0.12, y1 - 0.008, z), Vector3(-w + 0.035, y1 - 0.05, z), Vector3(-w, y1 - 0.13, z)])


# ---------------------------------------------------------------- the parts
static func _wheel() -> ArrayMesh:
	var b := MB.new()
	b.ground = WHEEL_R
	b.dirt_top = 2.6
	b.dirt = 0.72
	_tyre(b, 0.36)
	return b.commit("truck_wheel")


## A big cross-country tyre on a dished steel rim about the X axis, the hub towards +X.
static func _tyre(b, width: float) -> void:
	var st: Array = b.state()
	var R := WHEEL_R - 0.02
	var h := width * 0.5
	var prof := PackedVector2Array([Vector2(0.10, -h * 0.4), Vector2(0.28, -h * 0.5), Vector2(0.295, -h), Vector2(R - 0.09, -h - 0.012), Vector2(R - 0.015, -h * 0.8), Vector2(R, 0),
		Vector2(R - 0.015, h * 0.8), Vector2(R - 0.09, h + 0.012), Vector2(0.325, h), Vector2(0.318, h + 0.012), Vector2(0.285, h + 0.004), Vector2(0.272, h - 0.10), Vector2(0.15, h - 0.045), Vector2(0.13, h - 0.03), Vector2(0.0, h - 0.03)])
	var rub := [Color(0.055, 0.055, 0.055, 0.0), Color(0.9, 0.0, 0.0, 0.0)]
	var mats := [null, null, rub, rub, rub, rub, rub, rub, null, null, null, null, null, null]
	b.base(1.15, 0.55)
	b.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO))
	b.lathe(prof, 20, true, 40.0, mats)
	b.pop()
	# lugs: two rows, slanted against each other
	b.rubber()
	for row in 2:
		var way := -1.0 if row == 0 else 1.0
		for i in 14:
			b.push(Transform3D(Basis(Vector3.RIGHT, TAU * (i + row * 0.5) / 14.0) * Basis(Vector3.UP, -0.32 * way), Vector3.ZERO))
			var x0 := way * h * 0.04
			var x1 := way * h * 0.93
			var y1 := R + 0.02
			var lo := R - 0.05
			var w := 0.055
			var hint := Vector3(way, 0, 0)
			b.quad(Vector3(x0, y1, -w), Vector3(x1, y1 - 0.012, -w), Vector3(x1, y1 - 0.012, w), Vector3(x0, y1, w), Vector3.UP)
			b.quad(Vector3(x1, y1 - 0.012, -w), Vector3(x1 + way * 0.012, lo, -w), Vector3(x1 + way * 0.012, lo, w), Vector3(x1, y1 - 0.012, w), hint)
			for s: float in [-1.0, 1.0]:
				b.quad(Vector3(x0, y1, w * s), Vector3(x1, y1 - 0.012, w * s), Vector3(x1 + way * 0.012, lo, w * s), Vector3(x0, lo, w * s), Vector3(0, 0, s))
			b.pop()
	# the disc: round holes, wheel nuts, the hub
	for i in 8:
		var a := TAU * i / 8.0
		b.push(Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO))
		b.dark(0.02)
		b.dirt = 0.0
		var c := Vector3(h - 0.07, 0.215, 0)
		var tilt := Vector3(0.055, -0.122, 0).normalized()                # along the dish, towards the hub
		for k in 7:
			var a0 := TAU * k / 7.0
			var a1 := TAU * (k + 1) / 7.0
			b.tri(c + Vector3(0.004, 0, 0), c + Vector3(0.004, 0, 0) + tilt * cos(a0) * 0.032 + Vector3(0, 0, sin(a0) * 0.042), c + Vector3(0.004, 0, 0) + tilt * cos(a1) * 0.032 + Vector3(0, 0, sin(a1) * 0.042), Vector3.RIGHT)
		b.steel(0.35)
		b.dirt = 0.4
		b.push(Transform3D(Basis(Vector3.RIGHT, 0.39), Vector3.ZERO))
		b.box(Vector3(h - 0.02, 0.105, 0), Vector3(0.03, 0.024, 0.024))
		b.pop()
		b.pop()
	b.base(1.0)
	b.cyl(Vector3(h - 0.04, 0, 0), Vector3(h + 0.035, 0, 0), 0.075, 10, true, 0.06)
	b.restore(st)


static func _hull() -> ArrayMesh:
	var b := MB.new()
	b.dirt_top = 1.75
	_frame(b)
	_front(b)
	_cab(b)
	_bed(b)
	return b.commit("truck_hull")


static func _frame(b) -> void:
	b.dark(0.09)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.42, 0.86, 0.02), Vector3(0.09, 0.2, 6.6))
	for z: float in [-3.1, -1.2, 0.3, 1.95, 3.2]:
		b.box(Vector3(0, 0.86, z), Vector3(0.8, 0.14, 0.09))
	b.box(Vector3(0, 0.84, -1.35), Vector3(0.5, 0.34, 0.8))                 # gearbox
	b.cyl(Vector3(0, 0.72, -1.0), Vector3(0, 0.57, 1.1), 0.04, 7, false)           # drive shaft
	b.cyl(Vector3(0, 0.57, 1.5), Vector3(0, 0.57, 2.4), 0.04, 7, false)
	for z: float in AXLES:
		b.dark(0.1)
		b.cyl(Vector3(-0.84, WHEEL_R, z), Vector3(0.84, WHEEL_R, z), 0.075, 8, false)
		b.sphere(Vector3(0.0, WHEEL_R, z), 0.19, 8, 4)
		for sx: float in [-1.0, 1.0]:
			b.cyl(Vector3(sx * 0.62, WHEEL_R, z), Vector3(sx * 0.86, WHEEL_R, z), 0.16, 10)     # brake drum
			for k in 3:                                                                   # leaf springs
				b.box(Vector3(sx * 0.56, 0.66 + k * 0.028, z), Vector3(0.08, 0.024, 0.42 + k * 0.26))
	# right: the fuel tank with its straps and cap; left: a tool box with two lids
	b.paint(0.9, 0.5)
	b.cyl(Vector3(0.9, 0.80, -0.36), Vector3(0.9, 0.80, 0.62), 0.25, 16)
	b.dark(0.12)
	for z: float in [-0.14, 0.4]:
		b.cyl(Vector3(0.9, 0.80, z - 0.025), Vector3(0.9, 0.80, z + 0.025), 0.258, 16, true)
	b.steel(0.3)
	b.cyl(Vector3(0.99, 1.0, 0.14), Vector3(1.02, 1.07, 0.14), 0.05, 10)
	b.paint(0.95)
	b.bbox(Vector3(-0.92, 0.80, 0.13), Vector3(0.46, 0.44, 0.98), 0.02)
	b.paint(1.15)
	for z: float in [-0.11, 0.37]:
		b.bbox(Vector3(-1.152, 0.81, z), Vector3(0.02, 0.36, 0.43), 0.01)
		b.dark(0.2)
		b.box(Vector3(-1.168, 0.93, z), Vector3(0.016, 0.03, 0.1))
		b.paint(1.15)
	# mud flaps
	b.rubber()
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.98, 0.74, 3.16), Vector3(0.40, 0.66, 0.02))
		b.box(Vector3(sx * 0.98, 0.78, -1.86), Vector3(0.36, 0.42, 0.02))
	b.dark(0.12)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.98, 0.47, 3.175), Vector3(0.40, 0.04, 0.014))
	# tow hook in the middle at the back
	b.steel(0.2)
	b.box(Vector3(0, 0.86, 3.33), Vector3(0.22, 0.2, 0.09))


static func _front(b) -> void:
	# bonnet
	b.paint()
	b.loft([_nose(-3.24, 0.60, 0.92, 1.53), _nose(-3.18, 0.63, 0.88, 1.565), _nose(-2.5, 0.70, 0.88, 1.64), _nose(-1.86, 0.78, 0.88, 1.70)])
	b.dark(0.05)
	b.box(Vector3(0, 1.60, -3.0), Vector3(0.012, 0.012, 0.3))
	b.paint(1.2)
	b.push_at(Vector3(0, 1.648, -2.53), Basis(Vector3.RIGHT, -0.10))
	b.bbox(Vector3(0, 0.012, 0.0), Vector3(0.44, 0.05, 1.05), 0.02)                  # raised middle of the bonnet
	b.pop()
	# the radiator: a dark opening, a frame round it, upright bars
	b.dark(0.025)
	b.box(Vector3(0, 1.21, -3.245), Vector3(1.0, 0.50, 0.012))
	b.paint(1.15)
	b.bbox(Vector3(0, 1.485, -3.27), Vector3(1.14, 0.055, 0.08), 0.015)
	b.bbox(Vector3(0, 0.94, -3.27), Vector3(1.14, 0.055, 0.08), 0.015)
	for sx: float in [-1.0, 1.0]:
		b.bbox(Vector3(sx * 0.545, 1.21, -3.27), Vector3(0.055, 0.55, 0.08), 0.015)
	b.paint(1.3)
	for k in 9:
		b.box(Vector3((k - 4) * 0.112, 1.21, -3.265), Vector3(0.042, 0.50, 0.045))
	# louvres and a catch on each side of the bonnet
	for sx: float in [-1.0, 1.0]:
		for k in 6:
			var z := -2.52 + k * 0.085
			var x := 0.698 + (z + 2.5) * 0.125
			b.dark(0.03)
			b.box(Vector3(sx * x, 1.40, z), Vector3(0.012, 0.15, 0.05))
			b.paint(1.2)
			b.box(Vector3(sx * (x + 0.008), 1.40, z - 0.028), Vector3(0.02, 0.16, 0.014))
		b.steel(0.25)
		b.bbox(Vector3(sx * 0.655, 1.46, -2.86), Vector3(0.035, 0.09, 0.035), 0.008)
	# mudguards: flat and angular, one bent sheet over each front wheel
	for sx: float in [-1.0, 1.0]:
		var top := PackedVector2Array([Vector2(-3.24, 0.90), Vector2(-3.24, 1.21), Vector2(-3.17, 1.275), Vector2(-2.12, 1.275), Vector2(-1.90, 1.08), Vector2(-1.86, 0.74)])
		var prof := PackedVector2Array(top)
		var inn := [Vector2(-1.90, 0.74), Vector2(-1.94, 1.065), Vector2(-2.135, 1.235), Vector2(-3.155, 1.235), Vector2(-3.20, 1.195), Vector2(-3.20, 0.90)]
		for p: Vector2 in inn:
			prof.append(p)
		b.paint(1.0)
		b.stack_x(prof, [[sx * 0.58, 0.0], [sx * 1.185, 0.0], [sx * 1.20, 0.008]])
		# the turned-down outer edge
		var lip := PackedVector2Array([Vector2(-3.24, 0.90), Vector2(-3.24, 1.21), Vector2(-3.17, 1.275), Vector2(-2.12, 1.275), Vector2(-1.90, 1.08), Vector2(-1.86, 0.74),
			Vector2(-1.93, 0.74), Vector2(-1.965, 1.04), Vector2(-2.16, 1.19), Vector2(-3.12, 1.19), Vector2(-3.165, 1.15), Vector2(-3.165, 0.90)])
		b.paint(1.2)
		b.stack_x(lip, [[sx * 1.19, 0.0], [sx * 1.215, 0.004]])
		# headlight behind a guard, a small marker lamp on the mudguard
		var c := Vector3(sx * 0.90, 1.075, -3.24)
		b.paint(1.0)
		b.cyl(c, c + Vector3(0, 0, -0.07), 0.125, 16, true, 0.115)
		b.steel(0.5)
		b.cyl(c + Vector3(0, 0, -0.07), c + Vector3(0, 0, -0.076), 0.108, 16)
		b.lamp(Color(0.86, 0.85, 0.76), 0.05)
		b.sphere(c + Vector3(0, 0, -0.072), 0.094, 12, 6, Vector3(1, 1, 0.32))
		b.dark(0.1)
		for y: float in [-0.055, 0.055]:
			_tube(b, PackedVector3Array([c + Vector3(-0.14, y, 0), c + Vector3(-0.14, y, -0.12), c + Vector3(0, y, -0.145), c + Vector3(0.14, y, -0.12), c + Vector3(0.14, y, 0)]), 0.009, 4, false)
		b.dark(0.12)
		b.bbox(Vector3(sx * 1.10, 1.315, -3.08), Vector3(0.09, 0.075, 0.1), 0.015)
		b.lamp(G.AMBER, 0.07)
		b.box(Vector3(sx * 1.10, 1.317, -3.133), Vector3(0.066, 0.048, 0.008))
	# bumper: a heavy channel with two shackles, their red stripe at the ends
	b.paint(0.85, 0.5)
	b.bbox(Vector3(0, 0.73, -3.42), Vector3(2.34, 0.25, 0.13), 0.025)
	b.dark(0.06)
	b.box(Vector3(0, 0.73, -3.487), Vector3(1.0, 0.05, 0.004))
	for sx: float in [-1.0, 1.0]:
		b.dark(0.1)
		b.box(Vector3(sx * 0.42, 0.80, -3.33), Vector3(0.1, 0.16, 0.12))
		G.tow_hook(b, Vector3(sx * 0.62, 0.73, -3.46))
		b.team(0.65)
		b.quad(Vector3(sx * 0.80, 0.685, -3.487), Vector3(sx * 1.12, 0.685, -3.487), Vector3(sx * 1.12, 0.775, -3.487), Vector3(sx * 0.80, 0.775, -3.487), Vector3.FORWARD)
		b.dark(0.1)
		b.cyl(Vector3(sx * 1.13, 0.84, -3.42), Vector3(sx * 1.13, 1.30, -3.42), 0.008, 5)       # corner poles
		b.sphere(Vector3(sx * 1.13, 1.31, -3.42), 0.022, 6, 4)


static func _cab(b) -> void:
	# floor, firewall, back wall with a small window opening
	b.paint(0.9)
	b.box(Vector3(0, 0.98, -1.33), Vector3(2.1, 0.07, 1.14))
	b.paint()
	b.bbox(Vector3(0, 1.33, -1.875), Vector3(2.16, 0.78, 0.06), 0.02)
	b.bbox(Vector3(0, 1.30, -0.79), Vector3(2.16, 0.72, 0.06), 0.02)
	b.box(Vector3(0, 2.23, -0.79), Vector3(2.02, 0.12, 0.05))
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.72, 1.91, -0.79), Vector3(0.62, 0.54, 0.05))
	# cowl under the windscreen
	b.paint(1.1)
	b.loft([G.sec6(-1.98, 1.60, 1.64, 1.675, 0.84, 0.80), G.sec6(-1.87, 1.60, 1.70, 1.745, 1.08, 1.05), G.sec6(-1.80, 1.60, 1.70, 1.745, 1.08, 1.05)])
	# inside: a bench seat, the dashboard, the steering wheel
	b.raw(Color(0.13, 0.12, 0.105), 0.9)
	b.bbox(Vector3(0, 1.36, -1.05), Vector3(1.8, 0.16, 0.46), 0.04)
	b.bbox(Vector3(0, 1.68, -0.87), Vector3(1.8, 0.5, 0.1), 0.04)
	b.dark(0.06)
	b.bbox(Vector3(0, 1.62, -1.74), Vector3(2.0, 0.16, 0.2), 0.03)
	var hub := Vector3(-0.5, 1.72, -1.50)
	b.cyl(Vector3(-0.5, 1.55, -1.68), hub, 0.022, 6)
	var wb := Basis(Vector3.RIGHT, 0.75)
	var ring := PackedVector3Array()
	for i in 15:
		ring.append(hub + wb * Vector3(cos(TAU * i / 14.0) * 0.21, 0, sin(TAU * i / 14.0) * 0.21))
	_tube(b, ring, 0.013, 5, false)
	b.box(hub, Vector3(0.40, 0.02, 0.03))
	for sx: float in [-1.0, 1.0]:
		_door(b, sx)
	# windscreen frame: two posts, a middle post, a top bar
	b.paint(1.05)
	var lo := Vector3(0, 1.72, -1.865)
	var hi := Vector3(0, 2.29, -1.765)
	for x: float in [-1.0, 0.0, 1.0]:
		var w := 0.045 if x == 0.0 else 0.075
		var x0 := x * 1.035
		var x1 := x * 0.985
		b.loft([PackedVector3Array([lo + Vector3(x0 - w * 0.5, 0, -0.025), lo + Vector3(x0 + w * 0.5, 0, -0.025), lo + Vector3(x0 + w * 0.5, 0, 0.045), lo + Vector3(x0 - w * 0.5, 0, 0.045)]),
			PackedVector3Array([hi + Vector3(x1 - w * 0.5, 0, -0.025), hi + Vector3(x1 + w * 0.5, 0, -0.025), hi + Vector3(x1 + w * 0.5, 0, 0.045), hi + Vector3(x1 - w * 0.5, 0, 0.045)])])
	b.use("glass")
	for sx: float in [-1.0, 1.0]:
		b.quad(Vector3(sx * 0.02, 1.73, -1.862), Vector3(sx * 1.01, 1.73, -1.862), Vector3(sx * 0.96, 2.28, -1.766), Vector3(sx * 0.02, 2.28, -1.766), Vector3.FORWARD)
	b.quad(Vector3(-0.42, 1.64, -0.80), Vector3(0.42, 1.64, -0.80), Vector3(0.42, 2.18, -0.80), Vector3(-0.42, 2.18, -0.80), Vector3.BACK)
	b.use("paint")
	b.paint(1.1)
	b.bbox(Vector3(0, 1.755, -1.872), Vector3(2.06, 0.05, 0.05), 0.01)
	b.dark(0.05)
	for sx: float in [-1.0, 1.0]:                                                       # wipers
		b.push_at(Vector3(sx * 0.34, 1.775, -1.875), Basis(Vector3.RIGHT, 0.172) * Basis(Vector3.BACK, 0.75))
		b.box(Vector3(0, 0.17, 0), Vector3(0.014, 0.34, 0.012))
		b.box(Vector3(0.05, 0.30, -0.004), Vector3(0.012, 0.30, 0.012))
		b.pop()
	# roof with soft edges and a peak over the windscreen
	b.paint()
	var rp := PackedVector2Array([Vector2(-0.96, -1.90), Vector2(0.96, -1.90), Vector2(1.05, -1.80), Vector2(1.05, -0.80), Vector2(1.0, -0.745), Vector2(-1.0, -0.745), Vector2(-1.05, -0.80), Vector2(-1.05, -1.80)])
	b.stack_y(rp, [[2.265, 0.01], [2.285, 0.0], [2.335, 0.0], [2.385, 0.05], [2.405, 0.14]])
	b.paint(1.15)
	b.bbox(Vector3(0, 2.275, -1.94), Vector3(1.86, 0.025, 0.14), 0.008)
	for x: float in [-0.5, 0.0, 0.5]:
		b.box(Vector3(x, 2.41, -1.32), Vector3(0.05, 0.016, 0.72))
	for x: float in [-0.72, 0.72]:
		b.dark(0.1)
		b.bbox(Vector3(x, 2.41, -1.70), Vector3(0.12, 0.05, 0.08), 0.012)
		b.lamp(G.AMBER, 0.07)
		b.box(Vector3(x, 2.412, -1.743), Vector3(0.09, 0.03, 0.006))
	G.antenna(b, Vector3(-0.86, 2.36, -0.9), 1.0)
	# behind the cab: the spare wheel standing on its frame, the exhaust pipe with its heat shield, two fuel cans
	b.push(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, 0.2), Vector3(-0.12, 1.62, -0.56)))
	b.dirt = 0.3
	_tyre(b, 0.30)
	b.dirt = 1.0
	b.pop()
	b.dark(0.1)
	b.box(Vector3(-0.12, 1.0, -0.56), Vector3(1.0, 0.09, 0.3))
	b.cyl(Vector3(0.86, 0.90, -0.56), Vector3(0.86, 2.56, -0.56), 0.045, 10)
	_tube(b, PackedVector3Array([Vector3(0.86, 2.50, -0.56), Vector3(0.86, 2.58, -0.555), Vector3(0.86, 2.65, -0.51), Vector3(0.86, 2.68, -0.44)]), 0.045, 8)
	b.raw(Color(0.2, 0.17, 0.15), 0.7, 0.5)
	b.cyl(Vector3(0.86, 1.25, -0.56), Vector3(0.86, 2.2, -0.56), 0.078, 12)
	b.dark(0.03)
	for k in 8:
		b.box(Vector3(0.93, 1.34 + k * 0.105, -0.56), Vector3(0.02, 0.05, 0.05))
	b.dark(0.1)
	b.box(Vector3(-0.98, 1.02, -0.56), Vector3(0.36, 0.05, 0.3))
	for x: float in [-1.07, -0.89]:
		b.base(1.5, 0.65)
		b.bbox(Vector3(x, 1.27, -0.56), Vector3(0.155, 0.42, 0.30), 0.03)
		b.bbox(Vector3(x, 1.50, -0.52), Vector3(0.03, 0.05, 0.16), 0.01)
		b.cyl(Vector3(x, 1.47, -0.66), Vector3(x, 1.53, -0.68), 0.028, 8)
	b.dark(0.05)
	b.box(Vector3(-0.98, 1.30, -0.56), Vector3(0.37, 0.03, 0.312))


static func _door(b, sx: float) -> void:
	# the side of the cab: a wall with a window opening (between y 1.72 and 2.2), the door standing proud of it
	b.paint()
	b.bbox(Vector3(sx * 1.05, 1.335, -1.33), Vector3(0.06, 0.77, 1.14), 0.02)
	b.bbox(Vector3(sx * 1.03, 2.235, -1.30), Vector3(0.05, 0.09, 1.02), 0.012)
	b.loft([PackedVector3Array([Vector3(sx * 1.02, 1.70, -0.96), Vector3(sx * 1.075, 1.70, -0.96), Vector3(sx * 1.075, 1.70, -0.76), Vector3(sx * 1.02, 1.70, -0.76)]),
		PackedVector3Array([Vector3(sx * 0.98, 2.27, -0.92), Vector3(sx * 1.04, 2.27, -0.92), Vector3(sx * 1.04, 2.27, -0.76), Vector3(sx * 0.98, 2.27, -0.76)])])
	b.use("glass")
	b.quad(Vector3(sx * 1.052, 1.71, -1.84), Vector3(sx * 1.052, 1.71, -0.95), Vector3(sx * 1.02, 2.22, -0.91), Vector3(sx * 1.02, 2.22, -1.76), Vector3(sx, 0, 0))
	b.use("paint")
	b.paint(1.12)
	var skin := PackedVector2Array([Vector2(-1.80, 1.02), Vector2(-0.93, 1.02), Vector2(-0.93, 1.70), Vector2(-1.80, 1.70)])
	b.stack_x(skin, [[sx * 1.07, 0.0], [sx * 1.092, 0.0], [sx * 1.10, 0.012]])
	b.paint(1.2)
	b.box(Vector3(sx * 1.052, 1.96, -1.375), Vector3(0.022, 0.5, 0.022))                  # quarter light
	b.dark(0.12)
	b.bbox(Vector3(sx * 1.112, 1.60, -1.02), Vector3(0.022, 0.03, 0.13), 0.008)            # handle
	for y: float in [1.14, 1.58]:
		b.cyl(Vector3(sx * 1.10, y - 0.045, -1.815), Vector3(sx * 1.10, y + 0.045, -1.815), 0.018, 6)
	_sign(b, Vector3(sx * 1.1025, 1.335, -1.38), sx, 0.20)
	# two steps up to the door
	b.dark(0.1)
	for k in 2:
		b.box(Vector3(sx * (1.09 - k * 0.03), 0.56 + k * 0.27, -1.33), Vector3(0.24, 0.035, 0.74))
	for z: float in [-1.68, -0.98]:
		b.box(Vector3(sx * 1.0, 0.74, z), Vector3(0.05, 0.42, 0.04))
	# mirror on a bent tube
	b.dark(0.08)
	_tube(b, PackedVector3Array([Vector3(sx * 1.05, 1.76, -1.86), Vector3(sx * 1.20, 1.80, -1.96), Vector3(sx * 1.205, 2.16, -1.96), Vector3(sx * 1.0, 2.24, -1.80)]), 0.011, 5, false)
	b.bbox(Vector3(sx * 1.215, 1.98, -1.965), Vector3(0.16, 0.30, 0.045), 0.018)
	b.steel(0.75)
	b.box(Vector3(sx * 1.215, 1.98, -1.94), Vector3(0.13, 0.26, 0.004))
	b.paint(1.2)
	_tube(b, PackedVector3Array([Vector3(sx * 1.075, 1.74, -0.80), Vector3(sx * 1.115, 1.78, -0.80), Vector3(sx * 1.09, 2.12, -0.80), Vector3(sx * 1.05, 2.16, -0.80)]), 0.012, 5, false)   # grab rail


static func _bed(b) -> void:
	var mid := (BED0 + BED1) * 0.5
	var L := BED1 - BED0
	# bearers and edge rails under the floor
	b.dark(0.1)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.42, 1.03, mid), Vector3(0.08, 0.15, L - 0.1))
	for k in 7:
		b.box(Vector3(0, 1.13, BED0 + 0.1 + (L - 0.2) * k / 6.0), Vector3(2.3, 0.09, 0.07))
	b.paint(0.95)
	for sx: float in [-1.0, 1.0]:
		b.bbox(Vector3(sx * 1.19, 1.17, mid), Vector3(0.06, 0.16, L), 0.012)
	b.bbox(Vector3(0, 1.17, BED1 - 0.02), Vector3(2.36, 0.16, 0.06), 0.012)
	# the floor: planks with gaps
	b.dark(0.03)
	b.box(Vector3(0, FLOOR - 0.045, mid), Vector3(2.32, 0.03, L - 0.04))
	for k in 9:
		b.raw(WOOD * (0.62 + 0.12 * fmod(k * 0.618, 1.0)), 0.95)
		b.box(Vector3((k - 4) * 0.256, FLOOR - 0.015, mid), Vector3(0.24, 0.03, L - 0.03))
	# drop sides: pressed panels with ribs, posts and a top rail; the front board
	for sx: float in [-1.0, 1.0]:
		b.paint(1.0)
		b.box(Vector3(sx * 1.185, 1.47, mid), Vector3(0.03, 0.44, L))
		b.paint(1.12)
		b.bbox(Vector3(sx * 1.19, 1.70, mid), Vector3(0.062, 0.055, L), 0.012)
		for y: float in [1.36, 1.53]:
			b.bbox(Vector3(sx * 1.203, y, mid), Vector3(0.022, 0.055, L - 0.06), 0.009)
		b.paint(1.2)
		for k in 5:
			b.bbox(Vector3(sx * 1.196, 1.43, HOOPS[k] + (0.02 if k == 0 else 0.0)), Vector3(0.05, 0.60, 0.075), 0.012)
		b.dark(0.14)
		for k in 4:
			var z: float = (float(HOOPS[k]) + float(HOOPS[k + 1])) * 0.5
			b.box(Vector3(sx * 1.218, 1.255, z), Vector3(0.02, 0.09, 0.05))           # latches
		b.lamp(G.AMBER, 0.05)
		for z: float in [0.18, 2.86]:
			b.box(Vector3(sx * 1.222, 1.17, z), Vector3(0.006, 0.04, 0.09))
	b.paint(0.95)
	b.box(Vector3(0, 1.62, BED0 + 0.015), Vector3(2.36, 0.76, 0.03))
	# hoops
	b.dark(0.13)
	for z: float in HOOPS:
		var path := PackedVector3Array()
		for p in _arch(0.045):
			path.append(Vector3(p.x, p.y, z))
		path[0].y = 1.30
		path[path.size() - 1].y = 1.30
		_tube(b, path, 0.021, 5, false)
	for p: Vector2 in [Vector2(0.0, 2.785), Vector2(-0.80, 2.675), Vector2(0.80, 2.675)]:
		b.cyl(Vector3(p.x, p.y, HOOPS[0]), Vector3(p.x, p.y, HOOPS[4]), 0.015, 5, false)
	# benches along both sides
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			b.raw(WOOD * (0.95 + 0.12 * k), 0.92)
			b.bbox(Vector3(sx * (0.80 + k * 0.128), FLOOR + 0.43, mid), Vector3(0.115, 0.032, L - 0.14), 0.007)
		b.raw(WOOD * 1.05, 0.92)
		b.bbox(Vector3(sx * 1.135, FLOOR + 0.74, mid), Vector3(0.026, 0.13, L - 0.14), 0.007)
		b.dark(0.13)
		for k in 5:
			var z := BED0 + 0.2 + (L - 0.4) * k / 4.0
			b.box(Vector3(sx * 0.79, FLOOR + 0.2, z), Vector3(0.035, 0.42, 0.035))
			b.box(Vector3(sx * 0.94, FLOOR + 0.40, z), Vector3(0.36, 0.03, 0.035))
	# load by the front board: two crates and a rolled tarpaulin
	b.raw(Color(0.20, 0.21, 0.185), 0.85)
	b.box(Vector3(-0.22, FLOOR + 0.16, 0.0), Vector3(0.7, 0.32, 0.42))
	b.raw(Color(0.165, 0.17, 0.155), 0.85)
	b.box(Vector3(-0.12, FLOOR + 0.45, -0.02), Vector3(0.56, 0.26, 0.36))
	b.raw(CLOTH * 1.1, 0.95)
	b.cyl(Vector3(0.42, FLOOR + 0.13, -0.24), Vector3(0.46, FLOOR + 0.13, 0.6), 0.125, 10)
	# the back: posts with the lamps, the tailgate hanging down with two rungs to climb
	for sx: float in [-1.0, 1.0]:
		b.paint(1.15)
		b.bbox(Vector3(sx * 1.16, 1.46, BED1 - 0.01), Vector3(0.11, 0.58, 0.07), 0.015)
		b.dark(0.1)
		b.box(Vector3(sx * 1.08, 1.03, BED1 - 0.03), Vector3(0.2, 0.16, 0.03))
		G.tail_light(b, Vector3(sx * 1.08, 1.0, BED1 + 0.02))
	b.push_at(Vector3(0, 1.13, BED1 + 0.055), Basis(Vector3.RIGHT, -0.05))
	b.paint(1.0)
	b.bbox(Vector3(0, -0.24, 0), Vector3(1.86, 0.50, 0.035), 0.012)
	b.paint(1.2)
	b.bbox(Vector3(0, -0.015, 0.012), Vector3(1.88, 0.05, 0.055), 0.012)
	b.bbox(Vector3(0, -0.47, 0.012), Vector3(1.88, 0.05, 0.055), 0.012)
	for x: float in [-0.91, -0.32, 0.32, 0.91]:
		b.bbox(Vector3(x, -0.24, 0.014), Vector3(0.055, 0.44, 0.05), 0.012)
	b.steel(0.22)
	for x: float in [-0.7, 0.0, 0.7]:
		b.cyl(Vector3(x - 0.07, 0.02, -0.005), Vector3(x + 0.07, 0.02, -0.005), 0.026, 8)          # hinges
	for x: float in [-0.615, 0.615]:
		_tube(b, PackedVector3Array([Vector3(x - 0.15, -0.30, 0.02), Vector3(x - 0.15, -0.30, 0.075), Vector3(x + 0.15, -0.30, 0.075), Vector3(x + 0.15, -0.30, 0.02)]), 0.012, 5, false)
	b.team(0.65)
	b.quad(Vector3(-0.28, -0.28, 0.0182), Vector3(0.28, -0.28, 0.0182), Vector3(0.28, -0.19, 0.0182), Vector3(-0.28, -0.19, 0.0182), Vector3.BACK)
	b.pop()
	# the tailgate's chains, hanging loose from the posts
	b.steel(0.2)
	for sx: float in [-1.0, 1.0]:
		_tube(b, PackedVector3Array([Vector3(sx * 1.10, 1.62, BED1 + 0.03), Vector3(sx * 1.06, 1.30, BED1 + 0.05), Vector3(sx * 0.99, 1.02, BED1 + 0.10), Vector3(sx * 0.93, 0.76, BED1 + 0.10)]), 0.008, 4, false)


static func _canvas() -> ArrayMesh:
	var b := MB.new()
	b.dirt_top = 2.1
	b.dirt = 0.75
	var arch := _arch()
	var cols := arch.size()
	var z0 := BED0 - 0.02
	var z1 := BED1 + 0.02
	# the cloth hangs in from hoop to hoop, with folds pulled towards the ropes at the lower edge
	var zs := PackedFloat32Array()
	for h in HOOPS.size() - 1:
		var a: float = z0 if h == 0 else HOOPS[h]
		var e: float = z1 if h == HOOPS.size() - 2 else HOOPS[h + 1]
		for k in 5:
			zs.append(lerpf(a, e, k / 5.0))
	zs.append(z1)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 1.1
	var grid := []
	for i in zs.size():
		var u := fmod(float(i), 5.0) / 5.0
		var sag := sin(u * PI)
		var row := PackedVector3Array()
		for j in cols:
			var p := arch[j]
			var d := (arch[mini(j + 1, cols - 1)] - arch[maxi(j - 1, 0)]).normalized()
			var side := absf(j - (cols - 1) * 0.5) / ((cols - 1) * 0.5)            # 0 on top, 1 at the lower edge
			var deep := sag * (0.045 if side < 0.62 else lerpf(0.045, 0.012, (side - 0.62) / 0.38))
			deep += (noise.get_noise_3d(p.x * 1.2, p.y * 1.6, zs[i] * 1.5) * 0.5 + 0.5) * 0.022 * (1.0 if sag > 0.01 else 0.3)
			var q := p + Vector2(d.y, -d.x) * deep
			if j == 0 or j == cols - 1:
				q.y += sag * 0.045                                                   # the edge is held down at the hoops
			row.append(Vector3(q.x, q.y, zs[i]))
		grid.append(row)
	var tint := func(i: int, j: int) -> float:
		var seam := 0.80 if i % 5 == 0 and i > 0 else 1.0                                # a double strip of cloth at every hoop
		return seam * (0.95 + 0.1 * fmod((i / 5) * 0.618 + 0.3, 1.0)) * (0.86 if j == 0 or j == cols - 2 else 1.0)
	_cloth(b, grid, Vector3(0, 1.8, 0), tint)
	# front wall of cloth
	var fr: PackedVector3Array = grid[0]
	var c := Vector3(0, 1.75, z0)
	for j in cols - 1:
		b.raw(CLOTH * 0.9, 0.95)
		b.tri(c, fr[j], fr[j + 1], Vector3.FORWARD)
		b.raw(CLOTH.darkened(0.3), 0.95)
		b.tri(c + Vector3(0, 0, 0.01), fr[j] + Vector3(0, 0, 0.01), fr[j + 1] + Vector3(0, 0, 0.01), Vector3.BACK)
	b.raw(CLOTH * 0.9, 0.95)
	b.quad(fr[0], c, fr[cols - 1], (fr[0] + fr[cols - 1]) * 0.5, Vector3.FORWARD)
	# the back flap rolled up under the arch, tied with four straps; the side strips tied back
	var roll := PackedVector3Array()
	for j in range(4, cols - 4):
		roll.append(Vector3(arch[j].x * 0.95, arch[j].y - 0.085, z1 + 0.005 + 0.012 * sin(j * 2.1)))
	b.raw(CLOTH * 1.12, 0.95)
	_tube(b, roll, 0.072, 8)
	b.raw(Color(0.085, 0.085, 0.085), 0.9)
	for j: int in [2, 5, 7, 10]:
		var d := (roll[j + 1] - roll[j - 1]).normalized()
		b.cyl(roll[j] - d * 0.022, roll[j] + d * 0.022, 0.079, 8)
	for sx: float in [-1.0, 1.0]:
		var strip := []
		for L: Array in [[2.60, 0.98, 0.12], [2.3, 1.02, 0.17], [2.0, 1.115, 0.08], [1.72, 1.02, 0.17]]:
			strip.append(PackedVector3Array([Vector3(sx * 1.195 if float(L[0]) < 2.5 else sx * 1.07, L[0], z1), Vector3(sx * (float(L[1]) + 0.06), L[0], z1 + 0.05), Vector3(sx * float(L[1]), L[0], z1 + 0.01)]))
		for k in strip.size() - 1:
			var s0: PackedVector3Array = strip[k]
			var s1: PackedVector3Array = strip[k + 1]
			for j in 2:
				b.raw(CLOTH * (0.98 - 0.12 * j), 0.95)
				b.quad(s0[j], s0[j + 1], s1[j + 1], s1[j], Vector3.BACK)
				b.raw(CLOTH.darkened(0.35), 0.95)
				b.quad(s0[j] - Vector3(0, 0, 0.01), s0[j + 1] - Vector3(0, 0, 0.01), s1[j + 1] - Vector3(0, 0, 0.01), s1[j] - Vector3(0, 0, 0.01), Vector3.FORWARD)
		b.raw(Color(0.09, 0.088, 0.08), 0.9)
		b.box(Vector3(sx * 1.16, 2.0, z1 + 0.014), Vector3(0.09, 0.035, 0.066))
	# ropes from the edge of the cloth down to the hooks on the drop sides
	b.raw(Color(0.33, 0.30, 0.24), 0.95)
	for sx: float in [-1.0, 1.0]:
		var n := 16
		for k in n:
			var za := lerpf(z0 + 0.1, z1 - 0.1, k / float(n))
			var zb := lerpf(z0 + 0.1, z1 - 0.1, (k + 1) / float(n))
			var up := Vector3(sx * 1.232, 1.665, za)
			var dn := Vector3(sx * 1.232, 1.46, (za + zb) * 0.5)
			b.cyl(up, dn, 0.006, 3, false)
			b.cyl(dn, Vector3(sx * 1.232, 1.665, zb), 0.006, 3, false)
	return b.commit("truck_canvas")


## What the fire leaves of the canvas: strips hanging from the hoops and a torn piece at the front.
static func _rags() -> ArrayMesh:
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	b.raw(Color(0.05, 0.05, 0.05), 0.95)
	var arch := _arch(0.02)
	var cols := arch.size()
	for h in HOOPS.size():
		var z: float = HOOPS[h]
		for j in range(1, cols - 2):
			if rng.randf() > (0.75 if h == 0 else 0.42):
				continue
			var a := Vector3(arch[j].x, arch[j].y, z)
			var e := Vector3(arch[j + 1].x, arch[j + 1].y, z)
			var way := 1.0 if h == 0 or (h < 4 and rng.randf() < 0.5) else -1.0
			var top := absf(a.x) < 1.1
			var len := rng.randf_range(0.15, 0.5)
			# on the roof a strip sags down between the hoops, on the sides it hangs along the hoop
			var tip := (a + e) * 0.5 + Vector3(rng.randf_range(-0.08, 0.08), -len if top else -len * 0.8, way * rng.randf_range(0.05, 0.3))
			var midp := a.lerp(e, 0.25).lerp(tip, 0.5) + Vector3(0, 0.05, 0.0)
			var midq := a.lerp(e, 0.85).lerp(tip, 0.55) + Vector3(0, 0.03, 0.02)
			for f: Vector3 in [Vector3(0, 0.3, 1), Vector3(0, -0.3, -1)]:
				var o := f * 0.004
				b.tri(a + o, e + o, midq + o, f)
				b.tri(a + o, midq + o, midp + o, f)
				b.tri(midp + o, midq + o, tip + o, f)
	# the torn piece still on the first bay, left side and roof
	var z0: float = HOOPS[0]
	var reach := PackedFloat32Array()
	for j in cols:
		reach.append((0.42 + 0.22 * sin(j * 0.9 + 0.4) + rng.randf_range(-0.12, 0.12)) * smoothstep(0.0, 2.5, float(j)) * (1.0 - smoothstep(12.0, 16.5, float(j))))
	for j in range(0, 16):
		var p0 := Vector3(arch[j].x, arch[j].y, z0)
		var p1 := Vector3(arch[j + 1].x, arch[j + 1].y, z0)
		var out := Vector3(p0.x, p0.y - 1.9, 0).normalized()
		var q0 := p0 + Vector3(0, 0, reach[j]) - out * reach[j] * 0.16
		var q1 := p1 + Vector3(0, 0, reach[j + 1]) - out * reach[j + 1] * 0.16
		var spike := q0.lerp(q1, rng.randf_range(0.3, 0.7)) + Vector3(0, -0.04, rng.randf_range(0.10, 0.28)) - out * 0.05
		for s: float in [1.0, -1.0]:
			var o := out * 0.005 * s
			b.quad(p0 + o, p1 + o, q1 + o, q0 + o, out * s)
			if reach[j] > 0.1:
				b.tri(q0 + o, q1 + o, spike + o, out * s)
	return b.commit("truck_rags")
