extends RefCounted
## What the soldiers wear over their clothes (soldier_model.gd): belts, plate carriers and pouches, packs, radios, straps,
## pads; and the whole outfit of each class, ours and Scorn's. Nearly everything is laid on the clothes themselves
## (soldier_body.gd lay()), so it bends with them.

const R := preload("res://scripts/line/soldier_rig.gd")
const M := preload("res://scripts/line/soldier_mesh.gd")
const Body := preload("res://scripts/line/soldier_body.gd")
const Head := preload("res://scripts/line/soldier_head.gd")

const COYOTE := Color(0.385, 0.305, 0.205)
const EARTH := Color(0.285, 0.230, 0.160)
const OLIVE := Color(0.270, 0.275, 0.190)
const DARK := Color(0.095, 0.093, 0.088)
const GREEN := Color(0.10, 0.36, 0.17)
const WHITE := Color(0.88, 0.88, 0.86)
const S_CLOTH := Color(1.0, 1.0, 1.0)


## Where the second gun hangs (on the chest bone).
static func sling_at(id: String, pack: float) -> Transform3D:
	var back := 0.185 + pack
	if id == "at_rocket":
		# the tube lies on his back, its grips outwards
		return Transform3D(Basis(Vector3.BACK, -0.50) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI), Vector3(0.08, 0.30, back + 0.100))
	return Transform3D(Basis(Vector3.BACK, 0.62) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.02, 0.24, back))


## Where the gun from the hands goes when both hands are to be free (on the chest bone). other: something hangs there already,
## so this one crosses it.
static func back_at(id: String, pack: float, other: bool) -> Transform3D:
	if id == "at_rocket":
		return sling_at(id, pack)
	var t := sling_at("", pack)
	if other:
		t = Transform3D(Basis(Vector3.BACK, -0.70) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.055, 0.13 if pack > 0.03 else 0.24, (0.300 if pack > 0.03 else 0.250) + pack))
	return t


## The strap it hangs on: a loop over one shoulder and under the other arm, laid round whatever he wears, once for every
## outfit. arr: the arrays of his mesh; side: -1 over the left shoulder, 1 over the right.
static func sling_strap(arr: Array, side: float) -> ArrayMesh:
	const N := 36
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bn: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var c := Vector3(-0.005 * side, 1.275, 0.015)
	var e1 := Vector3(0.66 * side, 0.75, 0.0).normalized()
	var e2 := Vector3(0, 0, 1)
	var nr := e1.cross(e2)
	var far := PackedFloat32Array()
	far.resize(N)
	for i in v.size():
		var p := v[i] - c
		if absf(p.dot(nr)) > 0.030:
			continue
		var on_ := 0.0
		for k in 4:
			var q := bn[i * 4 + k]
			if q == R.SPINE or q == R.HIPS:
				on_ += bw[i * 4 + k]
		if on_ < 0.5:
			continue
		var x := p.dot(e1)
		var y := p.dot(e2)
		var j := int(round(atan2(y, x) / TAU * N + N)) % N
		far[j] = maxf(far[j], sqrt(x * x + y * y))
	for i in N:
		if far[i] < 0.05:                       # nothing measured just here
			far[i] = maxf(far[(i + 1) % N], far[(i - 1 + N) % N])
	for r in 3:                                  # it's pulled tight: straight over the hollows
		var o := far.duplicate()
		for i in N:
			far[i] = maxf(o[i], (o[(i + 1) % N] + o[(i - 1 + N) % N]) * 0.5 / cos(TAU / N))
	var b := M.Buf.new()
	b.mat(M.WEB, DARK.lightened(0.06), 0.9)
	b.lods([4, 2], [4, 4])
	var path := PackedVector3Array()
	var ups := PackedVector3Array()
	for i in N + 2:
		var a := TAU * i / N
		var d := e1 * cos(a) + e2 * sin(a)
		path.append(c + d * (far[i % N] + 0.0035))
		ups.append(d)
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.HIPS, R.SPINE, smoothstep(0.965, 1.16, p.y))
	b.strap(path, ups, 0.034, 0.0032, false, true)
	return b.finish("strap", [0.016, 0.052])


# ================================================================= pieces
## A frame on a surface: x to the wearer's right (seen from him), y up, z out of the cloth.
static func on(s: Body.Surf, u: float, v: float, off := 0.0, tilt := 0.0) -> Transform3D:
	var n := s.normal(u, v)
	n = (n * Vector3(1, 0.35, 1)).normalized()
	var x := Vector3.UP.cross(n).normalized()
	return Transform3D(Basis(x, n.cross(x), n) * Basis(Vector3.BACK, tilt), s.at(u, v) + n * off)


## A pouch: soft body, a flap over its top, a buckle strap.
static func pouch(b, at: Transform3D, w: float, h: float, d: float, col: Color, flap := 0.40, tab := true) -> void:
	b.mat(M.WEB, col, 0.92, 0.35)
	b.lods([4, [0, 3, 5]], [])
	b.pad(at, w, h, d, minf(w, h) * 0.18, 0.16, 0.05)
	if flap > 0.0:
		b.mat(M.WEB, col.lightened(0.05), 0.92, 0.2)
		b.lods([], [])
		b.pad(at * Transform3D(Basis.IDENTITY, Vector3(0, h * (0.5 - flap * 0.5) + 0.003, -0.001)), w * 1.06, h * flap + 0.004, d + 0.006, minf(w, h) * 0.14, 0.10)
	if tab:
		b.mat(M.HARD, DARK, 0.6)
		b.lods([], [])
		b.pad(at * Transform3D(Basis.IDENTITY, Vector3(0, h * (0.5 - flap) - 0.002, d * 0.96)), minf(w * 0.35, 0.020), 0.015, 0.0065, 0.003, 0.05, 0.0, 2)


## A strap that follows the jacket from one point to another ([u, v] pairs), off above it.
static func along(b, s: Body.Surf, pts: Array, w: float, off: float, th := 0.0025, n := 4) -> void:
	var path := PackedVector3Array()
	var ups := PackedVector3Array()
	var par := []
	for i in pts.size() - 1:
		for k in n + (1 if i == pts.size() - 2 else 0):
			var t := float(k) / n
			var u := lerpf(pts[i][0], pts[i + 1][0], t)
			var v := lerpf(pts[i][1], pts[i + 1][1], t)
			var q := s.normal(u, v)
			path.append(s.at(u, v) + q * off)
			ups.append(q)
			par.append([u, v])
	b.skin = func(p: Vector3, i: int, _j: int) -> void:
		s.bones(b, p, par[i][0], par[i][1])
	b.strap(path, ups, w, th)
	b.skin = Callable()


## Over a shoulder, at x to the side of the neck, from height v0 in front to v1 behind.
static func over(b, t: Body.Torso, x: float, v0: float, v1: float, w: float, off: float, th: float) -> void:
	var top := 1.40
	while top < 1.52 and t.p.at(top, 0) > absf(x) * 1.03:
		top += 0.002
	var path := PackedVector3Array()
	var ups := PackedVector3Array()
	var pt := func(v: float, front: float) -> Vector3:
		var a := t.p.at(v, 0)
		var q := pow(clampf(absf(x) / a, 0.0, 1.0), 1.0 / 0.82)
		var c := pow(sqrt(maxf(1.0 - q * q, 0.0)), 0.82)
		return Vector3(x, v, -front * c * t.p.at(v, 1 if front > 0.0 else 2) + t.p.at(v, 3))
	for i in 5:
		path.append(pt.call(lerpf(v0, top - 0.004, i / 4.0), 1.0))
	path.append(Vector3(x, top + 0.004, t.p.at(top, 3)))
	for i in 5:
		path.append(pt.call(lerpf(top - 0.004, v1, i / 4.0), -1.0))
	for i in path.size():
		var d := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var n := Vector3(0, -d.z, d.y)
		if n.dot(path[i] - Vector3(x, 1.38, 0)) < 0.0:
			n = -n
		n = (n + Vector3(signf(x) * 0.15, 0, 0)).normalized()
		ups.append(n)
	for i in path.size():
		path[i] += ups[i] * off
	b.rigid(R.SPINE)
	b.strap(path, ups, w, th, false, off > 0.010)


static func belt(b, t: Body.Torso, v0: float, v1: float, col: Color, buckle: Color, th := 0.0055) -> void:
	var keep := t.folds
	t.folds = 0.25
	b.mat(M.WEB, col, 0.85)
	b.lods([2, 1], [4, 1])
	t.grow += 0.004
	Head.ring(b, t, v0, v1, th, 28)
	b.mat(M.HARD, buckle, 0.4)
	b.metal = 0.5
	b.lods([2, 2], [])
	Body.lay(b, t, -0.026, 0.026, v0 - 0.002, v1 + 0.002, th + 0.006, 2, 2, 0.1)
	t.grow -= 0.004
	t.folds = keep


## A standing collar, open in front.
static func collar(b, col: Color, kind: int, h := 0.050, gap := 0.035) -> void:
	b.mat(kind, col, 0.9, 0.2)
	b.lods([2, 2], [])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.SPINE, R.NECK, smoothstep(1.49, 1.60, p.y) * 0.4)
	var rows := []
	for q: Array in [[1.488, 0.094, 0.0], [1.505, 0.088, 0.0], [1.505 + h * 0.6, 0.0815, 0.0], [1.505 + h, 0.0825, 0.0], [1.503 + h, 0.0785, 0.0], [1.505 + h * 0.4, 0.0740, 0.0]]:
		var r := PackedVector3Array()
		for j in 23:
			var u := lerpf(gap, 1.0 - gap, j / 22.0)
			var a := TAU * u
			var fr := smoothstep(0.2, 0.0, minf(u, 1.0 - u))
			r.append(Vector3(sin(a) * float(q[1]), float(q[0]) - 0.022 * fr * smoothstep(1.49, 1.54, float(q[0])), -cos(a) * float(q[1]) * 0.96 + 0.012))
		rows.append(r)
	b.grid(rows, false, Vector3.BACK)
	b.skin = Callable()


static func knees(b, leg: Body.Leg, col: Color, kind: int, sides := [1.0, -1.0]) -> void:
	for s: float in sides:
		var from: int = b.v.size()
		var ix0: Array = b.mark()
		leg.folds = 0.2
		b.mat(M.WEB, DARK, 0.9)
		b.lods([2, 1], [])
		for v: float in [0.452, 0.530]:
			leg.grow = 0.002
			Head.ring(b, leg, v, v + 0.024, 0.0028, 14)
		leg.grow = 0.0
		b.mat(kind, col, 0.7)
		b.lods([2, 2], [3, 3])
		Body.lay(b, leg, -0.165, 0.165, 0.425, 0.570, 0.015, 6, 6, 0.16, 0.55, 0.010)
		b.mat(kind, col.lightened(0.05), 0.6)
		b.lods([2, 2], [])
		Body.lay(b, leg, -0.105, 0.105, 0.450, 0.545, 0.0245, 4, 4, 0.20, 0.35, 0.006)
		leg.folds = 1.0
		if s < 0.0:
			flip(b, from, ix0)


## Turn what was added since `from` over to the other side of the body.
static func flip(b, from: int, ix0: Array) -> void:
	var sw := R.swaps()
	for i in range(from, b.v.size()):
		b.v[i] = (b.v[i] as Vector3) * Vector3(-1, 1, 1)
		b.n[i] = (b.n[i] as Vector3) * Vector3(-1, 1, 1)
		b.tg[i * 4] = -b.tg[i * 4]
		b.tg[i * 4 + 3] = -b.tg[i * 4 + 3]
	for i in range(from * 4, b.bn.size()):
		b.bn[i] = sw[b.bn[i]]
	for level in 3:
		var ix: PackedInt32Array = b.ix[level]
		for i in range(int(ix0[level]), ix.size(), 3):
			var q := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = q
		b.ix[level] = ix


## A white heart (the medic's sign), h high, on a frame.
static func heart(b, at: Transform3D, h: float) -> void:
	b.mat(M.CLOTH, WHITE, 0.85)
	b.lods([1, 1], [])
	var keep: Transform3D = b.xf
	b.xf = b.xf * at
	var rows := []
	for k: float in [1.0, 0.97, 0.5, 0.0]:
		var r := PackedVector3Array()
		for j in 20:
			var t := TAU * j / 20.0
			var s := sin(t)
			var p := Vector2(16.0 * s * s * s, 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 30.0 * h
			r.append(Vector3(p.x * k, p.y * k - 0.0 + 0.10 * h * (1.0 - k) * -0.4, 0.0 if k == 1.0 else 0.0014))
		rows.append(r)
	b.grid(rows, true, Vector3.BACK)
	b.xf = keep


## Plates in a cloth cover, front and back, straps and side panels.
static func carrier(b, t: Body.Torso, col: Color, thick := 0.027, wide := 0.135, low := 1.150) -> void:
	var keep := t.folds
	t.folds = 0.0
	b.mat(M.WEB, col, 0.93, 0.15)
	b.lods([2, 2], [4, 3])
	for s: float in [-1.0, 1.0]:
		Body.lay(b, t, s * 0.115, s * 0.385, low + 0.015, low + 0.130, 0.0115, 8, 3, 0.03, 0.0, 0.004)
	Body.lay(b, t, -wide, wide, low, 1.418, thick, 8, 6, 0.20, 0.12, 0.012)
	Body.lay(b, t, 0.5 - wide - 0.008, 0.5 + wide + 0.008, low - 0.004, 1.438, thick, 8, 6, 0.16, 0.10, 0.012)
	for s: float in [-1.0, 1.0]:
		b.mat(M.WEB, col.darkened(0.08), 0.93)
		b.lods([4, 2], [])
		over(b, t, s * 0.100, 1.375, 1.385, 0.052, 0.012, 0.0085)
	# rows of webbing to hang things on
	b.mat(M.WEB, col.darkened(0.14), 0.95)
	b.lods([], [])
	t.grow = thick * 1.04
	for v: float in [low + 0.045, low + 0.083, low + 0.121, low + 0.159, low + 0.197]:
		along(b, t, [[0.5 - wide * 0.8, v], [0.5 + wide * 0.8, v]], 0.024, 0.0018, 0.0014, 5)
	for v: float in [1.325, 1.362]:
		along(b, t, [[-wide * 0.72, v], [wide * 0.72, v]], 0.024, 0.0018, 0.0014, 5)
	t.grow = 0.0
	t.folds = keep


## A radio in a pouch with its aerial, and a cable to the ear.
static func radio(b, t: Body.Torso, u: float, v: float, col: Color, off: float) -> void:
	b.rigid(R.SPINE)
	var at := on(t, u, v, off)
	pouch(b, at, 0.058, 0.115, 0.034, col, 0.0, false)
	b.mat(M.HARD, DARK, 0.55)
	b.lods([4, [0, 3, 5]], [])
	b.pad(at * Transform3D(Basis.IDENTITY, Vector3(0, 0.068, 0.004)), 0.046, 0.045, 0.026, 0.006)
	b.lods([], [])
	b.turn(at * Transform3D(Basis.IDENTITY, Vector3(-0.012, 0.088, 0.016)), [Vector2(0.007, 0.0), Vector2(0.007, 0.012), Vector2(0.0, 0.013)], 8)
	b.lods([3, 2], [])
	var a := at * Vector3(0.013, 0.088, 0.016)
	b.cord(PackedVector3Array([a, a + Vector3(0, 0.03, 0.002), a + Vector3(-0.004, 0.14, 0.018), a + Vector3(-0.014, 0.27, 0.050)]), [0.0055, 0.0042, 0.0028, 0.0018], 6)


## A pack on the back: body, lid, side pockets, straps over the shoulders. Returns how far it sticks out.
static func pack(b, t: Body.Torso, col: Color, w: float, h: float, d: float, y: float, off: float) -> float:
	b.rigid(R.SPINE)
	var z := t.at(0.5, y).z + off
	var bs := Basis.IDENTITY
	b.mat(M.WEB, col, 0.93, 0.7)
	b.lods([2, [0, 1, 3, 5]], [2, [0, 3, 5]])
	b.pad(Transform3D(bs, Vector3(0, y, z)), w, h, d, 0.045, 0.14, 0.06, 4)
	b.mat(M.WEB, col.lightened(0.04), 0.93, 0.5)
	b.lods([2, [0, 1, 3, 5]], [])
	b.pad(Transform3D(bs * Basis(Vector3.RIGHT, -0.10), Vector3(0, y + h * 0.40, z - 0.004)), w * 1.03, h * 0.26, d * 1.10, 0.040, 0.22, 0.0, 4)
	b.pad(Transform3D(bs, Vector3(0, y - h * 0.17, z + d * 0.90)), w * 0.66, h * 0.42, 0.045, 0.024, 0.20)
	for s: float in [-1.0, 1.0]:
		b.pad(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * w * 0.485, y - h * 0.15, z + d * 0.45)), d * 0.75, h * 0.46, 0.036, 0.020, 0.20)
	b.mat(M.WEB, DARK, 0.9)
	b.lods([], [])
	for s: float in [-1.0, 1.0]:
		var x := s * w * 0.27
		b.strap(PackedVector3Array([Vector3(x, y + h * 0.30, z + d * 1.16), Vector3(x, y + h * 0.12, z + d * 1.15), Vector3(x, y + h * 0.05, z + d * 1.05)]), PackedVector3Array([Vector3.BACK]), 0.018, 0.0025)
		b.mat(M.HARD, DARK, 0.5)
		b.pad(Transform3D(bs, Vector3(x, y + h * 0.13, z + d * 1.15)), 0.026, 0.020, 0.006, 0.004)
		b.mat(M.WEB, DARK, 0.9)
	b.mat(M.WEB, col.darkened(0.12), 0.93)
	b.lods([4, 2], [])
	for s: float in [-1.0, 1.0]:
		over(b, t, s * 0.128, 1.20, 1.36, 0.046, off * 0.9 + 0.004, 0.0085)
	return off + d * 1.05 - 0.02


static func canteen(b, t: Body.Torso, u: float, col: Color) -> void:
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		t.bones(b, p, u, 0.90)
	pouch(b, on(t, u, 0.900, 0.004), 0.088, 0.115, 0.052, col, 0.30)
	b.mat(M.HARD, DARK, 0.6)
	b.lods([], [])
	b.turn(on(t, u, 0.958, 0.030), [Vector2(0.015, 0.0), Vector2(0.015, 0.016), Vector2(0.012, 0.019), Vector2(0.0, 0.019)], 10)
	b.skin = Callable()


static func on_belt(b, t: Body.Torso, u: float, w: float, h: float, d: float, col: Color, y := 0.915) -> void:
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		t.bones(b, p, u, maxf(p.y, 0.86))
	pouch(b, on(t, u, y, 0.004), w, h, d, col)
	b.skin = Callable()


## A pistol in a holster on the right thigh.
static func holster(b, leg: Body.Leg) -> void:
	leg.folds = 0.0
	var at := on(leg, 0.265, 0.745, 0.010)
	b.rigid(R.LEG_R)
	b.mat(M.HARD, DARK, 0.65)
	b.lods([4, [0, 3, 5]], [])
	b.pad(at, 0.075, 0.165, 0.032, 0.016, 0.12, 0.30)
	b.mat(M.HARD, Color(0.05, 0.05, 0.052), 0.6)
	b.pad(at * Transform3D(Basis(Vector3.BACK, 0.32), Vector3(0.026, 0.090, 0.004)), 0.036, 0.080, 0.026, 0.009)
	b.lods([], [])
	b.pad(at * Transform3D(Basis.IDENTITY, Vector3(-0.012, 0.082, 0.004)), 0.050, 0.030, 0.024, 0.005)
	b.mat(M.WEB, DARK, 0.9)
	b.lods([2, 1], [])
	leg.grow = 0.002
	b.skin = Callable()
	Head.ring(b, leg, 0.690, 0.718, 0.0030, 14)
	leg.grow = 0.0
	leg.folds = 1.0


# ================================================================= our side
static func dress(b, kit: String, bd: Dictionary, who: Dictionary) -> float:
	var k := {"cloth": M.CAMO}
	var leg := Body.trousers(b, bd, k)
	var heavy := kit == "heavy"
	var t := Body.jacket(b, bd, k)
	var medic := kit == "medic"
	Body.sleeves(b, bd, k, true, func(s: Body.Sleeve) -> void:
		# a pocket on the sleeve, elbow pads for the heavy ones
		if heavy:
			b.mat(M.WEB, COYOTE, 0.93, 0.15)
			b.lods([2, 2], [3, 3])
			Body.lay(b, s, 0.0, 0.54, -0.030, 0.092, 0.0150, 6, 4, 0.14, 0.25, 0.010)
		b.mat(M.HARD, Body.RUBBER.lightened(0.04), 0.75)
		b.lods([2, 2], [])
		if heavy or kit == "engineer":
			Body.lay(b, s, -0.16, 0.16, 0.245, 0.350, 0.0120, 4, 4, 0.18, 0.5, 0.008))
	Body.boots(b, Body.BOOT_TAN)
	Body.hands(b, k)
	collar(b, Color.WHITE, M.CAMO, 0.044 if not heavy else 0.03)
	belt(b, t, 0.952, 0.994, DARK, Color(0.16, 0.16, 0.155))
	var f := Head.head(b, who, true, kit != "assault")
	var out := 0.0
	match kit:
		"assault":
			carrier(b, t, COYOTE)
			b.rigid(R.SPINE)
			for i in 3:
				pouch(b, on(t, (i - 1) * 0.074, 1.228, 0.029), 0.077, 0.145, 0.034, EARTH if i == 1 else COYOTE.darkened(0.06), 0.42)
			pouch(b, on(t, 0.062, 1.366, 0.029), 0.070, 0.055, 0.020, COYOTE.darkened(0.10), 0.5, false)
			radio(b, t, -0.285, 1.265, EARTH, 0.014)
			out = pack(b, t, EARTH, 0.235, 0.300, 0.078, 1.275, 0.026)
			on_belt(b, t, 0.205, 0.072, 0.092, 0.040, COYOTE)
			on_belt(b, t, -0.200, 0.086, 0.104, 0.045, EARTH)
			canteen(b, t, 0.385, EARTH)
			on_belt(b, t, -0.385, 0.110, 0.110, 0.040, OLIVE)
			holster(b, leg)
			knees(b, leg, Color(0.17, 0.16, 0.14), M.HARD)
			var d := Head.helmet(b, k)
			Head.chin_strap(b, f, d)
			Head.headset(b, f)
			# the cable from the radio up to the ear
			b.mat(M.HARD, DARK, 0.6)
			b.lods([], [])
			b.skin = func(p: Vector3, _i: int, _j: int) -> void:
				b.two(R.SPINE, R.NECK, smoothstep(1.45, 1.60, p.y))
			b.cord(PackedVector3Array([Vector3(-0.170, 1.352, 0.030), Vector3(-0.150, 1.410, 0.080), Vector3(-0.115, 1.470, 0.095), Vector3(-0.098, 1.530, 0.070), Vector3(-0.099, 1.600, 0.030)]), 0.0026, 5)
			b.skin = Callable()
		"medic":
			carrier(b, t, COYOTE)
			b.rigid(R.SPINE)
			for s: float in [-1.0, 1.0]:
				pouch(b, on(t, s * 0.055, 1.225, 0.029), 0.100, 0.130, 0.040, OLIVE if s < 0.0 else COYOTE.darkened(0.06), 0.45)
			pouch(b, on(t, -0.055, 1.368, 0.029), 0.075, 0.052, 0.018, GREEN, 0.0, false)
			heart(b, on(t, -0.055, 1.368, 0.0505), 0.036)
			out = pack(b, t, OLIVE, 0.285, 0.390, 0.125, 1.270, 0.026)
			# the medic's sign: a green band with a white heart, on the pack, the right arm and the helmet
			var z := t.at(0.5, 1.27).z + 0.026
			b.mat(M.CLOTH, GREEN, 0.85, 0.1)
			b.lods([4, [0, 3, 5]], [])
			b.pad(Transform3D(Basis.IDENTITY, Vector3(0, 1.205, z + 0.158)), 0.180, 0.115, 0.0125, 0.012, 0.10)
			heart(b, Transform3D(Basis.IDENTITY, Vector3(0, 1.208, z + 0.1725)), 0.074)
			var s := Body.Sleeve.new(bd)
			s.folds = 0.2
			b.mat(M.CLOTH, GREEN, 0.85, 0.1)
			b.lods([2, 1], [6, [0, 2, 4]])
			Head.ring(b, s, 0.168, 0.226, 0.0055, 18)
			b.skin = func(p: Vector3, _i: int, _j: int) -> void:
				s.bones(b, p, 0.32, 0.197)
			var hn := s.normal(0.32, 0.197)
			var hy := -(s.line(0.197)[1] as Vector3)
			var hx := hy.cross(hn).normalized()
			heart(b, Transform3D(Basis(hx, hn.cross(hx), hn), s.at(0.32, 0.197) + hn * 0.0068), 0.040)
			b.skin = Callable()
			on_belt(b, t, 0.205, 0.092, 0.100, 0.046, OLIVE)
			on_belt(b, t, -0.200, 0.092, 0.100, 0.046, OLIVE)
			canteen(b, t, -0.390, EARTH)
			holster(b, leg)
			knees(b, leg, Color(0.17, 0.16, 0.14), M.HARD)
			var d := Head.helmet(b, k)
			Head.chin_strap(b, f, d)
			b.rigid(R.NECK)
			for side: float in [-1.0, 1.0]:
				b.mat(M.CLOTH, GREEN, 0.85)
				b.lods([2, 2], [])
				Body.lay(b, d, side * 0.215, side * 0.315, 0.225, 0.52, 0.0035, 3, 3, 0.2)
				heart(b, on(d, side * 0.265, 0.372, 0.0055), 0.036)
		"heavy":
			carrier(b, t, COYOTE, 0.040, 0.150, 1.120)
			b.rigid(R.SPINE)
			# a thick collar, a flap below the belt, plates at the sides
			var rows := []
			for q: Array in [[1.440, 0.150, 0.118], [1.475, 0.142, 0.120], [1.520, 0.128, 0.116], [1.548, 0.120, 0.112], [1.553, 0.110, 0.102], [1.530, 0.100, 0.092], [1.495, 0.100, 0.090]]:
				var r := PackedVector3Array()
				for j in 28:
					var a := TAU * j / 28.0
					var bk := 0.5 - 0.5 * cos(a)
					r.append(Vector3(sin(a) * float(q[1]), float(q[0]) + (bk - 0.6) * 0.040 * smoothstep(1.43, 1.53, float(q[0])), -cos(a) * float(q[2]) + 0.012))
				rows.append(r)
			b.mat(M.WEB, COYOTE.lightened(0.02), 0.93, 0.2)
			b.lods([2, 2], [4, 3])
			b.grid(rows, true)
			t.folds = 0.0
			b.mat(M.WEB, COYOTE, 0.93, 0.2)
			b.lods([2, 2], [])
			Body.lay(b, t, -0.085, 0.085, 0.795, 0.955, 0.016, 4, 4, 0.22, 0.2, 0.010)
			t.folds = 1.0
			b.rigid(R.SPINE)
			for s: float in [-1.0, 1.0]:
				pouch(b, on(t, s * 0.068, 1.212, 0.042), 0.120, 0.150, 0.056, OLIVE, 0.38)
				pouch(b, on(t, s * 0.235, 1.215, 0.014), 0.105, 0.130, 0.045, EARTH, 0.4)
			radio(b, t, -0.340, 1.340, EARTH, 0.030)
			out = 0.035
			on_belt(b, t, 0.215, 0.110, 0.120, 0.055, OLIVE)
			on_belt(b, t, -0.215, 0.110, 0.120, 0.055, OLIVE)
			canteen(b, t, 0.390, EARTH)
			knees(b, leg, COYOTE.darkened(0.15), M.HARD)
			# shin pads
			for s: float in [1.0, -1.0]:
				var from: int = b.v.size()
				var ix0: Array = b.mark()
				b.mat(M.WEB, COYOTE, 0.92, 0.15)
				b.lods([2, 2], [3, 3])
				leg.folds = 0.15
				Body.lay(b, leg, -0.18, 0.18, 0.255, 0.425, 0.014, 5, 4, 0.12, 0.35, 0.010)
				leg.folds = 1.0
				if s < 0.0:
					flip(b, from, ix0)
			var d := Head.helmet(b, k)
			Head.chin_strap(b, f, d)
			Head.goggles(b, d)
		"scout":
			# light: a chest rig, a satchel, a long scarf
			t.folds = 0.3
			b.mat(M.WEB, OLIVE, 0.93, 0.2)
			b.lods([2, 2], [4, 3])
			Body.lay(b, t, -0.165, 0.165, 1.145, 1.265, 0.011, 8, 3, 0.10, 0.0, 0.006)
			b.rigid(R.SPINE)
			for i in 4:
				pouch(b, on(t, (i - 1.5) * 0.074, 1.202, 0.012), 0.062, 0.112, 0.032, OLIVE.darkened(0.06) if i % 2 == 0 else EARTH, 0.45)
			b.mat(M.WEB, OLIVE.darkened(0.12), 0.93)
			b.lods([4, 2], [])
			for s: float in [-1.0, 1.0]:
				over(b, t, s * 0.112, 1.255, 1.230, 0.034, 0.003, 0.0045)
			along(b, t, [[0.165, 1.215], [0.335, 1.215], [0.5, 1.22], [0.665, 1.215], [0.835, 1.215]], 0.034, 0.003, 0.004, 4)
			t.folds = 1.0
			# a spyglass on the chest
			b.rigid(R.SPINE)
			b.mat(M.HARD, DARK, 0.5)
			b.lods([2, 2], [])
			var e := on(t, -0.075, 1.330, 0.020)
			b.turn(e * Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0, -0.055, 0.004)), [Vector2(0.0, 0.0), Vector2(0.019, 0.001), Vector2(0.019, 0.045), Vector2(0.024, 0.060), Vector2(0.024, 0.100), Vector2(0.021, 0.103), Vector2(0.0, 0.100)], 12)
			out = 0.012
			on_belt(b, t, 0.205, 0.075, 0.095, 0.040, OLIVE)
			on_belt(b, t, -0.205, 0.075, 0.095, 0.040, EARTH)
			canteen(b, t, 0.390, OLIVE)
			on_belt(b, t, -0.390, 0.130, 0.130, 0.055, EARTH, 0.905)
			Head.cap(b, k)
			Head.scarf(b, Color(0.60, 0.53, 0.40))
			# loose strips of cloth on the shoulders and the back, to blur his outline
			b.rigid(R.SPINE)
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			b.lods([4, 2], [])
			for i in 26:
				var u := 0.5 + rng.randf_range(-0.30, 0.30)
				var v := rng.randf_range(1.33, 1.44)
				var l := rng.randf_range(0.09, 0.20)
				b.mat(M.CLOTH, [Color(0.60, 0.52, 0.37), Color(0.48, 0.40, 0.27), Color(0.68, 0.61, 0.46), Color(0.40, 0.38, 0.24)][i % 4], 0.95, 0.5)
				var q := on(t, u, v, 0.004)
				var w := rng.randf_range(-0.02, 0.02)
				b.strap(PackedVector3Array([q.origin, q * Vector3(w * 0.5, -l * 0.35, 0.013), q * Vector3(w, -l * 0.7, 0.012), q * Vector3(w * 1.4, -l, 0.020)]), PackedVector3Array([q.basis.z]), rng.randf_range(0.022, 0.038), 0.002)
		"engineer":
			carrier(b, t, OLIVE)
			b.rigid(R.SPINE)
			pouch(b, on(t, -0.072, 1.225, 0.029), 0.090, 0.140, 0.038, EARTH, 0.42)
			pouch(b, on(t, 0.030, 1.225, 0.029), 0.080, 0.140, 0.034, OLIVE.darkened(0.1), 0.42)
			# shells in loops
			for i in 4:
				b.mat(M.HARD, Color(0.52, 0.07, 0.05), 0.5)
				b.lods([4, 2], [])
				b.turn(on(t, 0.092 + i * 0.021, 1.200, 0.036), [Vector2(0.0, 0.0), Vector2(0.0098, 0.001), Vector2(0.0098, 0.052), Vector2(0.0, 0.053)], 8)
				b.mat(M.METAL, Color(0.72, 0.55, 0.28), 0.35)
				b.turn(on(t, 0.092 + i * 0.021, 1.186, 0.036), [Vector2(0.0, 0.0), Vector2(0.0104, 0.001), Vector2(0.0104, 0.016), Vector2(0.0098, 0.017)], 8)
			radio(b, t, -0.290, 1.265, EARTH, 0.014)
			out = pack(b, t, EARTH, 0.300, 0.380, 0.130, 1.270, 0.026)
			var z := t.at(0.5, 1.27).z + 0.026
			# a coil of cable under the lid, a spade at the side, a roll on top
			b.mat(M.HARD, Color(0.08, 0.08, 0.08), 0.7)
			b.lods([4, 3], [])
			var ring := PackedVector3Array()
			for i in 37:
				var a := TAU * i / 12.0
				ring.append(Vector3(cos(a) * 0.066, 1.205 + sin(a) * 0.066, z + 0.178 + i * 0.0007 + 0.004 * (i % 2)))
			b.cord(ring, 0.0066, 5)
			b.mat(M.CLOTH, OLIVE.lightened(0.05), 0.95, 0.6)
			b.lods([2, 2], [4, 3])
			b.cord(PackedVector3Array([Vector3(-0.170, 1.495, z + 0.060), Vector3(-0.165, 1.495, z + 0.060), Vector3(0.0, 1.497, z + 0.062), Vector3(0.165, 1.495, z + 0.060), Vector3(0.170, 1.495, z + 0.060)]), [0.040, 0.048, 0.050, 0.048, 0.040], 12)
			b.mat(M.WEB, DARK, 0.9)
			b.lods([2, 1], [])
			for x: float in [-0.09, 0.09]:
				b.turn(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.012, 1.496, z + 0.061)), [Vector2(0.049, 0.0), Vector2(0.052, 0.001), Vector2(0.052, 0.023), Vector2(0.049, 0.024)], 12)
			b.mat(M.CLOTH, Color(0.42, 0.28, 0.15), 0.7)
			b.lods([3, 2], [])
			b.cord(PackedVector3Array([Vector3(0.192, 1.10, z + 0.075), Vector3(0.196, 1.30, z + 0.075), Vector3(0.200, 1.50, z + 0.075)]), 0.0125, 8)
			b.mat(M.METAL, Color(0.20, 0.21, 0.20), 0.55)
			b.lods([2, 2], [])
			b.pad(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.186, 1.045, z + 0.075)), 0.120, 0.170, 0.012, 0.045, 0.4)
			on_belt(b, t, 0.205, 0.095, 0.120, 0.050, EARTH)
			on_belt(b, t, -0.205, 0.085, 0.110, 0.045, OLIVE)
			on_belt(b, t, -0.390, 0.130, 0.120, 0.055, EARTH)
			on_belt(b, t, 0.385, 0.100, 0.110, 0.045, OLIVE)
			# pliers and a screwdriver in the tool pouch
			b.skin = func(p: Vector3, _i: int, _j: int) -> void:
				t.bones(b, p, 0.205, 0.90)
			var tl := on(t, 0.205, 0.968, 0.026)
			b.mat(M.HARD, Color(0.60, 0.12, 0.08), 0.5)
			b.lods([], [])
			for x: float in [-0.022, -0.006]:
				b.cord(PackedVector3Array([tl * Vector3(x, -0.02, 0), tl * Vector3(x * 1.35, 0.018, 0), tl * Vector3(x * 1.6, 0.050, 0)]), 0.0055, 6)
			b.mat(M.HARD, Color(0.75, 0.55, 0.10), 0.5)
			b.cord(PackedVector3Array([tl * Vector3(0.022, -0.02, 0), tl * Vector3(0.022, 0.045, 0)]), 0.0090, 8)
			b.skin = Callable()
			holster(b, leg)
			knees(b, leg, Color(0.20, 0.19, 0.15), M.HARD)
			var d := Head.helmet(b, k)
			Head.chin_strap(b, f, d)
			Head.goggles(b, d)
	return out


# ================================================================= Scorn's army
## The one big plate, on the left shoulder, with the sign: a circle and a line through it.
static func shoulder_plate(b, k: float) -> void:
	b.skin = func(_p: Vector3, _i: int, _j: int) -> void:
		b.two(R.SPINE, R.CAP_L, 0.25)
	var c := Vector3(-0.176, 1.422, 0.006)
	var rad := Vector3.ONE * 0.100 * k
	# the plate is part of a ball, seen from the point it faces: outwards, a little up and to the front
	var z := Vector3(-0.66, 0.22, -0.72).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var bs := Basis(x, z.cross(x), z)
	var pt := func(px: float, py: float, o: float) -> Vector3:          # metres across the plate
		var l := Vector2(px, py).length()
		var a := l / (0.122 * k)
		var dir := Vector3(0, 0, 1) if l < 1e-6 else Vector3(px / l * sin(a), py / l * sin(a), cos(a))
		return c + (bs * dir) * (rad + Vector3.ONE * o)
	b.mat(M.HARD, Head.S_ARMOUR, 0.46)
	var rows := []
	# a shield: straight top, long rounded bottom
	var shape := func(a: float) -> float:
		var s := sin(a)
		var q := pow(absf(cos(a)), 3.2) + pow(absf(s) / (1.02 if s > 0.0 else 1.18), 3.2)
		return 0.118 * k / pow(q, 1.0 / 3.2)
	for q: Array in [[0.0, -0.004], [0.5, -0.004], [0.93, -0.004], [1.0, -0.002], [1.0, 0.004], [0.965, 0.0125], [0.90, 0.0135], [0.62, 0.0140], [0.30, 0.0145], [0.0, 0.0145]]:
		var r := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28.0
			var l: float = shape.call(a) * float(q[0])
			r.append(pt.call(cos(a) * l, sin(a) * l, q[1]))
		rows.append(r)
	b.lods([2, [0, 3, 5, 7, 9]], [4, [0, 3, 9]])
	b.grid(rows, true)
	# a rolled rim
	b.mat(M.HARD, Head.S_BLACK, 0.5)
	b.lods([2, 1], [])
	rows = []
	for q: Array in [[1.005, 0.002], [1.03, 0.010], [1.0, 0.0175], [0.955, 0.0150]]:
		var r := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28.0
			var l: float = shape.call(a) * float(q[0])
			r.append(pt.call(cos(a) * l, sin(a) * l, q[1]))
		rows.append(r)
	b.grid(rows, true, z)
	# the sign, in pale paint
	b.mat(M.HARD, Head.S_PALE, 0.65)
	b.lods([2, 1], [4, 1])
	rows = []
	for q: float in [0.050, 0.054, 0.072, 0.076]:
		var r := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28.0
			r.append(pt.call(cos(a) * q * k, sin(a) * q * k, 0.0142 if q == 0.050 or q == 0.076 else 0.0160))
		rows.append(r)
	b.grid(rows, true, z)
	rows = []
	for q: float in [-0.0125, -0.0095, 0.0095, 0.0125]:
		var r := PackedVector3Array()
		for i in 9:
			r.append(pt.call(q * k, lerpf(-0.108, 0.100, i / 8.0) * k, 0.0142 if absf(q) > 0.012 else 0.0164))
		rows.append(r)
	b.lods([1, 2], [1, 8])
	b.grid(rows, false, z)
	b.skin = Callable()


const STEEL := Color(0.40, 0.41, 0.43)


## Bent steel plates, laid on the clothes: chest, belly in three bands, back, shoulders, thighs and shins, with rivets.
static func armour(b, t: Body.Torso, leg: Body.Leg, bd: Dictionary) -> void:
	var rivet := func(s: Body.Surf, u: float, v: float, off: float, bone: int) -> void:
		b.rigid(bone)
		b.lods([], [])
		b.ball(s.at(u, v) + s.normal(u, v) * off, Vector3.ONE * 0.0055, 6, 4)
	t.folds = 0.0
	b.mat(M.METAL, STEEL, 0.42)
	b.lods([2, 2], [3, 3])
	Body.lay(b, t, -0.215, 0.215, 1.195, 1.425, 0.052, 10, 6, 0.16, 0.22, 0.012)
	for i in 3:
		Body.lay(b, t, -0.205 + i * 0.012, 0.205 - i * 0.012, 1.140 - i * 0.052, 1.200 - i * 0.052, 0.046 - i * 0.006, 9, 2, 0.10, 0.10, 0.008)
	Body.lay(b, t, 0.285, 0.715, 1.080, 1.435, 0.050, 10, 7, 0.14, 0.12, 0.012)
	b.mat(M.METAL, STEEL.darkened(0.25), 0.45)
	for s: float in [-1.0, 1.0]:
		for q: Vector2 in [Vector2(0.185, 1.235), Vector2(0.185, 1.385)]:
			rivet.call(t, s * q.x, q.y, 0.054, R.SPINE)
			rivet.call(t, 0.5 + s * q.x, q.y, 0.052, R.SPINE)
	t.folds = 1.0
	leg.folds = 0.1
	for sd: float in [1.0, -1.0]:
		var from: int = b.v.size()
		var ix0: Array = b.mark()
		b.mat(M.METAL, STEEL, 0.42)
		b.lods([2, 2], [3, 3])
		Body.lay(b, leg, -0.17, 0.27, 0.590, 0.800, 0.020, 7, 5, 0.12, 0.30, 0.010)
		Body.lay(b, leg, -0.19, 0.19, 0.235, 0.425, 0.018, 6, 5, 0.12, 0.40, 0.010)
		var s := Body.Sleeve.new(bd)
		s.folds = 0.0
		Body.lay(b, s, 0.02, 0.50, -0.036, 0.075, 0.024, 7, 4, 0.12, 0.30, 0.012)
		Body.lay(b, s, 0.04, 0.48, 0.066, 0.155, 0.018, 7, 3, 0.12, 0.20, 0.010)
		b.mat(M.METAL, STEEL.darkened(0.25), 0.45)
		rivet.call(leg, -0.12, 0.775, 0.021, R.LEG_R)
		rivet.call(leg, 0.22, 0.775, 0.021, R.LEG_R)
		if sd < 0.0:
			flip(b, from, ix0)
	leg.folds = 1.0


## who: a face of soldier_head.gd PEOPLE for one who has taken his mask and helmet off.
## steel: plates over everything but his head (the armoured soldier).
static func dress_scorn(b, cls: String, bd: Dictionary, who := {}, steel := false) -> float:
	var k := {"cloth": M.CAMO, "glove": Color(0.085, 0.085, 0.09), "palm": Color(0.06, 0.06, 0.062), "guard": Color(0.13, 0.135, 0.14), "trousers": Color(0.80, 0.80, 0.80)}
	var heavy := cls == "heavy"
	if heavy:
		bd["w"] = float(bd["w"]) * 1.06
		bd["sh"] = float(bd["sh"]) * 1.03
		bd["limb"] = float(bd["limb"]) * 1.06
	var leg := Body.trousers(b, bd, k)
	var t := Body.jacket(b, bd, k, 0.815)
	Body.sleeves(b, bd, k, false)
	# armour on the left forearm only
	var from: int = b.v.size()
	var ix0: Array = b.mark()
	var s := Body.Sleeve.new(bd)
	s.folds = 0.1
	b.mat(M.HARD, Head.S_ARMOUR, 0.48)
	b.lods([2, 2], [3, 4])
	Body.lay(b, s, -0.12, 0.48, 0.365, 0.505, 0.0095, 7, 4, 0.12, 0.10, 0.006)
	flip(b, from, ix0)
	Body.boots(b, Body.BOOT_DARK)
	Body.hands(b, k)
	# the jacket closes on a slant, from the left shoulder to the right hip, with three clasps
	t.folds = 0.5
	b.mat(M.CAMO, Color(0.70, 0.70, 0.71), 0.88, 0.1)
	b.lods([2, 2], [])
	along(b, t, [[-0.115, 1.425], [-0.070, 1.34], [-0.020, 1.20], [0.030, 1.06], [0.070, 0.93], [0.095, 0.825]], 0.052, 0.002, 0.0035, 3)
	b.mat(M.HARD, Head.S_ARMOUR.lightened(0.18), 0.4)
	b.metal = 0.6
	b.lods([4, [0, 3, 5]], [])
	b.rigid(R.SPINE)
	for q: Array in [[-0.056, 1.305], [-0.030, 1.228], [-0.004, 1.150]]:
		b.pad(on(t, q[0], q[1], 0.006, 0.35), 0.034, 0.017, 0.0045, 0.006)
	t.folds = 1.0
	belt(b, t, 0.945, 0.998, Head.S_BLACK, Head.S_ARMOUR.lightened(0.10), 0.0060)
	b.rigid(R.SPINE)
	if cls != "scout":
		if not heavy:
			collar(b, Color(0.74, 0.74, 0.75), M.CAMO, 0.062, 0.030)
		shoulder_plate(b, 1.24 if heavy else 1.16)
	# pouches on the right side only
	on_belt(b, t, 0.115, 0.080, 0.108, 0.046, Head.S_BLACK)
	on_belt(b, t, 0.215, 0.090, 0.112, 0.050, Head.S_BLACK)
	on_belt(b, t, 0.420, 0.120, 0.096, 0.050, Head.S_BLACK)
	# one knee guard, on the left
	knees(b, leg, Head.S_ARMOUR if not steel else STEEL, M.HARD if not steel else M.METAL, [-1.0] if not steel else [1.0, -1.0])
	var out := 0.0
	b.rigid(R.SPINE)
	match cls:
		"heavy":
			# a breastplate in two pieces
			t.folds = 0.0
			b.mat(M.HARD, Head.S_ARMOUR, 0.46)
			b.lods([2, 2], [4, 3])
			Body.lay(b, t, -0.165, 0.165, 1.205, 1.420, 0.030, 8, 6, 0.20, 0.45, 0.014)
			Body.lay(b, t, -0.140, 0.140, 1.060, 1.198, 0.022, 7, 4, 0.14, 0.35, 0.010)
			Body.lay(b, t, 0.345, 0.655, 1.120, 1.430, 0.028, 8, 6, 0.16, 0.20, 0.014)
			t.folds = 1.0
			b.rigid(R.SPINE)
			for sd: float in [-1.0, 1.0]:
				b.mat(M.WEB, Head.S_BLACK, 0.9)
				b.lods([4, 2], [])
				over(b, t, sd * 0.118, 1.37, 1.38, 0.040, 0.012, 0.007)
			out = 0.032
		"engineer":
			b.mat(M.WEB, Head.S_BLACK, 0.9)
			b.lods([4, 2], [])
			over(b, t, 0.118, 1.395, 1.36, 0.040, 0.004, 0.004)
			b.lods([4, 2], [])
			along(b, t, [[0.0935, 1.415], [0.055, 1.31], [-0.010, 1.18], [-0.09, 1.06], [-0.17, 0.965]], 0.040, 0.005, 0.004, 3)
			on_belt(b, t, -0.215, 0.140, 0.135, 0.065, Head.S_BLACK.lightened(0.05), 0.900)
			b.rigid(R.SPINE)
			b.mat(M.WEB, Head.S_BLACK.lightened(0.04), 0.92, 0.5)
			b.lods([2, [0, 1, 3, 5]], [2, [0, 3, 5]])
			b.pad(Transform3D(Basis.IDENTITY, Vector3(0.025, 1.275, t.at(0.5, 1.275).z - 0.004)), 0.250, 0.330, 0.105, 0.035, 0.12, 0.04, 4)
			b.mat(M.HARD, Head.S_ARMOUR, 0.5)
			b.lods([2, 2], [])
			for x: float in [-0.040, 0.085]:
				b.cord(PackedVector3Array([Vector3(x, 1.15, t.at(0.5, 1.275).z + 0.118), Vector3(x, 1.40, t.at(0.5, 1.275).z + 0.118)]), 0.030, 12)
			out = 0.13
		"scout":
			# the short cape over the shoulders, longer on the left
			b.mat(M.CAMO, Color(0.72, 0.72, 0.72), 0.95, 0.55)
			b.lods([2, 2], [4, 3])
			var rows := []
			for q: Array in [[1.505, 0.092, 0.088], [1.480, 0.140, 0.112], [1.445, 0.212, 0.138], [1.395, 0.262, 0.160], [1.330, 0.290, 0.182], [1.255, 0.302, 0.196], [1.190, 0.306, 0.205], [1.186, 0.298, 0.197], [1.255, 0.292, 0.186]]:
				var r := PackedVector3Array()
				var low := smoothstep(1.44, 1.19, float(q[0]))
				for j in 32:
					var a := TAU * (j / 32.0 + 0.5)
					var fold := 1.0 + low * (0.050 * sin(a * 7.0 + 0.4) + 0.028 * sin(a * 11.0 + 1.3))
					r.append(Vector3(sin(a) * float(q[1]) * fold, float(q[0]) - low * (0.055 * maxf(-sin(a), 0.0) - 0.050 * maxf(cos(a), 0.0)), -cos(a) * float(q[2]) * fold + 0.010))
				rows.append(r)
			b.skin = func(p: Vector3, _i: int, _j: int) -> void:
				var w := smoothstep(0.13, 0.27, absf(p.x)) * 0.62
				b.two(R.SPINE, R.CAP_L if p.x < 0.0 else R.CAP_R, w)
			b.grid(rows, true)
			b.skin = Callable()
			b.rigid(R.SPINE)
			out = 0.05
		_:
			# a flat pack, set off to the right
			var z := t.at(0.5, 1.28).z - 0.004
			b.mat(M.WEB, Head.S_BLACK.lightened(0.03), 0.92, 0.4)
			b.lods([2, [0, 1, 3, 5]], [2, [0, 3, 5]])
			b.pad(Transform3D(Basis.IDENTITY, Vector3(0.030, 1.275, z)), 0.225, 0.290, 0.070, 0.030, 0.12, 0.05, 4)
			b.mat(M.HARD, Head.S_ARMOUR, 0.5)
			b.lods([2, [0, 1, 3, 5]], [])
			b.pad(Transform3D(Basis.IDENTITY, Vector3(0.030, 1.280, z + 0.074)), 0.150, 0.205, 0.012, 0.020, 0.15)
			b.mat(M.WEB, Head.S_BLACK, 0.9)
			b.lods([4, 2], [])
			over(b, t, 0.118, 1.395, 1.36, 0.036, 0.004, 0.004)
			b.lods([4, 2], [])
			along(b, t, [[0.0935, 1.415], [0.105, 1.33], [0.165, 1.22], [0.30, 1.14], [0.42, 1.14]], 0.036, 0.004, 0.004, 3)
			out = 0.07
	if steel:
		armour(b, t, leg, bd)
	if who.is_empty():
		Head.scorn(b, cls)
	else:
		Head.head(b, who, false, true)
	return out


# ================================================================= the villains with faces
## The Marshal: a red beret, dark glasses, a big moustache, and more pockets and ribbons than he has earned.
static func dress_marshal(b, bd: Dictionary) -> void:
	bd["belly"] = 0.022
	var tan_ := Color(0.58, 0.46, 0.30)
	var red := Color(0.50, 0.055, 0.050)
	var k := {"cloth": M.CLOTH, "jacket": tan_, "trousers": tan_.darkened(0.12), "glove": Color(0.62, 0.42, 0.30), "palm": Color(0.68, 0.48, 0.36), "guard": Color(0.62, 0.42, 0.30), "bare": true}
	var leg := Body.trousers(b, bd, k)
	var t := Body.jacket(b, bd, k, 0.800)
	Body.sleeves(b, bd, k, false)
	Body.boots(b, Color(0.10, 0.055, 0.035))
	Body.hands(b, k)
	collar(b, tan_.darkened(0.08), M.CLOTH, 0.030, 0.045)
	# a red stripe down the trousers
	for s: float in [1.0, -1.0]:
		var from: int = b.v.size()
		var ix0: Array = b.mark()
		b.mat(M.CLOTH, red, 0.85)
		b.lods([4, 2], [])
		along(b, leg, [[0.25, 0.92], [0.25, 0.60], [0.25, 0.27]], 0.026, 0.001, 0.0016, 6)
		if s < 0.0:
			flip(b, from, ix0)
	# the front, four pockets, gold buttons, a leather belt with a strap over the shoulder
	b.mat(M.CLOTH, tan_.darkened(0.10), 0.88, 0.1)
	b.lods([2, 2], [])
	along(b, t, [[0.0, 1.455], [0.0, 1.20], [0.0, 1.0], [0.0, 0.81]], 0.050, 0.001, 0.003, 4)
	t.folds = 0.4
	for s: float in [-1.0, 1.0]:
		for q: Array in [[0.088, 1.235, 1.345], [0.095, 0.835, 0.935]]:
			b.mat(M.CLOTH, tan_, 0.9, 0.2)
			Body.lay(b, t, s * (float(q[0]) - 0.050), s * (float(q[0]) + 0.050), q[1], q[2], 0.008, 4, 3, 0.10, 0.4, 0.006)
			b.mat(M.CLOTH, tan_.darkened(0.06), 0.9, 0.1)
			Body.lay(b, t, s * (float(q[0]) - 0.053), s * (float(q[0]) + 0.053), float(q[2]) - 0.028, float(q[2]) + 0.008, 0.012, 4, 1, 0.14, 0.1, 0.004)
			b.mat(M.METAL, Color(0.80, 0.62, 0.22), 0.3)
			b.rigid(R.SPINE if float(q[1]) > 1.0 else R.HIPS)
			b.ball(t.at(s * float(q[0]), float(q[2]) - 0.018) + t.normal(s * float(q[0]), float(q[2]) - 0.018) * 0.013, Vector3.ONE * 0.0055, 8, 5)
	b.mat(M.METAL, Color(0.80, 0.62, 0.22), 0.3)
	for v: float in [1.40, 1.30, 1.20, 1.10, 0.91]:
		b.rigid(R.SPINE if v > 1.05 else R.HIPS)
		b.ball(t.at(0.0, v) + Vector3(0, 0, -0.0045), Vector3(0.008, 0.008, 0.005), 10, 5)
	# ribbons, two rows and a half
	b.rigid(R.SPINE)
	var cols := [Color(0.55, 0.06, 0.05), Color(0.10, 0.25, 0.50), Color(0.80, 0.62, 0.18), Color(0.12, 0.38, 0.18), Color(0.82, 0.80, 0.74), Color(0.40, 0.12, 0.42), Color(0.75, 0.35, 0.08), Color(0.10, 0.10, 0.11)]
	b.lods([4, [0, 3, 5]], [])
	for i in 8:
		b.mat(M.CLOTH, cols[i], 0.7)
		b.pad(on(t, -0.118 + (i % 3) * 0.0285, 1.372 + (i / 3) * 0.0125, 0.002), 0.027, 0.0115, 0.004, 0.002, 0.05)
	t.folds = 1.0
	belt(b, t, 0.960, 1.006, Color(0.17, 0.085, 0.045), Color(0.80, 0.62, 0.22), 0.006)
	b.mat(M.LEATHER, Color(0.17, 0.085, 0.045), 0.6)
	b.lods([4, 2], [])
	over(b, t, 0.118, 1.395, 1.36, 0.030, 0.003, 0.004)
	b.lods([4, 2], [])
	along(b, t, [[0.0935, 1.415], [0.050, 1.31], [-0.030, 1.18], [-0.12, 1.06], [-0.19, 0.985]], 0.030, 0.003, 0.004, 3)
	# shoulder boards
	for s: float in [-1.0, 1.0]:
		b.mat(M.CLOTH, red, 0.8)
		b.lods([4, [0, 3, 5]], [])
		b.rigid(R.SPINE)
		b.pad(Transform3D(Basis(Vector3(0, 0, 1), Vector3(s, 0, 0), Vector3(0, s, 0)) if s > 0.0 else Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(s * 0.155, 1.470, 0.010)), 0.050, 0.105, 0.007, 0.012, 0.1)
		b.mat(M.METAL, Color(0.80, 0.62, 0.22), 0.3)
		for q in 2:
			b.ball(Vector3(s * (0.140 + q * 0.030), 1.478, 0.010), Vector3(0.008, 0.004, 0.008), 8, 4)
	var f := Head.head(b, Head.MARSHAL, true, true)
	Head.shades(b, f)
	Head.beret(b, red)


## The Falconer: a leather jacket with a woolly collar, a flying helmet, a white silk scarf.
static func dress_falconer(b, bd: Dictionary) -> void:
	var hide := Color(0.20, 0.115, 0.062)
	var k := {"cloth": M.LEATHER, "jacket": hide, "glove": Color(0.12, 0.075, 0.045), "palm": Color(0.10, 0.06, 0.04), "guard": hide, "bare": true}
	Body.trousers(b, bd, {"cloth": M.CLOTH, "trousers": Color(0.33, 0.30, 0.24)})
	var t := Body.jacket(b, bd, k, 0.905)
	Body.sleeves(b, bd, k, false)
	Body.boots(b, Color(0.07, 0.045, 0.03))
	Body.hands(b, k)
	Head.scarf(b, Color(0.80, 0.78, 0.72))
	# the woolly collar, a zip, a leather belt, two slanted pockets
	b.mat(M.CLOTH, Color(0.62, 0.53, 0.40), 1.0, 0.9)
	b.lods([2, 2], [4, 3])
	b.rigid(R.SPINE)
	var rows := []
	for i in 9:
		var a := lerpf(-1.1, PI + 0.6, i / 8.0)
		var r := PackedVector3Array()
		for j in 30:
			var u := lerpf(0.075, 0.925, j / 29.0)
			var tt := TAU * u
			var th := 0.030 * (1.0 + 0.10 * sin(tt * 9.0 + a * 4.0) + 0.06 * sin(tt * 17.0 - a * 3.0)) * smoothstep(0.075, 0.12, minf(u, 1.0 - u) + 0.012)
			var rr := 0.122 + cos(a) * th
			r.append(Vector3(sin(tt) * rr, 1.478 + sin(a) * th - 0.035 * maxf(cos(tt), 0.0), -cos(tt) * rr * 0.92 + 0.012))
		rows.append(r)
	b.grid(rows, false, Vector3.UP)
	t.folds = 0.4
	b.mat(M.METAL, Color(0.55, 0.52, 0.45), 0.4)
	b.lods([2, 2], [])
	along(b, t, [[0.0, 1.40], [0.0, 1.20], [0.0, 1.02], [0.0, 0.915]], 0.012, 0.001, 0.003, 4)
	t.folds = 1.0
	belt(b, t, 0.935, 0.975, Color(0.10, 0.06, 0.035), Color(0.60, 0.50, 0.28), 0.005)
	var f := Head.head(b, Head.FALCONER, true, false)
	Head.flying_helmet(b, f)


## The Colonel: an old linen shirt, a straw hat, a grey beard, a cartridge belt he never uses.
static func dress_colonel(b, bd: Dictionary) -> void:
	bd["belly"] = 0.030
	var shirt := Color(0.50, 0.50, 0.38)
	var k := {"cloth": M.CLOTH, "jacket": shirt, "trousers": Color(0.30, 0.31, 0.22), "glove": Color(0.60, 0.42, 0.30), "palm": Color(0.66, 0.47, 0.35), "guard": shirt, "bare": true}
	Body.trousers(b, bd, k)
	var t := Body.jacket(b, bd, k, 0.835)
	Body.sleeves(b, bd, k, false)
	Body.boots(b, Color(0.17, 0.10, 0.055))
	Body.hands(b, k)
	collar(b, shirt.lightened(0.04), M.CLOTH, 0.020, 0.075)
	b.mat(M.CLOTH, shirt.darkened(0.12), 0.9, 0.1)
	b.lods([2, 2], [])
	along(b, t, [[0.0, 1.44], [0.0, 1.20], [0.0, 1.0], [0.0, 0.845]], 0.040, 0.001, 0.0025, 4)
	t.folds = 0.4
	for s: float in [-1.0, 1.0]:
		b.mat(M.CLOTH, shirt, 0.9, 0.2)
		Body.lay(b, t, s * 0.045, s * 0.140, 1.225, 1.345, 0.006, 4, 3, 0.08, 0.4, 0.005)
		b.mat(M.CLOTH, shirt.darkened(0.07), 0.9, 0.1)
		Body.lay(b, t, s * 0.042, s * 0.143, 1.318, 1.352, 0.010, 4, 1, 0.14, 0.1, 0.004)
	t.folds = 1.0
	belt(b, t, 0.950, 1.000, Color(0.20, 0.115, 0.06), Color(0.62, 0.52, 0.30), 0.006)
	t.folds = 0.2
	for i in 16:
		var u := 0.5 + (i - 7.5) * 0.034
		b.rigid(R.HIPS)
		b.mat(M.METAL, Color(0.70, 0.53, 0.26), 0.35)
		b.lods([3, 2], [])
		b.turn(on(t, u, 0.958, 0.0105), [Vector2(0.0, 0.0), Vector2(0.0058, 0.001), Vector2(0.0058, 0.034), Vector2(0.0, 0.040)], 6)
	t.folds = 1.0
	Head.head(b, Head.COLONEL, true, true)
	Head.straw_hat(b)


## The Admiral: a dark blue coat with two rows of gold buttons, gold on his shoulders and sleeves, a white cap and a white moustache.
static func dress_admiral(b, bd: Dictionary) -> void:
	bd["belly"] = 0.018
	var navy := Color(0.045, 0.062, 0.115)
	var gold := Color(0.82, 0.64, 0.23)
	var skin := Color(0.66, 0.48, 0.38)
	var k := {"cloth": M.CLOTH, "jacket": navy, "trousers": navy.lightened(0.02), "glove": skin, "palm": skin.lightened(0.05), "guard": skin, "bare": true}
	Body.trousers(b, bd, k)
	var t := Body.jacket(b, bd, k, 0.790)
	Body.sleeves(b, bd, k, false)
	Body.boots(b, Color(0.025, 0.025, 0.028))
	Body.hands(b, k)
	collar(b, Color(0.86, 0.86, 0.83), M.CLOTH, 0.030, 0.050)
	# it closes to one side, with two rows of buttons
	t.folds = 0.4
	b.mat(M.CLOTH, navy.lightened(0.018), 0.88, 0.1)
	b.lods([2, 2], [])
	along(b, t, [[0.050, 1.430], [0.054, 1.22], [0.056, 1.0], [0.056, 0.80]], 0.022, 0.001, 0.003, 4)
	b.mat(M.METAL, gold, 0.3)
	for v: float in [1.350, 1.245, 1.140, 1.035, 0.930]:
		for s: float in [-1.0, 1.0]:
			b.rigid(R.SPINE if v > 1.05 else R.HIPS)
			b.ball(t.at(s * 0.056, v) + t.normal(s * 0.056, v) * 0.004, Vector3(0.0088, 0.0088, 0.0052), 10, 5)
	# ribbons: one row, and one big star he gave himself
	b.rigid(R.SPINE)
	b.lods([4, [0, 3, 5]], [])
	var cols := [Color(0.10, 0.25, 0.50), Color(0.82, 0.80, 0.74), Color(0.55, 0.06, 0.05), Color(0.80, 0.62, 0.18)]
	for i in 4:
		b.mat(M.CLOTH, cols[i], 0.7)
		b.pad(on(t, -0.128 + i * 0.0230, 1.375, 0.002), 0.0215, 0.0115, 0.004, 0.002, 0.05)
	t.folds = 1.0
	# shoulder boards, all gold
	for s: float in [-1.0, 1.0]:
		b.mat(M.METAL, gold.darkened(0.12), 0.5)
		b.lods([4, [0, 3, 5]], [])
		b.rigid(R.SPINE)
		b.pad(Transform3D(Basis(Vector3(0, 0, 1), Vector3(s, 0, 0), Vector3(0, s, 0)) if s > 0.0 else Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(s * 0.157, 1.470, 0.010)), 0.056, 0.110, 0.008, 0.014, 0.1)
		b.mat(M.CLOTH, navy, 0.8)
		for q in 3:
			b.ball(Vector3(s * (0.130 + q * 0.026), 1.4795, 0.010), Vector3(0.007, 0.004, 0.007), 8, 4)
	Head.head(b, Head.ADMIRAL, true, true)
	Head.officer_cap(b, Color(0.88, 0.88, 0.86), navy.darkened(0.2))


## Scorn himself: a plain black coat to the hip, a black collar up to his chin, no hair, one white eyebrow.
static func dress_boss(b, bd: Dictionary) -> void:
	bd["w"] = 0.97
	var black := Color(0.050, 0.051, 0.055)
	var k := {"cloth": M.CLOTH, "jacket": black, "trousers": Color(0.075, 0.076, 0.082), "glove": Color(0.035, 0.035, 0.038), "palm": Color(0.03, 0.03, 0.032), "guard": Color(0.035, 0.035, 0.038), "bare": true}
	Body.trousers(b, bd, k)
	var t := Body.jacket(b, bd, k, 0.780)
	Body.sleeves(b, bd, k, false)
	Body.boots(b, Color(0.028, 0.028, 0.03))
	Body.hands(b, k)
	Head.high_collar(b, black.lightened(0.01))
	# it closes to one side; the sign as a small pin
	b.mat(M.CLOTH, black.lightened(0.025), 0.85, 0.05)
	b.lods([2, 2], [])
	t.folds = 0.4
	along(b, t, [[-0.045, 1.450], [-0.050, 1.25], [-0.055, 1.0], [-0.055, 0.79]], 0.036, 0.0015, 0.003, 4)
	t.folds = 1.0
	b.rigid(R.SPINE)
	var at := on(t, 0.085, 1.345, 0.003)
	b.mat(M.HARD, Head.S_PALE, 0.4)
	b.lods([2, 1], [])
	b.turn(at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), [Vector2(0.0095, 0.0), Vector2(0.0100, 0.0025), Vector2(0.0135, 0.0025), Vector2(0.0140, 0.0)], 16)
	b.pad(at, 0.0035, 0.036, 0.0032, 0.001, 0.0, 0.0, 2)
	var f := Head.head(b, Head.BOSS, false, true)
	b.rigid(R.NECK)
	f.d = Head.BOSS
