extends RefCounted
## Where something as wide as a street can walk: a coarse grid of the map (2 m squares), made when a hunt starts. People have the
## walking map (place_base.gd); this is for what doesn't fit through a door.
##   make(game, wide)        how far its middle stays away from walls (m)
##   path(from, to)          corner points on the ground; empty: no way          near(p)     the closest spot it can stand on
##   shut(p, r)              something big stands here now: it goes round it
##   stands(p)               can it stand here?                                    print_map()  for tests

const CELL := 2.0
const STEP := 1.5                 # it steps over things lower than this
const RISE := 1.3                 # and up a slope of so much in one square

var level: Node3D
var _grid := AStarGrid2D.new()
var _size := Vector2i.ZERO
var _half := Vector2.ZERO          # half the plan, in metres
var _y := PackedFloat32Array()


## `only`: what else a square has to be (a worm wants sand): called with its middle on the ground, false = shut.
## `over`: how high its middle is over the ground (-1: over whatever it can step over); `houses` = false: a house on stilts is no wall.
func make(game: Node, wide: float, only := Callable(), over := -1.0, houses := true) -> void:
	level = game.level
	var s: Array = game.level_plan.get("size", [260, 232])
	_half = Vector2(float(s[0]), float(s[1])) * 0.5
	_size = Vector2i(int(float(s[0]) / CELL), int(float(s[1]) / CELL))
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var boxes: Array = []
	for p in level.places:
		if houses and str(p["kind"]) == "building":
			var b: AABB = p["box"]
			boxes.append(Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(wide))
	var ball := SphereShape3D.new()
	ball.radius = wide * 0.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var wet: float = game.water_at
	_y.resize(_size.x * _size.y)
	for i in _size.x:
		for k in _size.y:
			var p := _spot(Vector2i(i, k))
			var y: float = level.ground_at(p.x, p.z)
			_y[i + k * _size.x] = y
			var shut := y < wet - 0.4
			if not shut:
				for b: Rect2 in boxes:
					if b.has_point(Vector2(p.x, p.z)):
						shut = true
						break
			if not shut:
				q.transform = Transform3D(Basis(), Vector3(p.x, y + (STEP + wide if over < 0.0 else over), p.z))
				shut = not space.intersect_shape(q, 1).is_empty()
			if not shut and only.is_valid():
				shut = not bool(only.call(Vector3(p.x, y, p.z)))
			_grid.set_point_solid(Vector2i(i, k), shut)
	for i in range(1, _size.x):          # steps and walls too high for it
		for k in range(1, _size.y):
			var y := _y[i + k * _size.x]
			if absf(y - _y[i - 1 + k * _size.x]) > RISE * 1.6 or absf(y - _y[i + (k - 1) * _size.x]) > RISE * 1.6:
				_grid.set_point_solid(Vector2i(i, k), true)


func shut(p: Vector3, r: float) -> void:
	var c := _cell(p)
	var n := int(ceilf(r / CELL)) + 1
	for i in range(-n, n + 1):
		for k in range(-n, n + 1):
			var o := c + Vector2i(i, k)
			if _grid.is_in_boundsv(o) and Vector2(_spot(o).x - p.x, _spot(o).z - p.z).length() < r:
				_grid.set_point_solid(o, true)


func _spot(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL - _half.x, 0.0, (c.y + 0.5) * CELL - _half.y)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((p.x + _half.x) / CELL), 0, _size.x - 1), clampi(floori((p.z + _half.y) / CELL), 0, _size.y - 1))


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, level.ground_at(p.x, p.z), p.z)


func stands(p: Vector3) -> bool:
	return not _grid.is_point_solid(_cell(p))


## The closest square it can stand on (within `reach`), INF when there's none.
func near(p: Vector3, reach := 30.0) -> Vector3:
	var c := _cell(p)
	if not _grid.is_point_solid(c):
		return ground(p)
	var best := Vector3.INF
	var bd := reach
	for r in range(1, int(reach / CELL) + 1):
		if best != Vector3.INF and r * CELL > bd + CELL:
			break
		for i in range(-r, r + 1):
			for k in ([-r, r] if absi(i) != r else range(-r, r + 1)):
				var o := c + Vector2i(i, k)
				if not _grid.is_in_boundsv(o) or _grid.is_point_solid(o):
					continue
				var s := _spot(o)
				var d := Vector2(s.x - p.x, s.z - p.z).length()
				if d < bd:
					bd = d
					best = s
	return ground(best) if best != Vector3.INF else best


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := near(from)
	var b := near(to)
	var out := PackedVector3Array()
	if a == Vector3.INF or b == Vector3.INF:
		return out
	var ids := _grid.get_id_path(_cell(a), _cell(b))
	if ids.is_empty():
		return out
	# straight on as far as it goes: only the corners stay
	out.append(ground(from))
	var i := 0
	while i < ids.size() - 1:
		var k := ids.size() - 1
		while k > i + 1 and not _clear(ids[i], ids[k]):
			k -= 1
		out.append(ground(_spot(ids[k])))
		i = k
	out[out.size() - 1] = b if out.size() > 1 else out[0]
	return out


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in n + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / maxf(n, 1.0))
		if _grid.is_point_solid(Vector2i(roundi(p.x), roundi(p.y))):
			return false
	return true


func print_map(marks := {}) -> void:
	for k in range(0, _size.y, 1):
		var l := ""
		for i in _size.x:
			var c := Vector2i(i, k)
			l += str(marks.get(c, "#" if _grid.is_point_solid(c) else "."))
		print("WAYS ", l)
