extends RefCounted
## The mesh builder for the first-person guns and gloves (view_guns.gd, view_hand.gd). Seen from 20 cm away, so
## every edge is rounded: shapes carry exact normals (flat faces stay flat, the narrow bevels between them shade
## round and catch the light) and every bevel is marked, so the shader can wear the paint off it.
##   var b := VB.new();  b.steel();  b.side([Vector2(f, y), ...], width);  mesh = b.commit()
## Gun space: x right, y up, -Z forward. Side outlines are given as (f, y) with f = metres forward.
## COLOR.rgb = colour, COLOR.a = baked shade (ambient occlusion); CUSTOM0 = roughness, metal, edge, grain.


## A closed 2D outline with exact normals. Corners sharper than 20 degrees are rounded with radius r.
## pts: Vector2, or Vector3 whose z is that corner's own radius.
class Outline extends RefCounted:
	var p := PackedVector2Array()
	var n := PackedVector2Array()
	var e := PackedByteArray()          # 1 = the segment that starts here is a rounded (worn) corner

	static func make(pts: Array, r := 0.002, segs := 1) -> Outline:
		var o := Outline.new()
		var q := PackedVector2Array()
		var rad := PackedFloat32Array()
		for a in pts:
			if a is Vector3:
				q.append(Vector2(a.x, a.y))
				rad.append(a.z)
			else:
				q.append(a)
				rad.append(r)
		var m := q.size()
		var area := 0.0
		for i in m:
			area += q[i].cross(q[(i + 1) % m])
		if area < 0.0:
			q.reverse()
			rad.reverse()
		for i in m:
			var p1 := q[i]
			var d0 := p1 - q[(i - 1 + m) % m]
			var d1 := q[(i + 1) % m] - p1
			var l0 := d0.length()
			var l1 := d1.length()
			d0 /= maxf(l0, 1e-9)
			d1 /= maxf(l1, 1e-9)
			var n0 := Vector2(d0.y, -d0.x)
			var n1 := Vector2(d1.y, -d1.x)
			var ang := absf(d0.angle_to(d1))
			if ang < 0.36:
				o.p.append(p1)
				o.n.append((n0 + n1).normalized())
				o.e.append(0)
				continue
			var tn := tan(ang * 0.5)
			var rr := minf(rad[i], 0.46 * minf(l0, l1) / maxf(tn, 1e-6))
			var a := p1 - d0 * rr * tn
			var convex := d0.cross(d1) > 0.0
			var c := a - n0 * rr if convex else a + n0 * rr
			var sweep := n0.angle_to(n1)
			for k in segs + 1:
				var nk := n0.rotated(sweep * k / segs)
				o.p.append(c + nk * rr if convex else c - nk * rr)
				o.n.append(nk)
				o.e.append(1 if convex and k < segs else 0)
		return o

	static func rect(w: float, h: float, r := 0.002, segs := 1, cx := 0.0, cy := 0.0) -> Outline:
		return make([Vector2(cx - w * 0.5, cy - h * 0.5), Vector2(cx + w * 0.5, cy - h * 0.5), Vector2(cx + w * 0.5, cy + h * 0.5), Vector2(cx - w * 0.5, cy + h * 0.5)], r, segs)

	## A smooth closed curve (superellipse), no worn edges. pw: 2 = ellipse, 4 = squarish.
	static func oval(w: float, h: float, pts := 16, pw := 2.0, cx := 0.0, cy := 0.0) -> Outline:
		var o := Outline.new()
		for i in pts:
			var t := TAU * i / pts
			var c := cos(t)
			var s := sin(t)
			var x := signf(c) * pow(absf(c), 2.0 / pw)
			var y := signf(s) * pow(absf(s), 2.0 / pw)
			o.p.append(Vector2(cx + x * w * 0.5, cy + y * h * 0.5))
			o.n.append(Vector2(signf(c) * pow(absf(c), 2.0 - 2.0 / pw) / w, signf(s) * pow(absf(s), 2.0 - 2.0 / pw) / h).normalized())
			o.e.append(0)
		return o

	func scaled(sx: float, sy: float, dx := 0.0, dy := 0.0) -> Outline:
		var o := Outline.new()
		o.e = e
		for i in p.size():
			o.p.append(Vector2(p[i].x * sx + dx, p[i].y * sy + dy))
			o.n.append(Vector2(n[i].x / sx, n[i].y / sy).normalized())
		return o


class VB extends RefCounted:
	var tris := 0
	var col := Color(0.05, 0.05, 0.055)
	var rough := 0.5
	var metal := 0.0
	var grain := 0.5
	var wear := 1.0                       # how worn the edges get (0 = none)
	var shade := 1.0                      # darker in recesses
	var xf := Transform3D.IDENTITY
	var _nb := Basis.IDENTITY
	var _stack: Array[Transform3D] = []
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var x := PackedByteArray()

	# ------------------------------------------------ materials
	func mat(k: Color, ro: float, me := 0.0, gr := 0.4, we := 1.0) -> void:
		col = k
		rough = ro
		metal = me
		grain = gr
		wear = we

	func steel(s := 1.0) -> void:                  # dark phosphate finish on steel and aluminium
		mat(Color(0.158 * s, 0.155 * s, 0.152 * s), 0.40, 0.80, 0.30, 1.0)

	func alloy(s := 1.0) -> void:                  # anodised receiver
		mat(Color(0.168 * s, 0.165 * s, 0.160 * s), 0.50, 0.50, 0.50, 0.9)

	func bare(s := 1.0) -> void:                   # polished working parts: bolts, chambers
		mat(Color(0.52 * s, 0.52 * s, 0.53 * s), 0.27, 0.95, 0.2, 0.5)

	func poly(s := 1.0) -> void:                   # black polymer
		mat(Color(0.100 * s, 0.100 * s, 0.100 * s), 0.70, 0.0, 1.0, 0.40)

	func tan_poly(s := 1.0) -> void:               # dark earth polymer
		mat(Color(0.36 * s, 0.30 * s, 0.215 * s), 0.66, 0.0, 1.0, 0.4)

	func olive(s := 1.0) -> void:                  # painted metal or fibreglass
		mat(Color(0.255 * s, 0.265 * s, 0.175 * s), 0.6, 0.1, 0.7, 0.9)

	func rubber(s := 1.0) -> void:
		mat(Color(0.06 * s, 0.06 * s, 0.062 * s), 0.85, 0.0, 0.8, 0.0)

	func brass() -> void:
		mat(Color(0.87, 0.67, 0.36), 0.22, 0.96, 0.12, 0.0)

	func copper() -> void:
		mat(Color(0.72, 0.38, 0.22), 0.32, 0.95, 0.15, 0.2)

	func black(ro := 0.9) -> void:                 # holes
		mat(Color(0.008, 0.008, 0.009), ro, 0.0, 0.0, 0.0)

	# ------------------------------------------------ transforms
	func push(t: Transform3D) -> void:
		_stack.append(xf)
		xf = xf * t
		_nb = xf.basis.inverse().transposed()

	func at(pos: Vector3, b := Basis.IDENTITY) -> void:
		push(Transform3D(b, pos))

	func pop() -> void:
		xf = _stack.pop_back()
		_nb = xf.basis.inverse().transposed()

	# ------------------------------------------------ output
	func _vert(p: Vector3, nr: Vector3, edge: float) -> void:
		v.append(p)
		n.append(nr)
		c.append(Color(col.r, col.g, col.b, shade))
		x.append(int(clampf(rough, 0.0, 1.0) * 255.0))
		x.append(int(clampf(metal, 0.0, 1.0) * 255.0))
		x.append(int(clampf(edge * wear, 0.0, 1.0) * 255.0))
		x.append(int(clampf(grain, 0.0, 1.0) * 255.0))

	## One triangle, turned so that it faces its normals (Godot draws clockwise triangles).
	func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, edge := 0.0) -> void:
		var wa := xf * a
		var wb := xf * b
		var wd := xf * d
		var g := (wb - wa).cross(wd - wa)
		if g.length_squared() < 1e-17:
			return
		var ta := (_nb * na).normalized()
		var tb := (_nb * nb).normalized()
		var td := (_nb * nd).normalized()
		_vert(wa, ta, edge)
		if g.dot(ta + tb + td) > 0.0:
			_vert(wd, td, edge)
			_vert(wb, tb, edge)
		else:
			_vert(wb, tb, edge)
			_vert(wd, td, edge)
		tris += 1

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ne: Vector3, edge := 0.0) -> void:
		tri(a, b, d, na, nb, nd, edge)
		tri(a, d, e, na, nd, ne, edge)

	func flat(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nr: Vector3, edge := 0.0) -> void:
		quad(a, b, d, e, nr, nr, nr, nr, edge)

	# ------------------------------------------------ lofts
	## Skin a run of outlines (all with the same number of points) placed by frames (outline x, y -> frame X, Y).
	## b0 / b1: bevels at the ends, closed by flat caps.
	func loft(outs: Array, frames: Array[Transform3D], b0 := 0.0, b1 := 0.0, cap0 := true, cap1 := true) -> void:
		var nf := frames.size()
		var m: int = (outs[0] as Outline).p.size()
		var rows: Array[PackedVector3Array] = []
		var nrm: Array[PackedVector3Array] = []
		var first := (frames[1].origin - frames[0].origin).normalized()
		var last := (frames[nf - 1].origin - frames[nf - 2].origin).normalized()
		for k in nf:
			var o: Outline = outs[mini(k, outs.size() - 1)]
			var r := PackedVector3Array()
			var f := frames[k]
			var shift := Vector3.ZERO
			if k == 0:
				shift = first * b0
			elif k == nf - 1:
				shift = -last * b1
			for j in m:
				r.append(f * Vector3(o.p[j].x, o.p[j].y, 0.0) + shift)
			rows.append(r)
		for k in nf:
			var o: Outline = outs[mini(k, outs.size() - 1)]
			var row := PackedVector3Array()
			var up: PackedVector3Array = rows[mini(k + 1, nf - 1)]
			var dn: PackedVector3Array = rows[maxi(k - 1, 0)]
			for j in m:
				var q := (frames[k].basis * Vector3(o.n[j].x, o.n[j].y, 0.0)).normalized()
				var t := (up[j] - dn[j]).normalized()
				row.append((q - t * q.dot(t)).normalized())
			nrm.append(row)
		for k in nf - 1:
			var o: Outline = outs[mini(k, outs.size() - 1)]
			for j in m:
				var i := (j + 1) % m
				quad(rows[k][j], rows[k][i], rows[k + 1][i], rows[k + 1][j], nrm[k][j], nrm[k][i], nrm[k + 1][i], nrm[k + 1][j], float(o.e[j]))
		for side in 2:
			if (side == 0 and not cap0) or (side == 1 and not cap1):
				continue
			var kk := 0 if side == 0 else nf - 1
			var o: Outline = outs[mini(kk, outs.size() - 1)]
			var bv := b0 if side == 0 else b1
			var out := -first if side == 0 else last
			var fr := frames[kk]
			var inner := PackedVector3Array()
			var flat2 := PackedVector2Array()
			for j in m:
				var q := o.p[j] - o.n[j] * bv
				flat2.append(q)
				inner.append(fr * Vector3(q.x, q.y, 0.0))
			if bv > 0.0:
				for j in m:
					var i := (j + 1) % m
					quad(rows[kk][j], rows[kk][i], inner[i], inner[j], nrm[kk][j], nrm[kk][i], out, out, 1.0)
			fill(flat2, inner, out)

	func fill(flat2: PackedVector2Array, pts: PackedVector3Array, out: Vector3) -> void:
		# drop doubled points: the triangulation needs a clean outline
		var q := PackedVector2Array()
		var w := PackedVector3Array()
		for j in flat2.size():
			if q.is_empty() or q[q.size() - 1].distance_to(flat2[j]) > 2e-5:
				q.append(flat2[j])
				w.append(pts[j])
		while q.size() > 3 and q[0].distance_to(q[q.size() - 1]) <= 2e-5:
			q.remove_at(q.size() - 1)
			w.remove_at(w.size() - 1)
		var big := PackedVector2Array()
		for a in q:
			big.append(a * 1000.0)
		var idx := Geometry2D.triangulate_polygon(big)
		if idx.is_empty():
			var cen := Vector3.ZERO
			for a in w:
				cen += a
			cen /= w.size()
			for j in w.size():
				tri(cen, w[j], w[(j + 1) % w.size()], out, out, out)
			return
		for t in range(0, idx.size(), 3):
			tri(w[idx[t]], w[idx[t + 1]], w[idx[t + 2]], out, out, out)

	## A side outline [(f, y), ...] pushed out sideways to a width.
	func side(pts: Array, w: float, bevel := 0.0018, r := 0.003, segs := 1, cx := 0.0) -> void:
		side_o(Outline.make(pts, r, segs), w, bevel, cx)

	func side_o(o: Outline, w: float, bevel := 0.0018, cx := 0.0) -> void:
		var bs := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT)
		bevel = minf(bevel, w * 0.45)
		loft([o], [Transform3D(bs, Vector3(cx - w * 0.5, 0, 0)), Transform3D(bs, Vector3(cx + w * 0.5, 0, 0))], bevel, bevel)

	## A cross-section (x, y) run forwards from f0 to f1.
	func along(o: Outline, f0: float, f1: float, b0 := 0.0015, b1 := 0.0015, cap0 := true, cap1 := true) -> void:
		loft([o], [Transform3D(Basis.IDENTITY, Vector3(0, 0, -f0)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -f1))], b0, b1, cap0, cap1)

	## A box with rounded edges. s = (x, y, z) size.
	func box(cen: Vector3, s: Vector3, bevel := 0.0015, segs := 1) -> void:
		bevel = minf(bevel, minf(s.x, minf(s.y, s.z)) * 0.45)
		var o := Outline.rect(s.x, s.y, bevel, segs, cen.x, cen.y)
		loft([o], [Transform3D(Basis.IDENTITY, Vector3(0, 0, cen.z + s.z * 0.5)), Transform3D(Basis.IDENTITY, Vector3(0, 0, cen.z - s.z * 0.5))], bevel, bevel)

	## Sweep an outline along a path (trigger guards, slings, wires). up: which way the outline's Y points.
	func sweep(path: PackedVector3Array, o: Outline, up := Vector3.RIGHT, bevel := 0.0) -> void:
		var fr: Array[Transform3D] = []
		for i in path.size():
			var t := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var yy := (up - t * up.dot(t)).normalized()
			fr.append(Transform3D(Basis(yy.cross(t), yy, t), path[i]))
		loft([o], fr, bevel, bevel)

	## Turn a profile of (radius, height) round an axis from o along dir. Corners get a small bevel of size bv.
	func lathe(o: Vector3, dir: Vector3, prof: Array, segs := 20, bv := 0.0008) -> void:
		var y := dir.normalized()
		var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.BACK
		var xx := y.cross(ref).normalized()
		push(Transform3D(Basis(xx, y, xx.cross(y)), o))
		# walk the profile; every sharp corner becomes two points with their own normals
		var pp := PackedVector2Array()
		var pn := PackedVector2Array()
		var pe := PackedByteArray()
		var m := prof.size()
		for i in m:
			var q: Vector2 = prof[i]
			var d0 := (q - (prof[i - 1] as Vector2)) if i > 0 else Vector2.ZERO
			var d1 := ((prof[i + 1] as Vector2) - q) if i < m - 1 else Vector2.ZERO
			var l0 := d0.length()
			var l1 := d1.length()
			d0 = d0 / l0 if l0 > 1e-9 else d1 / maxf(l1, 1e-9)
			d1 = d1 / l1 if l1 > 1e-9 else d0
			var n0 := Vector2(d0.y, -d0.x)
			var n1 := Vector2(d1.y, -d1.x)
			if absf(d0.angle_to(d1)) < 0.45 or i == 0 or i == m - 1:
				pp.append(q)
				pn.append((n0 + n1).normalized())
				pe.append(0)
			else:
				var t := minf(bv, 0.4 * minf(l0, l1))
				pp.append(q - d0 * t)
				pn.append(n0)
				pe.append(1 if d0.cross(d1) > 0.0 else 0)
				pp.append(q + d1 * t)
				pn.append(n1)
				pe.append(0)
		for i in pp.size() - 1:
			var a := pp[i]
			var b := pp[i + 1]
			if a.x < 1e-7 and b.x < 1e-7:
				continue
			for j in segs:
				var t0 := TAU * j / segs
				var t1 := TAU * (j + 1) / segs
				var c0 := Vector3(cos(t0), 0, sin(t0))
				var c1 := Vector3(cos(t1), 0, sin(t1))
				var na0 := c0 * pn[i].x + Vector3(0, pn[i].y, 0)
				var na1 := c1 * pn[i].x + Vector3(0, pn[i].y, 0)
				var nb0 := c0 * pn[i + 1].x + Vector3(0, pn[i + 1].y, 0)
				var nb1 := c1 * pn[i + 1].x + Vector3(0, pn[i + 1].y, 0)
				quad(c0 * a.x + Vector3(0, a.y, 0), c1 * a.x + Vector3(0, a.y, 0), c1 * b.x + Vector3(0, b.y, 0), c0 * b.x + Vector3(0, b.y, 0),
					na0, na1, nb1, nb0, float(pe[i]))
		pop()

	func cyl(a: Vector3, b: Vector3, r: float, segs := 14, bv := 0.0008, r2 := -1.0) -> void:
		var L := a.distance_to(b)
		if L < 1e-6:
			return
		lathe(a, b - a, [Vector2(0, 0), Vector2(r, 0), Vector2(r if r2 < 0.0 else r2, L), Vector2(0, L)], segs, bv)

	func ball(cen: Vector3, r: float, segs := 12, rings := 7, sc := Vector3.ONE) -> void:
		push(Transform3D(Basis.from_scale(sc), cen))
		var prof := []
		for i in rings + 1:
			var a := -PI * 0.5 + PI * i / rings
			prof.append(Vector2(maxf(cos(a) * r, 0.0), sin(a) * r))
		lathe(Vector3.ZERO, Vector3.UP, prof, segs, 0.0)
		pop()

	# ------------------------------------------------ details
	## A slot or dimple that looks cut into a face: a dark floor inside a rim whose normals lean inwards.
	## nr: the face's outward normal, along: the slot's long direction.
	func slot(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, rim := 0.0016, depth_col := 0.012, segs := 4) -> void:
		var u := dir.normalized()
		var w := nr.cross(u).normalized()
		var r := width * 0.5
		var h := maxf(length * 0.5 - r, 0.0)
		var pts: Array[Vector2] = []
		for k in segs + 1:
			pts.append(Vector2(h, 0) + Vector2(cos(-PI * 0.5 + PI * k / segs), sin(-PI * 0.5 + PI * k / segs)) * r)
		for k in segs + 1:
			pts.append(Vector2(-h, 0) + Vector2(cos(PI * 0.5 + PI * k / segs), sin(PI * 0.5 + PI * k / segs)) * r)
		_recess(cen, nr, u, w, pts, rim, depth_col)

	## The same with a rectangular outline (ejection ports, magazine windows).
	func port(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, rim := 0.0016, depth_col := 0.012) -> void:
		var u := dir.normalized()
		var w := nr.cross(u).normalized()
		var a := length * 0.5
		var b := width * 0.5
		var k := minf(rim * 1.2, minf(a, b) * 0.5)
		_recess(cen, nr, u, w, [Vector2(a, -b + k), Vector2(a, b - k), Vector2(a - k, b), Vector2(-a + k, b), Vector2(-a, b - k), Vector2(-a, -b + k), Vector2(-a + k, -b), Vector2(a - k, -b)], rim, depth_col)

	func _recess(cen: Vector3, nr: Vector3, u: Vector3, w: Vector3, pts: Array, rim: float, dark: float) -> void:
		var m := pts.size()
		var o3 := PackedVector3Array()
		var i3 := PackedVector3Array()
		var lean := PackedVector3Array()
		var lift := nr * 0.00025
		for k in m:
			var q: Vector2 = pts[k]
			var t: Vector2 = ((pts[(k + 1) % m] as Vector2) - (pts[(k - 1 + m) % m] as Vector2)).normalized()
			var out := Vector2(t.y, -t.x)
			if out.dot(q) < 0.0:
				out = -out
			o3.append(cen + u * q.x + w * q.y + lift)
			var qi := q - out * rim
			i3.append(cen + u * qi.x + w * qi.y + lift)
			lean.append((nr * 0.55 - (u * out.x + w * out.y) * 0.85).normalized())
		for k in m:
			var j := (k + 1) % m
			# the bright worn lip, then the dark wall
			quad(o3[k], o3[j], i3[j], i3[k], (nr + lean[k]).normalized(), (nr + lean[j]).normalized(), lean[j], lean[k], 0.55)
		var keep := [col, rough, metal, grain, shade]
		col = Color(dark, dark, dark * 1.05)
		rough = 0.95
		metal = 0.0
		grain = 0.0
		var cc := Vector3.ZERO
		for a in i3:
			cc += a
		cc /= m
		for k in m:
			tri(cc, i3[k], i3[(k + 1) % m], nr, nr, nr)
		col = keep[0]
		rough = keep[1]
		metal = keep[2]
		grain = keep[3]
		shade = keep[4]

	## A round-headed screw or pin with a hexagon hole.
	func screw(cen: Vector3, dir: Vector3, r := 0.003, h := 0.0012, hexa := true) -> void:
		var d := dir.normalized()
		lathe(cen - d * 0.0005, d, [Vector2(r, 0), Vector2(r, h + 0.0005), Vector2(0, h + 0.0005)], 12, 0.0005)
		if hexa:
			var keep := [col, rough, metal, grain, wear]
			black()
			var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
			var w := d.cross(u)
			var top := cen + d * (h + 0.0002)
			for k in 6:
				var a := TAU * k / 6.0
				var b := TAU * (k + 1) / 6.0
				tri(top, top + (u * cos(a) + w * sin(a)) * r * 0.5, top + (u * cos(b) + w * sin(b)) * r * 0.5, d, d, d)
			mat(keep[0], keep[1], keep[2], keep[3], keep[4])

	## An accessory rail with cross-cut teeth from f0 to f1; its top is at height y.
	func rail(f0: float, f1: float, y: float, w := 0.0212, h := 0.0058, pitch := 0.01) -> void:
		var base := Outline.make([Vector2(-w * 0.5 + 0.0028, y - h), Vector2(w * 0.5 - 0.0028, y - h), Vector2(w * 0.5 - 0.0028, y - h * 0.5), Vector2(-w * 0.5 + 0.0028, y - h * 0.5)], 0.0002)
		along(base, f0, f1, 0.0003, 0.0003)
		var tooth := Outline.make([Vector2(-w * 0.5 + 0.0028, y - h * 0.8), Vector2(w * 0.5 - 0.0028, y - h * 0.8), Vector2(w * 0.5, y - h * 0.5),
			Vector2(w * 0.5, y - h * 0.32), Vector2(w * 0.5 - 0.0022, y), Vector2(-w * 0.5 + 0.0022, y), Vector2(-w * 0.5, y - h * 0.32), Vector2(-w * 0.5, y - h * 0.5)], 0.0003)
		var f := f0
		while f + pitch * 0.55 <= f1 + 0.0001:
			along(tooth, f, f + pitch * 0.55, 0.0004, 0.0004)
			f += pitch

	## Grip texture: rows of small raised diamonds on a face.
	func knurl(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, step := 0.003, h := 0.0005) -> void:
		var u := dir.normalized()
		var w := nr.cross(u).normalized()
		var nu := int(length / step)
		var nw := int(width / step)
		var keep := wear
		wear = 0.25
		for i in nu:
			for j in nw:
				var q := cen + u * ((i + 0.5 - nu * 0.5) * step) + w * ((j + 0.5 - nw * 0.5) * step)
				var r := step * 0.46
				var top := q + nr * h
				for k in 4:
					var a: Vector3 = [u, w, -u, -w][k]
					var b: Vector3 = [w, -u, -w, u][k]
					var fn := (a + b + nr * 1.6).normalized()
					tri(q + a * r, q + b * r, top, fn, fn, fn, 1.0)
		wear = keep

	# ------------------------------------------------ marks: thin things laid on a face
	## A bright scratch from a to b on a face: a sliver that tapers at both ends. deep: 1 = down to the metal.
	func scratch(a: Vector3, b: Vector3, nr: Vector3, w := 0.0005, deep := 1.0) -> void:
		var keep := [col, rough, metal, grain, wear]
		var steel_ := metal > 0.3
		mat(col.lerp(Color(0.42, 0.415, 0.40) if steel_ else col.lightened(0.28), 0.75 * deep), 0.34 if steel_ else 0.5, 0.95 if steel_ else 0.0, 0.0, 0.0)
		var u := (b - a)
		var s := nr.cross(u).normalized() * w * 0.5
		var up := nr * 0.00030
		var m := a.lerp(b, 0.42)
		tri(a + up, m + s + up, b + up, nr, nr, nr)
		tri(a + up, m - s + up, b + up, nr, nr, nr)
		mat(keep[0], keep[1], keep[2], keep[3], keep[4])

	## Some scratches at random round cen, mostly along dir. rng: so that every build makes the same ones.
	func scuffs(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, n: int, rng: RandomNumberGenerator, w := 0.00045) -> void:
		var u := dir.normalized()
		var v2 := nr.cross(u).normalized()
		for i in n:
			var p := cen + u * rng.randf_range(-0.5, 0.5) * length + v2 * rng.randf_range(-0.5, 0.5) * width
			var a := rng.randf_range(-0.5, 0.5)
			var d := (u * cos(a) + v2 * sin(a)) * rng.randf_range(0.12, 0.42) * length
			scratch(p, p + d, nr, w * rng.randf_range(0.6, 1.4), rng.randf_range(0.45, 1.0))

	## A place where hands or gear have rubbed the finish thin: strongest in the middle, nothing at the rim.
	func rub(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, much := 0.85) -> void:
		var u := dir.normalized()
		var v2 := nr.cross(u).normalized()
		var up := nr * 0.00012
		var keep := wear
		wear = 1.0
		much *= 0.62                    # polished rather than chipped
		for ring in 2:
			for k in 10:
				var a := TAU * k / 10.0
				var b := TAU * (k + 1) / 10.0
				var pa := u * cos(a) * length * 0.5 + v2 * sin(a) * width * 0.5
				var pb := u * cos(b) * length * 0.5 + v2 * sin(b) * width * 0.5
				if ring == 0:
					_tri3(cen + up, cen + pa * 0.5 + up, cen + pb * 0.5 + up, nr, much, much * 0.8, much * 0.8)
				else:
					_tri3(cen + pa * 0.5 + up, cen + pa + up, cen + pb + up, nr, much * 0.8, 0.0, 0.0)
					_tri3(cen + pa * 0.5 + up, cen + pb + up, cen + pb * 0.5 + up, nr, much * 0.8, 0.0, much * 0.8)
		wear = keep

	func _tri3(a: Vector3, b: Vector3, d: Vector3, nr: Vector3, ea: float, eb: float, ed: float) -> void:
		var wa := xf * a
		var wb := xf * b
		var wd := xf * d
		var t := (_nb * nr).normalized()
		_vert(wa, t, ea)
		if (wb - wa).cross(wd - wa).dot(t) > 0.0:
			_vert(wd, t, ed)
			_vert(wb, t, eb)
		else:
			_vert(wb, t, eb)
			_vert(wd, t, ed)
		tris += 1

	## A line cut into a face, through points on it: a dark bottom with one bright lip.
	func groove(pts: Array, nr: Vector3, w := 0.0008) -> void:
		var keep := [col, rough, metal, grain, wear]
		var up := nr * 0.00026
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var s := nr.cross(b - a).normalized() * w * 0.5
			if s.y < 0.0:
				s = -s
			mat(Color(0.012, 0.012, 0.013), 0.9, 0.0, 0.0, 0.0)
			flat(a - s + up, b - s + up, b + s + up, a + s + up, nr)
			mat(keep[0], keep[1], keep[2], keep[3], 1.0)
			var n2 := (nr + s.normalized() * 0.9).normalized()
			flat(a - s * 1.75 + up, b - s * 1.75 + up, b - s + up, a - s + up, n2, 0.5)
		mat(keep[0], keep[1], keep[2], keep[3], keep[4])

	const DIGITS := {
		"0": [[1, 0, 3, 0, 4, 1, 4, 5, 3, 6, 1, 6, 0, 5, 0, 1, 1, 0]], "1": [[1, 5, 2, 6, 2, 0], [1, 0, 3, 0]], "2": [[0, 5, 1, 6, 3, 6, 4, 5, 4, 4, 0, 0, 4, 0]],
		"3": [[0, 5, 1, 6, 3, 6, 4, 5, 4, 4, 3, 3, 4, 2, 4, 1, 3, 0, 1, 0, 0, 1], [2, 3, 3, 3]], "4": [[3, 0, 3, 6, 0, 2, 4, 2]], "5": [[4, 6, 0, 6, 0, 3.5, 3, 3.5, 4, 2.5, 4, 1, 3, 0, 0, 0]],
		"6": [[4, 5, 3, 6, 1, 6, 0, 5, 0, 1, 1, 0, 3, 0, 4, 1, 4, 2, 3, 3, 0, 3]], "7": [[0, 6, 4, 6, 1.5, 0]], "8": [[1, 3, 0, 4, 0, 5, 1, 6, 3, 6, 4, 5, 4, 4, 3, 3, 1, 3, 0, 2, 0, 1, 1, 0, 3, 0, 4, 1, 4, 2, 3, 3]],
		"9": [[0, 1, 1, 0, 3, 0, 4, 1, 4, 5, 3, 6, 1, 6, 0, 5, 0, 4, 1, 3, 4, 3]], "-": [[1, 3, 3, 3]]}

	## Plain digits (a serial number, a scale), h metres high, in the colour of the moment: the middle of their line is at
	## cen, they read along dir and stand up towards nr x dir.
	func digits(text: String, cen: Vector3, nr: Vector3, dir: Vector3, h: float, thick := 0.16) -> void:
		var u := dir.normalized()
		var v2 := nr.cross(u).normalized()
		var k := h / 6.0
		var adv := k * 6.0
		var x0 := -0.5 * (adv * text.length() - k * 2.0)
		var keep := wear
		wear = 0.0
		for ch in text:
			for line: Array in DIGITS.get(ch, []):
				for i in range(0, line.size() - 2, 2):
					var a := cen + u * (x0 + float(line[i]) * k) + v2 * (float(line[i + 1]) * k - h * 0.5) + nr * 0.00028
					var b := cen + u * (x0 + float(line[i + 2]) * k) + v2 * (float(line[i + 3]) * k - h * 0.5) + nr * 0.00028
					var t := (b - a).normalized() * h * thick * 0.35
					var s := nr.cross(b - a).normalized() * h * thick * 0.5
					flat(a - t - s, b + t - s, b + t + s, a - t + s, nr)
			x0 += adv
		wear = keep

	## A wire loop for a sling: a D of round steel standing on a face at cen, its flat side along dir.
	func loop(cen: Vector3, out: Vector3, dir: Vector3, w := 0.018, h := 0.012, th := 0.0030) -> void:
		var u := dir.normalized()
		var path := PackedVector3Array()
		for i in 11:
			var a := PI * i / 10.0
			path.append(cen + u * cos(a) * w * 0.5 + out * (sin(a) * h + 0.001))
		path.insert(0, cen + u * w * 0.5 - out * 0.002)
		path.append(cen - u * w * 0.5 - out * 0.002)
		sweep(path, Outline.oval(th, th, 8), out.cross(u).normalized())

	## A slotted screw head.
	func slotted(cen: Vector3, dir: Vector3, r := 0.003, h := 0.001, turn := 0.6) -> void:
		var d := dir.normalized()
		screw(cen, d, r, h, false)
		var keep := [col, rough, metal, grain, wear]
		black()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, turn)
		var w := d.cross(u) * r * 0.16
		var top := cen + d * (h + 0.00025)
		flat(top - u * r * 0.86 - w, top + u * r * 0.86 - w, top + u * r * 0.86 + w, top - u * r * 0.86 + w, d)
		mat(keep[0], keep[1], keep[2], keep[3], keep[4])

	## Parallel ribs across a face (a polymer grip surface): n raised bars.
	func ribs(cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, n: int, h := 0.0007) -> void:
		var u := dir.normalized()
		var v2 := nr.cross(u).normalized()
		var st := length / n
		for i in n:
			var c0 := cen + u * ((i + 0.5) * st - length * 0.5)
			var a := u * st * 0.36
			var b := u * st * 0.16
			var s := v2 * width * 0.5
			var up := nr * h
			var n1 := (nr - u * 1.1).normalized()
			var n2 := (nr + u * 1.1).normalized()
			flat(c0 - a - s, c0 - b - s + up, c0 - b + s + up, c0 - a + s, n1, 0.5)
			flat(c0 - b - s + up, c0 + b - s + up, c0 + b + s + up, c0 - b + s + up, nr, 0.7)
			flat(c0 + b - s + up, c0 + a - s, c0 + a + s, c0 + b + s + up, n2, 0.5)
			for e: float in [-1.0, 1.0]:
				tri(c0 - a + s * e, c0 - b + s * e + up, c0 + b + s * e + up, v2 * e, v2 * e, v2 * e, 0.4)
				tri(c0 - a + s * e, c0 + b + s * e + up, c0 + a + s * e, v2 * e, v2 * e, v2 * e, 0.4)

	func commit(name := "") -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_CUSTOM0] = x
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.set_meta("tris", tris)
		mesh.resource_name = name
		return mesh
