extends RefCounted
## Riverlong, the giant anaconda (models_monster.gd loads this file; see its header for the API). Only in Hold the Line's hunt 5.
## 108 m of snake in the model (45 m in the game), as thick as a car is high: olive green, dark blotches in pairs down its back, ochre
## eyes along the sides, a pale belly (the "snake" shader draws them, scale by scale), a broad flat head with amber eyes and a black
## stripe behind them, a forked tongue. The weak spot: the pale soft throat (Hit_Throat).
## Skeleton (rest = stretched out straight along +Z, head to the front, the middle of the body CY above the ground):
##   Root > Head > Jaw, Tongue, LidL, LidR;  Root > S0 ... S35 (3 m apart; every one of them hangs on the root)
## The body goes wherever the game says: st "spine" = NB + 1 points in the model's own metres (0 = where the neck meets the head, then S1 ...).
##   more st: heap (rolled up, for the shelf), hy / hp (the head turned / nodding more than the body says), open (jaw 0..1), tongue (0..1), lid (1 = shut), ember (throat)
## Without a spine it lies there in a lazy S with its head up.

const M := preload("res://scripts/battle/models_monster.gd")

const SEG := 3.0
const NB := 36
const CY := 2.3
const AMBER := Color(1.0, 0.66, 0.12)
const OLIVE := Color(0.33, 0.37, 0.17)
const PALE := Color(0.86, 0.80, 0.56)


static func _r(z: float) -> float:
	var a := lerpf(1.72, 2.3, smoothstep(2.0, 24.0, z))
	return maxf(0.18, a * (1.0 - pow(clampf((z - 58.0) / 50.0, 0.0, 1.0), 1.5) * 0.93))


static func _bones() -> Array:
	var spec := [["Root", -1, Vector3.ZERO], ["Head", 0, Vector3(0, CY, 0)], ["Jaw", 1, Vector3(0, -0.45, -1.0)], ["Tongue", 1, Vector3(0, -0.75, -6.0)],
		["LidL", 1, Vector3(-2.25, 0.95, -4.7)], ["LidR", 1, Vector3(2.25, 0.95, -4.7)]]
	for k in NB:
		spec.append(["S%d" % k, 0, Vector3(0, CY, SEG * k)])
	return M.bones(spec)


static func build_tree() -> Node3D:
	var root := Node3D.new()
	root.name = "snake"
	var bones := _bones()
	var g := M.gpos(bones)
	var bi := M.bidx(bones)
	var b := M.SB.new()
	b.skinned = true
	b.dirt = 0.0
	# ---- the body
	var cpts := PackedVector3Array()
	var own := PackedInt32Array()
	for k in NB:
		cpts.append(g["S%d" % k])
		own.append(bi["S%d" % k])
	var path := PackedVector3Array()
	var rad := PackedVector3Array()
	var z := 0.0
	while z <= SEG * NB + 0.01:
		var r := _r(z)
		path.append(Vector3(0, CY, z))
		rad.append(Vector3(r * 1.06, r * 0.97, r * 0.86))
		z += 1.0
	b.use("snake")
	b.raw(OLIVE, 0.5)
	b.m1 = 1.0
	M.tube(b, path, rad, Vector3.UP, 24, 1, 2.0, [cpts, own], 1.5, 0.0, 0.6)
	# ---- the head: broad and flat
	b.rigid(bi["Head"])
	b.m1 = 0.0
	var H: Vector3 = g["Head"]
	var top := [[1.6, 0.0, 1.75, 1.62, 1.5], [0.0, 0.05, 1.95, 1.68, 1.3], [-1.6, 0.12, 2.6, 1.72, 0.8], [-3.2, 0.16, 3.12, 1.72, 0.55], [-4.8, 0.08, 2.95, 1.5, 0.5],
		[-6.4, -0.04, 2.35, 1.2, 0.48], [-7.9, -0.16, 1.85, 0.95, 0.45], [-8.9, -0.24, 1.35, 0.72, 0.4], [-9.4, -0.28, 0.7, 0.42, 0.3]]
	var hp := PackedVector3Array()
	var hr := PackedVector3Array()
	for q: Array in top:
		hp.append(H + Vector3(0, q[1], q[0]))
		hr.append(Vector3(q[2], q[3], q[4]))
	var paint := func(_f: float, p: Vector3, o: Vector3) -> Color:
		var q := p - H
		var c := OLIVE.lerp(Color(0.42, 0.44, 0.22), clampf(o.y, 0.0, 1.0) * 0.6)
		var stripe := smoothstep(0.55, 0.8, absf(o.x)) * smoothstep(-0.15, 0.15, o.y) * (1.0 - smoothstep(0.42, 0.62, o.y)) * smoothstep(-5.4, -4.6, q.z)
		c = c.lerp(Color(0.05, 0.045, 0.03), stripe * 0.95)
		c = c.lerp(Color(0.10, 0.10, 0.05), smoothstep(0.78, 0.95, o.y) * smoothstep(-2.6, 0.6, q.z) * 0.7)
		return c.lerp(PALE, 1.0 - smoothstep(-0.55, -0.12, o.y))
	M.tube(b, hp, hr, Vector3.UP, 28, 3, 2.3, [], 1.5, 0.0, 0.25, paint)
	for sx: float in [-1.0, 1.0]:                  # brows, and cheeks
		b.col = OLIVE.darkened(0.25)
		M.blob(b, H + Vector3(sx * 1.95, 1.62, -4.5), Vector3(0.75, 0.32, 1.65), Basis(Vector3.BACK, -sx * 0.35) * Basis(Vector3.RIGHT, -0.10), 12, 6)
		b.col = OLIVE.lerp(PALE, 0.35)
		M.blob(b, H + Vector3(sx * 2.0, -0.12, -2.0), Vector3(1.0, 0.85, 2.0), Basis.IDENTITY, 12, 8)
	# eyes: amber, a slit in them, a shining dot
	b.use("horn")
	for sx: float in [-1.0, 1.0]:
		var e := H + Vector3(sx * 2.25, 0.95, -4.7)
		b.raw(AMBER, 0.12, 0.0, 0.10)
		M.blob(b, e, Vector3(0.82, 0.82, 0.82), Basis.IDENTITY, 18, 12)
		b.raw(Color(0.02, 0.02, 0.015), 0.1)
		var d := Vector3(sx * 0.80, 0.10, -0.60).normalized()
		M.blob(b, e + d * 0.62, Vector3(0.15, 0.56, 0.24), Basis.looking_at(d, Vector3.UP), 10, 8)
		b.raw(Color(1, 1, 1), 0.1, 0.0, 0.3)
		M.blob(b, e + (d + Vector3(0, 0.42, 0)).normalized() * 0.76, Vector3(0.11, 0.11, 0.11), Basis.IDENTITY, 6, 4)
		b.raw(Color(0.03, 0.03, 0.02), 0.5)
		M.blob(b, H + Vector3(sx * 0.78, 0.18, -8.95), Vector3(0.16, 0.20, 0.22), Basis.IDENTITY, 8, 5)
	b.use("snake")
	b.raw(OLIVE.darkened(0.12), 0.5)
	for side: String in ["L", "R"]:
		b.rigid(bi["Lid" + side])
		M.blob(b, g["Lid" + side], Vector3(0.95, 0.95, 0.95), Basis.IDENTITY, 14, 8)
	# ---- the lower jaw
	b.rigid(bi["Jaw"])
	var J := H
	var low := [[0.4, -1.0, 1.7, 0.45, 1.05], [-1.6, -1.05, 2.5, 0.42, 0.92], [-3.4, -1.0, 2.78, 0.40, 0.85], [-5.4, -0.92, 2.35, 0.36, 0.78], [-7.4, -0.86, 1.8, 0.32, 0.62],
		[-8.6, -0.82, 1.25, 0.28, 0.45], [-9.1, -0.80, 0.65, 0.2, 0.3]]
	var jp := PackedVector3Array()
	var jr := PackedVector3Array()
	for q: Array in low:
		jp.append(J + Vector3(0, q[1], q[0]))
		jr.append(Vector3(q[2], q[3], q[4]))
	M.tube(b, jp, jr, Vector3.UP, 24, 2, 2.2, [], 1.5, 0.3, 0.2, func(_f: float, _p: Vector3, o: Vector3) -> Color: return OLIVE.lerp(PALE, 1.0 - smoothstep(-0.2, 0.45, o.y)))
	# the inside: pink, and teeth that hold on rather than cut
	b.use("skin")
	b.raw(Color(0.82, 0.45, 0.42), 0.4)
	M.blob(b, J + Vector3(0, -0.70, -4.4), Vector3(2.1, 0.22, 4.0), Basis.IDENTITY, 18, 6)
	b.rigid(bi["Head"])
	M.blob(b, H + Vector3(0, -0.36, -4.4), Vector3(2.4, 0.20, 4.2), Basis.IDENTITY, 18, 6)
	b.raw(Color(0.45, 0.14, 0.16), 0.5)
	M.blob(b, H + Vector3(0, -0.55, -0.7), Vector3(1.5, 0.75, 1.0), Basis.IDENTITY, 14, 8)
	b.use("horn")
	b.raw(Color(0.95, 0.92, 0.80), 0.3)
	for sx: float in [-1.0, 1.0]:
		for q: Array in [[1.0, -8.0, 1.35], [1.75, -6.3, 0.95], [2.25, -4.6, 0.75], [2.4, -3.1, 0.6]]:
			var p := H + Vector3(sx * float(q[0]), -0.42, float(q[1]))
			M.cone(b, p + Vector3(0, 0.15, 0), p + Vector3(-sx * 0.1, -float(q[2]), 0.35), 0.24, 7)
	b.rigid(bi["Jaw"])
	for sx: float in [-1.0, 1.0]:
		for q: Array in [[0.85, -7.8, 0.95], [1.5, -6.2, 0.7], [1.95, -4.6, 0.6]]:
			var p := J + Vector3(sx * float(q[0]), -0.66, float(q[1]))
			M.cone(b, p - Vector3(0, 0.15, 0), p + Vector3(-sx * 0.1, float(q[2]), 0.3), 0.2, 7)
	# ---- the tongue
	b.rigid(bi["Tongue"])
	b.use("skin")
	b.raw(Color(0.80, 0.13, 0.20), 0.35)
	var T: Vector3 = g["Tongue"]
	M.tube(b, PackedVector3Array([T + Vector3(0, 0, 1.5), T + Vector3(0, 0, -2.0), T + Vector3(0, 0.1, -4.6)]), PackedVector3Array([Vector3(0.32, 0.14, 0.14), Vector3(0.30, 0.13, 0.13), Vector3(0.24, 0.12, 0.12)]), Vector3.UP, 8, 3)
	for sx: float in [-1.0, 1.0]:
		M.tube(b, PackedVector3Array([T + Vector3(sx * 0.08, 0.1, -4.3), T + Vector3(sx * 0.42, 0.22, -5.6), T + Vector3(sx * 1.05, 0.5, -6.9)]), PackedVector3Array([Vector3(0.15, 0.1, 0.1), Vector3(0.12, 0.08, 0.08), Vector3(0.03, 0.03, 0.03)]), Vector3.UP, 6, 3)
	# ---- the soft throat, right behind the jaw: pale, and it glows a little when it can't hide it
	b.use("glow")
	b.raw(Color(0.98, 0.84, 0.36), 0.45)
	b.fixed = [bi["Head"], bi["S1"], 0.35]
	for th: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var o := Vector3(sin(th), -cos(th), 0)
		M.blob(b, H + Vector3(0, 0, 2.0) + Vector3(o.x * 1.68, o.y * 1.38, 0), Vector3(0.62, 0.20, 2.0 - 0.6 * absf(th)), Basis(Vector3.BACK, th), 12, 6)
	b.fixed = []
	M.skin_mesh(root, "snake", b, bones)
	# ---- the game's nodes
	M.mark(root, "CamTarget", bi["Head"], H, H + Vector3(0, 0.5, -3.0))
	M.mark(root, "Mouth", bi["Head"], H, H + Vector3(0, -0.6, -9.2))
	M.hit(root, "Head", bi["Head"], H, H + Vector3(0, 0.1, -1.4), H + Vector3(0, 0.0, -7.0), 2.1)
	M.hit(root, "Throat", bi["S0"], g["S0"], g["S0"] + Vector3(0, -0.55, 1.0), g["S0"] + Vector3(0, -0.5, 3.2), 1.85, true)
	for k in range(1, NB - 1, 2):
		var p: Vector3 = g["S%d" % k]
		M.hit(root, "Body%d" % k, bi["S%d" % k], p, p + Vector3(0, 0, -2.2 if k > 1 else 0.6), p + Vector3(0, 0, 2.9), _r(SEG * k) * 0.98)
	return root


static func bind(_a: Dictionary) -> void:
	pass


## A lazy S on the ground, the head up: when nobody says where the body is.
static func lazy(clock: float) -> PackedVector3Array:
	var pts: Array[Vector3] = []
	for k in 13:                                  # the neck: up from the ground in an S, the head level
		var t := k / 12.0
		var q := 1.0 - t
		pts.append(Vector3(0, 9.0, -9.0) * q * q * q + Vector3(0, 9.6, -3.0) * 3.0 * q * q * t + Vector3(0, 1.0, 1.5) * 3.0 * q * t * t + Vector3(0, 2.0, 9.0) * t * t * t)
	for k in 60:
		pts.append(Vector3(6.0 * sin(k * 0.17 + 0.3 * sin(clock * 0.2)) * smoothstep(0.0, 6.0, k), 2.0, 9.0 + 2.0 * (k + 1)))
	var out := PackedVector3Array()
	var want := 0.0
	var at := 0.0
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		while want <= at + l and out.size() <= NB:
			var p := pts[i].lerp(pts[i + 1], (want - at) / l)
			out.append(Vector3(p.x, maxf(p.y, _r(SEG * out.size()) * 0.86) if p.y > 2.2 else _r(SEG * out.size()) * 0.86, p.z))
			want += SEG
		at += l
	return out


## Rolled up in a heap, his head on top (st "heap": the shelf in the team room).
static func heap() -> PackedVector3Array:
	var pts: Array[Vector3] = [Vector3(0, 9.6, -5.6), Vector3(0, 9.4, -2.4), Vector3(0.4, 8.6, 0.4)]
	for i in 78:
		var t := i / 77.0
		var a := -PI * 0.5 + 0.35 + TAU * 2.55 * t
		var r := lerpf(3.4, 9.4, pow(t, 0.8))
		pts.append(Vector3(cos(a) * r, lerpf(7.9, 2.0, smoothstep(0.0, 0.85, t)), sin(a) * r))
	var out := PackedVector3Array()
	var want := 0.0
	var at := 0.0
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		while want <= at + l and out.size() <= NB:
			out.append(pts[i].lerp(pts[i + 1], (want - at) / l))
			want += SEG
		at += l
	while out.size() <= NB:
		out.append(out[-1] + (out[-1] - out[-2]).normalized() * SEG)
	return out


static func pose(a: Dictionary, c: Dictionary, _dt: float, _ev: Array) -> void:
	var st: Dictionary = c["st"]
	var sp: PackedVector3Array = st.get("spine", PackedVector3Array())
	if sp.size() < NB + 1:
		sp = heap() if st.has("heap") else lazy(float(c["clock"]))
	var bi: Dictionary = a["bi"]
	M.pose_bone(a, 0, Vector3.ZERO, Quaternion.IDENTITY)
	var dirs: Array[Quaternion] = []
	for k in NB + 1:
		var d := sp[maxi(k - 1, 0)] - sp[mini(k + 1, NB)]
		if d.length_squared() < 1e-6:
			d = Vector3.FORWARD
		d = d.normalized()
		var x := d.cross(Vector3.UP)
		if x.length_squared() < 0.02:              # straight up: whichever way the next one looks
			x = (dirs[-1] * Vector3.RIGHT) if not dirs.is_empty() else Vector3.RIGHT
		x = (x - d * x.dot(d)).normalized()
		dirs.append(Quaternion(Basis(x, x.cross(d), -d)))
	for k in NB:
		M.pose_bone(a, bi["S%d" % k], sp[k], dirs[k])
	var h := Quaternion(Vector3.UP, float(st.get("hy", 0.0)) + clampf(float(c["ly"]), -0.8, 0.8) * float(st.get("looks", 0.0)))
	var n := Quaternion(Vector3.RIGHT, float(st.get("hp", 0.0)) + 0.25 * float(c["flinch"]))
	M.pose_bone(a, bi["Head"], sp[0], (dirs[0] * h * n).normalized())
	var open := clampf(float(st.get("open", 0.0)) + 0.3 * float(c["flinch"]), 0.0, 1.0)
	M.jaw(a, "Jaw", open * 0.95 - 0.07)
	a["mouth_tilt"] = open * 0.4
	var rest: Array[Vector3] = a["rest"]
	var tg := float(st.get("tongue", 0.0))
	M.pose_bone(a, bi["Tongue"], rest[bi["Tongue"]] + Vector3(0, -0.10 * open, 5.4 * (1.0 - tg)), Quaternion(Vector3.RIGHT, 0.11 * tg * sin(float(c["clock"]) * 26.0) - 0.3 * open))
	for nm: String in ["LidL", "LidR"]:
		M.pose_bone(a, bi[nm], rest[bi[nm]] + Vector3(-0.42 if nm == "LidR" else 0.42, 0.15, 0.25) * (1.0 - float(st.get("lid", 0.0))) * 1.3, Quaternion(Vector3.RIGHT, 0.7 * (1.0 - float(st.get("lid", 0.0)))))
