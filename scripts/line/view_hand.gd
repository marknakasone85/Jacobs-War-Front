extends RefCounted
## The gloved hands and sleeves for the first-person view (viewmodel.gd), made in code.
## The glove is one smooth skin: finger bones, palm muscles and wrist are described as soft shapes that melt into
## each other (a distance field), and the surface is pulled out of that once, in a half-closed hand. Rubber guards,
## strap and sleeve are laid on top of it. Then it's bent by bones: three a finger, plus one between each pair that
## turns half as far, so the knuckles stay round when the hand closes.
##   var arm := Hand.new(left);  add_child(arm.sk)
##   arm.set_fingers(pose);  arm.place(hand_transform, shoulder, pole)
## Hand space (right hand): the wrist is the origin, the fingers point to -Z, the back of the hand is +Y, the thumb is
## at -X. The left hand is the mirror image. A pose is 21 numbers: bend, bend, bend, spread for each finger from the
## index to the little one, then the thumb: across, out, bend, bend, twist.

const Mats := preload("res://scripts/line/view_mats.gd")
const K := preload("res://scripts/battle/models_mats.gd")

const UPPER := 0.29
const FORE := 0.27
const CELL := 0.0036
const POSE_N := 21
## The coloured band round the forearm: from, to (metres from the wrist).
const BAND0 := 0.1165
const BAND1 := 0.1405

## Fingers: knuckle, turn to the side, the three bone lengths, thickness at the knuckle, two joints and tip (gloved).
const F_POS := [Vector3(-0.0285, 0.0025, -0.0890), Vector3(-0.0085, 0.0050, -0.0935), Vector3(0.0115, 0.0030, -0.0880), Vector3(0.0300, -0.0020, -0.0785)]
const F_YAW := [0.07, 0.015, -0.05, -0.12]
const F_LEN := [[0.0430, 0.0255, 0.0215], [0.0475, 0.0290, 0.0225], [0.0440, 0.0275, 0.0220], [0.0345, 0.0205, 0.0190]]
const F_RAD := [[0.0110, 0.0102, 0.0095, 0.0081], [0.0113, 0.0104, 0.0097, 0.0082], [0.0108, 0.0099, 0.0093, 0.0079], [0.0097, 0.0088, 0.0082, 0.0070]]
const T_POS := Vector3(-0.0190, -0.0100, -0.0180)
const T_DIR := Vector3(-0.62, -0.26, -0.74)
const T_BACK := Vector3(-0.62, 0.78, 0.0)
const T_LEN := [0.0450, 0.0340, 0.0265]
const T_RAD := [0.0140, 0.0122, 0.0113, 0.0094]
## The half-closed pose the skin is made in.
const REST := [0.30, 0.52, 0.34, 0.075, 0.43, 0.60, 0.36, 0.02, 0.55, 0.62, 0.36, -0.05, 0.64, 0.60, 0.36, -0.10, 0.22, 0.0, 0.22, 0.25, 0.0]

## "blue" = our squad in the harbour town (the soldiers' "desert" cloth). Any other camouflage of models_mats.gd works
## too: setup("woodland") gives our gloves and blue bands with that cloth.
const LOOKS := {
	"blue": {"camo": "desert", "dim": 0.62, "knit": Color(0.27, 0.275, 0.235), "palm": Color(0.215, 0.175, 0.135), "guard": Color(0.075, 0.078, 0.08), "accent": Color(0.12, 0.25, 0.52), "strap": Color(0.13, 0.13, 0.125)},
	"scorn": {"camo": "black", "knit": Color(0.10, 0.10, 0.105), "palm": Color(0.07, 0.068, 0.066), "guard": Color(0.05, 0.05, 0.052), "accent": Color(0.42, 0.08, 0.06), "strap": Color(0.06, 0.06, 0.06)},
}

enum {B_UPPER, B_ELBOW, B_FORE, B_MID, B_END, B_WRIST, B_HAND, B_FINGERS}

static var _meshes := {}
static var _rest_fk := []
static var _skin: Skin

var left := false
var sk: Skeleton3D
var pose := PackedFloat32Array()
var wrist := Transform3D.IDENTITY       # the end of the forearm: a watch sits here
var _mi: MeshInstance3D
var _last := PackedFloat32Array()


# ================================================================= bones
static func finger_base(f: int) -> Basis:
	if f < 4:
		return Basis(Vector3.UP, F_YAW[f])
	var z := -(T_DIR as Vector3).normalized()
	var y := (T_BACK - z * T_BACK.dot(z)).normalized()
	return Basis(y.cross(z), y, z)


static func rest_pose() -> PackedFloat32Array:
	return PackedFloat32Array(REST)


## Where a finger's joints are (right hand, hand space): [3 bases, 3 joint positions, tip position].
static func fk(ps: PackedFloat32Array, f: int) -> Array:
	var b := finger_base(f)
	var o: Vector3 = F_POS[f] if f < 4 else T_POS
	var ln: Array = F_LEN[f] if f < 4 else T_LEN
	var bases: Array[Basis] = []
	var pos := PackedVector3Array()
	if f < 4:
		var i := f * 4
		b = Basis(Vector3.UP, ps[i + 3]) * b * Basis(Vector3.RIGHT, -ps[i])
		bases.append(b)
		pos.append(o)
		for j in 2:
			o -= b.z * float(ln[j])
			b = b * Basis(Vector3.RIGHT, -ps[i + 1 + j])
			bases.append(b)
			pos.append(o)
	else:
		b = b * Basis(Vector3.RIGHT, -ps[16]) * Basis(Vector3.UP, ps[17]) * Basis(Vector3.BACK, ps[20])
		bases.append(b)
		pos.append(o)
		for j in 2:
			o -= b.z * float(ln[j])
			b = b * Basis(Vector3.RIGHT, -ps[18 + j])
			bases.append(b)
			pos.append(o)
	return [bases, pos, o - b.z * float(ln[2])]


## Where the joints are in the pose the skin was made in.
static func rests() -> Array:
	if _rest_fk.is_empty():
		var r := rest_pose()
		for f in 5:
			_rest_fk.append(fk(r, f))
	return _rest_fk


# ================================================================= the glove's shape (a distance field)
## Capsules with two radii: a, b, ra, rb, group (0 palm, 1-4 fingers, 5 thumb), bone segment.
class Field extends RefCounted:
	var a := PackedVector3Array()
	var ab := PackedVector3Array()
	var il := PackedFloat32Array()
	var ra := PackedFloat32Array()
	var rd := PackedFloat32Array()
	var g := PackedInt32Array()
	var seg := PackedInt32Array()
	var all := PackedInt32Array()
	const K_PALM := 0.013
	const K_FINGER := 0.0035
	const K_ROOT := 0.0075

	func add(p: Vector3, q: Vector3, r0: float, r1: float, group: int, s := 0) -> void:
		all.append(a.size())
		a.append(p)
		ab.append(q - p)
		il.append(1.0 / maxf((q - p).length_squared(), 1e-10))
		ra.append(r0)
		rd.append(r1 - r0)
		g.append(group)
		seg.append(s)

	func prim(i: int, p: Vector3) -> float:
		var pa := p - a[i]
		var t := clampf(pa.dot(ab[i]) * il[i], 0.0, 1.0)
		return (pa - ab[i] * t).length() - ra[i] - rd[i] * t

	func eval(p: Vector3, list: PackedInt32Array) -> float:
		var palm := 1.0
		var d := 1.0
		var cur := -1
		var fd := 1.0
		for i in list:
			var gi := g[i]
			var pa := p - a[i]
			var t := clampf(pa.dot(ab[i]) * il[i], 0.0, 1.0)
			var e := (pa - ab[i] * t).length() - ra[i] - rd[i] * t
			if gi == 0:
				var h := maxf(K_PALM - absf(palm - e), 0.0)
				palm = minf(palm, e) - h * h * (0.25 / K_PALM)
			elif gi == cur:
				var h := maxf(K_FINGER - absf(fd - e), 0.0)
				fd = minf(fd, e) - h * h * (0.25 / K_FINGER)
			else:
				if cur >= 0:
					d = minf(d, _root(palm, fd, cur))
				cur = gi
				fd = e
		if cur >= 0:
			d = minf(d, _root(palm, fd, cur))
		else:
			d = palm
		return d

	func _root(palm: float, fd: float, grp: int) -> float:
		var kk := K_PALM if grp == 5 else K_ROOT
		var h := maxf(kk - absf(palm - fd), 0.0)
		return minf(palm, fd) - h * h * (0.25 / kk)

	func only(group: int) -> PackedInt32Array:
		var o := PackedInt32Array()
		for i in all:
			if g[i] == group:
				o.append(i)
		return o

	## Walk from o along dir (inwards) to the surface of the shapes in list.
	func trace(o: Vector3, dir: Vector3, list: PackedInt32Array) -> Vector3:
		var p := o
		for i in 14:
			var d := eval(p, list)
			p += dir * d * 0.95
			if absf(d) < 0.00012:
				break
		return p


static func _field() -> Field:
	var fl := Field.new()
	# palm: one bone to every knuckle, the ball of the thumb, the heel, the pad under the knuckles, the web
	var wr := [Vector3(-0.0125, 0.000, -0.004), Vector3(-0.0045, 0.002, -0.002), Vector3(0.0045, 0.001, -0.002), Vector3(0.0125, -0.001, -0.004)]
	for i in 4:
		fl.add(wr[i], F_POS[i], 0.0130, 0.0116 - 0.0008 * float(i == 3), 0, i)
	fl.add(Vector3(-0.0130, -0.0115, -0.0140), Vector3(-0.0330, -0.0150, -0.0560), 0.0150, 0.0118, 0, 4)
	fl.add(Vector3(0.0160, -0.0095, -0.0100), Vector3(0.0285, -0.0090, -0.0620), 0.0135, 0.0110, 0, 5)
	fl.add(Vector3(-0.0250, -0.0055, -0.0800), Vector3(0.0280, -0.0085, -0.0680), 0.0095, 0.0090, 0, 6)
	fl.add(Vector3(-0.0290, -0.0055, -0.0500), Vector3(-0.0295, -0.0030, -0.0760), 0.0098, 0.0098, 0, 7)
	fl.add(Vector3(-0.0110, 0.0, 0.002), Vector3(-0.0100, 0.0, 0.075), 0.0185, 0.0195, 0, 8)
	fl.add(Vector3(0.0110, 0.0, 0.002), Vector3(0.0100, 0.0, 0.075), 0.0180, 0.0195, 0, 9)
	var rest := rests()
	for f in 5:
		var pos: PackedVector3Array = rest[f][1]
		var rr: Array = F_RAD[f] if f < 4 else T_RAD
		var pts := [pos[0], pos[1], pos[2], rest[f][2]]
		for j in 3:
			fl.add(pts[j], pts[j + 1], rr[j], rr[j + 1], f + 1, j)
		# knuckles and joints stand out a little on the back; the finger pads are full underneath
		var bs: Array[Basis] = rest[f][0]
		if f < 4:
			var up := (bs[0].y + Vector3.UP).normalized()
			fl.add(pos[0] + up * 0.0024, pos[0] + up * 0.0025, rr[0] - 0.0006, rr[0] - 0.0006, f + 1, 0)
			fl.add(pos[1] + (bs[0].y + bs[1].y) * 0.0006, pos[1] + bs[1].y * 0.0013, rr[1], rr[1], f + 1, 1)
		var tip: Vector3 = rest[f][2]
		fl.add(tip + bs[2].z * 0.007 - bs[2].y * 0.0012, tip - bs[2].y * 0.0008, rr[3] + 0.0006, rr[3] - 0.0004, f + 1, 2)
	return fl


# ================================================================= the mesh
class Buf extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var x := PackedByteArray()
	var rp := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bn := PackedInt32Array()
	var bw := PackedFloat32Array()
	var ix := PackedInt32Array()

	func vert(p: Vector3, nr: Vector3, col: Color, rough: float, kind: float, joint: float, t: Vector2, bones: PackedInt32Array, w: PackedFloat32Array, tip := 0.0, finger := 0) -> int:
		v.append(p)
		n.append(nr)
		c.append(col)
		x.append(int(clampf(rough, 0.0, 1.0) * 255.0))
		x.append(int(clampf(kind, 0.0, 1.0) * 255.0))
		x.append(int(clampf(joint, 0.0, 1.0) * 255.0))
		x.append(int(clampf(tip, 0.0, 1.0) * 255.0))
		rp.append(p.x)
		rp.append(p.y)
		rp.append(p.z)
		rp.append(float(finger))
		uv.append(t)
		uv2.append(Vector2(nr.x, nr.y))
		for k in 4:
			bn.append(bones[k] if k < bones.size() else 0)
			bw.append(w[k] if k < w.size() else 0.0)
		return v.size() - 1

	## A triangle turned to face out (Godot draws clockwise triangles).
	func tri(a: int, b: int, d: int) -> void:
		var g := (v[b] - v[a]).cross(v[d] - v[a])
		if g.dot(n[a] + n[b] + n[d]) > 0.0:
			ix.append(a)
			ix.append(d)
			ix.append(b)
		else:
			ix.append(a)
			ix.append(b)
			ix.append(d)

	func mirror() -> Buf:
		var o := Buf.new()
		o.v = v.duplicate()
		o.n = n.duplicate()
		for i in v.size():
			o.v[i].x = -v[i].x
			o.n[i].x = -n[i].x
		o.c = c
		o.x = x
		o.rp = rp
		o.uv = uv
		o.uv2 = uv2
		o.bn = bn
		o.bw = bw
		o.ix = ix.duplicate()
		for i in range(0, ix.size(), 3):
			o.ix[i + 1] = ix[i + 2]
			o.ix[i + 2] = ix[i + 1]
		return o

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_CUSTOM0] = x
		arr[Mesh.ARRAY_CUSTOM1] = rp
		arr[Mesh.ARRAY_BONES] = bn
		arr[Mesh.ARRAY_WEIGHTS] = bw
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		m.set_meta("tris", ix.size() / 3)
		return m


static func look_of(look: String) -> Dictionary:
	var d: Dictionary = (LOOKS.get(look, LOOKS["blue"]) as Dictionary).duplicate()
	if not LOOKS.has(look) and K.CAMOS.has(look):
		d["camo"] = look
	return d


## [right mesh, left mesh] for a look; made once.
static func meshes(look: String) -> Array:
	var lk := look_of(look)
	if not LOOKS.has(look):
		look = "blue"              # (only the cloth's pattern differs, and that's in the material)
	if _meshes.has(look):
		return _meshes[look]
	var fl := _field()
	var b := Buf.new()
	_skin_glove(b, fl, lk)
	_guards(b, fl, lk)
	_sleeve(b, lk)
	var out := [b.commit(), b.mirror().commit()]
	_meshes[look] = out
	return out


## Pull the glove's surface out of the field: sample it on a grid near the surface only, put one point in every
## cell the surface runs through, and join them up (surface nets).
static func _skin_glove(b: Buf, fl: Field, lk: Dictionary) -> void:
	const B := 4
	var lo := Vector3(-0.100, -0.092, -0.176)
	var hi := Vector3(0.058, 0.034, 0.041)
	var bx := int(ceilf((hi.x - lo.x) / (CELL * B)))
	var by := int(ceilf((hi.y - lo.y) / (CELL * B)))
	var bz := int(ceilf((hi.z - lo.z) / (CELL * B)))
	var nx := bx * B
	var ny := by * B
	var nz := bz * B
	var d := PackedFloat32Array()
	d.resize(nx * ny * nz)
	d.fill(0.01)
	var half := CELL * B * 0.5
	var diag := half * sqrt(3.0)
	# 1: which blocks of the grid does the surface run through, and which shapes matter there?
	var rows := []
	rows.resize(by * bz)
	var find := func(q: int) -> void:
		var o := []
		for i in bx:
			var cen := lo + Vector3(i * B + B * 0.5 - 0.5, (q % by) * B + B * 0.5 - 0.5, (q / by) * B + B * 0.5 - 0.5) * CELL
			var dc := fl.eval(cen, fl.all)
			if absf(dc) < diag + CELL * 2.0:
				var list := PackedInt32Array()
				var lim := maxf(dc, 0.0) + diag * 2.0 + 0.013
				for w in fl.all:
					if fl.prim(w, cen) < lim:
						list.append(w)
				o.append([i, q % by, q / by, list])
			elif dc < 0.0:
				o.append([i, q % by, q / by])
		rows[q] = o
	for q in rows.size():          # (every call reads the whole list: on many cores they'd only wait for each other)
		find.call(q)
	var blocks: Array = []
	for row: Array in rows:
		for bl: Array in row:
			if bl.size() == 4:
				blocks.append(bl)
				continue
			for kk in B:
				for jj in B:
					for ii in B:
						d[((int(bl[2]) * B + kk) * ny + int(bl[1]) * B + jj) * nx + int(bl[0]) * B + ii] = -0.01
	# 2: sample those blocks
	var res := []
	res.resize(blocks.size())
	var sample := func(q: int) -> void:
		var bl: Array = blocks[q]
		var list: PackedInt32Array = bl[3]
		var o := PackedFloat32Array()
		o.resize(B * B * B)
		var base := lo + Vector3(bl[0] * B, bl[1] * B, bl[2] * B) * CELL
		var w := 0
		for kk in B:
			for jj in B:
				for ii in B:
					o[w] = fl.eval(base + Vector3(ii, jj, kk) * CELL, list)
					w += 1
		res[q] = o
	_spread(sample, blocks.size())
	for q in blocks.size():
		var bl: Array = blocks[q]
		var o: PackedFloat32Array = res[q]
		var w := 0
		for kk in B:
			for jj in B:
				var at := ((int(bl[2]) * B + kk) * ny + int(bl[1]) * B + jj) * nx + int(bl[0]) * B
				for ii in B:
					d[at + ii] = o[w]
					w += 1
	# 3: one point per crossed cell
	var id := PackedInt32Array()
	id.resize(nx * ny * nz)
	id.fill(-1)
	var sx := 1
	var sy := nx
	var sz := nx * ny
	var knit: Color = lk["knit"]
	var rest := rests()
	var pts := []
	pts.resize(blocks.size())
	var cells := func(q: int) -> void:
		var bl: Array = blocks[q]
		var list: PackedInt32Array = bl[3]
		var o := []
		for kk in B:
			var z: int = bl[2] * B + kk
			if z >= nz - 1:
				continue
			for jj in B:
				var y: int = bl[1] * B + jj
				if y >= ny - 1:
					continue
				for ii in B:
					var xx: int = bl[0] * B + ii
					if xx >= nx - 1:
						continue
					var at := (z * ny + y) * nx + xx
					var v0 := d[at]
					var v1 := d[at + sx]
					var v2 := d[at + sy]
					var v3 := d[at + sx + sy]
					var v4 := d[at + sz]
					var v5 := d[at + sx + sz]
					var v6 := d[at + sy + sz]
					var v7 := d[at + sx + sy + sz]
					var mn := minf(minf(minf(v0, v1), minf(v2, v3)), minf(minf(v4, v5), minf(v6, v7)))
					if mn >= 0.0:
						continue
					var mx := maxf(maxf(maxf(v0, v1), maxf(v2, v3)), maxf(maxf(v4, v5), maxf(v6, v7)))
					if mx < 0.0:
						continue
					var gr := Vector3(v1 + v3 + v5 + v7 - v0 - v2 - v4 - v6, v2 + v3 + v6 + v7 - v0 - v1 - v4 - v5, v4 + v5 + v6 + v7 - v0 - v1 - v2 - v3) * 0.25
					var mean := (v0 + v1 + v2 + v3 + v4 + v5 + v6 + v7) * 0.125
					var off := gr * (-mean / maxf(gr.length_squared(), 1e-12))
					off = off.clamp(Vector3(-0.6, -0.6, -0.6), Vector3(0.6, 0.6, 0.6))
					var p := lo + (Vector3(xx, y, z) + Vector3(0.5, 0.5, 0.5) + off) * CELL
					var nr := gr.normalized()
					# baked shade: how close the next surface is above this point
					var ao := 1.0
					for st in 2:
						var far := 0.0055 if st == 0 else 0.013
						var qp := ((p + nr * far) - lo) / CELL
						var qi := Vector3i(int(qp.x + 0.5), int(qp.y + 0.5), int(qp.z + 0.5))
						if qi.x >= 0 and qi.y >= 0 and qi.z >= 0 and qi.x < nx and qi.y < ny and qi.z < nz:
							ao = minf(ao, clampf(d[(qi.z * ny + qi.y) * nx + qi.x] / minf(far, 0.01) + 0.12, 0.25, 1.0))
					o.append([at, p, nr, ao, _bind(fl, rest, p, nr, list)])
		pts[q] = o
	_spread(cells, blocks.size())
	for o: Array in pts:
		for e: Array in o:
			var s: Array = e[4]
			id[e[0]] = b.vert(e[1], e[2], Color(knit.r, knit.g, knit.b, e[3]), 0.88, 0.0, s[2], Vector2(s[0], s[1]), s[3], s[4], s[5], s[6])
	for bl: Array in blocks:
		for kk in B:
			var z: int = bl[2] * B + kk
			if z >= nz - 1:
				continue
			for jj in B:
				var y: int = bl[1] * B + jj
				if y >= ny - 1:
					continue
				for ii in B:
					var xx: int = bl[0] * B + ii
					if xx >= nx - 1:
						continue
					var at := (z * ny + y) * nx + xx
					var neg := d[at] < 0.0
					if y > 0 and z > 0 and neg != (d[at + sx] < 0.0):
						_net(b, id[at], id[at - sy], id[at - sy - sz], id[at - sz])
					if xx > 0 and z > 0 and neg != (d[at + sy] < 0.0):
						_net(b, id[at], id[at - sx], id[at - sx - sz], id[at - sz])
					if xx > 0 and y > 0 and neg != (d[at + sz] < 0.0):
						_net(b, id[at], id[at - sx], id[at - sx - sy], id[at - sy])


## Run job(0 .. n - 1) on all the computer's cores.
static func _spread(job: Callable, n: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, n, -1, true, "gloves"))


static func _net(b: Buf, i: int, j: int, k: int, l: int) -> void:
	if i < 0 or j < 0 or k < 0 or l < 0:
		return
	b.tri(i, j, k)
	b.tri(i, k, l)


## Which bones carry a point of the glove: [distance along the finger, -1 palm .. 1 back, near a joint, bones, weights,
## near the fingertip, which finger (0 = the palm)].
static func _bind(fl: Field, rest: Array, p: Vector3, nr: Vector3, list: PackedInt32Array) -> Array:
	var best := 1.0
	var bi := -1
	var palm := 1.0
	var two := 1.0                 # the nearest other finger
	for i in list:
		var e := fl.prim(i, p)
		if fl.g[i] == 0:
			palm = minf(palm, e)
		elif e < best:
			if bi >= 0 and fl.g[bi] != fl.g[i]:
				two = best
			best = e
			bi = i
		elif fl.g[i] != fl.g[bi]:
			two = minf(two, e)
	var side := nr.y
	if bi < 0 or palm < best - 0.006:
		# palm and wrist
		if p.z > -0.022:
			var t := smoothstep(-0.022, 0.016, p.z)
			var bones := PackedInt32Array([B_HAND, B_WRIST, B_END])
			var w := PackedFloat32Array([maxf(1.0 - 2.0 * t, 0.0), 1.0 - absf(2.0 * t - 1.0), maxf(2.0 * t - 1.0, 0.0)])
			return [p.z, side, 0.0, bones, w, 0.0, 0]
		return [p.z, side, 0.0, PackedInt32Array([B_HAND]), PackedFloat32Array([1.0]), 0.45 * smoothstep(-0.050, -0.074, p.z), 0]
	var f := fl.g[bi] - 1
	var pos: PackedVector3Array = rest[f][1]
	var bs: Array[Basis] = rest[f][0]
	var pts := [pos[0], pos[1], pos[2], rest[f][2]]
	var ln: Array = F_LEN[f] if f < 4 else T_LEN
	var rr: Array = F_RAD[f] if f < 4 else T_RAD
	# distance along the finger, from the nearest of its three bones
	var s := 0.0
	var bd := 1.0
	var run := 0.0
	var sg := 0
	for j in 3:
		var ax: Vector3 = pts[j + 1] - pts[j]
		var t: float = (p - pts[j]).dot(ax) / ax.length_squared()
		var tc := clampf(t, 0.0, 1.0)
		var e := (p - (pts[j] as Vector3) - ax * tc).length()
		if e < bd - 0.0001:
			bd = e
			sg = j
			s = run + (t if (j == 0 and t < 0.0) or (j == 2 and t > 1.0) else tc) * float(ln[j])
		run += float(ln[j])
	var chain := PackedInt32Array([B_HAND])
	for j in 6:
		chain.append(B_FINGERS + f * 6 + j)
	var at := 0.0
	var prev := 0
	var bones := PackedInt32Array()
	var w := PackedFloat32Array()
	var near := 0.0
	var ribbed := 1.0
	for j in 3:
		var wd := float(rr[j]) * (1.15 if j > 0 else 1.25)
		if f == 4 and j == 0:
			wd = 0.020
		var u := (s - at) / wd
		if u < -1.0:
			break
		if u <= 1.0:
			near = 1.0 - absf(u)
			ribbed = 0.0 if f == 4 and j == 0 else 1.0          # (no ribbed panel at the root of the thumb)
			bones = PackedInt32Array([chain[1 + j * 2], chain[prev] if u < 0.0 else chain[2 + j * 2]])
			w = PackedFloat32Array([near, 1.0 - near])
			break
		prev = 2 + j * 2
		at += float(ln[j])
	if bones.is_empty():
		bones = PackedInt32Array([chain[prev]])
		w = PackedFloat32Array([1.0])
	# the web between two fingers stays with the hand, or it would be stretched into strings
	var fw := smoothstep(-0.006, 0.0035, palm - best) * lerpf(1.0, smoothstep(0.0, 0.0050, two - best), 1.0 - smoothstep(0.012, 0.024, s))
	side = lerpf(side, nr.dot(bs[sg].y), fw)
	side -= smoothstep(-0.003, 0.006, s - run) * 1.1
	if fw < 0.999:
		for q in w.size():
			w[q] *= fw
		var hi := bones.find(B_HAND)
		if hi >= 0:
			w[hi] += 1.0 - fw
		else:
			bones.append(B_HAND)
			w.append(1.0 - fw)
	return [s, side, near * fw * ribbed, bones, w, smoothstep(run - 0.024, run - 0.004, s), f + 1]


# ---------------------------------------------------------------- guards, strap
## Lay a raised piece on the glove: a grid of rays (u, v from -1 to 1) walks in to the surface and rises by height.
static func _shell(b: Buf, fl: Field, on: PackedInt32Array, us: Array, vs: Array, ray: Callable, height: Callable, col: Color, rough: float, kind: float, bones: PackedInt32Array, w: PackedFloat32Array, loop := false) -> void:
	var nu := us.size()
	var nv := vs.size()
	var pos: Array[PackedVector3Array] = []
	var hs: Array[PackedFloat32Array] = []
	for i in nu:
		var row := PackedVector3Array()
		var hr := PackedFloat32Array()
		for j in nv:
			var r: Array = ray.call(us[i], vs[j])
			var h: float = height.call(us[i], vs[j])
			row.append(fl.trace(r[0], r[1], on) - (r[1] as Vector3) * h)
			hr.append(h)
		pos.append(row)
		hs.append(hr)
	var first := b.v.size()
	for i in nu:
		for j in nv:
			var iu := mini(i + 1, nu - 1)
			var id := maxi(i - 1, 0)
			if loop:
				iu = i + 1 if i < nu - 1 else 1
				id = i - 1 if i > 0 else nu - 2
			var du := pos[iu][j] - pos[id][j]
			var dv := pos[i][mini(j + 1, nv - 1)] - pos[i][maxi(j - 1, 0)]
			var nr := du.cross(dv).normalized()
			var r: Array = ray.call(us[i], vs[j])
			if nr.dot(r[1]) > 0.0:
				nr = -nr
			var ao := clampf(0.45 + hs[i][j] * 420.0, 0.4, 1.0)
			var bb := bones
			var ww := w
			if bones.is_empty():
				var t := smoothstep(-0.022, 0.016, pos[i][j].z)
				bb = PackedInt32Array([B_HAND, B_WRIST, B_END])
				ww = PackedFloat32Array([maxf(1.0 - 2.0 * t, 0.0), 1.0 - absf(2.0 * t - 1.0), maxf(2.0 * t - 1.0, 0.0)])
			b.vert(pos[i][j], nr, Color(col.r, col.g, col.b, ao), rough, kind, 0.0, Vector2(pos[i][j].z, float(us[i]) * 0.5 + 0.5), bb, ww)
	for i in nu - 1:
		for j in nv - 1:
			var q := first + i * nv + j
			b.tri(q, q + nv, q + nv + 1)
			b.tri(q, q + nv + 1, q + 1)


static func _edge(u: float, v: float, soft := 0.16, pw := 5.0) -> float:
	var k := pow(pow(absf(u), pw) + pow(absf(v), pw), 1.0 / pw)
	return smoothstep(1.0, 1.0 - soft, k)


static func _guards(b: Buf, fl: Field, lk: Dictionary) -> void:
	var rest := rests()
	var guard: Color = lk["guard"]
	var us := [-1.0, -0.92, -0.8, -0.42, -0.34, -0.26, 0.18, 0.26, 0.34, 0.8, 0.92, 1.0]
	var vs := [-1.0, -0.88, -0.72, 0.0, 0.72, 0.88, 1.0]
	# a ribbed rubber pad on the back of the first two bones of every finger, and one on the thumb
	for f in 5:
		var bs: Array[Basis] = rest[f][0]
		var ps: PackedVector3Array = rest[f][1]
		var pts := [ps[0], ps[1], ps[2], rest[f][2]]
		var ln: Array = F_LEN[f] if f < 4 else T_LEN
		for j in range(0 if f < 4 else 1, 2):
			var o: Vector3 = pts[j]
			var B := bs[j]
			var a0 := 0.40 if j == 0 else 0.24
			var a1 := 0.86 if j == 0 else 0.84
			var L: float = ln[j]
			var ang := 0.92 if f < 4 else 0.85
			var ray := func(u: float, v: float) -> Array:
				var dirv := B.y * cos(v * ang) + B.x * sin(v * ang)
				var q := o - B.z * L * lerpf(a0, a1, u * 0.5 + 0.5)
				return [q + dirv * 0.026, -dirv]
			var hh := func(u: float, v: float) -> float:
				var e := _edge(u, v, 0.2)
				var rib := 1.0
				for g: float in [-0.34, 0.26]:
					rib = minf(rib, 0.4 + 0.6 * smoothstep(0.0, 0.085, absf(u - g)))
				return lerpf(-0.0007, 0.0017, e) * (rib if e > 0.5 else 1.0)
			_shell(b, fl, fl.only(f + 1), us, vs, ray, hh, guard, 0.55, 0.67, PackedInt32Array([B_FINGERS + f * 6 + j * 2 + 1]), PackedFloat32Array([1.0]))
	# the knuckle guard: one moulded bar with a dome over every knuckle
	var ku := []
	for i in 33:
		ku.append(-1.0 + i / 16.0)
	ku[1] = -0.96
	ku[31] = 0.96
	var kv := [-1.0, -0.92, -0.8, -0.45, 0.0, 0.45, 0.8, 0.92, 1.0]
	var kz := func(xx: float) -> float:
		for i in 3:
			if xx < F_POS[i + 1].x or i == 2:
				var t: float = (xx - F_POS[i].x) / (F_POS[i + 1].x - F_POS[i].x)
				return lerpf(F_POS[i].z, F_POS[i + 1].z, clampf(t, -0.4, 1.35))
		return -0.09
	var kray := func(u: float, v: float) -> Array:
		var xx := 0.0010 + u * 0.0395
		var z: float = kz.call(xx) + 0.0045 + v * 0.0115 * (1.0 - 0.18 * u * u)
		var tilt := Vector3(-0.42 * u * absf(u), -1.0, 0.0).normalized()
		var q := Vector3(xx, 0.0, z) - tilt * 0.03
		return [q, tilt]
	var kh := func(u: float, v: float) -> float:
		var e := _edge(u, v, 0.17, 6.0)
		var xx := 0.0010 + u * 0.0395
		var dome := 0.0
		for i in 4:
			var dx := (xx - (F_POS[i] as Vector3).x) / 0.0078
			dome = maxf(dome, sqrt(maxf(1.0 - dx * dx - v * v * 0.75, 0.0)))
		return lerpf(-0.0008, 0.0014 + 0.0024 * dome, e)
	_shell(b, fl, fl.all, ku, kv, kray, kh, guard, 0.5, 0.67, PackedInt32Array([B_HAND]), PackedFloat32Array([1.0]))
	# a soft panel on the back of the hand
	var pray := func(u: float, v: float) -> Array:
		return [Vector3(0.001 + u * 0.021 * (1.0 + 0.22 * -v), 0.035, -0.043 + v * 0.019), Vector3(0, -1, 0)]
	var ph := func(u: float, v: float) -> float:
		var e := _edge(u, v, 0.14, 7.0)
		var g := minf(smoothstep(0.0, 0.1, absf(v - 0.33)), smoothstep(0.0, 0.1, absf(v + 0.33)))
		return lerpf(-0.0006, 0.0008 + 0.0006 * g, e)
	_shell(b, fl, fl.only(0), kv, [-1.0, -0.94, -0.84, -0.42, -0.33, -0.24, 0.24, 0.33, 0.42, 0.84, 0.94, 1.0], pray, ph, guard.lightened(0.05), 0.75, 0.33, PackedInt32Array([B_HAND]), PackedFloat32Array([1.0]))
	# the strap round the wrist with its tab
	var ring := []
	for i in 25:
		ring.append(-1.0 + i / 12.0)
	var sray := func(u: float, v: float) -> Array:
		var a := u * PI
		var dirv := Vector3(sin(a) * 1.25, cos(a), 0.0).normalized()
		return [Vector3(sin(a) * 0.05, cos(a) * 0.042, 0.017 + v * 0.0105), -dirv]
	var sh := func(_u: float, v: float) -> float:
		return lerpf(-0.0006, 0.0017, smoothstep(1.0, 0.8, absf(v)))
	_shell(b, fl, fl.only(0), ring, [-1.0, -0.9, -0.78, 0.0, 0.78, 0.9, 1.0], sray, sh, lk["strap"], 0.85, 0.13, PackedInt32Array(), PackedFloat32Array(), true)
	var tray := func(u: float, v: float) -> Array:
		return sray.call(0.02 + u * 0.21, v * 0.86)
	var th := func(u: float, v: float) -> float:
		return lerpf(0.0010, 0.0031, _edge(u, v, 0.14, 8.0))
	_shell(b, fl, fl.only(0), us, vs, tray, th, lk["strap"].lightened(0.04), 0.6, 0.67, PackedInt32Array(), PackedFloat32Array())
	var aray := func(u: float, v: float) -> Array:
		return sray.call(-0.215 + u * 0.05, v * 0.86)
	_shell(b, fl, fl.only(0), vs, vs, aray, th, lk["accent"], 0.6, 0.67, PackedInt32Array(), PackedFloat32Array())


# ---------------------------------------------------------------- sleeve
## A combat shirt sleeve: a cuff over the glove, gathered cloth, long slanting folds, deep folds at the elbow.
static func _sleeve(b: Buf, lk: Dictionary) -> void:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = 8
	nz.frequency = 1.0
	nz.fractal_octaves = 2
	const N := 36
	var zs := PackedFloat32Array([0.0465, 0.0300, 0.0286, 0.0290, 0.0310, 0.0345, 0.0380, 0.0560, 0.0590, 0.0604, 0.0618, 0.0650, 0.0690, 0.0735])
	var z := 0.0735
	while z < 0.555:
		z += 0.0075 if z < 0.34 else 0.018
		zs.append(z)
	# our side's colour: a band sewn round the forearm (extra rings at its edges; the shader colours it)
	for e: float in [BAND0 - 0.0014, BAND0 + 0.0006, BAND0 + 0.0030, BAND1 - 0.0030, BAND1 - 0.0006, BAND1 + 0.0014]:
		zs.append(e)
	var inner := zs.slice(0, 14)
	var tail := zs.slice(14)
	tail.sort()
	zs = inner + tail
	var rad := func(s: float) -> Vector2:
		# half width and half height of the arm under the cloth
		var t := clampf((s - 0.03) / 0.15, 0.0, 1.0)
		var w := lerpf(0.0365, 0.0500, smoothstep(0.0, 1.0, t))
		var hh := lerpf(0.0300, 0.0470, smoothstep(0.0, 1.0, t))
		var u := clampf((s - 0.27) / 0.2, 0.0, 1.0)
		return Vector2(w + 0.012 * u, hh + 0.014 * u)
	var folds := func(a: float, s: float) -> float:
		# gathers just above the cuff, then slanting folds, then the elbow's; cloth hangs from the arm
		var ca := cos(a)
		var sa := sin(a)
		var loose := smoothstep(0.0605, 0.085, s)
		var elbow := exp(-pow((s - 0.27) / 0.055, 2.0))
		var gth := sin(a * 11.0 + nz.get_noise_2d(ca * 2.0, sa * 2.0) * 4.0) * 0.0011 * (1.0 - smoothstep(0.061, 0.085, s))
		var q := Vector3(ca * 1.05, sa * 1.05, s * 17.0 + ca * 0.9 + sa * 0.5)
		var f1 := 1.0 - absf(nz.get_noise_3dv(q)) * 2.2
		var f2 := nz.get_noise_3dv(q * 2.1 + Vector3(5, 1, 3))
		var big := nz.get_noise_3dv(Vector3(ca * 0.7, sa * 0.7, s * 6.0 + 9.0))
		# the sewn-on band holds the cloth in
		var held := 1.0 - 0.75 * exp(-pow((s - 0.1285) / 0.016, 2.0))
		return 0.0042 * smoothstep(0.0605, 0.075, s) + gth + held * loose * (0.0040 * maxf(f1, 0.0) + 0.0016 * f2 + 0.0040 * big) \
			+ elbow * 0.0045 * sin(s * 230.0 + sa * 2.5 + nz.get_noise_2d(ca * 3.0, sa * 3.0) * 3.0) + loose * held * 0.0055 * maxf(-sa, 0.0)
	var rows: Array[PackedVector3Array] = []
	for k in zs.size():
		var s := zs[k]
		var r: Vector2 = rad.call(s)
		var row := PackedVector3Array()
		var cuff := 1.0 - smoothstep(0.0590, 0.0612, s)
		for j in N:
			var a := TAU * j / N
			var ca := cos(a)
			var sa := sin(a)
			var out := 0.0
			if k == 0:
				out = -0.007
			elif k == 1:
				out = -0.0035
			elif cuff > 0.5:
				out = 0.0006 if k == 2 else 0.0016
				if s > 0.0335 and s < 0.0575:
					out = 0.0010
			else:
				out = folds.call(a, s)
				if s > BAND0 and s < BAND1:
					out += 0.0009 if s < BAND0 + 0.0010 or s > BAND1 - 0.0010 else 0.0015
			row.append(Vector3(ca * (r.x + out), sa * (r.y + out), s))
		rows.append(row)
	var tint := Color(1, 1, 1)
	var first := b.v.size()
	var nk := rows.size()
	for k in nk:
		var s := zs[k]
		var bones := PackedInt32Array()
		var w := PackedFloat32Array()
		if s < 0.13:
			var t := clampf((s - 0.060) / 0.070, 0.0, 1.0)          # the cuff turns with the wrist (the watch sits on it)
			bones = PackedInt32Array([B_END, B_MID])
			w = PackedFloat32Array([1.0 - t, t])
		elif s < 0.225:
			var t := (s - 0.13) / 0.095
			bones = PackedInt32Array([B_MID, B_FORE])
			w = PackedFloat32Array([1.0 - t, t])
		elif s < 0.27:
			var t := (s - 0.225) / 0.045
			bones = PackedInt32Array([B_FORE, B_ELBOW])
			w = PackedFloat32Array([1.0 - t, t])
		else:
			var t := clampf((s - 0.27) / 0.045, 0.0, 1.0)
			bones = PackedInt32Array([B_ELBOW, B_UPPER])
			w = PackedFloat32Array([1.0 - t, t])
		for j in N + 1:
			var i := j % N
			var du := rows[k][(i + 1) % N] - rows[k][(i - 1 + N) % N]
			var dv := rows[mini(k + 1, nk - 1)][i] - rows[maxi(k - 1, 0)][i]
			var nr := du.cross(dv).normalized()
			if k > 1 and nr.dot(Vector3(rows[k][i].x, rows[k][i].y, 0)) < 0.0:
				nr = -nr
			elif k <= 1:
				nr = Vector3(0, 0, -1)
			# folds: the bottom of a crease is darker
			var mid := (rows[k][(i + 2) % N] + rows[k][(i - 2 + N) % N] + rows[mini(k + 2, nk - 1)][i] + rows[maxi(k - 2, 0)][i]) * 0.25
			var dip := (mid - rows[k][i]).dot(nr)
			var ao := clampf(1.0 - dip * 230.0, 0.4, 1.0)
			if k <= 1:
				ao = 0.25
			var cc := tint
			if s > BAND0 - 0.002 and s < BAND1 + 0.002:
				ao = maxf(ao, 0.8)
			if s > 0.0345 and s < 0.0575 and k > 2:
				cc = Color(0.93, 0.93, 0.93)
			b.vert(rows[k][i], nr, Color(cc.r, cc.g, cc.b, ao), 0.9, 1.0, 0.0, Vector2(s, float(j) / N), bones, w)
	# all turned the same way (the rim folds inwards, so its normals can't tell which side is out)
	var q0 := first + 20 * (N + 1)
	var out_ := (b.v[q0 + N + 1] - b.v[q0]).cross(b.v[q0 + N + 2] - b.v[q0]).dot(b.n[q0]) > 0.0
	for k in nk - 1:
		for j in N:
			var q := first + k * (N + 1) + j
			for t: Array in [[q, q + N + 1, q + N + 2], [q, q + N + 2, q + 1]]:
				b.ix.append(t[0])
				b.ix.append(t[2] if out_ else t[1])
				b.ix.append(t[1] if out_ else t[2])


# ================================================================= one arm
func setup(is_left: bool, look: String) -> void:
	left = is_left
	sk = Skeleton3D.new()
	sk.name = "ArmL" if left else "ArmR"
	var rest := rests()
	var pos := PackedVector3Array([Vector3(0, 0, FORE + UPPER), Vector3(0, 0, FORE), Vector3(0, 0, FORE), Vector3(0, 0, FORE * 0.5), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	for f in 5:
		for j in 3:
			var q: Vector3 = (rest[f][1] as PackedVector3Array)[j]
			pos.append(q)
			pos.append(q)
	var names := ["Upper", "ElbowHalf", "Fore", "ForeMid", "ForeEnd", "WristHalf", "Hand"]
	var skin := Skin.new()
	for i in pos.size():
		var p := pos[i]
		if left:
			p.x = -p.x
		sk.add_bone(names[i] if i < 7 else "F%d_%d%s" % [(i - 7) / 6, ((i - 7) % 6) / 2, "h" if (i - 7) % 2 == 0 else ""])
		if i >= B_FINGERS:
			sk.set_bone_parent(i, B_HAND)
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, p))
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -p))
	sk.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = meshes(look)[1 if left else 0]
	var lk := look_of(look)
	var m := Mats.cloth(look, K.camo_of(lk["camo"]))
	m.set_shader_parameter("palm_col", lk["palm"])
	m.set_shader_parameter("cloth_dim", lk.get("dim", 0.86))
	m.set_shader_parameter("band_col", lk["accent"])
	m.set_shader_parameter("band_at", Vector2(BAND0, BAND1))
	mi.set_surface_override_material(0, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	mi.extra_cull_margin = 4.0
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skin
	_mi = mi
	set_fingers(rest_pose())


## Bend the fingers.
func set_fingers(ps: PackedFloat32Array) -> void:
	if ps == _last:
		return
	_last = ps.duplicate()
	pose = ps
	var rest := rests()
	for f in 5:
		var k := fk(ps, f)
		var bs: Array[Basis] = k[0]
		var ps3: PackedVector3Array = k[1]
		var rb: Array[Basis] = rest[f][0]
		var prev := Quaternion.IDENTITY
		for j in 3:
			var q := (bs[j] * rb[j].transposed()).get_rotation_quaternion()
			var h := prev.slerp(q, 0.5)
			var p := ps3[j]
			prev = q
			if left:
				q = Quaternion(q.x, -q.y, -q.z, q.w)
				h = Quaternion(h.x, -h.y, -h.z, h.w)
				p.x = -p.x
			var i := B_FINGERS + f * 6 + j * 2
			sk.set_bone_pose_position(i, p)
			sk.set_bone_pose_rotation(i, h)
			sk.set_bone_pose_position(i + 1, p)
			sk.set_bone_pose_rotation(i + 1, q)
	# the cloth's creases follow (see ribs() in view_mats.gd)
	_mi.set_instance_shader_parameter("bend", Vector4(_bent(ps, 0), _bent(ps, 4), _bent(ps, 8), _bent(ps, 12)))
	_mi.set_instance_shader_parameter("bend_thumb", clampf((ps[18] + ps[19]) / 1.5, 0.0, 1.0))


static func _bent(ps: PackedFloat32Array, i: int) -> float:
	return clampf((ps[i] + ps[i + 1]) / 2.4, 0.0, 1.0)


## Put the hand at t (in the skeleton's parent space) and hang the arm between it and the shoulder. The shoulder is
## off the screen, so it gives way when the arm would be too short.
func place(t: Transform3D, shoulder: Vector3, pole: Vector3) -> void:
	var w := t.origin
	var hb := t.basis.orthonormalized()
	var to := shoulder - w
	var dist := to.length()
	var reach := (UPPER + FORE) * 0.985
	if dist > reach:
		to *= reach / dist
		dist = reach
	elif dist < 0.12:
		to = to.normalized() * 0.12 if dist > 0.001 else Vector3(0, -0.12, 0)
		dist = 0.12
	var s := w + to
	var u := to / dist
	var a := (FORE * FORE - UPPER * UPPER + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(FORE * FORE - a * a, 0.0))
	var pv := (pole - u * pole.dot(u)).normalized()
	var e := w + u * a + pv * h
	var zf := (e - w).normalized()
	var zu := (s - e).normalized()
	# the forearm's roll follows the elbow at the top and the hand at the wrist
	var side := pv
	var bf := _roll(zf, side)
	var bu := _roll(zu, side)
	var hy := hb.y
	var be := _roll(zf, hy if absf(hy.dot(zf)) < 0.94 else hb.y - hb.z * 0.6)
	var qf := bf.get_rotation_quaternion()
	var qe := be.get_rotation_quaternion()
	var qh := hb.get_rotation_quaternion()
	var qm := qf.slerp(qe, 0.5)
	_bone(B_UPPER, s, bu.get_rotation_quaternion())
	_bone(B_ELBOW, e, bu.get_rotation_quaternion().slerp(qf, 0.5))
	_bone(B_FORE, e, qf)
	_bone(B_MID, w + zf * FORE * 0.5, qm)
	_bone(B_END, w, qe)
	wrist = Transform3D(Basis(qe), w)
	_bone(B_WRIST, w, qe.slerp(qh, 0.5))
	_bone(B_HAND, w, qh)


func _bone(i: int, p: Vector3, q: Quaternion) -> void:
	sk.set_bone_pose_position(i, p)
	sk.set_bone_pose_rotation(i, q)


static func _roll(z: Vector3, y: Vector3) -> Basis:
	var x := y.cross(z).normalized()
	return Basis(x, z.cross(x), z)


# ================================================================= closing a hand round something
## Shapes to hold are rounded boxes: [centre, basis, half size, corner radius] in gun space.
static func shape(cen: Vector3, half: Vector3, r: float, b := Basis.IDENTITY) -> Array:
	return [cen, b.inverse(), half - Vector3(r, r, r), r]


static func _dist(shapes: Array, p: Vector3) -> float:
	var d := 1.0
	for s: Array in shapes:
		var q: Vector3 = ((s[1] as Basis) * (p - (s[0] as Vector3))).abs() - (s[2] as Vector3)
		var e := q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - float(s[3])
		d = minf(d, e)
	return d


## Does finger f touch or cut into the shapes with its bones from joint j on?
static func _hits(ps: PackedFloat32Array, f: int, from: int, t: Transform3D, mir: bool, shapes: Array, slack := 0.0012) -> bool:
	var k := fk(ps, f)
	var pts := [k[1][0], k[1][1], k[1][2], k[2]]
	var rr: Array = F_RAD[f] if f < 4 else T_RAD
	for j in range(from, 3):
		for q in 4:
			var u := (q + 1) / 4.0
			var p: Vector3 = (pts[j] as Vector3).lerp(pts[j + 1], u)
			if mir:
				p.x = -p.x
			if _dist(shapes, t * p) < lerpf(rr[j], rr[j + 1], u) - slack:
				return true
	return false


## Close the fingers named in which (0 index .. 3 little, 4 thumb) round the shapes until they touch.
static func grip(t: Transform3D, mir: bool, shapes: Array, start: PackedFloat32Array, which := [0, 1, 2, 3], most := [1.45, 1.75, 1.15]) -> PackedFloat32Array:
	var ps := start.duplicate()
	const STEP := 0.05
	for f: int in which:
		var ids := [f * 4, f * 4 + 1, f * 4 + 2] if f < 4 else [16, 18, 19]
		if f < 4:
			ps[ids[0]] = -0.15
			ps[ids[1]] = 0.12
			ps[ids[2]] = 0.08
		else:
			ps[ids[0]] = -0.35
			ps[ids[1]] = 0.0
			ps[ids[2]] = 0.0
		var lim := most if f < 4 else [0.9, 0.9, 1.0]
		var stop := [false, false, false]
		for n in 60:
			var moved := false
			for j in 3:
				if stop[j]:
					continue
				var keep := ps[ids[j]]
				ps[ids[j]] = keep + STEP
				if ps[ids[j]] > lim[j] or _hits(ps, f, j, t, mir, shapes):
					ps[ids[j]] = keep
					stop[j] = true
				else:
					moved = true
			if not moved:
				break
	return ps


## Spheres along a hand's fingers, for the other hand to close over.
static func finger_shapes(t: Transform3D, mir: bool, ps: PackedFloat32Array) -> Array:
	var o := []
	for f in range(1, 4):
		var k := fk(ps, f)
		var pts := [k[1][0], k[1][1], k[1][2], k[2]]
		for j in 3:
			for q in 3:
				var p: Vector3 = (pts[j] as Vector3).lerp(pts[j + 1], q / 3.0)
				if mir:
					p.x = -p.x
				var r := lerpf(F_RAD[f][j], F_RAD[f][j + 1], q / 3.0)
				o.append(shape(t * p, Vector3(r, r, r), r))
	return o


## Bend finger f so that the pad of its tip rests on target (gun space), keeping its bones out of the shapes.
static func reach(t: Transform3D, mir: bool, start: PackedFloat32Array, f: int, target: Vector3, shapes := []) -> PackedFloat32Array:
	var ps := start.duplicate()
	_descend(func(q: PackedFloat32Array) -> float: return _miss(t, mir, q, f, target, shapes), ps, f)
	return ps


## Lay the thumb along three points (its two joints and the middle of its tip, gun space).
static func thumb(t: Transform3D, mir: bool, start: PackedFloat32Array, pts: Array) -> PackedFloat32Array:
	var inv := t.affine_inverse()
	var want := PackedVector3Array()
	for p: Vector3 in pts:
		var q := inv * p
		if mir:
			q.x = -q.x
		want.append(q)
	var off := func(q: PackedFloat32Array) -> float:
		var k := fk(q, 4)
		return (k[1][1] as Vector3).distance_squared_to(want[0]) + (k[1][2] as Vector3).distance_squared_to(want[1]) + (k[2] as Vector3).distance_squared_to(want[2]) * 1.5
	var best := 1e9
	var out := start
	for w: Array in [[0.0, 0.0, 0.2, 0.2, 0.0], [0.9, -0.5, 0.2, 0.2, 0.0], [0.8, 0.5, 0.2, 0.2, 0.0], [0.5, 0.0, 0.5, 0.5, 0.5], [0.5, 0.0, 0.5, 0.5, -0.5], [-0.3, -0.6, 0.4, 0.4, 0.0]]:
		var ps := start.duplicate()
		for i in 5:
			ps[16 + i] = w[i]
		var e := _descend(off, ps, 4)
		if e < best:
			best = e
			out = ps
	return out


static func _miss(t: Transform3D, mir: bool, ps: PackedFloat32Array, f: int, target: Vector3, shapes: Array) -> float:
	var k := fk(ps, f)
	var bs: Array[Basis] = k[0]
	var pts := [k[1][0], k[1][1], k[1][2], k[2]]
	var rr: Array = F_RAD[f] if f < 4 else T_RAD
	var p: Vector3 = (k[2] as Vector3) - bs[2].y * float(rr[3])
	if mir:
		p.x = -p.x
	var e := (t * p).distance_to(target)
	# bones inside the gun cost the more the deeper they are
	if not shapes.is_empty():
		for j in 3:
			for q in 3:
				var u := (q + 1) / 3.0
				var c: Vector3 = (pts[j] as Vector3).lerp(pts[j + 1], u)
				if mir:
					c.x = -c.x
				e += 2.5 * maxf(lerpf(rr[j], rr[j + 1], u) - 0.0015 - _dist(shapes, t * c), 0.0)
	return e


## Turn one joint at a time, in smaller and smaller steps, while cost.call(pose) goes down. Changes ps.
static func _descend(cost: Callable, ps: PackedFloat32Array, f: int) -> float:
	var ids := [f * 4, f * 4 + 1, f * 4 + 3] if f < 4 else [16, 17, 18, 19, 20]
	var lo := [-0.35, 0.0, -0.3] if f < 4 else [-0.7, -1.0, -0.1, -0.1, -1.1]
	var hi := [1.4, 1.7, 0.3] if f < 4 else [1.3, 1.0, 0.9, 1.1, 1.1]
	for q in ids.size():
		ps[ids[q]] = clampf(ps[ids[q]], lo[q], hi[q])
	var best: float = cost.call(ps)
	var step := 0.3
	while step > 0.01:
		var better := false
		for q in ids.size():
			for sgn: float in [-1.0, 1.0]:
				var keep := ps[ids[q]]
				ps[ids[q]] = clampf(keep + sgn * step, lo[q], hi[q])
				if f < 4:
					ps[f * 4 + 2] = ps[f * 4 + 1] * 0.55
				var e: float = cost.call(ps)
				if e < best - 1e-9:
					best = e
					better = true
				else:
					ps[ids[q]] = keep
					if f < 4:
						ps[f * 4 + 2] = ps[f * 4 + 1] * 0.55
		if not better:
			step *= 0.5
	return best


static func mix(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> PackedFloat32Array:
	if t <= 0.0:
		return a
	if t >= 1.0:
		return b
	var o := a.duplicate()
	for i in POSE_N:
		o[i] = lerpf(a[i], b[i], t)
	return o
