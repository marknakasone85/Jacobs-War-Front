extends RefCounted
## The mesh builder behind the soldiers (soldier_model.gd). Everything on a person is a smooth sheet: rows of points
## that become a skin with soft normals, a grain that follows the cloth, bone weights, and three levels of detail
## (the coarser ones skip rows and columns of the same sheet, so nothing pops when they change).
##   var b := Buf.new();  b.mat(Buf.CAMO, Color.WHITE, 0.9);  b.rigid(bone);  b.grid(rows, true)
## Vertex channels: COLOR = colour and baked shade; CUSTOM0 = roughness, kind, fold strength, metal or wear;
## CUSTOM1 = where the point is on the standing body (dirt, stains); UV = metres along the cloth; TANGENT for the folds.

const KINDS := 11.0
enum {CAMO, CLOTH, WEB, SKIN, LEATHER, HARD, METAL, HAIR, EYE, GLASS, TEAM}


class Buf extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tg := PackedFloat32Array()
	var c := PackedColorArray()
	var x := PackedByteArray()
	var uv := PackedVector2Array()
	var bn := PackedInt32Array()
	var bw := PackedFloat32Array()
	var ix: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	# what the next points are made of
	var col := Color.WHITE
	var kind := 0
	var rough := 0.8
	var fold := 0.0
	var metal := 0.0
	var ao := 1.0
	var skin := Callable()              # func(p, i, j): sets b0.. w0.. for this point (else the last ones stay)
	var paint := Callable()             # func(p, i, j): sets col, ao, fold... for this point
	var b0 := 0
	var b1 := 0
	var b2 := 0
	var b3 := 0
	var w0 := 1.0
	var w1 := 0.0
	var w2 := 0.0
	var w3 := 0.0
	# levels of detail: [column step, row step or list of rows]; [] = left out of that level
	var l1: Array = [2, 2]
	var l2: Array = [4, 4]
	var l0 := true
	var hole := Callable()              # func(p) -> bool: squares whose four corners are all in it are left out
	var xf := Transform3D.IDENTITY
	var morphs := []                    # other shapes of a part: [name, first point, points, normals, tangents]

	# ---------------------------------------------------------------- state
	func mat(k: int, cl := Color.WHITE, ro := 0.85, fo := 0.0, me := 0.0) -> void:
		kind = k
		col = cl
		rough = ro
		fold = fo
		metal = me
		ao = 1.0
		paint = Callable()

	func rigid(bone: int) -> void:
		skin = Callable()
		b0 = bone
		b1 = 0
		b2 = 0
		b3 = 0
		w0 = 1.0
		w1 = 0.0
		w2 = 0.0
		w3 = 0.0

	func two(a: int, d: int, t: float) -> void:
		b0 = a
		b1 = d
		w0 = 1.0 - t
		w1 = t
		w2 = 0.0
		w3 = 0.0

	func lods(a: Array, d: Array) -> void:
		l1 = a
		l2 = d

	func tris(level := 0) -> int:
		return ix[level].size() / 3

	func vert(p: Vector3, nr: Vector3, t: Vector3, hand: float, u: Vector2) -> int:
		v.append(p)
		n.append(nr)
		tg.append(t.x)
		tg.append(t.y)
		tg.append(t.z)
		tg.append(hand)
		c.append(Color(col.r, col.g, col.b, ao))
		x.append(int(clampf(rough, 0.0, 1.0) * 255.0))
		x.append(int((kind + 0.5) / KINDS * 255.0))
		x.append(int(clampf(fold, 0.0, 1.0) * 255.0))
		x.append(int(clampf(metal, 0.0, 1.0) * 255.0))
		uv.append(u)
		bn.append(b0)
		bn.append(b1)
		bn.append(b2)
		bn.append(b3)
		bw.append(w0)
		bw.append(w1)
		bw.append(w2)
		bw.append(w3)
		return v.size() - 1

	# ---------------------------------------------------------------- the sheet
	## rows: PackedVector3Arrays of the same length. closed: the columns run all the way round.
	## out: for an open sheet, roughly which way its outside is. Returns the first new point's number.
	func grid(rows: Array, closed: bool, out := Vector3.ZERO, uv0 := Vector2.ZERO) -> int:
		var nr := rows.size()
		var m: int = (rows[0] as PackedVector3Array).size()
		var first := v.size()
		var cols := m + 1 if closed else m
		var P: Array[PackedVector3Array] = []
		if xf == Transform3D.IDENTITY:
			for r: PackedVector3Array in rows:
				P.append(r)
		else:
			for r: PackedVector3Array in rows:
				P.append(xf * r)
			out = xf.basis * out
		# how long the sheet is, both ways (metres of cloth)
		var len_v := PackedFloat32Array()
		len_v.resize(nr)
		var acc := 0.0
		var wide := 0.0
		for i in nr:
			var r := P[i]
			if i > 0:
				var q := P[i - 1]
				var s := 0.0
				for j in range(0, m, 3):
					s += r[j].distance_to(q[j])
				acc += s / ceilf(m / 3.0)
			len_v[i] = acc
			var w := 0.0
			for j in range(1, m):
				w += r[j].distance_to(r[j - 1])
			wide = maxf(wide, w)
		# which way is out? One answer for the whole sheet
		var vote := 0.0
		var step := maxi(1, m / 6)
		for i in range(0, nr):
			var r := P[i]
			var ru := P[mini(i + 1, nr - 1)]
			var rd := P[maxi(i - 1, 0)]
			var cen := Vector3.ZERO
			if closed:
				for j in m:
					cen += r[j]
				cen /= m
			for j in range(0, m, step):
				var du := (r[(j + 1) % m] - r[(j - 1 + m) % m]) if closed else (r[mini(j + 1, m - 1)] - r[maxi(j - 1, 0)])
				var nn := du.cross(ru[j] - rd[j])
				vote += nn.dot(out) if out != Vector3.ZERO else nn.dot(r[j] - cen)
		var sgn := 1.0 if vote >= 0.0 else -1.0
		var mid := P[nr / 2]
		for i in nr:
			var r := P[i]
			var ru := P[mini(i + 1, nr - 1)]
			var rd := P[maxi(i - 1, 0)]
			var flat := r[0].distance_squared_to(r[m / 2]) + r[0].distance_squared_to(r[m / 4]) < 1e-9
			var cap := Vector3.ZERO
			if flat:
				var other := P[1] if i == 0 else P[nr - 2]
				var oc := Vector3.ZERO
				for j in m:
					oc += other[j]
				cap = (r[0] - oc / m).normalized()
				if cap.length_squared() < 0.5:
					cap = Vector3.UP
				elif absf(cap.dot((other[1] - other[0]).normalized())) > 0.7:
					cap = out if out != Vector3.ZERO else cap
			for jj in cols:
				var j := jj % m if closed else jj
				var du: Vector3
				if closed:
					du = r[(j + 1) % m] - r[(j - 1 + m) % m]
				else:
					du = r[mini(j + 1, m - 1)] - r[maxi(j - 1, 0)]
				var dv := ru[j] - rd[j]
				var nn: Vector3
				if flat:
					nn = cap
				else:
					nn = du.cross(dv) * sgn
					var l := nn.length()
					nn = nn / l if l > 1e-12 else (mid[j] - mid[(j + m / 2) % m]).normalized()
				var t := (du - nn * nn.dot(du))
				var tl := t.length()
				t = t / tl if tl > 1e-9 else (Vector3.RIGHT if absf(nn.x) < 0.9 else Vector3.UP).cross(nn).normalized()
				if paint.is_valid():
					paint.call(r[j], i, j)
				if skin.is_valid():
					skin.call(r[j], i, j)
				vert(r[j], nn, t, sgn, uv0 + Vector2(wide * jj / maxf(cols - 1, 1), len_v[i]))
		for level in 3:
			if level == 0 and not l0:
				continue
			var spec: Array = [1, 1] if level == 0 else (l1 if level == 1 else l2)
			if spec.is_empty():
				continue
			_quads(level, first, nr, cols, int(spec[0]), spec[1], sgn > 0.0)
		return first

	func _quads(level: int, first: int, nr: int, cols: int, cs: int, rs: Variant, flip: bool) -> void:
		var R := PackedInt32Array()
		if rs is Array:
			for q: int in rs:
				if q < nr - 1:
					R.append(q)
			R.append(nr - 1)
		else:
			var st := int(rs)
			for i in range(0, nr, st):
				R.append(i)
			if R[R.size() - 1] != nr - 1:
				if nr - 1 - R[R.size() - 1] <= st / 2 and R.size() > 2:
					R[R.size() - 1] = nr - 1
				else:
					R.append(nr - 1)
		var C := PackedInt32Array()
		for j in range(0, cols, cs):
			C.append(j)
		if C[C.size() - 1] != cols - 1:
			C.append(cols - 1)
		var o := ix[level]
		for i in R.size() - 1:
			var a := first + R[i] * cols
			var d := first + R[i + 1] * cols
			for j in C.size() - 1:
				var p := a + C[j]
				var q := a + C[j + 1]
				var r := d + C[j + 1]
				var s := d + C[j]
				if hole.is_valid() and hole.call(v[p]) and hole.call(v[q]) and hole.call(v[r]) and hole.call(v[s]):
					continue
				if v[p].distance_squared_to(v[q]) > 1e-12:
					if flip:
						o.append(p)
						o.append(r)
						o.append(q)
					else:
						o.append(p)
						o.append(q)
						o.append(r)
				if v[r].distance_squared_to(v[s]) > 1e-12:
					if flip:
						o.append(p)
						o.append(s)
						o.append(r)
					else:
						o.append(p)
						o.append(r)
						o.append(s)
		ix[level] = o

	# ---------------------------------------------------------------- shapes made of sheets
	## A soft-edged pad: a rounded rectangle w x h in the frame's XY plane, standing out d along +Z. No back.
	## puff: how much its face bulges. taper: how much narrower the bottom is.
	func pad(at: Transform3D, w: float, h: float, d: float, r := 0.01, puff := 0.12, taper := 0.0, seg := 3) -> void:
		var keep := xf
		xf = xf * at
		r = minf(r, minf(w, h) * 0.49)
		var rows := []
		var e := minf(d * 0.55, r)
		for L: Vector2 in [Vector2(0.0, 0.0), Vector2(d - e, 0.0), Vector2(d - e * 0.32, e * 0.30), Vector2(d, e)]:
			rows.append(_round(w, h, r, L.y, L.x, seg, taper))
		var pf := d * (1.0 + puff)
		if seg > 2:
			var inner := PackedVector3Array()
			for q: Vector3 in rows[3]:
				inner.append(Vector3(q.x * 0.50, q.y * 0.58, pf))
			rows.append(inner)
		else:
			rows.remove_at(2)
		var tip := PackedVector3Array()
		tip.resize((rows[0] as PackedVector3Array).size())
		tip.fill(Vector3(0, 0, pf + d * puff * 0.15))
		rows.append(tip)
		grid(rows, true, Vector3.BACK)
		xf = keep

	func _round(w: float, h: float, r: float, inset: float, z: float, seg: int, taper: float) -> PackedVector3Array:
		var o := PackedVector3Array()
		var a := w * 0.5 - r
		var bb := h * 0.5 - r
		var rr := maxf(r - inset, 0.0004)
		for q in 4:
			var sx: float = [1.0, -1.0, -1.0, 1.0][q]
			var sy: float = [1.0, 1.0, -1.0, -1.0][q]
			for k in seg:
				var t := PI * 0.5 * (q + float(k) / maxf(seg - 1, 1))
				var p := Vector3(sx * a + cos(t) * rr, sy * bb + sin(t) * rr, z)
				p.x *= 1.0 - taper * (0.5 - p.y / h)
				o.append(p)
		return o

	## A flat strap with soft edges along a path; ups = which way its outside faces at each point.
	func strap(path: PackedVector3Array, ups: PackedVector3Array, w: float, th := 0.0022, thin := false, shut := false) -> void:
		var rows := []
		var m := path.size()
		for i in m:
			var t := (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
			var up := ups[mini(i, ups.size() - 1)]
			var s := t.cross(up).normalized()
			up = s.cross(t)
			var p := path[i]
			rows.append(PackedVector3Array([p - s * w * 0.5, p + up * th * 1.1, p + s * w * 0.5]) if thin else PackedVector3Array([p - s * w * 0.5, p - s * w * 0.46 + up * th, p + up * th * 1.12, p + s * w * 0.46 + up * th, p + s * w * 0.5]))
		if shut:                                   # with an underside
			grid(rows, true)
		else:
			grid(rows, false, _mean(ups))

	func _mean(a: PackedVector3Array) -> Vector3:
		var s := Vector3.ZERO
		for q in a:
			s += q
		return s.normalized() if s.length_squared() > 1e-6 else (a[0] if a.size() > 0 else Vector3.UP)

	## A round cord or tube along a path, closed at both ends. rad: one radius, or one per point.
	func cord(path: PackedVector3Array, rad: Variant, sides := 6, caps := true) -> void:
		var rows := []
		var m := path.size()
		var side := Vector3.ZERO
		for i in m:
			var t := (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
			side = (side - t * side.dot(t)).normalized()
			var up := side.cross(t)
			var r: float = rad if rad is float else float(rad[i])
			var ring := PackedVector3Array()
			for k in sides:
				var a := TAU * k / sides
				ring.append(path[i] + (side * cos(a) + up * sin(a)) * r)
			if caps and i == 0:
				rows.append(_dot(path[i] - t * r * 0.6, sides))
			rows.append(ring)
			if caps and i == m - 1:
				rows.append(_dot(path[i] + t * r * 0.6, sides))
		grid(rows, true)

	func _dot(p: Vector3, k: int) -> PackedVector3Array:
		var o := PackedVector3Array()
		o.resize(k)
		o.fill(p)
		return o

	## Turn a profile of (radius, height) round the local +Y axis at a frame.
	func turn(at: Transform3D, prof: Array, sides := 12, squash := Vector2.ONE) -> void:
		var keep := xf
		xf = xf * at
		var rows := []
		for q: Vector2 in prof:
			var ring := PackedVector3Array()
			for k in sides:
				var a := TAU * k / sides
				ring.append(Vector3(cos(a) * q.x * squash.x, q.y, sin(a) * q.x * squash.y))
			rows.append(ring)
		grid(rows, true)
		xf = keep

	func ball(cen: Vector3, r: Vector3, sides := 10, rings := 6) -> void:
		var prof := []
		for i in rings + 1:
			var a := -PI * 0.5 + PI * i / rings
			prof.append(Vector2(cos(a) if i > 0 and i < rings else 0.0, sin(a)))
		turn(Transform3D(Basis.from_scale(r), cen), prof, sides)

	# ---------------------------------------------------------------- copies
	## The other side of the body: everything from point `from` on again, mirrored left-right. swap: bone -> bone.
	func mirror(from: int, ix0: Array, swap: PackedInt32Array) -> void:
		var m := v.size()
		var add := m - from
		for i in range(from, m):
			var p := v[i]
			var q := n[i]
			v.append(Vector3(-p.x, p.y, p.z))
			n.append(Vector3(-q.x, q.y, q.z))
		for i in range(from, m):
			tg.append(-tg[i * 4])
			tg.append(tg[i * 4 + 1])
			tg.append(tg[i * 4 + 2])
			tg.append(-tg[i * 4 + 3])
		c.append_array(c.slice(from, m))
		x.append_array(x.slice(from * 4, m * 4))
		for i in range(from, m):
			uv.append(uv[i] + Vector2(0.37, 0.21))          # the same cut, another piece of cloth
		for i in range(from * 4, m * 4):
			bn.append(swap[bn[i]])
		bw.append_array(bw.slice(from * 4, m * 4))
		for level in 3:
			var o := ix[level]
			for i in range(int(ix0[level]), o.size(), 3):
				o.append(o[i] + add)
				o.append(o[i + 2] + add)
				o.append(o[i + 1] + add)
			ix[level] = o

	func mark() -> Array:
		return [ix[0].size(), ix[1].size(), ix[2].size()]

	## Everything of another buffer, added at the end.
	func join(o: Buf) -> void:
		var at := v.size()
		v.append_array(o.v)
		n.append_array(o.n)
		tg.append_array(o.tg)
		c.append_array(o.c)
		x.append_array(o.x)
		uv.append_array(o.uv)
		bn.append_array(o.bn)
		bw.append_array(o.bw)
		for level in 3:
			var src := o.ix[level]
			var dst := ix[level]
			var k := dst.size()
			dst.resize(k + src.size())
			for i in src.size():
				dst[k + i] = src[i] + at
			ix[level] = dst

	# ---------------------------------------------------------------- shade
	## Soft dark places where things meet (under pouches, in the armpits, below the helmet's rim), worked out once from
	## which small cubes of space the surface runs through.
	func bake(cell := 0.018, deep := 0.62) -> void:
		var box := AABB(v[0], Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		box = box.grow(cell * 9.0)
		var nx := int(box.size.x / cell) + 1
		var ny := int(box.size.y / cell) + 1
		var nz := int(box.size.z / cell) + 1
		var full := PackedByteArray()
		full.resize(nx * ny * nz)
		var inv := 1.0 / cell
		var o := box.position
		var t := ix[0]
		for i in range(0, t.size(), 3):
			var a := v[t[i]]
			var d := v[t[i + 1]]
			var e := v[t[i + 2]]
			var big := maxf(a.distance_squared_to(d), a.distance_squared_to(e))
			var k := 1 if big < cell * cell * 2.0 else (2 if big < cell * cell * 9.0 else 4)
			for g in k:
				for h in k - g:
					var q := a + (d - a) * ((g + 0.33) / k) + (e - a) * ((h + 0.33) / k) - o
					full[(int(q.z * inv) * ny + int(q.y * inv)) * nx + int(q.x * inv)] = 1
		var reach := [1.9 * cell, 3.4 * cell, 6.0 * cell]
		for i in v.size():
			var p := v[i] - o
			var nn := n[i]
			var s := Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])
			var w := nn.cross(s)
			var hit := 0.0
			for dir: Vector3 in [nn, (nn + s * 0.8) * 0.78, (nn - s * 0.8) * 0.78, (nn + w * 0.8) * 0.78, (nn - w * 0.8) * 0.78]:
				for k in 3:
					var q: Vector3 = (p + dir * float(reach[k])) * inv
					if full[(int(q.z) * ny + int(q.y)) * nx + int(q.x)] == 1:
						hit += 1.0 - 0.28 * k
						break
			var cc := c[i]
			cc.a *= 1.0 - deep * minf(hit / 5.0, 1.0)
			c[i] = cc

	## lift: how far over the ground it's worn (things high up aren't dusty).
	func finish(name_: String, detail: Array, lift := 0.0) -> ArrayMesh:
		var m := ArrayMesh.new()
		var rest := v
		if lift != 0.0:
			rest = v.duplicate()
			for i in rest.size():
				rest[i].y += lift
		surface(m, rest, detail[0], detail[1])
		m.resource_name = name_
		m.set_meta("tris", [tris(0), tris(1), tris(2)])
		return m

	func surface(mesh: ArrayMesh, rest: PackedVector3Array, edge1: float, edge2: float) -> void:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = tg
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_CUSTOM0] = x
		var rp := PackedFloat32Array()
		rp.resize(rest.size() * 3)
		for i in rest.size():
			var p := rest[i]
			rp[i * 3] = p.x
			rp[i * 3 + 1] = p.y
			rp[i * 3 + 2] = p.z
		arr[Mesh.ARRAY_CUSTOM1] = rp
		arr[Mesh.ARRAY_BONES] = bn
		arr[Mesh.ARRAY_WEIGHTS] = bw
		arr[Mesh.ARRAY_INDEX] = ix[0]
		var lod := {}
		if ix[1].size() > 0:
			lod[edge1] = ix[1]
		if ix[2].size() > 0:
			lod[edge2] = ix[2]
		var shapes := []
		if not morphs.is_empty():
			mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
			for q: Array in morphs:
				mesh.add_blend_shape(q[0])
				var s := []
				s.resize(Mesh.ARRAY_MAX)
				var vv := v.duplicate()
				var nn := n.duplicate()
				var tt := tg.duplicate()
				var at: int = q[1]
				var mv: PackedVector3Array = q[2]
				var mn: PackedVector3Array = q[3]
				var mt: PackedFloat32Array = q[4]
				for i in mv.size():
					vv[at + i] = mv[i]
					nn[at + i] = mn[i]
				for i in mt.size():
					tt[at * 4 + i] = mt[i]
				s[Mesh.ARRAY_VERTEX] = vv
				s[Mesh.ARRAY_NORMAL] = nn
				s[Mesh.ARRAY_TANGENT] = tt
				shapes.append(s)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes, lod,
			(Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
