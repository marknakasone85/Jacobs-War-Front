extends RefCounted
## What Barnaby the donkey and Duchess the camel share (models_animal_barnaby.gd, models_animal_duchess.gd): ears like cups,
## manes and fringes, packs, eyes that look about, and one way of moving that each of them fills in with its own numbers.
## st for both: speed (m/s), turn; graze (head down, chewing), alert (ears forward, head up; `alarm` 0..1 does the same),
## nuzzle 0..1 (the head comes forward and down a little against somebody's chest, eyes half shut), chew (while standing),
## bags (true / false: what it carries; shown unless you say false).
## Nodes right under the model, moved every frame: Medal (in the middle of the chest, -Z out of it), Stroke / Stroke2 (where a
## hand strokes its neck, right / left: +Y out of the fur, -Z up the neck), Nose (the tip of it, -Z forward).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")
const FAR := 35.0


# ================================================================= making
## An ear: a cup along `dir` from `base`, open towards `face`. widths: how wide it is at 0, 1/5 ... 1 of its length (1 = wide).
static func ear(g: Kit.Geo, bones: Array, base: Vector3, dir: Vector3, face: Vector3, long: float, wide: float, widths: Array,
		curl: Vector2, outside: Color, inside: Color, tip: Color, rows := 9, cols := 6) -> void:
	dir = dir.normalized()
	face = (face - dir * dir.dot(face)).normalized()
	var side := dir.cross(face)
	var ids := PackedInt32Array([g.rig.id(bones[0]), g.rig.id(bones[1]), 0, 0])
	for skin in 2:                              # the furry back of it, then the inside
		var first := g.P.size()
		for i in rows + 1:
			var t := float(i) / rows
			var q := t * (widths.size() - 1)
			var w: float = wide * lerpf(widths[int(q)], widths[mini(int(q) + 1, widths.size() - 1)], q - int(q))
			var open := lerpf(curl.x, curl.y, Kit.ss(0.0, 0.55, t))       # how far round it goes: a tube at the bottom, a leaf at the top
			var r := w / sin(minf(open, PI * 0.5))
			var c := base + dir * long * t + face * r * cos(minf(open, 1.4)) * 0.5
			var up := Kit.ss(0.30, 0.65, t)
			for j in cols + 1:
				var u := (float(j) / cols) * 2.0 - 1.0
				var an := u * open
				var d := (side * sin(an) - face * cos(an))
				var rr := r - (0.0 if skin == 0 else minf(0.007, r * 0.4) * (1.0 - absf(u * u * u)))
				var col := outside.lerp(tip, maxf(Kit.ss(0.80, 1.0, t), Kit.ss(0.86, 1.0, absf(u)) * 0.55))
				if skin == 1:
					col = inside.lerp(outside, Kit.ss(0.72, 1.0, absf(u)) * 0.8).lerp(tip, Kit.ss(0.86, 1.0, t))
				g.vert(c + d * rr, (d + dir * 0.15).normalized() * (1.0 if skin == 0 else -1.0), Color(col.r, col.g, col.b, 0.9), 0.05, dir, ids, PackedFloat32Array([1.0 - up, up, 0, 0]))
		for i in rows:
			for j in cols:
				var a := first + i * (cols + 1) + j
				g.tri(a, a + cols + 1, a + 1)
				g.tri(a + 1, a + cols + 1, a + cols + 2)


## One lock of hair: from p along d, `n` is the way it faces.
static func blade(g: Kit.Geo, p: Vector3, d: Vector3, n: Vector3, long: float, wide: float, col: Color, tip: Color, b: PackedInt32Array, w: PackedFloat32Array, droop := 0.15) -> void:
	var s := d.cross(n).normalized()
	var i := g.vert(p - s * wide, n, col, 0.04, d, b, w)
	g.vert(p + s * wide, n, col, 0.04, d, b, w)
	g.vert(p + d * long * 0.5 + s * wide * 0.4, n, col, 0.04, d, b, w)
	g.vert(p + d * long - Vector3(0, long * droop, 0), n, tip, 0.04, d, b, w)
	g.tri(i, i + 2, i + 3)
	g.tri(i, i + 1, i + 2)


## Hair along a line on the skin (a mane, a beard under the neck). pts: points outside the skin; into: which way the skin is
## from there; lie: (t 0..1, rng) -> direction of one lock; long: (t) -> metres.
static func fringe(g: Kit.Geo, s: Kit.Sculpt, pts: Array, into: Vector3, count: int, lie: Callable, long: Callable, cols: Array, spread: float, sd := 5, thick := 0.16, face := Vector3.ZERO) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for k in count:
		var t := (k + rng.randf()) / count
		var q := t * (pts.size() - 1)
		var p: Vector3 = (pts[int(q)] as Vector3).lerp(pts[mini(int(q) + 1, pts.size() - 1)], q - int(q))
		p.x += rng.randf_range(-spread, spread)
		p = s.hit(p, into)
		var d: Vector3 = (lie.call(t, rng) as Vector3).normalized()
		var l: float = float(long.call(t)) * rng.randf_range(0.75, 1.2)
		var bw := s.pull(p, s.all)
		var n := Vector3(1.0 if rng.randf() < 0.5 else -1.0, rng.randf_range(-0.3, 0.5), rng.randf_range(-0.6, 0.6))
		if face != Vector3.ZERO:
			n = face + n * 0.35
		n = (n - d * n.dot(d)).normalized()
		var c: Color = (cols[0] as Color).lerp(cols[1], rng.randf())
		blade(g, p - d * 0.008, d, n, l, l * thick * rng.randf_range(0.8, 1.25), Color(c.r, c.g, c.b, 0.9), Color(c.r, c.g, c.b, 0.9).lightened(0.08), bw[0], bw[1])


## A full sack: a box with everything round. e: 0.3 nearly a box ... 1 an egg. col: (point on it, -1..1 each way) -> Color.
static func sack(g: Kit.Geo, c: Vector3, h: Vector3, e: float, col: Callable, rot := Vector3.ZERO, segs := 16, rings := 9, slump := 0.0) -> void:
	var bs := Basis.from_euler(rot)
	var pw := func(v: float, q: float) -> float: return signf(v) * pow(absf(v), q)
	var base := g.P.size()
	for i in rings + 1:
		var v := PI * i / rings
		for j in segs + 1:
			var u := TAU * j / segs
			var d := Vector3(pw.call(sin(v), e) * pw.call(cos(u), e), pw.call(cos(v), e), pw.call(sin(v), e) * pw.call(sin(u), e))
			var n := Vector3(pw.call(sin(v), 2.0 - e) * pw.call(cos(u), 2.0 - e) / h.x, pw.call(cos(v), 2.0 - e) / h.y, pw.call(sin(v), 2.0 - e) * pw.call(sin(u), 2.0 - e) / h.z)
			var p := d * h
			p *= Vector3(1.0 + slump * (0.5 - d.y * 0.5), 1.0, 1.0 + slump * 0.6 * (0.5 - d.y * 0.5))
			var cc: Color = col.call(d)
			g.v(c + bs * p, (bs * n).normalized(), cc)
	for i in rings:
		for j in segs:
			var a := base + i * (segs + 1) + j
			if i > 0:
				g.tri(a, a + segs + 1, a + 1)
			if i < rings - 1:
				g.tri(a + 1, a + segs + 1, a + segs + 2)


## A twisted rope along points (closed: back to the first one): two strands, one light and one dark, round each other.
static func rope(g: Kit.Geo, pts: Array, r: float, col: Color, closed := false, segs := 5, plain := false) -> void:
	var l := pts.duplicate()
	if closed:
		l.append(pts[0])
	var len := 0.0
	for i in l.size() - 1:
		len += (l[i] as Vector3).distance_to(l[i + 1])
	var n := maxi(l.size() - 1, int(len / (r * (9.0 if plain else 4.4))))
	var path: Array[Vector3] = []
	var seg := 0
	var gone := 0.0
	for i in n + 1:
		var want := len * i / n
		while seg < l.size() - 2 and gone + (l[seg] as Vector3).distance_to(l[seg + 1]) < want:
			gone += (l[seg] as Vector3).distance_to(l[seg + 1])
			seg += 1
		var d := (l[seg] as Vector3).distance_to(l[seg + 1])
		path.append((l[seg] as Vector3).lerp(l[seg + 1], clampf((want - gone) / maxf(d, 1e-6), 0.0, 1.0)))
	var base := g.P.size()
	var u := Vector3.ZERO
	for i in n + 1:
		var t := (path[mini(i + 1, n)] - path[maxi(i - 1, 0)])
		if closed and (i == 0 or i == n):
			t = path[1] - path[n - 1]
		t = t.normalized()
		if i == 0:
			u = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		for j in segs + 1:
			var an := TAU * j / segs
			var tw := cos(an * 2.0 - i * 1.9)
			var o := u * cos(an) + w * sin(an)
			var c := col if plain else col.darkened(clampf(0.16 - 0.30 * tw, 0.0, 0.42))
			g.v(path[i] + o * r * (1.0 if plain else 1.0 + 0.10 * tw), o, c)
	for i in n:
		for j in segs:
			var a := base + i * (segs + 1) + j
			g.tri(a, a + segs + 1, a + 1)
			g.tri(a + 1, a + segs + 1, a + segs + 2)


## A woven cloth over the body, every stitch a colour of its own (nothing bleeds): along a - b inside the body, from arc.x to
## arc.y round it (0 = straight up, + = towards the right side). col: (i along, j round) -> Color; a colour with alpha 1 = a hole.
## Gives back the points along its two lower edges and round its ends, for tassels: [left, right].
static func rug(g: Kit.Geo, s: Kit.Sculpt, a: Vector3, b: Vector3, arc: Vector2, thick: float, nu: int, nv: int, col: Callable) -> Array:
	var pts := PackedVector3Array()
	var out := PackedVector3Array()
	var bw: Array = []
	for i in nu + 1:
		for j in nv + 1:
			var an := lerpf(arc.x, arc.y, float(j) / nv)
			var d := Vector3(sin(an), cos(an), 0)
			var c := a.lerp(b, float(i) / nu)
			var p := s.hit(c + d * 1.6, -d, 3.0)
			pts.append(p + d * thick)
			out.append(d)
			bw.append(s.pull(p, s.all))
	var nrm := PackedVector3Array()
	for i in nu + 1:
		for j in nv + 1:
			var k := i * (nv + 1) + j
			var du := pts[mini(i + 1, nu) * (nv + 1) + j] - pts[maxi(i - 1, 0) * (nv + 1) + j]
			var dv := pts[i * (nv + 1) + mini(j + 1, nv)] - pts[i * (nv + 1) + maxi(j - 1, 0)]
			var n := du.cross(dv).normalized()
			nrm.append(n if n.dot(out[k]) > 0.0 else -n)
	for i in nu:
		for j in nv:
			var c: Color = col.call(i, j)
			if c.a >= 1.0:
				continue
			var q := [i * (nv + 1) + j, (i + 1) * (nv + 1) + j, (i + 1) * (nv + 1) + j + 1, i * (nv + 1) + j + 1]
			var f := g.P.size()
			for e: int in q:
				g.vert(pts[e], nrm[e], c, 0.03, Vector3(0, 0, 1), bw[e][0], bw[e][1])
			g.tri(f, f + 1, f + 2)
			g.tri(f, f + 2, f + 3)
			# the edge has a thickness
			for e: Array in [[i == 0, 0, 3], [i == nu - 1, 1, 2], [j == 0, 0, 1], [j == nv - 1, 3, 2]]:
				if e[0]:
					var v := g.P.size()
					var mid := (pts[q[0]] + pts[q[2]]) * 0.5
					for x: int in [e[1], e[2]]:
						var y: int = q[x]
						var sn := ((pts[q[e[1]]] + pts[q[e[2]]]) * 0.5 - mid).normalized()
						g.vert(pts[y], sn, c.darkened(0.15), 0.03, Vector3(0, 0, 1), bw[y][0], bw[y][1])
						g.vert(pts[y] - out[y] * thick * 1.7, sn, c.darkened(0.45), 0.03, Vector3(0, 0, 1), bw[y][0], bw[y][1])
					g.tri(v, v + 1, v + 2)
					g.tri(v + 1, v + 3, v + 2)
	var left: Array = []
	var right: Array = []
	for i in nu + 1:
		left.append([pts[i * (nv + 1)], bw[i * (nv + 1)]])
		right.append([pts[i * (nv + 1) + nv], bw[i * (nv + 1) + nv]])
	return [left, right]


## Eyelashes on the upper lid: they go down with it.
static func lashes(g: Kit.Geo, side: String, r: float, dir: Vector3, count: int, long: float, col: Color) -> void:
	dir = dir.normalized()
	var c := g.rig.at[g.rig.id("Lid" + side)]
	var sd := dir.cross(Vector3.UP).normalized()
	var up := sd.cross(dir)
	g.on("Lid" + side, 0.1)
	for i in count:
		var q := (i / float(count - 1) - 0.5) * 2.3
		var o := (dir * cos(q) + sd * sin(q)).normalized()
		var p := c + (o * cos(0.42) + up * sin(0.42)) * r * 1.12
		g.tube([p, p + (o + up * 0.05) * long * 0.55, p + (o * 0.9 + up * 0.45) * long], [r * 0.085, r * 0.06, r * 0.012], col, 3, Vector3.ZERO, 1.0, false)


## The node the game gets. made: {rig, mesh, far, bags, bags_far, mat, figures}
static func spawn(kind: String, made: Dictionary, extra: Dictionary = {}) -> Node3D:
	var rig: Kit.Rig = made["rig"]
	var a := {"legs": Kit.quad_legs(rig), "f": made["figures"], "al": 0.0, "gz": 0.0, "nz": 0.0, "ch": 0.0, "rl": 0.0, "rk": 0, "rs": 2, "rt": 2.0 + randf() * 4.0}
	a.merge(extra, true)
	var m := Kit.spawn(kind, rig, made["mesh"], made["mat"], a)
	a = m.get_meta("an")
	var sk := m.get_node("Skeleton") as Skeleton3D
	a["pose"] = Ape.Bones.new(rig, sk)
	var near := sk.get_node("Mesh") as MeshInstance3D
	near.visibility_range_end = FAR
	near.visibility_range_end_margin = 2.0
	var bags: Array = []
	for q: Array in [["Far", "far", true], ["Bags", "bags", false], ["BagsFar", "bags_far", true]]:
		var n := MeshInstance3D.new()
		n.name = q[0]
		n.mesh = made[q[1]]
		n.material_override = made["mat"]
		sk.add_child(n)
		n.skeleton = NodePath("..")
		n.skin = near.skin
		n.extra_cull_margin = 0.6
		if q[2]:
			n.visibility_range_begin = FAR
			n.visibility_range_begin_margin = 2.0
		else:
			n.visibility_range_end = FAR
			n.visibility_range_end_margin = 2.0
		if str(q[0]).begins_with("Bags"):
			bags.append(n)
	a["bags"] = bags
	var spots: Array = []
	for q: Array in (made["figures"] as Dictionary)["spots"]:
		var n := Node3D.new()
		n.name = q[0]
		m.add_child(n)
		spots.append([n, rig.id(q[1]), (q[2] as Vector3) - rig.at[rig.id(q[1])], q[3]])
	a["spots"] = spots
	var ids := {}
	for n in rig.names:
		ids[n] = rig.id(n)
	a["id"] = ids
	move(m, a, {}, 0.0)
	return m


## Which way something points: -Z along f, +Y along u.
static func facing(f: Vector3, u: Vector3) -> Basis:
	return Basis.looking_at(f, u)


# ================================================================= moving
## Four feet like the workshop's gait(), with this animal's own order of feet (a camel moves both legs of one side together).
static func steps(a: Dictionary, g: Dictionary, dt: float) -> void:
	var sp: float = a["sp"]
	var h: float = g["h"]
	var gt := Kit.ss(float(g["trot"]) * 0.75, float(g["trot"]) * 1.1, sp) + Kit.ss(float(g["gal"]) * 0.8, float(g["gal"]) * 1.1, sp)
	var gg := Kit.ease_to(a["g"], gt, dt, 3.5)
	a["g"] = gg
	var du: Array = g["duty"]
	var duty: float = lerpf(du[0], du[1], gg) if gg < 1.0 else lerpf(du[1], du[2], gg - 1.0)
	var stride: float = maxf(2.3 * h * pow(sp * sp / (9.8 * h), 0.3), 0.02)
	duty = minf(duty, float(g["smax"]) / stride)
	var ph := fposmod(float(a["ph"]) + sp / stride * dt, 1.0)
	a["ph"] = ph
	a["c"] = ph * TAU
	var half := duty * stride * 0.5
	var mw: float = a["mw"]
	var fz := PackedFloat32Array([0, 0, 0, 0])
	var fy := PackedFloat32Array([0, 0, 0, 0])
	var fp := PackedFloat32Array([0, 0, 0, 0])
	var lift: float = float(g["lift"]) * (0.65 + 0.35 * minf(gg, 1.5))
	var heel: float = g["heel"]
	var fold: float = g["fold"]
	var order: Array = g["order"]
	for i in 4:
		var o: float = lerpf(order[0][i], order[1][i], gg) if gg < 1.0 else lerpf(order[1][i], order[2][i], gg - 1.0)
		var u := fposmod(ph + o, 1.0)
		if u < duty:
			var s := u / duty
			fz[i] = lerpf(-half, half, s) * mw
			fp[i] = -heel * Kit.ss(0.6, 1.0, s) * mw
		else:
			var s := (u - duty) / (1.0 - duty)
			var e := s * s * (3.0 - 2.0 * s)
			fz[i] = lerpf(half, -half, e) * mw
			fy[i] = sin(PI * pow(s, 0.8)) * lift * mw
			fp[i] = (-heel * (1.0 - Kit.ss(0.0, 0.5, s)) - fold * sin(PI * minf(1.0, s * 1.25)) + 0.2 * sin(PI * Kit.ss(0.6, 1.0, s))) * mw
	a["fz"] = fz
	a["fy"] = fy
	a["fp"] = fp


static func _to(a: Dictionary, key: String, to: float, dt: float, rate: float) -> float:
	var v := Kit.ease_to(a[key], to, dt, rate)
	if absf(v - to) < 0.0008:
		v = to
	a[key] = v
	return v * v * (3.0 - 2.0 * v)


static func move(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var F: Dictionary = a["f"]
	var B: Dictionary = a["id"]
	var t := Kit.life(m, a, st, dt, F["look"])
	var ps: Ape.Bones = a["pose"]
	var sd: float = a["sd"]
	steps(a, F["gait"], dt)
	var mw: float = a["mw"]
	var k: float = F["k"]
	var calm := mw < 0.3
	var gz := _to(a, "gz", 1.0 if bool(st.get("graze", false)) and calm else 0.0, dt, 2.4)
	var nz := _to(a, "nz", clampf(float(st.get("nuzzle", 0.0)), 0.0, 1.0) if calm else 0.0, dt, 3.2) * (1.0 - gz)
	var al := _to(a, "al", maxf(1.0 if bool(st.get("alert", false)) else 0.0, Kit.ss(0.15, 0.6, float(st.get("alarm", 0.0)))), dt, 6.0) * (1.0 - gz) * (1.0 - nz)
	var ch := _to(a, "ch", 1.0 if bool(st.get("chew", false)) or bool(st.get("graze", false)) else 0.0, dt, 4.0) * (1.0 - al) * (1.0 - 0.7 * mw)
	var bags := bool(st.get("bags", true))
	for n: MeshInstance3D in a["bags"]:
		if n.visible != bags:
			n.visible = bags
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var walk := mw * (1.0 - trot) * (1.0 - gal)
	var pace: float = F["pace"]
	var br := sin(t * (1.5 + 2.2 * mw) + sd)
	var bend: float = a["bend"]
	var sinc := sin(c)
	# an old hand rests a hind leg when nothing happens
	a["rt"] = float(a["rt"]) - dt
	if float(a["rt"]) < 0.0:
		a["rt"] = randf_range(5.0, 11.0)
		a["rk"] = 0 if int(a["rk"]) != 0 else 2 + randi() % 2
		if int(a["rk"]) != 0 and float(a["rl"]) < 0.02:
			a["rs"] = a["rk"]
	var rs: int = a["rs"]
	var rl := _to(a, "rl", 1.0 if int(a["rk"]) == rs and mw < 0.05 and al < 0.1 and float(a["still"]) > 1.5 else 0.0, dt, 2.2)
	var rg := (-1.0 if rs == 2 else 1.0) * rl
	# ---- the trunk
	var bob := k * (-0.013 * walk * cos(2.0 * c) + 0.028 * trot * (1.0 - 0.4 * pace) * cos(2.0 * c - 2.2) + 0.058 * gal * cos(c + 1.2))
	ps.turn(B["Root"], 0.10 * gal * -cos(c - 0.9) + 0.012 * mw * sin(2.0 * c) - float(F["bow"]) * gz - 0.012 * nz, 0.0, -bend * 0.08 * mw + (0.018 + 0.045 * pace) * sinc * (walk + trot) - 0.022 * rg,
		Vector3(k * (0.012 + 0.035 * pace) * sinc * (walk + trot) + 0.018 * k * rg, bob - 0.018 * k * mw + 0.004 * br - float(F["dip"]) * gz - 0.006 * k * rl, -0.020 * k * nz))
	ps.turn(B["Hips"], -0.08 * gal * sinc, 0.055 * sinc * (walk + trot) - bend * 0.2, 0.035 * sinc * mw - 0.035 * rg)
	ps.turn(B["Chest"], 0.065 * gal * sinc + 0.004 * br, -0.045 * sinc * (walk + trot) + bend * 0.25, -0.02 * sinc * mw)
	if B.has("Hump"):
		ps.local(B["Hump"], Quaternion.from_euler(Vector3(0.05 * gal * sin(c - 0.6), 0.0, 0.075 * sin(c - 0.7) * (walk + trot))))
	# ---- neck and head
	var ly: float = float(a["ly"]) * (1.0 - 0.85 * nz) * (1.0 - 0.6 * gz) * (1.0 - 0.3 * al)
	var lp: float = float(a["lp"]) * (1.0 - 0.7 * nz)
	var nod := sin(2.0 * c + 0.9)
	var rub := nz * sin(t * 1.7 + sd)
	var tear := gz * pow(maxf(0.0, sin(t * 2.3 + sd)), 6.0)          # pulls at the grass
	var ns: Array = F["neck"]
	var n := ns.size()
	for i in n:
		var q: Array = ns[i]
		var last := i == n - 1
		ps.turn(B[q[0]], mw * float(q[1]) + gal * float(q[2]) + gz * float(q[3]) + nz * float(q[4]) + al * float(q[5]) + float(q[6]) * nod * (walk + 0.6 * trot + 1.4 * gal)
			+ lp * (0.6 if last else 0.35) + (0.012 * sin(t * 0.7 + sd) + 0.030 * rub + 0.03 * tear) * (-0.6 if last else 1.0),
			ly * float(q[7]) + bend * (0.1 if last else 0.25) + (0.10 * gz * sin(t * 0.45 + sd) if i == 0 else 0.0) + (0.035 * rub if last else 0.0),
			(0.07 * sin(t * 0.37 + sd * 2.0) * (1.0 - mw) * (1.0 - gz) + 0.10 * nz * sin(t * 0.6 + sd)) if last else 0.0)
	# ---- the face: grinding from side to side, lips that go with it, eyes before the head
	var gr: float = F["grind"]
	var cp := t * float(F["chews"])
	ps.local(B["Jaw"], Quaternion.from_euler(Vector3(-0.055 * ch * (1.0 + sin(cp)) - 0.10 * gal * (0.5 + 0.5 * sinc), gr * ch * cos(cp), 0.0)))
	var feel := sin(t * 5.0) * maxf(nz * 0.5, gz * 0.8)                # soft lips, feeling about
	ps.local(B["LipT"], Quaternion.from_euler(Vector3(0.10 * feel + 0.05 * ch * sin(cp + 0.8), gr * 0.5 * ch * cos(cp - 0.6), 0.0)), Vector3(0.05 * gr * ch * cos(cp - 0.6), 0.003 * k * ch * sin(cp) + 0.003 * k * feel, 0.0))
	ps.local(B["LipB"], Quaternion.from_euler(Vector3(-0.10 * ch * (0.5 + 0.5 * sin(cp + 0.5)) - 0.06 * nz, 0.0, 0.0)))
	var ex := clampf((float(a["gy"]) - float(a["ly"])) * 0.4, -0.25, 0.25) * (1.0 - nz)
	var eq := Quaternion.from_euler(Vector3(-0.2 * gz, ex, 0.0))
	var lid: float = maxf(-1.12, -1.10 * float(a["blink"]) - float(F["lid"]) * (1.0 - 0.8 * al) - 0.50 * nz * (0.85 + 0.15 * sin(t * 0.9 + sd)) - 0.12 * gz - 0.10 * rl)
	var eb: Array = F["ears"]
	var ld: Vector3 = F["eye"]
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		ps.local(B["Eye" + side], eq)
		# the lid turns about the line across the eye, whichever way the eye looks
		ps.local(B["Lid" + side], Quaternion(Vector3(ld.x * sg, 0.0, ld.z).cross(Vector3.UP).normalized(), lid))
		# ears: each minds its own business, both forward when something's up, sideways and soft when it's happy
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		var idle := sin(t * 0.55 + sd + i * 2.4) * (1.0 - al) * (1.0 - 0.5 * nz)
		var back := float(eb[0]) * (0.5 + 0.5 * idle) * (1.0 - gz * 0.4) + float(eb[1]) * gal + float(eb[2]) * nz + float(eb[3]) * al + 0.05 * nod * mw + 0.10 * trot
		var out := float(eb[4]) * nz + float(eb[5]) * al + 0.30 * fl + float(eb[6]) * rl
		ps.turn(B["Ear" + side], back, -sg * (0.45 * idle - 0.35 * al + 0.5 * nz), -sg * out)
		ps.local(B["EarB" + side], Quaternion.from_euler(Vector3(0.12 * sin(t * 1.3 + i) * (1.0 - al) + 0.12 * nod * mw + 0.10 * nz, 0.0, -sg * (0.20 * fl + 0.12 * nz + 0.10 * rl))))
	# ---- the tail: hangs, swings, and now and then a proper swish at a fly
	var sw := 0.10 * sin(t * 1.3 + sd) + 0.75 * pow(maxf(0.0, sin(t * 0.41 + sd * 1.7)), 10.0) * sin(t * 5.5)
	ps.turn(B["Tail1"], -0.10 * mw - 0.35 * gal - 0.15 * al, 0.0, sw * 0.6 + 0.05 * sinc * mw)
	ps.turn(B["Tail2"], -0.12 * gal, 0.0, sw * 0.9 - 0.03 * sin(t * 1.3 + sd - 0.8))
	ps.local(B["Tail3"], Quaternion.from_euler(Vector3(-0.10 * gal, 0.0, 0.11 * sin(t * 1.3 + sd - 1.1) + 0.82 * pow(maxf(0.0, sin(t * 0.41 - 0.05 + sd * 1.7)), 10.0) * sin(t * 5.5 - 0.9))))
	# ---- what it carries swings a little
	if bags:
		var g2 := (0.045 * sin(2.0 * c - 0.6) * (1.0 - pace) + 0.075 * pace * sin(c - 0.5)) * (walk + trot) + 0.09 * gal * absf(sin(c + 0.4))
		ps.local(B["BagL"], Quaternion.from_euler(Vector3(0.05 * gal * sinc, 0.0, -absf(g2) * 0.7)))
		ps.local(B["BagR"], Quaternion.from_euler(Vector3(0.05 * gal * sinc, 0.0, absf(g2) * 0.7)))
	# ---- legs
	var legs: Array = a["legs"]
	var fz: PackedFloat32Array = a["fz"]
	var fy: PackedFloat32Array = a["fy"]
	var fp: PackedFloat32Array = a["fp"]
	var straddle: float = F["straddle"]
	for i in 4:
		var p := Vector3(0, fy[i], fz[i])
		var tip := fp[i]
		if gz > 0.0 and i < 2:                    # one front foot forward, one back, to get down to the grass
			p += Vector3((-0.25 if i == 0 else 0.25) * straddle, 0, -straddle if i == 0 else straddle * 0.7) * gz
		if rl > 0.0 and i == rs:
			p += Vector3(0, 0.006 * k, -0.055 * k) * rl
			tip -= 0.42 * rl
		Kit.plant(ps, legs[i], p, tip, 0.0 if p.y < 0.01 else 0.9)
	# ---- the places a hand, a medal and a camera want to know
	for q: Array in a["spots"]:
		var rq: Quaternion = ps.q[q[1]]
		(q[0] as Node3D).transform = Transform3D(Basis(rq) * (q[3] as Basis), ps.p[q[1]] + rq * (q[2] as Vector3))
