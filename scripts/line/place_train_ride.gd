extends Node3D
## The world that goes by while you're on the train (looks only: the train stands still, and nothing here is solid). It's a line of
## pieces, 40 m each, that come from the front, slide past and are used again: forest, walls of snow cut by ploughs, a cliff over a
## valley, farmhouses, a little stop with lamps, tunnels. Mountains stand further out: near ones slide by slowly, far ones don't move.
##   begin()             makes all the meshes on every core; wait for the job it returns, then start() puts the first pieces down
##   roll(v)             metres a second; 0 = brakes, so that the train comes to stand in the middle of the high bridge
##   to_gorge()          from now on the gorge comes (place_train.gd says so when you get near the engine: "one minute ahead")
##   step(dt, eye)       every frame; `gone`: metres since the start, `speed`: now
##   in_tunnel(z)        is this spot of the train under the mountain?            fall(t)   the bridge breaks, from the back to the front
## The origin is the top of the rails under the middle of the train; -Z is forwards. One piece: z from +20 (back) to -20.

const Crew := preload("res://scripts/crew.gd")
const Kit := preload("res://scripts/line/town_kit.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")
const Mats := preload("res://scripts/line/place_train_look.gd")

const C := 40.0
const AHEAD := 330.0
const BEHIND := 290.0
const NOSE := 75.0                     # from the middle of the train to its front and its back
const TAIL := 78.0
const DEEP := -76.0                    # the bottom of the gorge
const LAND := ["forest", "forest2", "wall_in", "wall", "wall", "wall_out", "forest", "farms", "cliff_in", "cliff", "cliff2", "cliff_out", "forest2", "tun_in", "tun", "tun", "tun_out",
	"halt", "forest", "farms", "forest2", "wall_in", "wall", "wall_out", "cliff_in", "cliff2", "cliff", "cliff_out", "tun_in", "tun", "tun_out", "farms"]
const KINDS := ["forest", "forest2", "wall_in", "wall", "wall_out", "farms", "halt", "cliff_in", "cliff", "cliff2", "cliff_out", "tun_in", "tun", "tun_out", "gorge_in", "bridge", "river", "gorge_out"]
const XS := [3.0, 3.4, 3.9, 4.6, 5.6, 7.0, 9.0, 12.0, 16.0, 22.0, 30.0, 42.0, 58.0, 82.0, 115.0, 160.0, 220.0, 300.0, 400.0, 520.0]
const ROWS := 17
const HALF := 3.2                      # the tunnels: half their width, where the arch begins, its top
const SPRINGS := 4.3
const CROWN := 7.9
const BEAM := Color(0.155, 0.105, 0.072, 2 / 255.0)
const STEEL := Color(0.16, 0.17, 0.18, 7 / 255.0)
const IRONRED := Color(0.27, 0.085, 0.065, 7 / 255.0)
const STONE := Color(0.40, 0.395, 0.39, 21 / 255.0)

class Dim:                             # light in a tunnel: only the lamps on its wall
	var lamps := PackedVector3Array()
	var mouth := 9999.0
	func light_at(p: Vector3) -> Vector2:
		var w := 0.0
		for l in lamps:
			w += 1.0 / (1.0 + p.distance_squared_to(l) * 0.15)
		return Vector2(0.05 + 0.60 * exp(-absf(p.z - mouth) / 4.0), minf(w, 1.3))

var speed := 0.0
var gone := 0.0
var gorge := false                     # it has been asked for
var stands := false                    # on the bridge, and stopped
var _want := 0.0
var _full := 19.0
var _stop_at := INF
var _gorge_at := -INF                  # the middle of the piece where the ground ends, metres along the line
var _rim_at := INF                     # and where it begins again
var _line: Array = []                  # {"node", "kind", "at"}: from the back to the front
var _i := 0
var _made := {}                        # kind -> what it's made of
var _free := {}
var _near_mesh: Array = []
var _far_mesh: Mesh
var _walls: Node3D
var _streaks: MultiMeshInstance3D
var _noise := FastNoiseLite.new()
var _fallen := 0.0
var _falling: Array = []               # {"node", "at", "z", "v", "turn", "y"}


# ================================================================ the shape of the land
func _n(x: float, z: float, f: float) -> float:                    # the same at both ends of a piece
	var a := z / C * TAU
	return _noise.get_noise_3d(x * f, cos(a) * C * f / TAU * 1.6 + 31.0, sin(a) * C * f / TAU * 1.6)


static func _s(a: float, b: float, v: float) -> float:
	return smoothstep(a, b, v)


## The land beside the line where nothing special happens: up on the left, down into a valley on the right, up again beyond.
func _land(x: float, z: float) -> float:
	var d := absf(x)
	if d < 3.05:
		return -0.32
	var h := -0.32 - 0.35 * _s(3.0, 5.2, d)
	if x < 0.0:
		h += 6.5 * _s(6.0, 44.0, d) + 42.0 * _s(34.0, 170.0, d) + 160.0 * _s(130.0, 560.0, d)
	else:
		h += -9.0 * _s(7.0, 46.0, d) - 26.0 * _s(38.0, 160.0, d) + 150.0 * _s(230.0, 600.0, d)
	return h + _n(x, z, 1.0) * (0.10 + 0.55 * _s(3.2, 14.0, d)) + _n(x, z, 0.24) * (7.0 * _s(20.0, 160.0, d) + 24.0 * _s(150.0, 500.0, d))


func _height(kind: String, x: float, z: float) -> float:
	var h := _land(x, z)
	var d := absf(x)
	var t := (20.0 - z) / C                                        # 0 at the back, 1 at the front
	match kind:
		"wall_in", "wall", "wall_out":
			var k := 1.0 if kind == "wall" else (_s(0.05, 0.75, t) if kind == "wall_in" else 1.0 - _s(0.25, 0.95, t))
			h += k * (5.0 + _n(x * 0.2, z, 2.0) * 0.8) * _s(3.25, 3.75, d) * (1.0 - _s(8.0, 34.0, d))
		"cliff_in", "cliff", "cliff2", "cliff_out":
			var k := 1.0
			if kind == "cliff_in":
				k = _s(0.05, 0.8, t)
			elif kind == "cliff_out":
				k = 1.0 - _s(0.2, 0.95, t)
			if x < 0.0:
				h += k * (15.0 * _s(4.2, 8.5, d) + 12.0 * _s(8.0, 20.0, d) + _n(x, z, 3.0) * 5.0 * _s(4.0, 7.0, d)) * (1.0 - _s(40.0, 150.0, d))
			else:
				h -= k * (42.0 * _s(4.4, 26.0, d) + _n(x, z, 2.5) * 4.0 * _s(5.0, 10.0, d)) * (1.0 - _s(70.0, 200.0, d))
		"farms", "halt":
			var k := _s(0.0, 0.25, t) * (1.0 - _s(0.75, 1.0, t))
			h = lerpf(h, -0.55 + _n(x, z, 1.0) * 0.5, k * (1.0 - _s(28.0, 80.0, d)) * _s(3.0, 4.0, d))
		"tun":
			h = maxf(h, 0.0) + 17.0 + _n(x, z, 1.4) * 3.0
		"tun_in", "tun_out":
			var into := -z if kind == "tun_in" else z                  # how deep in the mountain
			if into > 0.01:
				h = lerpf(h + 4.0, maxf(h, 0.0) + 17.0, _s(0.0, 20.0, into)) + _n(x, z, 1.4) * 3.0 * _s(4.0, 20.0, into)
				h = maxf(h, 9.6 - _s(12.0, 30.0, d) * 6.0) if d < 40.0 else h
		"gorge_in", "gorge_out", "bridge", "river":
			var floor_ := DEEP + _n(x, z, 0.24) * (5.0 + 10.0 * _s(30.0, 200.0, d)) + _n(x, z, 0.6) * 1.6
			floor_ = lerpf(floor_, maxf(h, 10.0) + 14.0, _s(130.0, 540.0, d))          # far to the left and right the gorge closes
			if kind == "river":
				floor_ -= 5.0 * (1.0 - _s(5.0, 13.0, absf(z + 4.0 * sin(x * 0.03))))
			var over := 1.0
			if kind == "gorge_in":
				over = _brink(x, -z)
			elif kind == "gorge_out":
				over = _brink(x + 900.0, z)
			h = lerpf(h, floor_, over)
	return h


## How far down the wall of the gorge a spot is (0 up on the rim, 1 at the bottom), `into` metres out from the middle of the piece:
## a wall that goes in and out, with a ledge or two where snow lies.
func _brink(x: float, into: float) -> float:
	var near := _s(7.0, 40.0, absf(x) if x < 400.0 else absf(x - 900.0))
	var a := into - near * (_noise.get_noise_2d(x * 0.9, 4.0) * 16.0 + _noise.get_noise_2d(x * 3.1, 14.0) * 5.0)
	var ledge := 0.42 + 0.16 * _noise.get_noise_2d(x * 0.7, 40.0)
	var wide := 2.0 + near * (3.5 + 5.0 * _noise.get_noise_2d(x * 1.1, 80.0))
	return ledge * _s(-2.0, 2.2, a) + (1.0 - ledge) * _s(2.2 + wide, 6.5 + wide, a)


# ================================================================ making the pieces
func begin() -> int:
	_noise.seed = 5
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_octaves = 3
	_noise.frequency = 0.030
	for k: String in KINDS:
		_made[k] = {"geo": Kit.Geo.new(), "det": Kit.Geo.new(), "near": [[], []], "far": [], "lamps": [], "parts": [], "tris": 0}
	_make(KINDS[0])                                                    # (one alone first: crew.gd says why)
	var same := PackedInt32Array()
	for k: String in KINDS.slice(1):
		same.append(1 if k.begins_with("tun") else (2 if k in ["gorge_in", "bridge", "river", "gorge_out"] else 0))
	return Crew.start(func(i: int) -> void: _make(KINDS[i + 1]), KINDS.size() - 1, "the way", true, same)


func _make(kind: String) -> void:
	var d: Dictionary = _made[kind]
	var m: Kit.Geo = d["geo"]
	var r := RandomNumberGenerator.new()
	r.seed = 40 + KINDS.find(kind) * 17
	var gorge_ := kind in ["gorge_in", "gorge_out", "bridge", "river"]
	match kind:
		"tun_in":
			_skin(m, kind, 0.0, C * 0.5, false)
			_skin(m, kind, -C * 0.5, -0.02, true)
			_portal(m, 0.0, 1.0)
			_bore(m, d, -C * 0.5, 0.52, 0.5)
		"tun_out":
			_skin(m, kind, -C * 0.5, 0.0, false)
			_skin(m, kind, 0.02, C * 0.5, true)
			_portal(m, 0.0, -1.0)
			_bore(m, d, -0.52, C * 0.5, -0.5)
		"tun":
			_skin(m, kind, -C * 0.5, C * 0.5, true)
			_bore(m, d, -C * 0.5, C * 0.5, 9999.0)
		_:
			_skin(m, kind, -C * 0.5, C * 0.5, false)
	if not gorge_:
		_track(m, -C * 0.5, C * 0.5)
	elif kind == "gorge_in":
		_track(m, 0.0, C * 0.5)
	elif kind == "gorge_out":
		_track(m, -C * 0.5, 0.0)
	if not gorge_ and not kind.begins_with("tun"):
		_poles(d["det"], kind)
	if not gorge_:
		_stakes(d["det"], kind, r)
	_trees(d, kind, r)
	match kind:
		"farms":
			_farm(m, -19.0, 4.0, 0.25, 9.0, r)
			_farm(m, -31.0, -12.0, -0.4, 7.5, r)
			_farm(m, 21.0, -6.0, 0.1, 8.5, r)
			for q in 9:                                              # a fence, stacks of straw with snow on them
				m.box(-8.5, _height(kind, -8.5, 16.0 - q * 4.0) - 0.2, 15.95 - q * 4.0, -8.4, _height(kind, -8.5, 16.0 - q * 4.0) + 1.0, 16.05 - q * 4.0, BEAM, 1)
			for q in 4:
				var p := Vector3(11.0 + q * 3.1, 0, 12.0 - q * 2.0)
				p.y = _height(kind, p.x, p.z) - 0.1
				m.dome(p, Vector3(1.0, 1.7, 1.0), 9, 4, Kit.C(Kit.BURLAP, 0.50, 0.40, 0.24))
				m.dome(p + Vector3(0, 0.75, 0), Vector3(0.95, 1.15, 0.95), 9, 4, Snow.WHITE, 0.1)
		"halt": _halt(m, d, r)
		"cliff", "cliff2":
			for q in 8:                                              # a fence on the edge
				var z := 17.5 - q * 5.0
				m.box(3.75, -0.7, z - 0.05, 3.85, 0.75, z + 0.05, BEAM, 1)
			m.box(3.76, 0.35, -C * 0.5, 3.84, 0.45, C * 0.5, BEAM, 0)
		"gorge_in", "gorge_out":
			var s := 1.0 if kind == "gorge_in" else -1.0
			m.box(-3.4, -9.0, minf(0.0, s * 5.0), 3.4, -0.36, maxf(0.0, s * 5.0), STONE, 1)          # where the bridge rests
			for x: float in [-3.1, 3.1]:
				m.box(x - 0.45, -0.4, s * 1.0 - 0.45, x + 0.45, 2.6, s * 1.0 + 0.45, STONE, 1)
				m.dome(Vector3(x, 2.55, s * 1.0), Vector3(0.55, 0.35, 0.55), 9, 3, Snow.WHITE)
			_span(d, -s * 10.0)
		"bridge", "river":
			_span(d, 10.0)
			_span(d, -10.0)
			if kind == "river":
				var w := Kit.C(Kit.METAL, 0.07, 0.13, 0.16)
				m.quad(Vector3(-520, DEEP - 3.2, -16), Vector3(520, DEEP - 3.2, -16), Vector3(520, DEEP - 3.2, 14), Vector3(-520, DEEP - 3.2, 14), Vector3.UP, w)
	d["tris"] = m.tris() + (d["det"] as Kit.Geo).tris()


## The snow, from far left to far right. `split`: over a tunnel, straight across from one wall to the other (always above the vault).
func _skin(m: Kit.Geo, kind: String, z0: float, z1: float, split: bool) -> void:
	var xs := []
	for q in range(XS.size() - 1, -1, -1):
		xs.append(-float(XS[q]))
	if split:
		xs.append(-HALF - 0.05)
		xs.append(HALF + 0.05)
		xs = xs.filter(func(x: float) -> bool: return absf(x) > HALF)
	else:
		xs.append(0.0)
	for x: float in XS:
		if not split or x > HALF:
			xs.append(x)
	if kind.begins_with("gorge"):                                       # the walls of the gorge need more of them
		for q in XS.size() - 1:
			if float(XS[q]) >= 12.0:
				for e in range(1, 4 if float(XS[q]) > 50.0 else 2):
					var x := lerpf(XS[q], XS[q + 1], e / (4.0 if float(XS[q]) > 50.0 else 2.0))
					xs.append_array([x, -x])
	xs.sort()
	var rows := maxi(5, roundi((ROWS - 1) * (z1 - z0) / C) + 1)
	if kind.begins_with("gorge"):
		rows = 27
	var base := m.v.size()
	var nx := xs.size()
	for j in rows:
		var z := lerpf(z0, z1, float(j) / (rows - 1))
		for x: float in xs:
			var e := 0.25 + absf(x) * 0.02
			var h := _height(kind, x, z)
			var zz := clampf(z, z0 + 0.3, z1 - 0.3)
			var n := Vector3(_height(kind, x - e, z) - _height(kind, x + e, z), e * 2.0, 0.0) + Vector3(0, 0, (_height(kind, x, zz - 0.3) - _height(kind, x, zz + 0.3)) / 0.6 * e * 2.0)
			m.v.append(Vector3(x, h, z))
			n = n.normalized()
			if not kind.begins_with("gorge"):                                # the far side of the valley: deep snow, no bare rock
				n = n.lerp(Vector3.UP, 0.72 * _s(42.0, 72.0, absf(x))).normalized()
			m.n.append(n)
			m.c.append(Color(0.5 if absf(x) < 3.3 else 0.05, 0.0, 0.25 if kind.begins_with("cliff") or kind.begins_with("gorge") else 0.0, 40 / 255.0))
			m.t.append(Vector2(1, 0))
	for j in rows - 1:
		for i in nx - 1:
			var a := base + j * nx + i                                 # j grows towards +Z
			m.i.append_array(PackedInt32Array([a, a + 1, a + nx + 1, a, a + nx + 1, a + nx]))


func _track(m: Kit.Geo, z0: float, z1: float) -> void:
	var n := roundi((z1 - z0) / 0.625)
	for q in n:
		var z := lerpf(z0, z1, (q + 0.5) / n)
		m.day = Snow.CLEAR if q % 3 else Vector2(1, 0)
		m.box(-1.18, -0.34, z - 0.12, 1.18, -0.17, z + 0.12, Kit.C(Kit.WOOD, 0.20, 0.155, 0.12), 1)
	m.day = Snow.CLEAR
	for s: float in [-0.72, 0.72]:
		m.box(s - 0.035, -0.18, z0, s + 0.035, 0.0, z1, Kit.C(Kit.METAL, 0.34, 0.32, 0.31), 1 | 16 | 32)
	m.day = Vector2(1, 0)


## Telegraph poles, close beside the train, wires going up and down between them.
func _poles(m: Kit.Geo, kind: String) -> void:
	var x := 4.3
	for z: float in [10.0, -10.0]:
		var y := minf(_height(kind, x, z), 0.0)
		m.tube(Vector3(x, y - 0.4, z), Vector3(x, 7.4, z), 0.13, 0.10, 7, BEAM, false, true)
		m.box(x - 0.7, 6.5, z - 0.05, x + 0.7, 6.62, z + 0.05, BEAM, 0)
		m.tube(Vector3(x, 5.6, z), Vector3(x + 0.55, 6.5, z), 0.03, 0.03, 4, BEAM)
		m.dome(Vector3(x, 7.38, z), Vector3(0.15, 0.13, 0.15), 6, 3, Snow.WHITE)
		for e: float in [-0.6, 0.0, 0.6]:
			m.tube(Vector3(x + e, 6.62, z), Vector3(x + e, 6.80, z), 0.045, 0.03, 6, Kit.C(Kit.PLAIN, 0.60, 0.68, 0.66))
			for t in 6:
				var a := t / 6.0
				var b := (t + 1) / 6.0
				m.tube(Vector3(x + e, 6.80 - sin(a * PI) * 0.62, z - a * 20.0), Vector3(x + e, 6.80 - sin(b * PI) * 0.62, z - b * 20.0), 0.013, 0.013, 3, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.055), false, false)


## Red and white poles that show the snow plough where the track is: nothing says "fast" like small things close by.
func _stakes(m: Kit.Geo, kind: String, r: RandomNumberGenerator) -> void:
	if kind.begins_with("tun"):
		return
	for q in 8:
		for s: float in [-1.0, 1.0]:
			if kind == "halt" and s < 0.0:
				continue
			var z := 17.5 - q * 5.0
			var x := s * 2.95
			var y := -0.35
			for e in 4:
				m.tube(Vector3(x, y + e * 0.42, z), Vector3(x + r.randf_range(-0.01, 0.01), y + (e + 1) * 0.42, z), 0.028, 0.028, 5, Kit.C(Kit.PLAIN, 0.70, 0.08, 0.06) if e % 2 else Kit.C(Kit.PLAIN, 0.84, 0.84, 0.82), false, e == 3)
	for q in 3:                                                        # stones and lumps of snow thrown up by the plough
		var z := r.randf_range(-19.0, 19.0)
		var x := r.randf_range(3.2, 4.0) * (1.0 if q % 2 else -1.0)
		m.dome(Vector3(x, _height(kind, x, z) - 0.1, z), Vector3(r.randf_range(0.3, 0.7), r.randf_range(0.2, 0.5), r.randf_range(0.4, 0.9)), 8, 3, Snow.WHITE)


func _trees(d: Dictionary, kind: String, r: RandomNumberGenerator) -> void:
	var near: int = {"forest": 15, "forest2": 13, "wall_in": 4, "wall": 5, "wall_out": 4, "farms": 5, "halt": 6, "cliff_in": 4, "cliff_out": 4, "tun_in": 5, "tun_out": 5, "gorge_in": 5, "gorge_out": 5}.get(kind, 0)
	var far: int = {"forest": 95, "forest2": 85, "bridge": 34, "river": 24, "tun": 30, "farms": 55, "halt": 60}.get(kind, 62)
	var tries := 0
	while near > 0 and tries < 400:
		tries += 1
		var s := -1.0 if r.randf() < 0.55 else 1.0
		var x := s * (6.2 + 31.0 * pow(r.randf(), 1.6))
		var z := r.randf_range(-19.5, 19.5)
		if kind.begins_with("wall") and absf(x) < 11.0 or kind.begins_with("cliff") and absf(x) < 14.0 or kind in ["farms", "halt"] and x < 0.0 and absf(x) < 16.0:
			continue
		if kind == "gorge_in" and z < 8.0 or kind == "gorge_out" and z > -8.0 or kind == "tun_in" and z < 2.0 or kind == "tun_out" and z > -2.0:
			continue
		var h := _height(kind, x, z)
		if absf(_height(kind, x + 0.6, z) - _height(kind, x - 0.6, z)) > 1.3:
			continue
		var k := r.randf_range(0.62, 1.05)
		(d["near"][r.randi() % 2] as Array).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, k * r.randf_range(0.9, 1.1), k)), Vector3(x, h - 0.2, z)))
		near -= 1
	tries = 0
	while far > 0 and tries < 1200:
		tries += 1
		var s := -1.0 if r.randf() < 0.6 else 1.0
		var x := s * (38.0 + 312.0 * pow(r.randf(), 1.5))              # (simple trees: never close enough to see how simple)
		var z := r.randf_range(-20.0, 20.0)
		if kind in ["farms", "halt"] and absf(x) < 44.0:
			continue
		if _n(x * 0.8, z, 0.9) < -0.22:
			continue
		var h := _height(kind, x, z)
		if absf(_height(kind, x + 1.0, z) - _height(kind, x - 1.0, z)) > 2.2 or absf(_height(kind, x, z + 1.0) - _height(kind, x, z - 1.0)) > 2.2:
			continue
		var k := r.randf_range(0.75, 1.4)
		(d["far"] as Array).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, k, k)), Vector3(x, h - 0.3, z)))
		far -= 1


## A farmhouse with a very steep roof, its windows lit: people are having breakfast.
func _farm(m: Kit.Geo, x: float, z: float, yaw: float, w: float, r: RandomNumberGenerator) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var c := Vector3(x, _height("farms", x, z) - 0.3, z)
	var ln := w * 1.25
	var at := func(a: float, h: float, b: float) -> Vector3: return c + bs * Vector3(a, h, b)
	m.obox(Transform3D(bs, at.call(0, 1.6, 0)), Vector3(w, 3.2, ln), Kit.C(Kit.WOOD, 0.24, 0.165, 0.11), 3)
	var top := 3.1 + w * 0.68
	for s: float in [-1.0, 1.0]:
		var e0: Vector3 = at.call(s * (w * 0.5 + 0.8), 2.5, -ln * 0.5 - 0.6)
		var e1: Vector3 = at.call(s * (w * 0.5 + 0.8), 2.5, ln * 0.5 + 0.6)
		var r0: Vector3 = at.call(0, top, -ln * 0.5 - 0.6)
		var r1: Vector3 = at.call(0, top, ln * 0.5 + 0.6)
		var up := Vector3(0, 0.55, 0)
		m.face(e0 + up, e1 + up, r1 + up, r0 + up, Snow.WHITE, bs * Vector3(s, 0.7, 0))
		m.face(e0 + up, e1 + up, e1, e0, Kit.C(Kit.BURLAP, 0.44, 0.35, 0.22), bs * Vector3(s, 0, 0))
		m.face(at.call(0, 3.1, s * ln * 0.5) + bs * Vector3(-w * 0.5, 0, 0), at.call(0, 3.1, s * ln * 0.5) + bs * Vector3(w * 0.5, 0, 0), at.call(0.01, top, s * ln * 0.5), at.call(-0.01, top, s * ln * 0.5), Kit.C(Kit.WOOD, 0.30, 0.21, 0.14), bs * Vector3(0, 0, s))
		m.face(e0 if s < 0.0 else e1, at.call(-s * (w * 0.5 + 0.8), 2.5, s * (ln * 0.5 + 0.6)), r0 + up if s < 0.0 else r1 + up, r0 + up if s < 0.0 else r1 + up, Kit.C(Kit.BURLAP, 0.40, 0.31, 0.20), bs * Vector3(0, 0, s))
		for q in 4:
			if r.randf() < 0.75:
				m.obox(Transform3D(bs, at.call(s * (w * 0.5 + 0.02), 1.55, -ln * 0.36 + q * ln * 0.24)), Vector3(0.05, 1.1, 1.3), Kit.C(Kit.GLOW, 0.60, 0.33, 0.13), 0)
		m.obox(Transform3D(bs, at.call(0, 4.4, s * (ln * 0.5 + 0.02))), Vector3(1.3, 1.0, 0.05), Kit.C(Kit.GLOW, 0.55, 0.30, 0.12), 0)


## A stop in the middle of nowhere: a short platform, a hut, lamps, somebody's bicycle, and it's gone.
func _halt(m: Kit.Geo, d: Dictionary, r: RandomNumberGenerator) -> void:
	m.box(-6.2, -1.2, -14.0, -2.15, 0.72, 14.0, STONE, 1)
	m.day = Snow.CLEAR
	m.box(-2.55, 0.72, -14.0, -2.35, 0.728, 14.0, Kit.C(Kit.PLAIN, 0.74, 0.54, 0.09), 1)
	m.day = Vector2(1, 0)
	for z: float in [-11.0, -2.0, 7.0, 12.5]:
		m.box(-5.0, 0.72, z - 0.06, -4.88, 3.9, z + 0.06, BEAM, 1)
		m.box(-4.94, 3.62, z - 0.03, -4.2, 3.70, z + 0.03, BEAM, 0)
		for e: Array in [[2.95, 3.09, 0.12, 0.17, 0.7], [3.09, 3.37, 0.17, 0.17, 1.0], [3.37, 3.51, 0.17, 0.12, 0.7]]:
			m.tube(Vector3(-4.3, e[0], z), Vector3(-4.3, e[1], z), e[2], e[3], 9, Kit.C(Kit.GLOW, 0.66 * float(e[4]), 0.34 * float(e[4]), 0.14 * float(e[4])), false, false)
	(d["lamps"] as Array).append(Vector3(-4.0, 3.2, -2.0))
	m.box(-9.4, -0.8, -5.0, -6.0, 3.3, 4.0, Kit.C(Kit.WOOD, 0.30, 0.205, 0.135), 1)          # the hut
	for z: float in [-3.4, -0.5, 2.2]:
		m.box(-6.0, 1.7, z - 0.6, -5.97, 2.8, z + 0.6, Kit.C(Kit.GLOW, 0.62, 0.35, 0.14), 0)
	m.face(Vector3(-5.2, 3.2, -5.8), Vector3(-5.2, 3.2, 4.8), Vector3(-7.7, 4.9, 4.8), Vector3(-7.7, 4.9, -5.8), Snow.WHITE, Vector3(0.6, 1, 0))
	m.face(Vector3(-10.2, 3.2, -5.8), Vector3(-10.2, 3.2, 4.8), Vector3(-7.7, 4.9, 4.8), Vector3(-7.7, 4.9, -5.8), Snow.WHITE, Vector3(-0.6, 1, 0))
	m.face(Vector3(-5.2, 3.2, -5.8), Vector3(-5.2, 3.2, 4.8), Vector3(-5.2, 2.95, 4.8), Vector3(-5.2, 2.95, -5.8), BEAM, Vector3(1, 0, 0))
	for s: float in [-5.0, 4.0]:
		m.tri(Vector3(-9.4, 3.3, s), Vector3(-6.0, 3.3, s), Vector3(-7.7, 4.8, s), Vector3(0, 0, signf(s)), Kit.C(Kit.WOOD, 0.26, 0.18, 0.12))
	m.box(-3.4, 0.72, 9.0, -3.3, 2.5, 9.1, BEAM, 1)                       # a board: a mountain, a line, two dots
	m.box(-3.4, 0.72, 10.8, -3.3, 2.5, 10.9, BEAM, 1)
	m.box(-3.38, 1.6, 8.8, -3.32, 2.4, 11.1, Kit.C(Kit.PLAIN, 0.82, 0.80, 0.74), 0)
	m.box(-3.315, 1.70, 8.85, -3.31, 1.80, 11.05, Kit.C(Kit.PLAIN, 0.10, 0.28, 0.46), 0)
	m.tri(Vector3(-3.31, 2.32, 9.95), Vector3(-3.31, 1.88, 9.6), Vector3(-3.31, 1.88, 10.3), Vector3(1, 0, 0), Kit.C(Kit.PLAIN, 0.70, 0.10, 0.07))
	# a level crossing: barriers down, red lamps, a lane that waits
	for s: float in [-1.0, 1.0]:
		m.box(s * 3.3 - 0.07, -0.6, -17.3, s * 3.3 + 0.07, 2.7, -17.16, Kit.C(Kit.PLAIN, 0.78, 0.60, 0.08), 1)
		for e: float in [-0.3, 0.3]:
			m.tube(Vector3(s * 3.3, 2.3, -17.23 + e), Vector3(s * 3.42, 2.3, -17.23 + e), 0.13, 0.13, 10, Kit.C(Kit.GLOW, 1.0, 0.10, 0.05), true, true)
		for q in 6:
			m.box(s * 3.0 - 0.03, 0.55, -17.0 + q * 0.62 - 1.8, s * 3.0 + 0.03, 0.68, -16.4 + q * 0.62 - 1.8, Kit.C(Kit.PLAIN, 0.70, 0.08, 0.06) if q % 2 else Kit.C(Kit.PLAIN, 0.84, 0.84, 0.82), 0)
	for q in 5:
		m.dome(Vector3(-5.6 + r.randf(), 0.68, -12.0 + q * 5.6), Vector3(0.7, 0.25, 1.2), 9, 3, Snow.WHITE)


static func _arch(u: float) -> float:
	return SPRINGS + (CROWN - SPRINGS) * sqrt(maxf(0.0, 1.0 - (u / HALF) * (u / HALF)))


## The front of a tunnel at z, looking backwards (s = 1) or forwards (-1).
func _portal(m: Kit.Geo, z: float, s: float) -> void:
	var xs := [-26.0, -18.0, -13.0, -9.0, -6.0, -4.4, 4.4, 6.0, 9.0, 13.0, 18.0, 26.0]
	for q in 25:
		xs.append(-HALF + HALF * 2.0 * q / 24.0)
	xs.sort()
	var kind := "tun_in" if s > 0.0 else "tun_out"
	for q in xs.size() - 1:
		var a := float(xs[q])
		var b := float(xs[q + 1])
		if b - a < 0.001:
			continue
		var open_ := absf((a + b) * 0.5) < HALF
		var ta := maxf(_height(kind, a, z - s * 0.05), 9.0 if absf(a) < 9.5 else -5.0) + 0.3
		var tb := maxf(_height(kind, b, z - s * 0.05), 9.0 if absf(b) < 9.5 else -5.0) + 0.3
		var la := _arch(a) if open_ else _height(kind, a, z + s * 0.1) - 0.6
		var lb := _arch(b) if open_ else _height(kind, b, z + s * 0.1) - 0.6
		m.face(Vector3(a, ta, z + s * 0.5), Vector3(b, tb, z + s * 0.5), Vector3(b, lb, z + s * 0.5), Vector3(a, la, z + s * 0.5), STONE, Vector3(0, 0, s))
		m.face(Vector3(a, ta, z + s * 0.5), Vector3(b, tb, z + s * 0.5), Vector3(b, tb, z - s * 0.9), Vector3(a, ta, z - s * 0.9), Snow.WHITE, Vector3.UP)
	for e: float in [-1.0, 1.0]:
		m.box(e * (HALF + 0.75) - 0.45, -0.8, minf(z + s * 0.4, z + s * 0.95), e * (HALF + 0.75) + 0.45, 8.4, maxf(z + s * 0.4, z + s * 0.95), STONE, 1)
		m.dome(Vector3(e * (HALF + 0.75), 8.38, z + s * 0.68), Vector3(0.6, 0.36, 0.45), 9, 3, Snow.WHITE)
	for q in 15:
		var t := PI * (q + 0.5) / 15.0
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5 - t + PI * 0.5), Vector3(-cos(t) * (HALF + 0.22), SPRINGS + sin(t) * (CROWN - SPRINGS + 0.22), z + s * 0.55)), Vector3(0.62, 0.86, 0.24), Kit.C(Kit.CONCRETE, 0.43 + 0.05 * (q % 2), 0.42 + 0.05 * (q % 2), 0.41 + 0.05 * (q % 2)), 0)


## The inside of a tunnel, with a lamp on the wall every ten metres.
func _bore(m: Kit.Geo, d: Dictionary, z0: float, z1: float, mouth: float) -> void:
	var li := Dim.new()
	li.mouth = mouth
	var n := roundi((z1 - z0) / 10.0)
	var first := roundf(z0 / 10.0) * 10.0 + 5.0
	for q in range(-1, n + 1):
		var p := Vector3(-HALF + 0.22, 3.7, first + q * 10.0)
		li.lamps.append(p)
		if q >= 0 and q < n:
			m.box(p.x - 0.14, p.y - 0.14, p.z - 0.10, p.x + 0.06, p.y + 0.16, p.z + 0.10, Kit.C(Kit.GLOW, 1.0, 0.62, 0.28), 0)
			(d["lamps"] as Array).append(p + Vector3(0.5, 0.2, 0))
	var ring := [Vector2(-HALF, -0.5), Vector2(-HALF, 1.6), Vector2(-HALF, 3.2)]
	for q in 13:
		var u := -HALF + HALF * 2.0 * q / 12.0
		ring.append(Vector2(u, _arch(u)))
	ring.append_array([Vector2(HALF, 3.2), Vector2(HALF, 1.6), Vector2(HALF, -0.5)])
	m.lit = li
	var brick := Kit.C(Kit.ASHLAR, 0.40, 0.36, 0.33)
	var nz := roundi((z1 - z0) / 2.0)
	for j in nz:
		var za := lerpf(z0, z1, float(j) / nz)
		var zb := lerpf(z0, z1, float(j + 1) / nz)
		for q in ring.size() - 1:
			var p: Vector2 = ring[q]
			var r: Vector2 = ring[q + 1]
			m.face(Vector3(p.x, p.y, za), Vector3(r.x, r.y, za), Vector3(r.x, r.y, zb), Vector3(p.x, p.y, zb), brick, Vector3(-(p.x + r.x), 2.5 - (p.y + r.y) * 0.5, 0))
		m.quad(Vector3(-HALF, -0.36, za), Vector3(HALF, -0.36, za), Vector3(HALF, -0.36, zb), Vector3(-HALF, -0.36, zb), Vector3.UP, Kit.C(Kit.PLAIN, 0.17, 0.165, 0.16))
	for h: float in [2.6, 2.75, 2.9]:                                  # cables along the wall
		m.tube(Vector3(HALF - 0.06, h, z0), Vector3(HALF - 0.06, h, z1), 0.03, 0.03, 4, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.065), false, false)
	m.lit = null


## Snow the wind has left along something: long, low, round.
static func _drift(m: Kit.Geo, p: Vector3, w: float, h: float, ln: float, r: RandomNumberGenerator) -> void:
	var line := PackedVector3Array()
	for q in 6:
		line.append(p + Vector3(r.randf_range(-0.04, 0.04), 0, (q / 5.0 - 0.5) * ln))
	Snow.heap(m, line, w, h, r)


## Twenty metres of the bridge and the tower under it, as a piece of its own: that's how it will fall.
func _span(d: Dictionary, zc: float) -> void:
	var m := Kit.Geo.new()
	_track(m, -10.0, 10.0)
	m.day = Vector2(0.9, 0)
	m.box(-2.5, -0.62, -10.0, 2.5, -0.34, 10.0, Kit.C(Kit.BOARDS, 0.26, 0.20, 0.15), 0)
	var r := RandomNumberGenerator.new()
	r.seed = int(zc) + 40
	for q in 4:
		_drift(m, Vector3(-2.05 if q % 2 else 2.05, -0.36, -7.6 + q * 5.0), 0.55, 0.16, 3.6, r)
	for s: float in [-1.0, 1.0]:
		m.box(s * 2.35 - 0.10, -2.7, -10.0, s * 2.35 + 0.10, -2.45, 10.0, IRONRED, 0)          # two girders with crosses between
		m.box(s * 2.35 - 0.10, -0.85, -10.0, s * 2.35 + 0.10, -0.60, 10.0, IRONRED, 0)
		for q in 8:
			var z := -10.0 + q * 2.5
			m.box(s * 2.35 - 0.05, -2.5, z - 0.05, s * 2.35 + 0.05, -0.8, z + 0.05, IRONRED, 3)
			m.tube(Vector3(s * 2.35, -2.55, z), Vector3(s * 2.35, -0.75, z + 2.5), 0.05, 0.05, 4, IRONRED, false, false)
		for h: float in [0.30, 0.80]:                                    # a railing
			m.tube(Vector3(s * 2.45, h, -10.0), Vector3(s * 2.45, h, 10.0), 0.03, 0.03, 4, STEEL, false, false)
		for q in 9:
			m.tube(Vector3(s * 2.45, -0.4, -10.0 + q * 2.5), Vector3(s * 2.45, 0.84, -10.0 + q * 2.5), 0.03, 0.03, 4, STEEL, false, false)
	var foot := DEEP - 4.0
	var legs := func(h: float, sx: float, sz: float) -> Vector3:       # four legs that spread as they go down
		var t := (h + 2.6) / (foot + 2.6)
		return Vector3(sx * lerpf(2.0, 8.5, t), h, sz * lerpf(1.6, 6.0, t))
	var levels := [-2.6, -12.0, -23.0, -36.0, -51.0, foot]
	for q in levels.size() - 1:
		var a: float = levels[q]
		var b: float = levels[q + 1]
		var thick := 0.20 + 0.05 * q
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			m.tube(legs.call(a, e.x, e.y), legs.call(b, e.x, e.y), thick, thick + 0.05, 6, IRONRED, false, false)
			var f := Vector2(-e.y, e.x)                                    # the next leg round
			m.tube(legs.call(a, e.x, e.y), legs.call(b, f.x, f.y), 0.09, 0.09, 4, IRONRED, false, false)
			m.tube(legs.call(b, e.x, e.y), legs.call(a, f.x, f.y), 0.09, 0.09, 4, IRONRED, false, false)
			m.tube(legs.call(b, e.x, e.y), legs.call(b, f.x, f.y), 0.12, 0.12, 4, IRONRED, false, false)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector3 = legs.call(foot + 5.0, e.x, e.y)
		m.box(p.x - 1.4, foot, p.z - 1.4, p.x + 1.4, foot + 5.0, p.z + 1.4, STONE, 1)
	(d["parts"] as Array).append({"geo": m, "z": zc})


# ================================================================ nodes
func start(trees: Array, far_tree: Mesh, quality: int) -> int:
	_near_mesh = trees
	_far_mesh = far_tree
	var mat := Snow.outdoor()
	var tris := 0
	for k: String in KINDS:
		var d: Dictionary = _made[k]
		d["mesh"] = (d["geo"] as Kit.Geo).mesh(mat)
		d["detail"] = (d["det"] as Kit.Geo).mesh(mat) if not (d["det"] as Kit.Geo).i.is_empty() else null
		for p: Dictionary in d["parts"]:
			p["mesh"] = (p["geo"] as Kit.Geo).mesh(mat)
			(p["geo"] as Kit.Geo).wipe()
		var mm := []
		for q in 2:
			mm.append(_many(_near_mesh[q], d["near"][q]))
		d["near_mm"] = mm
		d["far_mm"] = _many(_far_mesh, d["far"])
		tris += int(d["tris"])
		(d["geo"] as Kit.Geo).wipe()
		(d["det"] as Kit.Geo).wipe()
	_near_mountains()
	_snowfall([500, 900, 1400][clampi(quality, 0, 2)])
	var at := -BEHIND
	while at < AHEAD:
		_add(LAND[_i % LAND.size()], at)
		_i += 1
		at += C
	return tris


static func _many(mesh: Mesh, list: Array) -> MultiMesh:
	if list.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for q in list.size():
		mm.set_instance_transform(q, list[q])
	return mm


func _node(kind: String) -> Node3D:
	var list: Array = _free.get(kind, [])
	if not list.is_empty():
		var old: Node3D = list.pop_back()
		old.visible = true
		return old
	var d: Dictionary = _made[kind]
	var n := Node3D.new()
	n.name = "Piece_%s" % kind
	var g := MeshInstance3D.new()
	g.mesh = d["mesh"]
	n.add_child(g)
	if d["detail"]:
		var e := MeshInstance3D.new()
		e.mesh = d["detail"]
		e.visibility_range_end = 190.0
		n.add_child(e)
	for q in 2:
		var mm: MultiMesh = d["near_mm"][q]
		if mm:
			var t := MultiMeshInstance3D.new()
			t.multimesh = mm
			t.visibility_range_end = 260.0
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(t)
			var s := MultiMeshInstance3D.new()                               # (simple trees throw the shadows for the real ones)
			s.multimesh = _many(_far_mesh, d["near"][q])
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			s.visibility_range_end = 120.0
			n.add_child(s)
	if d["far_mm"]:
		var t := MultiMeshInstance3D.new()
		t.multimesh = d["far_mm"]
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(t)
	for p: Vector3 in d["lamps"]:                                      # real lights: they sweep through the wagons as they pass
		var o := OmniLight3D.new()
		o.position = p
		o.light_color = Color(1.0, 0.66, 0.36)
		o.light_energy = 1.8
		o.omni_range = 10.0
		o.light_specular = 0.3
		o.shadow_enabled = false
		o.distance_fade_enabled = true
		o.distance_fade_begin = 38.0
		o.distance_fade_length = 14.0
		n.add_child(o)
	for p: Dictionary in d["parts"]:
		var s := MeshInstance3D.new()
		s.mesh = p["mesh"]
		s.name = "Span"
		s.position.z = p["z"]
		s.set_meta("home", p["z"])
		n.add_child(s)
	add_child(n)
	return n


func _add(kind: String, at: float) -> void:
	_line.append({"node": _node(kind), "kind": kind, "at": at})


func _drop(e: Dictionary) -> void:
	(e["node"] as Node3D).visible = false
	if not _free.has(e["kind"]):
		_free[e["kind"]] = []
	(_free[e["kind"]] as Array).append(e["node"])


func _swap(i: int, kind: String) -> void:
	var e: Dictionary = _line[i]
	if e["kind"] == kind:
		return
	_drop(e)
	e["node"] = _node(kind)
	e["kind"] = kind


## Near mountains, left and right: they repeat every 1800 m, so they can slide by for ever.
func _near_mountains() -> void:
	var n := FastNoiseLite.new()
	n.seed = 31
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 3
	n.frequency = 1.0 / 700.0
	var ln := 1800.0
	var m := Kit.Geo.new()
	for s: float in [-1.0, 1.0]:
		var rows := []
		for q in 97:
			var z := -2700.0 + q * 56.25
			var a := z / ln * TAU
			var row := PackedVector3Array()
			for x: float in [430.0, 520.0, 610.0, 700.0, 790.0, 880.0, 980.0, 1100.0, 1250.0]:
				var h := n.get_noise_3d(x, cos(a) * ln / TAU, sin(a) * ln / TAU) * 0.5 + 0.5
				row.append(Vector3(s * x, -60.0 + smoothstep(420.0, 1000.0, x) * (60.0 + 330.0 * pow(h, 1.4)) * (1.0 if s < 0.0 else 0.72), z))
			rows.append(row)
		Snow.skin(m, rows, Color.WHITE, Vector3.UP)
	var mat := Mats.peaks().duplicate() as ShaderMaterial
	mat.set_shader_parameter("haze", 0.42)
	mat.set_shader_parameter("foot", -20.0)
	mat.set_shader_parameter("top", 250.0)
	_walls = Node3D.new()
	_walls.name = "Mountains"
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_walls.add_child(mi)
	add_child(_walls)


func _snowfall(n: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = Mats.streaks()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for k in n:
		mm.set_instance_transform(k, Transform3D.IDENTITY)
		mm.set_instance_custom_data(k, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	_streaks = MultiMeshInstance3D.new()
	_streaks.name = "SnowGoingBy"
	_streaks.multimesh = mm
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.custom_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
	add_child(_streaks)


## The middles of the two wagons without a roof: snow blows through those.
func open_wagons(a: float, b: float) -> void:
	Mats.streaks().set_shader_parameter("open_", Vector4(a - 8.4, a + 7.6, b - 8.4, b + 8.4))


# ================================================================ driving
func roll(v: float) -> void:
	if v > 0.01:
		_want = v
		_full = v
		_stop_at = INF
		stands = false
	elif _stop_at == INF and not stands:
		_brake()


func at_once(v: float) -> void:                                      # (tests and pictures)
	roll(v)
	speed = v


## The gorge begins `ahead` metres in front of the engine's nose, or as soon after that as a new piece begins.
func to_gorge(ahead := 112.0) -> void:
	if gorge:
		return
	gorge = true
	var i := 0
	while i < _line.size() and float(_line[i]["at"]) - gone < NOSE + ahead:
		i += 1
	if i >= _line.size():                                              # it comes with the next piece
		return
	var last := str(_line[i - 1]["kind"])                                # not with half a mountain in the way
	_swap(i - 1, {"tun": "tun_out", "tun_in": "forest", "wall": "wall_out", "wall_in": "forest", "cliff": "cliff_out", "cliff2": "cliff_out", "cliff_in": "forest"}.get(last, last))
	_gorge_at = float(_line[i]["at"])
	for k in range(i, _line.size()):
		_swap(k, _of_gorge(float(_line[k]["at"])))


func _of_gorge(at: float) -> String:
	if _gorge_at == -INF:
		_gorge_at = at
	if at < _gorge_at - 1.0:
		return "forest"
	if at < _gorge_at + 1.0:
		return "gorge_in"
	if at > _rim_at + 1.0:
		return "forest" if roundi(at / C) % 2 else "forest2"
	if at > _rim_at - 1.0:
		return "gorge_out"
	return "river" if roundi((at - _gorge_at) / C) % 5 == 3 else "bridge"


func _brake() -> void:
	if not gorge:
		to_gorge(60.0)
	if _gorge_at == -INF:
		_gorge_at = float(_line[-1]["at"]) + C
	_stop_at = maxf(gone + _full * 2.0, _gorge_at + TAIL + 8.0)
	# the other side, far enough ahead that nobody sees it arrive out of nothing
	var want := maxf(gone + NOSE + 150.0, _stop_at + NOSE + 70.0)
	_rim_at = _gorge_at + ceilf((want - _gorge_at) / C) * C
	for k in _line.size():
		if float(_line[k]["at"]) > _rim_at - 1.0:
			_swap(k, _of_gorge(float(_line[k]["at"])))
	# and this side again, if it has been out of sight for a long time
	if float(_line[0]["at"]) > _gorge_at + 1.0:
		var edge := _stop_at - TAIL - 34.0
		var k := 0
		while k < _line.size() - 1 and float(_line[k + 1]["at"]) < edge:
			k += 1
		_gorge_at = float(_line[k]["at"])
		_swap(k, "gorge_in")
		for q in k:
			_swap(q, "forest" if q % 2 else "forest2")


func step(dt: float, eye: Vector3) -> void:
	if _stop_at < INF:
		var left := _stop_at - gone
		var a := _full / 4.0
		speed = minf(maxf(speed, 0.6), sqrt(maxf(0.0, 2.0 * a * left)))
		if left < 0.03 or speed < 0.03:
			speed = 0.0
			gone = _stop_at
			_stop_at = INF
			_want = 0.0
			stands = true
	else:
		speed = move_toward(speed, _want, dt * 9.0)
	gone += speed * dt
	while not _line.is_empty() and float(_line[0]["at"]) - gone < -BEHIND:
		_drop(_line.pop_front())
	while _line.is_empty() or float(_line[-1]["at"]) - gone < AHEAD:
		var at := float(_line[-1]["at"]) + C if not _line.is_empty() else gone - BEHIND
		if gorge:
			_add(_of_gorge(at), at)
		else:
			_add(LAND[_i % LAND.size()], at)
			_i += 1
	for e: Dictionary in _line:
		(e["node"] as Node3D).position.z = gone - float(e["at"])
	_walls.position.z = fposmod(gone, 1800.0) - 900.0
	var m := Mats.streaks()
	m.set_shader_parameter("gone", fposmod(gone, 64.0 * 400.0))
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("eye", eye - global_position)
	m.set_shader_parameter("dark", _dark())
	if _fallen > 0.0:
		_fall_on(dt)


## Where the tunnels are now: from z to z, twice.
func _dark() -> Vector4:
	var out := [9999.0, 9999.0, 9999.0, 9999.0]
	var n := 0
	var open_ := false
	for q in range(_line.size() - 1, -1, -1):                            # from the front (-Z) to the back
		var e: Dictionary = _line[q]
		var z := gone - float(e["at"])
		var k := str(e["kind"])
		if k.begins_with("tun") and n < 2:
			var a := z if k == "tun_out" else z - C * 0.5
			var b := z if k == "tun_in" else z + C * 0.5
			if k == "tun_in":
				a = z - C * 0.5
			if not open_:
				out[n * 2] = a
				open_ = true
			out[n * 2 + 1] = b
		elif open_:
			open_ = false
			n += 1
	return Vector4(out[0], out[1], out[2], out[3])


func in_tunnel(z: float, more := 0.0) -> bool:
	var d := _dark()
	return z > d.x - more and z < d.y + more or z > d.z - more and z < d.w + more


# ================================================================ the end of the line
## The bridge breaks: every span lets go when the wagon over it does. `when.call(z)` -> seconds from now.
func fall(when: Callable) -> void:
	if _fallen > 0.0:
		return
	_fallen = 0.001
	for e: Dictionary in _line:
		if not e["kind"] in ["bridge", "river", "gorge_in", "gorge_out"]:
			continue
		for s: Node in (e["node"] as Node3D).get_children():
			if not s.has_meta("home"):
				continue
			var z := (e["node"] as Node3D).position.z + float(s.get_meta("home"))
			if z > TAIL + 24.0 or z < -NOSE - 34.0:                      # the ends stay up, broken off
				continue
			_falling.append({"node": s, "t": float(when.call(z)), "v": 0.0, "spin": Vector3(randf_range(-0.22, 0.10), randf_range(-0.05, 0.05), randf_range(-0.16, 0.16))})


func _fall_on(dt: float) -> void:
	_fallen += dt
	for f: Dictionary in _falling:
		if _fallen < float(f["t"]):
			continue
		var n: Node3D = f["node"]
		if not n.visible:
			continue
		f["v"] = float(f["v"]) + 9.8 * dt
		n.position.y -= float(f["v"]) * dt
		n.rotation += (f["spin"] as Vector3) * dt * minf(1.0 + (_fallen - float(f["t"])), 2.4)
		if n.position.y < DEEP * 1.05:
			n.visible = false
