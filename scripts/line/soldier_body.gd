extends RefCounted
## The clothed body of a soldier: trousers, jacket, sleeves, boots and gloves (soldier_model.gd puts it together).
## Every piece of clothing is a surface you can ask for a point: at(u, v) with u once round (0 = front, 0.25 = the
## person's right, 0.5 = back) and v along (a height, or metres down the arm). Pockets, straps, plates and bands are
## then laid on those surfaces with lay(), so they always follow the body and move with it.

const R := preload("res://scripts/line/soldier_rig.gd")
const M := preload("res://scripts/line/soldier_mesh.gd")
const Hand := preload("res://scripts/line/view_hand.gd")

const GLOVE := Color(0.25, 0.245, 0.205)
const PALM := Color(0.20, 0.165, 0.125)
const RUBBER := Color(0.085, 0.085, 0.088)
const BOOT_TAN := Color(0.40, 0.31, 0.21)
const BOOT_DARK := Color(0.055, 0.055, 0.06)
const SOLE := Color(0.10, 0.09, 0.08)


## A table of measurements, read smoothly: rows of [where, value, value...] in rising order.
class Prof extends RefCounted:
	const N := 96
	var t0 := 0.0
	var inv := 1.0
	var k := 1
	var d := PackedFloat32Array()

	func _init(keys: Array) -> void:
		k = (keys[0] as Array).size() - 1
		t0 = keys[0][0]
		var t1: float = keys[keys.size() - 1][0]
		inv = (N - 1) / (t1 - t0)
		d.resize(N * k)
		var s := 0
		for i in N:
			var t := t0 + i / inv
			while s < keys.size() - 2 and t > float(keys[s + 1][0]):
				s += 1
			var a: Array = keys[s]
			var b: Array = keys[s + 1]
			var pa: Array = keys[maxi(s - 1, 0)]
			var nb: Array = keys[mini(s + 2, keys.size() - 1)]
			var h := float(b[0]) - float(a[0])
			var q := clampf((t - float(a[0])) / h, 0.0, 1.0)
			for j in range(1, k + 1):
				var ma := (float(b[j]) - float(pa[j])) / maxf(float(b[0]) - float(pa[0]), 1e-5) * h
				var mb := (float(nb[j]) - float(a[j])) / maxf(float(nb[0]) - float(a[0]), 1e-5) * h
				var q2 := q * q
				var q3 := q2 * q
				d[i * k + j - 1] = (2.0 * q3 - 3.0 * q2 + 1.0) * float(a[j]) + (q3 - 2.0 * q2 + q) * ma + (3.0 * q2 - 2.0 * q3) * float(b[j]) + (q3 - q2) * mb

	func at(t: float, j := 0) -> float:
		var f := clampf((t - t0) * inv, 0.0, N - 1.001)
		var i := int(f)
		f -= i
		return d[i * k + j] * (1.0 - f) + d[(i + 1) * k + j] * f


## A piece of clothing or armour: at() gives its points, bones() says which bones carry them.
class Surf extends RefCounted:
	var seam := 0.5                     # where the cloth is sewn together (a place nobody looks at)

	func at(_u: float, _v: float) -> Vector3:
		return Vector3.ZERO

	func bones(_b, _p: Vector3, _u: float, _v: float) -> void:
		pass

	func normal(u: float, v: float) -> Vector3:
		var e := 0.004
		var a := at(u + e, v) - at(u - e, v)
		var c := at(u, v + e) - at(u, v - e)
		var nn := a.cross(c).normalized()
		return nn if nn.dot(at(u, v) - at(u + 0.5, v)) > 0.0 else -nn


## The jacket. v is the height above the ground.
class Torso extends Surf:
	var p: Prof
	var grow := 0.0
	var sock := R.SHOULDER.x
	var folds := 1.0

	func _init(bd: Dictionary, hem := 0.835) -> void:
		var w: float = bd.get("w", 1.0)
		var sh: float = bd.get("sh", 1.0)
		var hip: float = bd.get("hip", 1.0)
		var bel: float = bd.get("belly", 0.0)
		var bust: float = bd.get("bust", 0.0)
		# height, half width, front, back, how far the middle sits back
		p = Prof.new([
			[hem, 0.186 * hip, 0.128 + bel * 0.4, 0.140 * hip, 0.0], [0.90, 0.181 * hip, 0.124 + bel * 0.7, 0.139 * hip, 0.0], [0.97, 0.170 * hip, 0.118 + bel, 0.124, 0.0],
			[1.05, 0.160 * w, 0.114 + bel, 0.108, -0.002], [1.12, 0.160 * w, 0.116 + bel * 0.8, 0.106, -0.002], [1.20, 0.168 * w, 0.122 + bel * 0.4 + bust * 0.3, 0.113, 0.0],
			[1.29, 0.180 * w, 0.128 + bust, 0.124, 0.002], [1.36, 0.188 * w, 0.124 + bust * 0.6, 0.128, 0.006], [1.41, 0.192 * sh, 0.110, 0.122, 0.010],
			[1.440, 0.186 * sh, 0.094, 0.110, 0.013], [1.465, 0.156 * sh, 0.080, 0.096, 0.015], [1.485, 0.112, 0.071, 0.084, 0.015], [1.505, 0.080, 0.064, 0.075, 0.013], [1.53, 0.066, 0.060, 0.068, 0.010]])

	func at(u: float, v: float) -> Vector3:
		var t := TAU * u
		var s := sin(t)
		var c := cos(t)
		var q := pow(absf(s), 0.82)
		var g := pow(absf(c), 0.82)
		var a := p.at(v, 0)
		var dz := p.at(v, 1) if c >= 0.0 else p.at(v, 2)
		var o := grow
		if folds > 0.0:
			# cloth gathers above the belt and hangs in soft pleats below it
			var w := smoothstep(1.17, 1.06, v) * smoothstep(0.94, 1.02, v)
			o += folds * w * (0.0042 * sin(v * 168.0 + sin(t * 2.0 + 0.7) * 1.9 + s * 1.4) + 0.0028 * sin(v * 97.0 - t * 3.0))
			var h := smoothstep(0.97, 0.86, v)
			o += folds * h * (0.0050 * sin(t * 7.0 + sin(t * 3.0) * 1.3) + 0.0035 * sin(t * 12.0 + v * 20.0))
			o += folds * 0.0022 * sin(v * 52.0 + t * 4.0 + sin(t * 2.0) * 2.0)
		return Vector3((a + o) * signf(s) * q, v, -(dz + o) * signf(c) * g + p.at(v, 3))

	func bones(b, pt: Vector3, _u: float, v: float) -> void:
		b.b2 = R.HIPS
		b.w2 = 0.0
		b.b3 = R.HIPS
		b.w3 = 0.0
		if v < 0.955:
			var w := smoothstep(0.955, 0.845, v) * 0.62
			var l := smoothstep(0.07, -0.07, pt.x)
			b.b0 = R.HIPS
			b.w0 = 1.0 - w
			b.b1 = R.HIP_L
			b.w1 = w * l
			b.b2 = R.HIP_R
			b.w2 = w * (1.0 - l)
			return
		if v < 1.17:
			var w := smoothstep(0.965, 1.16, v)
			b.b0 = R.HIPS
			b.w0 = 1.0 - w
			b.b1 = R.SPINE
			b.w1 = w
			return
		b.b0 = R.SPINE
		var nk := smoothstep(1.47, 1.54, v) * 0.5
		var d := Vector3(absf(pt.x) - sock, pt.y - 1.43, pt.z).length()
		var c := smoothstep(0.115, 0.045, d) * 0.75
		b.b1 = R.CAP_L if pt.x < 0.0 else R.CAP_R
		b.w1 = c
		b.b2 = R.NECK
		b.w2 = nk * (1.0 - c)
		b.w0 = 1.0 - b.w1 - b.w2


## A trouser leg (the right one). v is the height above the ground.
class Leg extends Surf:
	var p: Prof
	var grow := 0.0
	var folds := 1.0

	func _init(bd: Dictionary, blouse := true) -> void:
		seam = 0.75
		var k: float = bd.get("limb", 1.0)
		var q: float = bd.get("hip", 1.0)
		var s := 1.0 if blouse else 0.90
		# height, half width, front, back, middle's z, middle's x
		p = Prof.new([
			[0.195, 0.050, 0.052, 0.054, 0.006, 0.1], [0.215, 0.061 * s, 0.062 * s, 0.066 * s, 0.006, 0.1], [0.245, 0.071 * k * s, 0.071 * k * s, 0.077 * k * s, 0.006, 0.1], [0.29, 0.069 * k * s, 0.068 * k * s, 0.078 * k * s, 0.006, 0.1],
			[0.36, 0.067 * k, 0.065 * k, 0.080 * k, 0.006, 0.1], [0.43, 0.068 * k, 0.067 * k, 0.073 * k, 0.002, 0.1], [0.49, 0.071 * k, 0.075 * k, 0.069 * k, -0.002, 0.1], [0.56, 0.075 * k, 0.081 * k, 0.074 * k, -0.004, 0.1],
			[0.66, 0.083 * k, 0.090 * k, 0.086 * k, -0.003, 0.098], [0.76, 0.090 * k * q, 0.096 * k, 0.098 * k * q, 0.0, 0.096], [0.85, 0.095 * k * q, 0.098 * k, 0.112 * k * q, 0.004, 0.094], [0.92, 0.094 * q, 0.094, 0.116 * q, 0.006, 0.090], [0.985, 0.082 * q, 0.086, 0.104 * q, 0.004, 0.082]])

	func at(u: float, v: float) -> Vector3:
		var t := TAU * u
		var s := sin(t)
		var c := cos(t)
		var o := grow
		if folds > 0.0:
			var bl := smoothstep(0.34, 0.24, v)
			o += folds * bl * (0.0040 * sin(t * 8.0 + sin(t * 3.0 + 1.0) * 1.5) * smoothstep(0.30, 0.215, v) + 0.0050 * sin(v * 150.0 + sin(t * 2.0) * 2.2))
			# the knee: folds behind it, a smooth front
			var kn := exp(-pow((v - 0.485) / 0.075, 2.0))
			o += folds * kn * (0.35 - c * 0.65) * 0.0062 * sin(v * 170.0 + sin(t * 1.0 + 0.6) * 1.8)
			o += folds * (0.0026 * sin(v * 47.0 + t * 2.0 + sin(t) * 2.0) + 0.0022 * sin(v * 71.0 - t * 3.0))
			# under the seat of the trousers
			o += folds * smoothstep(0.74, 0.82, v) * smoothstep(0.92, 0.86, v) * maxf(-c, 0.0) * 0.006 * sin(v * 130.0 + s * 2.0)
		var a := p.at(v, 0) + o
		var d := (p.at(v, 1) if c >= 0.0 else p.at(v, 2)) + o
		return Vector3(p.at(v, 4) + a * s, v, p.at(v, 3) - d * c)

	func bones(b, _pt: Vector3, _u: float, v: float) -> void:
		b.w2 = 0.0
		b.w3 = 0.0
		if v > 0.80:
			var t := clampf((0.98 - v) / 0.18, 0.0, 1.0)
			if t < 0.5:
				b.two(R.HIPS, R.HIP_R, smoothstep(0.0, 1.0, t * 2.0))
			else:
				b.two(R.HIP_R, R.LEG_R, smoothstep(0.0, 1.0, t * 2.0 - 1.0))
		else:
			var t := clampf((0.575 - v) / 0.17, 0.0, 1.0)
			if t < 0.5:
				b.two(R.LEG_R, R.BEND_R, smoothstep(0.0, 1.0, t * 2.0))
			else:
				b.two(R.BEND_R, R.KNEE_R, smoothstep(0.0, 1.0, t * 2.0 - 1.0))


## A sleeve (the right one), along the bent arm of the bind pose. v: metres from the shoulder (-0.07 .. 0.56).
class Sleeve extends Surf:
	var p: Prof
	var grow := 0.0
	var folds := 1.0
	var s0: Vector3
	var d0: Vector3
	var d1: Vector3
	var side: Vector3
	const BEND := 0.055

	func _init(bd: Dictionary) -> void:
		seam = 0.75
		var k: float = bd.get("limb", 1.0)
		var g := R.bind_pose()
		s0 = g[R.ARM_R].origin
		d0 = -g[R.ARM_R].basis.y
		d1 = -g[R.ELBOW_R].basis.y
		side = g[R.ARM_R].basis.x
		p = Prof.new([[-0.060, 0.003, 0.003], [-0.054, 0.027, 0.027], [-0.038, 0.047, 0.046], [-0.012, 0.0605 * k, 0.0600 * k], [0.03, 0.0670 * k, 0.0660 * k], [0.09, 0.0665 * k, 0.0655 * k], [0.16, 0.0625 * k, 0.062 * k], [0.24, 0.0585 * k, 0.059 * k],
			[0.30, 0.0575 * k, 0.060 * k], [0.36, 0.0565 * k, 0.0575 * k], [0.42, 0.0525 * k, 0.0530 * k], [0.49, 0.0455 * k, 0.0455 * k], [0.530, 0.0415, 0.0400], [0.537, 0.0435, 0.0415], [0.556, 0.0430, 0.0405], [0.562, 0.036, 0.034]])

	## The middle line and its direction.
	func line(v: float) -> Array:
		var e := s0 + d0 * R.UPPER
		if v < R.UPPER - BEND:
			return [s0 + d0 * v, d0]
		if v > R.UPPER + BEND:
			return [e + d1 * (v - R.UPPER), d1]
		var t := (v - R.UPPER + BEND) / (2.0 * BEND)
		var a := e - d0 * BEND
		var c := e + d1 * BEND
		return [a * (1.0 - t) * (1.0 - t) + e * 2.0 * t * (1.0 - t) + c * t * t, (d0 * (1.0 - t) + d1 * t).normalized()]

	## u: 0 = the back of the arm (the elbow's point), 0.25 = outside, 0.5 = the inside of the elbow.
	func at(u: float, v: float) -> Vector3:
		var l := line(v)
		var dir: Vector3 = l[1]
		var back := dir.cross(side).normalized()
		var t := TAU * u
		var s := sin(t)
		var c := cos(t)
		var o := grow
		if folds > 0.0 and v > 0.0:
			var el := exp(-pow((v - 0.30) / 0.075, 2.0))
			o += folds * el * ((0.42 - c * 0.58) * 0.0056 * sin(v * 185.0 + sin(t + 0.5) * 1.8) + maxf(c, 0.0) * 0.0035)
			o += folds * (0.0024 * sin(v * 62.0 + t * 2.0 + sin(t) * 1.6) + 0.0022 * sin(v * 88.0 - t * 3.0 + 1.0)) * smoothstep(0.0, 0.05, v) * smoothstep(0.55, 0.50, v)
			o += folds * 0.0042 * smoothstep(0.42, 0.49, v) * smoothstep(0.535, 0.515, v) * sin(v * 190.0 + sin(t * 2.0) * 1.6)
		var a := p.at(v, 0) + o
		var b := p.at(v, 1) + o
		return (l[0] as Vector3) + side * a * s + back * b * c

	func bones(b, _pt: Vector3, _u: float, v: float) -> void:
		b.w2 = 0.0
		b.w3 = 0.0
		if v < 0.12:
			b.two(R.CAP_R, R.ARM_R, smoothstep(-0.045, 0.10, v))
		else:
			var t := clampf((v - 0.225) / 0.15, 0.0, 1.0)
			if t < 0.5:
				b.two(R.ARM_R, R.CROOK_R, smoothstep(0.0, 1.0, t * 2.0))
			else:
				b.two(R.CROOK_R, R.ELBOW_R, smoothstep(0.0, 1.0, t * 2.0 - 1.0))


# ================================================================= sheets
## A whole piece of clothing: us columns round, one row for every v.
static func sheet(b, s: Surf, vs: Array, us: int, lod1 := [2, 2], lod2 := [4, 4]) -> void:
	var rows := []
	for v: float in vs:
		var r := PackedVector3Array()
		for j in us:
			r.append(s.at(s.seam + float(j) / us, v))
		rows.append(r)
	b.lods(lod1, lod2)
	b.skin = func(p: Vector3, i: int, j: int) -> void:
		s.bones(b, p, s.seam + float(j) / us, vs[i])
	b.grid(rows, true)
	b.skin = Callable()


## Something laid on a surface: from u0 to u1 and v0 to v1, standing th off it, with soft rolled edges and round corners.
## puff: how much more it stands out in the middle. nu, nv: how many squares.
static func lay(b, s: Surf, u0: float, u1: float, v0: float, v1: float, th: float, nu: int, nv: int, round_ := 0.12, puff := 0.0, edge := 0.0) -> void:
	var rows := []
	var us := PackedFloat32Array()
	var vs := PackedFloat32Array()
	var wide := s.at(u0, (v0 + v1) * 0.5).distance_to(s.at((u0 + u1) * 0.5, (v0 + v1) * 0.5)) * 2.0
	var e := edge if edge > 0.0 else th * 0.8
	var eu := clampf(e / maxf(wide, 0.001), 0.004, 0.2)
	var ev := clampf(e / maxf(absf(v1 - v0), 0.001), 0.004, 0.2)
	us.append(0.0)
	for j in nu + 1:
		us.append(lerpf(eu, 1.0 - eu, float(j) / nu))
	us.append(1.0)
	vs.append(0.0)
	for i in nv + 1:
		vs.append(lerpf(ev, 1.0 - ev, float(i) / nv))
	vs.append(1.0)
	var par := []
	for i in vs.size():
		var r := PackedVector3Array()
		var pr := PackedVector2Array()
		for j in us.size():
			var q := us[j] * 2.0 - 1.0
			var w := vs[i] * 2.0 - 1.0
			var qq := q * (1.0 - round_ * pow(absf(w), 7.0))
			var ww := w * (1.0 - round_ * pow(absf(q), 7.0))
			var u := lerpf(u0, u1, qq * 0.5 + 0.5)
			var v := lerpf(v0, v1, ww * 0.5 + 0.5)
			var rim := i == 0 or j == 0 or i == vs.size() - 1 or j == us.size() - 1
			var p := s.at(u, v)
			var off := -0.001 if rim else th * (1.0 + puff * (1.0 - q * q) * (1.0 - w * w))
			r.append(p + s.normal(u, v) * off)
			pr.append(Vector2(u, v))
		rows.append(r)
		par.append(pr)
	b.skin = func(p: Vector3, i: int, j: int) -> void:
		var q: Vector2 = (par[i] as PackedVector2Array)[j]
		s.bones(b, p, q.x, q.y)
	b.grid(rows, false, s.normal((u0 + u1) * 0.5, (v0 + v1) * 0.5))
	b.skin = Callable()


static func span(a: float, d: float, n: int) -> Array:
	var o := []
	for i in n + 1:
		o.append(lerpf(a, d, float(i) / n))
	return o


# ================================================================= clothes
static func trousers(b, bd: Dictionary, k: Dictionary) -> Leg:
	var from: int = b.v.size()
	var ix0: Array = b.mark()
	var leg := Leg.new(bd)
	b.mat(k["cloth"], k.get("trousers", Color.WHITE), 0.9, 0.30)
	b.paint = func(p: Vector3, _i: int, _j: int) -> void:
		b.fold = 0.16 + 0.62 * exp(-pow((p.y - 0.47) / 0.09, 2.0)) + 0.5 * smoothstep(0.36, 0.24, p.y) + 0.35 * smoothstep(0.78, 0.86, p.y)
	sheet(b, leg, [0.985, 0.93, 0.88, 0.83, 0.78, 0.72, 0.66, 0.61, 0.575, 0.545, 0.52, 0.495, 0.47, 0.445, 0.42, 0.385, 0.35, 0.32, 0.295, 0.27, 0.248, 0.228, 0.212, 0.195], 18, [2, [0, 3, 6, 9, 11, 13, 16, 19, 21, 23]], [3, [0, 5, 11, 16, 20, 23]])
	# the pocket on the thigh: two pleats and a flap
	b.mat(k["cloth"], k.get("trousers", Color.WHITE), 0.9, 0.22)
	b.lods([2, 2], [])
	leg.folds = 0.4
	lay(b, leg, 0.165, 0.345, 0.60, 0.755, 0.013, 5, 4, 0.10, 0.35, 0.012)
	lay(b, leg, 0.158, 0.352, 0.722, 0.775, 0.0185, 5, 2, 0.16, 0.2, 0.006)
	leg.folds = 1.0
	b.mirror(from, ix0, R.swaps())
	# the seat, seen when a leg swings out from under the jacket
	b.mat(k["cloth"], k.get("trousers", Color.WHITE), 0.9, 0.3)
	b.rigid(R.HIPS)
	b.lods([2, 2], [])
	b.ball(Vector3(0, 0.925, 0.004), Vector3(0.155, 0.10, 0.108), 12, 6)
	return leg


static func jacket(b, bd: Dictionary, k: Dictionary, hem := 0.835) -> Torso:
	var t := Torso.new(bd, hem)
	b.mat(k["cloth"], k.get("jacket", Color.WHITE), 0.9, 0.2)
	b.paint = func(p: Vector3, _i: int, _j: int) -> void:
		b.fold = 0.14 + 0.6 * exp(-pow((p.y - 1.08) / 0.07, 2.0)) + 0.35 * smoothstep(0.97, 0.88, p.y)
	sheet(b, t, [1.53, 1.508, 1.488, 1.468, 1.443, 1.41, 1.36, 1.29, 1.21, 1.165, 1.14, 1.115, 1.09, 1.065, 1.04, 1.01, 0.97, 0.93, 0.895, 0.865, hem], 28, [2, [0, 2, 4, 6, 8, 10, 13, 16, 18, 20]], [4, [0, 3, 6, 8, 13, 16, 20]])
	# the hem turns under
	var rows := []
	for q: Array in [[0.0, hem], [-0.012, hem + 0.004], [-0.022, hem + 0.07]]:
		var r := PackedVector3Array()
		for j in 28:
			var p := t.at(j / 28.0, float(hem))
			var out := Vector3(p.x, 0, p.z).normalized()
			r.append(Vector3(p.x, float(q[1]), p.z) + out * float(q[0]))
		rows.append(r)
	b.mat(k["cloth"], k.get("jacket", Color.WHITE) * Color(0.45, 0.45, 0.45), 0.95)
	b.ao = 0.5
	b.lods([2, 1], [])
	b.skin = func(p: Vector3, _i: int, j: int) -> void:
		t.bones(b, p, j / 28.0, hem)
	b.grid(rows, true, Vector3.DOWN)
	b.skin = Callable()
	return t


static func sleeves(b, bd: Dictionary, k: Dictionary, band := true, extra := Callable()) -> Sleeve:
	var from: int = b.v.size()
	var ix0: Array = b.mark()
	var s := Sleeve.new(bd)
	b.mat(k["cloth"], k.get("jacket", Color.WHITE), 0.9, 0.2)
	b.paint = func(_p: Vector3, i: int, _j: int) -> void:
		b.fold = 0.75 if i > 8 and i < 17 else (0.5 if i >= 19 else 0.22)
	sheet(b, s, [-0.060, -0.054, -0.038, -0.012, 0.02, 0.055, 0.095, 0.14, 0.185, 0.22, 0.245, 0.268, 0.29, 0.312, 0.335, 0.358, 0.385, 0.42, 0.455, 0.482, 0.506, 0.530, 0.537, 0.556, 0.562], 16, [2, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24]], [4, [0, 3, 7, 12, 16, 23]])
	if band:
		# our colour, wide and plain
		b.mat(M.TEAM, Color.WHITE, 0.8, 0.1)
		b.lods([2, 1], [4, [0, 2, 4]])
		s.folds = 0.35
		var vs := [0.100, 0.1015, 0.130, 0.1585, 0.160]
		var off := [-0.002, 0.0048, 0.0056, 0.0048, -0.002]
		var rows := []
		for i in vs.size():
			s.grow = off[i]
			var r := PackedVector3Array()
			for j in 16:
				r.append(s.at(j / 16.0, vs[i]))
			rows.append(r)
		s.grow = 0.0
		b.skin = func(p: Vector3, i: int, j: int) -> void:
			s.bones(b, p, j / 16.0, vs[i])
		b.grid(rows, true)
		b.skin = Callable()
		s.folds = 1.0
	if extra.is_valid():
		extra.call(s)
	# the cuff is closed inside: nobody looks up a sleeve
	var end := PackedVector3Array()
	for j in 16:
		end.append(s.at(j / 16.0, 0.561))
	var dot := PackedVector3Array()
	dot.resize(16)
	dot.fill(s.line(0.555)[0])
	b.mat(M.CLOTH, Color(0.05, 0.05, 0.05), 1.0)
	b.rigid(R.ELBOW_R)
	b.lods([4, 1], [])
	b.grid([end, dot], true, s.line(0.56)[1])
	b.mirror(from, ix0, R.swaps())
	return s


## A laced boot and its sole. Rings start level round the shin and turn until they stand upright at the toes.
static func boots(b, col: Color, high := 0.30) -> void:
	var from: int = b.v.size()
	var ix0: Array = b.mark()
	# [front/top z, y, back/bottom z, y, half width, how flat the bottom is]
	var S := [[-0.046, high, 0.058, high, 0.049, 0.0], [-0.047, 0.24, 0.056, 0.24, 0.048, 0.0], [-0.049, 0.18, 0.052, 0.175, 0.045, 0.0], [-0.055, 0.135, 0.054, 0.118, 0.043, 0.0], [-0.066, 0.115, 0.067, 0.074, 0.041, 0.1],
		[-0.082, 0.103, 0.076, 0.040, 0.040, 0.3], [-0.098, 0.0935, 0.066, 0.018, 0.038, 0.7], [-0.114, 0.0855, 0.020, 0.018, 0.038, 0.8], [-0.132, 0.078, -0.045, 0.020, 0.041, 0.9], [-0.152, 0.071, -0.105, 0.019, 0.0465, 1.0],
		[-0.172, 0.0655, -0.145, 0.019, 0.0475, 1.0], [-0.190, 0.060, -0.172, 0.020, 0.045, 1.0], [-0.206, 0.050, -0.195, 0.023, 0.036, 1.0], [-0.214, 0.036, -0.212, 0.030, 0.018, 0.6], [-0.2145, 0.033, -0.2145, 0.033, 0.0, 0.0]]
	var rows := []
	for q: Array in S:
		var a := Vector3(0.1, q[1], q[0])
		var d := Vector3(0.1, q[3], q[2])
		var mid := (a + d) * 0.5
		var h := (a - d) * 0.5
		var r := PackedVector3Array()
		var fl: float = q[5]
		for j in 16:
			var t := TAU * j / 16.0
			var c := cos(t)
			var s := sin(t)
			# the bottom is broad and flat, the top round
			var pw := 1.0 - 0.5 * fl if c < 0.0 else 1.0
			r.append(mid + h * signf(c) * pow(absf(c), pw) + Vector3(float(q[4]) * signf(s) * pow(absf(s), pw), 0, 0))
		rows.append(r)
	b.mat(M.LEATHER, col, 0.72, 0.35)
	b.paint = func(p: Vector3, _i: int, _j: int) -> void:
		b.fold = 0.55 if p.y > 0.09 and p.y < 0.17 else 0.15
	b.lods([2, [0, 2, 4, 6, 8, 10, 12, 14]], [4, [0, 4, 6, 10, 14]])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		if p.y > 0.075 and p.z > -0.09:
			b.two(R.KNEE_R, R.FOOT_R, smoothstep(0.165, 0.085, p.y))
		else:
			b.two(R.FOOT_R, R.TOE_R, smoothstep(-0.105, -0.150, p.z))
	b.grid(rows, true)
	# laces: crossed cords up the front
	b.mat(M.CLOTH, col.darkened(0.45), 0.9)
	b.lods([], [])
	var front := func(y: float) -> Vector3:
		for i in range(1, S.size()):
			if y >= float(S[i][1]):
				var t := (y - float(S[i][1])) / maxf(float(S[i - 1][1]) - float(S[i][1]), 0.0001)
				return Vector3(0.1, y, lerpf(S[i][0], S[i - 1][0], t))
		return Vector3(0.1, y, -0.15)
	var ys := [0.076, 0.085, 0.095, 0.107, 0.123, 0.145, 0.170, 0.196]
	for i in ys.size() - 1:
		for sx: float in [-1.0, 1.0]:
			var a: Vector3 = front.call(ys[i])
			var d: Vector3 = front.call(ys[i + 1])
			var dir := (d - a).normalized()
			var up := Vector3(0, dir.z, -dir.y)
			if up.z > 0.0:
				up = -up
			var w := 0.017
			b.strap(PackedVector3Array([a + Vector3(-sx * w, 0, 0) - up * 0.003, a.lerp(d, 0.5) + up * 0.0022, d + Vector3(sx * w, 0, 0) - up * 0.003]), PackedVector3Array([up]), 0.0060, 0.0024, true)
	# the sole: a slab cut to the foot's outline, a heel, a lifted arch
	b.mat(M.HARD, SOLE, 0.95)
	b.lods([2, [0, 2, 4]], [4, [0, 2, 4]])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.FOOT_R, R.TOE_R, smoothstep(-0.105, -0.150, p.z))
	var outline := PackedVector2Array()
	for q: Vector2 in [Vector2(0.0, 0.0835), Vector2(0.024, 0.077), Vector2(0.036, 0.058), Vector2(0.038, 0.030), Vector2(0.036, 0.0), Vector2(0.038, -0.035), Vector2(0.045, -0.075), Vector2(0.0505, -0.115), Vector2(0.050, -0.150), Vector2(0.044, -0.182), Vector2(0.030, -0.207), Vector2(0.0, -0.221)]:
		outline.append(q)
	for i in range(outline.size() - 2, 0, -1):
		outline.append(Vector2(-outline[i].x * (0.93 if outline[i].y < -0.05 else 1.0), outline[i].y))
	rows = []
	for q: Array in [[0.034, 0.965], [0.028, 1.03], [0.007, 1.02], [0.0, 0.95], [0.0, 0.5]]:
		var r := PackedVector3Array()
		for o in outline:
			var arch := smoothstep(-0.075, -0.03, o.y) * smoothstep(0.028, 0.008, o.y)
			var y := float(q[0])
			if y < 0.01:
				y += arch * 0.012
			y += smoothstep(-0.17, -0.22, o.y) * 0.010
			r.append(Vector3(0.1 + o.x * float(q[1]), y, (o.y + 0.07) * float(q[1]) - 0.07))
		rows.append(r)
	b.grid(rows, true)
	b.skin = Callable()
	b.mirror(from, ix0, R.swaps())


# ================================================================= gloves
## The fingers round a pistol grip, one on the trigger; and the left hand under a fore-end (solved by view_guns.gd for the
## guns in your own hands: bend, bend, bend, spread for each finger, then the thumb).
const GRIP_R := [-0.30, 1.20, 0.66, 0.24, 1.10, 1.32, 1.13, 0.02, 1.10, 1.27, 1.13, -0.05, 0.45, 1.32, 1.13, -0.1, 0.37, 0.33, 0.90, 0.76, 1.10]
const GRIP_L := [-0.05, 1.02, 1.03, 0.08, 0.50, 1.07, 1.03, 0.02, 0.70, 1.02, 0.93, -0.05, 0.75, 1.02, 0.93, -0.1, 0.16, -0.02, -0.10, -0.10, 0.70]


## An open, relaxed hand.
const OPEN := [0.03, 0.14, 0.08, 0.030, 0.04, 0.16, 0.10, 0.005, 0.05, 0.18, 0.11, -0.010, 0.07, 0.20, 0.12, -0.025, 0.10, -0.12, 0.12, 0.16, 0.0]


## Hand space (view_hand.gd: fingers -Z, back of the hand +Y) to the hand bone's (fingers -Y, back of the hand outwards).
static func _on_bone(p: Vector3) -> Vector3:
	return Vector3(p.y, p.z, p.x)


## How the hand bone lies when the hand of view_hand.gd lies at t.
static func bone_for(t: Transform3D, left: bool) -> Transform3D:
	var q := t.basis
	return Transform3D(Basis(-q.y, q.z, -q.x) if left else Basis(q.y, q.z, q.x), t.origin)


static func hands(b, k: Dictionary) -> void:
	for left: bool in [true, false]:
		var from: int = b.v.size()
		_one(b, left, GRIP_L if left else GRIP_R, k)
		# the same hand open: the mesh melts from one to the other (soldier_move.gd _grip)
		var o := M.Buf.new()
		_one(o, left, OPEN, k)
		b.morphs.append(["OpenL" if left else "OpenR", from, o.v, o.n, o.tg])


static func _one(b, left: bool, ps: Array, k: Dictionary) -> void:
	var from: int = b.v.size()
	var ix0: Array = b.mark()
	_hand(b, PackedFloat32Array(ps), k, R.bind_pose()[R.HAND_R])
	if not left:
		return
	# made on the right arm like the other one, then turned over
	for i in range(from, b.v.size()):
		b.v[i] = (b.v[i] as Vector3) * Vector3(-1, 1, 1)
		b.n[i] = (b.n[i] as Vector3) * Vector3(-1, 1, 1)
		b.tg[i * 4] = -b.tg[i * 4]
		b.tg[i * 4 + 3] = -b.tg[i * 4 + 3]
	var sw := R.swaps()
	for i in range(from * 4, b.bn.size()):
		b.bn[i] = sw[b.bn[i]]
	for level in 3:
		var ix: PackedInt32Array = b.ix[level]
		for i in range(int(ix0[level]), ix.size(), 3):
			var q := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = q
		b.ix[level] = ix


static func _hand(b, ps: PackedFloat32Array, k: Dictionary, on: Transform3D) -> void:
	var back: Color = k.get("glove", GLOVE)
	var palm: Color = k.get("palm", PALM)
	var plain: bool = k.get("bare", false)               # no guards or straps on them
	var skin_ := plain and back.r > 0.3                    # bare hands
	var top := M.SKIN if skin_ else (M.LEATHER if plain else M.CLOTH)
	var low := M.SKIN if skin_ else M.LEATHER
	b.xf = on
	b.rigid(R.HAND_R)
	# wrist and palm: rounds from the cuff to the knuckles
	var S := [[0.030, 0.0, 0.0, 0.0300, 0.0250], [0.004, 0.0, 0.0, 0.0285, 0.0215], [-0.020, -0.002, -0.001, 0.0325, 0.0205], [-0.045, -0.002, -0.001, 0.0385, 0.0190], [-0.068, 0.000, 0.000, 0.0415, 0.0168], [-0.088, 0.001, 0.0005, 0.0405, 0.0140], [-0.098, 0.001, 0.0, 0.0340, 0.0095], [-0.101, 0.001, 0.0, 0.004, 0.002]]
	var rows := []
	for q: Array in S:
		var r := PackedVector3Array()
		for j in 14:
			var t := TAU * j / 14.0
			var c := cos(t)
			var s := sin(t)
			var x := float(q[1]) + float(q[3]) * signf(c) * pow(absf(c), 0.8)
			var y := float(q[2]) + float(q[4]) * signf(s) * pow(absf(s), 0.8)
			# the little finger's side is thinner, the heel of the hand fuller
			y *= 1.0 - 0.12 * smoothstep(0.0, 0.04, x)
			r.append(_on_bone(Vector3(x, y - 0.0012, float(q[0]) + 0.010 * absf(x) / 0.04 * smoothstep(-0.07, -0.10, float(q[0])))))
		rows.append(r)
	b.mat(M.CLOTH, back, 0.85, 0.3)
	b.paint = func(_p: Vector3, _i: int, j: int) -> void:
		var under := sin(TAU * j / 14.0) < -0.15
		b.kind = low if under else top
		b.col = palm if under else back
		b.rough = 0.65 if under else 0.85
	b.lods([2, [0, 1, 3, 5, 7]], [])
	b.grid(rows, true)
	# the ball of the thumb
	b.mat(low, palm, 0.65, 0.3)
	b.lods([3, 2], [])
	b.cord(PackedVector3Array([_on_bone(Vector3(-0.012, -0.010, -0.006)), _on_bone(Vector3(-0.022, -0.013, -0.028)), _on_bone(Vector3(-0.031, -0.010, -0.052))]), [0.0125, 0.0160, 0.0120], 9)
	# the fingers
	for f in 5:
		var fk := Hand.fk(ps, f)
		var bs: Array[Basis] = fk[0]
		var jo: PackedVector3Array = fk[1]
		var pts := [jo[0], jo[1], jo[2], fk[2]]
		var rr: Array = Hand.F_RAD[f] if f < 4 else Hand.T_RAD
		rows = []
		var ring := func(c: Vector3, dir: Vector3, up: Vector3, rad: float, flat: float) -> void:
			var x := up.cross(dir).normalized()
			var y := dir.cross(x)
			var r := PackedVector3Array()
			for j in 8:
				var t := TAU * j / 8.0
				r.append(_on_bone(c + x * cos(t) * rad * 1.03 + y * sin(t) * rad * (flat if sin(t) < 0.0 else 1.0)))
			rows.append(r)
		for j in 3:
			var a: Vector3 = pts[j]
			var d: Vector3 = pts[j + 1]
			var dir := (d - a).normalized()
			var up := bs[j].y
			var r0: float = rr[j]
			var r1: float = rr[j + 1]
			if j == 0:
				ring.call(a - dir * 0.004, dir, up, r0 * 0.96, 1.0)
			else:
				var before := (a - (pts[j - 1] as Vector3)).normalized()
				ring.call(a + up * 0.0008, (dir + before).normalized(), (up + bs[j - 1].y).normalized(), r0 * 1.05, 0.95)
			if j < 2:
				ring.call(a.lerp(d, 0.50), dir, up, lerpf(r0, r1, 0.5) * 1.0, 1.06)
			if j == 2:
				ring.call(d - dir * 0.001, dir, up, r1 * 0.95, 1.0)
				ring.call(d + dir * r1 * 0.62, dir, up, r1 * 0.62, 0.9)
				ring.call(d + dir * r1 * 0.90, dir, up, 0.0004, 1.0)
		b.mat(M.CLOTH, back, 0.85, 0.35)
		b.paint = func(_p: Vector3, i: int, j: int) -> void:
			var under := j > 4
			b.kind = low if under or i > 4 else top
			b.col = palm if under or i > 4 else back
			b.rough = 0.62 if under else 0.85
		if f < 4:
			b.skin = func(_p: Vector3, i: int, _j: int) -> void:
				b.two(R.HAND_R, R.GRIP_R, 0.35 if i == 0 else 1.0)
		b.lods([2, [0, 2, 4, 6, 7]], [])
		b.grid(rows, true)
		b.skin = Callable()
		b.rigid(R.HAND_R)
	# the guard over the knuckles, the strap at the wrist
	if plain:
		b.xf = Transform3D.IDENTITY
		return
	b.mat(M.HARD, k.get("guard", RUBBER), 0.62)
	b.lods([4, 3], [])
	b.pad(Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(1, 0, 0)), _on_bone(Vector3(0.001, 0.0125, -0.082))), 0.070, 0.024, 0.0075, 0.009, 0.25)
	b.mat(M.WEB, k.get("guard", RUBBER), 0.85)
	rows = []
	for q: Array in [[0.012, 0.0015], [0.0115, 0.0045], [0.0, 0.0050], [-0.0095, 0.0045], [-0.010, 0.0015]]:
		var r := PackedVector3Array()
		for j in 14:
			var t := TAU * j / 14.0
			var c := cos(t)
			var s := sin(t)
			r.append(_on_bone(Vector3((0.0290 + float(q[1])) * signf(c) * pow(absf(c), 0.8), (0.0215 + float(q[1])) * signf(s) * pow(absf(s), 0.8) - 0.0012, float(q[0]))))
		rows.append(r)
	b.lods([2, 2], [])
	b.grid(rows, true)
	# far away a hand is a mitten
	b.mat(M.CLOTH, back, 0.85)
	b.l0 = false
	b.lods([], [1, 1])
	rows = []
	for q: Array in [[0.02, 0.0, 0.028, 0.022], [-0.05, 0.0, 0.040, 0.020], [-0.115, -0.020, 0.036, 0.026], [-0.118, -0.045, 0.030, 0.012]]:
		rows.append(PackedVector3Array([_on_bone(Vector3(-float(q[2]), float(q[1]) - float(q[3]), q[0])), _on_bone(Vector3(float(q[2]), float(q[1]) - float(q[3]), q[0])), _on_bone(Vector3(float(q[2]), float(q[1]) + float(q[3]), q[0])), _on_bone(Vector3(-float(q[2]), float(q[1]) + float(q[3]), q[0]))]))
	b.grid(rows, true)
	b.l0 = true
	b.xf = Transform3D.IDENTITY
