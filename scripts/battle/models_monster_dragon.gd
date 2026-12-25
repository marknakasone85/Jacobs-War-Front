extends RefCounted
## The Ember Queen, the dragon of the volcano (models_monster.gd loads this file; see its header for the API). In metres: 31 m from wing tip
## to wing tip, 24 m from nose to tail, her head 9 m up when she stands. Copper scales, plates of old gold underneath, a crown of five pale
## horns, wings like red glass when the sun is behind them. Across her chest run bright cracks (the "glow" part, Hit_Chest): her fire is right behind them.
## Skeleton (rest = standing on four legs, wings flat out to the sides; rest rotations identity):
##   Root > Hips > Spine > Chest > Neck1 > Neck2 > Neck3 > Head > (Jaw, LidL, LidR);  Hips > Tail1 > ... > Tail6;
##   Chest > ShoulderL/R > ElbowL/R > HandL/R;  Hips > LegL/R > KneeL/R > FootL/R;
##   Chest > WingL1/R1 (shoulder) > WingL2/R2 (elbow) > WingL3/R3 (wrist) > WingLa..c / WingRa..c (three fingers)
## The skin of the wings is one sheet per wing, hung between the fingers, the arm and her side (SB.pskin4: four bones a vertex).
## More in st: fly (0..1 in the air), beat (0..1 how hard her wings beat; 0 = she glides), land (0..1 she brakes: wings wide, feet first),
##   wing (0..1 how far her wings are open on the ground), sit (0..1 soaked: she sits up, coughs, chest towards you), bow (0..1 her head right down beside you),
##   hold (0..1 something in her front claws), lid (0 awake .. 1 eyes shut), trail (six angles, as with the lizard), dive (0..1 wings half in)
## Actions: roar (up on her hind legs, wings wide), breath, tail, wings (up, and both wings come down in front of her), strafe (in the air: head down, fire).
## Events: "beat" at every stroke of her wings in the air.

const M := preload("res://scripts/battle/models_monster.gd")
const K := preload("res://scripts/battle/models_mats.gd")

const BIG := 1.24                   # her head is drawn so much bigger than it was measured: you want to see her face
const BONES := [
	["Root", -1, Vector3.ZERO],
	["Hips", 0, Vector3(0, 4.3, 2.6)],
	["Spine", 1, Vector3(0, 0.2, -2.6)],
	["Chest", 2, Vector3(0, 0.3, -2.4)],
	["Neck1", 3, Vector3(0, 0.7, -1.5)],
	["Neck2", 4, Vector3(0, 1.15, -1.25)],
	["Neck3", 5, Vector3(0, 1.3, -0.8)],
	["Head", 6, Vector3(0, 0.95, -0.55)],
	["Jaw", 7, Vector3(0, -0.24, -0.15) * BIG],
	["LidL", 7, Vector3(-0.50, 0.30, -0.80) * BIG],
	["LidR", 7, Vector3(0.50, 0.30, -0.80) * BIG],
	["Tail1", 1, Vector3(0, -0.05, 1.6)],
	["Tail2", 11, Vector3(0, -0.35, 2.0)],
	["Tail3", 12, Vector3(0, -0.55, 2.1)],
	["Tail4", 13, Vector3(0, -0.65, 2.1)],
	["Tail5", 14, Vector3(0, -0.60, 2.0)],
	["Tail6", 15, Vector3(0, -0.45, 1.9)],
	["ShoulderL", 3, Vector3(-1.25, -0.7, 0.0)],
	["ElbowL", 17, Vector3(-0.15, -1.9, 0.75)],
	["HandL", 18, Vector3(0.05, -1.75, -0.85)],
	["ShoulderR", 3, Vector3(1.25, -0.7, 0.0)],
	["ElbowR", 20, Vector3(0.15, -1.9, 0.75)],
	["HandR", 21, Vector3(-0.05, -1.75, -0.85)],
	["LegL", 1, Vector3(-1.25, -0.3, 0.2)],
	["KneeL", 23, Vector3(-0.20, -1.8, -1.05)],
	["FootL", 24, Vector3(0.05, -1.75, 1.15)],
	["LegR", 1, Vector3(1.25, -0.3, 0.2)],
	["KneeR", 26, Vector3(0.20, -1.8, -1.05)],
	["FootR", 27, Vector3(-0.05, -1.75, 1.15)],
	["WingL1", 3, Vector3(-0.85, 1.15, 0.2)],
	["WingL2", 29, Vector3(-4.3, 0, 1.1)],
	["WingL3", 30, Vector3(-3.7, 0, -2.1)],
	["WingLa", 31, Vector3.ZERO],
	["WingLb", 31, Vector3.ZERO],
	["WingLc", 31, Vector3.ZERO],
	["WingR1", 3, Vector3(0.85, 1.15, 0.2)],
	["WingR2", 35, Vector3(4.3, 0, 1.1)],
	["WingR3", 36, Vector3(3.7, 0, -2.1)],
	["WingRa", 37, Vector3.ZERO],
	["WingRb", 37, Vector3.ZERO],
	["WingRc", 37, Vector3.ZERO],
]
const TAIL_TIP := Vector3(0, 0.35, 16.6)
## from the tail tip to the head: points, and half width / back / belly
const BODY_PTS := [Vector3(0, 0.45, 16.6), Vector3(0, 1.15, 14.3), Vector3(0, 1.65, 12.4), Vector3(0, 2.25, 10.4), Vector3(0, 2.90, 8.3), Vector3(0, 3.55, 6.2), Vector3(0, 4.15, 4.2),
	Vector3(0, 4.30, 2.6), Vector3(0, 4.40, 1.2), Vector3(0, 4.55, -0.2), Vector3(0, 4.80, -1.5), Vector3(0, 4.90, -2.6), Vector3(0, 5.35, -3.7), Vector3(0, 6.10, -4.65), Vector3(0, 6.95, -5.35), Vector3(0, 7.85, -5.9), Vector3(0, 8.75, -6.35)]
const BODY_RAD := [Vector3(0.05, 0.05, 0.05), Vector3(0.20, 0.20, 0.18), Vector3(0.32, 0.32, 0.28), Vector3(0.46, 0.46, 0.42), Vector3(0.64, 0.64, 0.58), Vector3(0.86, 0.86, 0.80), Vector3(1.14, 1.10, 1.06),
	Vector3(1.34, 1.22, 1.26), Vector3(1.20, 1.12, 1.14), Vector3(1.26, 1.18, 1.26), Vector3(1.48, 1.36, 1.56), Vector3(1.50, 1.36, 1.66), Vector3(1.18, 1.10, 1.30), Vector3(0.84, 0.86, 0.86), Vector3(0.66, 0.70, 0.64), Vector3(0.58, 0.60, 0.54), Vector3(0.54, 0.54, 0.46)]
const HEAD_TAB := [[0.45, 0.02, 0.56, 0.50, 0.32], [-0.15, 0.10, 0.68, 0.56, 0.30], [-0.70, 0.08, 0.60, 0.48, 0.26], [-1.25, 0.0, 0.43, 0.33, 0.22], [-1.85, -0.06, 0.34, 0.26, 0.19], [-2.35, -0.10, 0.30, 0.24, 0.17], [-2.62, -0.13, 0.17, 0.13, 0.11]]
const JAW_TAB := [[0.35, -0.06, 0.50, 0.12, 0.26], [-0.4, -0.10, 0.46, 0.12, 0.24], [-1.1, -0.10, 0.34, 0.11, 0.19], [-1.75, -0.07, 0.26, 0.10, 0.15], [-2.20, -0.05, 0.18, 0.08, 0.11]]
const BACK := Color(0.36, 0.12, 0.05)
const FLANK := Color(0.58, 0.27, 0.09)
const BELLY := Color(0.82, 0.60, 0.27)
const HORN := Color(0.90, 0.83, 0.68)
const CLAW := Color(0.16, 0.12, 0.10)
const TOOTH := Color(0.93, 0.90, 0.80)
const MOUTH := Color(0.40, 0.08, 0.05)
const SKIN := Color(0.62, 0.13, 0.045)
const CRACK := Color(1.0, 0.50, 0.08)
## the three fingers of a wing, from the wrist (right wing)
const FINGERS := [Vector3(7.0, 0, 1.2), Vector3(5.4, 0, 5.6), Vector3(2.0, 0, 7.6)]


# ================================================================= the model
static func _tab(tab: Array, z: float, col: int) -> float:
	for i in tab.size() - 1:
		var a: Array = tab[i]
		var b: Array = tab[i + 1]
		if z <= float(a[0]) and z >= float(b[0]):
			return lerpf(float(a[col]), float(b[col]), (float(a[0]) - z) / (float(a[0]) - float(b[0])))
	return float((tab[0] if z > float(tab[0][0]) else tab[tab.size() - 1])[col])


static func _body_at(u: float) -> Array:
	var n := BODY_PTS.size()
	var k := clampi(int(floor(u)), 0, n - 2)
	var t := u - k
	var p := func(q: float) -> Vector3:
		var kk := clampi(int(floor(q)), 0, n - 2)
		return M.cr(BODY_PTS[maxi(kk - 1, 0)], BODY_PTS[kk], BODY_PTS[kk + 1], BODY_PTS[mini(kk + 2, n - 1)], q - kk)
	var c: Vector3 = p.call(u)
	var d: Vector3 = ((p.call(minf(u + 0.03, n - 1.001)) as Vector3) - (p.call(maxf(u - 0.03, 0.0)) as Vector3)).normalized()
	var x := Vector3.UP.cross(d).normalized()
	return [c, d, d.cross(x).normalized(), (BODY_RAD[k] as Vector3).lerp(BODY_RAD[k + 1], t), x]


static func build_tree() -> Node3D:
	var root := Node3D.new()
	root.name = "dragon"
	var bones := M.bones(BONES)
	var g := M.gpos(bones)
	var bi := M.bidx(bones)
	var b := M.SB.new()
	b.skinned = true
	b.dirt = 0.0
	# ---- the body: one tube from the tip of her tail to her head
	var cp := PackedVector3Array([TAIL_TIP, g["Tail6"], g["Tail5"], g["Tail4"], g["Tail3"], g["Tail2"], g["Tail1"], g["Hips"], g["Spine"], g["Chest"], g["Neck1"], g["Neck2"], g["Neck3"], g["Head"]])
	var co := PackedInt32Array([bi["Tail6"], bi["Tail5"], bi["Tail4"], bi["Tail3"], bi["Tail2"], bi["Tail1"], bi["Hips"], bi["Hips"], bi["Spine"], bi["Chest"], bi["Neck1"], bi["Neck2"], bi["Neck3"], bi["Head"]])
	b.use("scale")
	b.raw(FLANK, 0.42)
	var paint := func(_f: float, p: Vector3, o: Vector3, up: Vector3) -> Color:
		var d := o.dot(up)
		var c := FLANK.lerp(BACK, smoothstep(0.05, 0.75, d)).lerp(BELLY, smoothstep(-0.38, -0.70, d))
		return c.darkened(0.16 * smoothstep(0.2, 0.9, sin(p.z * 2.1 + p.y)) * smoothstep(-0.2, 0.4, d))
	var mask := func(_f: float, _p: Vector3, o: Vector3, up: Vector3) -> Vector2:
		return Vector2(0.0, smoothstep(-0.32, -0.62, o.dot(up)))
	M.tube(b, PackedVector3Array(BODY_PTS), PackedVector3Array(BODY_RAD), Vector3.UP, 30, 4, 2.15, [cp, co], 1.0, 0.0, 0.0, paint, mask)
	# ---- plates that stand up along her back, small on the neck and the tail
	b.use("horn")
	for i in 44:
		var u := lerpf(15.4, 1.2, float(i) / 43.0)
		var fr := _body_at(u)
		var h := 0.16 + 0.52 * exp(-pow((u - 9.4) / 3.2, 2.0)) + 0.10 * exp(-pow((u - 14.0) / 1.0, 2.0))
		var top: Vector3 = (fr[0] as Vector3) + (fr[2] as Vector3) * (fr[3] as Vector3).y * 0.93
		b.fixed = M.chain_w(cp, co, fr[0], 1.0)
		b.raw(HORN.lerp(BACK, 0.45 + 0.35 * M.h3(Vector3(i, 2.2, 1.1))), 0.4)
		var back := ((fr[2] as Vector3) * 0.8 - (fr[1] as Vector3) * 0.65).normalized()
		M.tube(b, PackedVector3Array([top - (fr[2] as Vector3) * 0.12, top + back * h * 0.55, top + back * h]), PackedVector3Array([Vector3(0.09 + h * 0.07, h * 0.42, h * 0.42), Vector3(0.05 + h * 0.03, h * 0.25, h * 0.25), Vector3(0.01, 0.02, 0.02)]), fr[1], 7, 2, 2.0, [], 1.0, 0.0, 0.0)
	# ---- the cracks across her chest: her fire shows through
	b.use("glow")
	b.m1 = 0.0
	b.m2 = 0.0
	var lines := [[[11.7, 0.0], [12.0, 0.16], [12.35, -0.08], [12.7, 0.12], [13.1, 0.0], [13.5, 0.08]], [[11.9, 0.10], [11.75, 0.45], [11.95, 0.78], [11.7, 1.10], [11.85, 1.42]], [[11.9, -0.08], [11.8, -0.42], [12.0, -0.74], [11.75, -1.06], [11.95, -1.40]],
		[[12.35, 0.0], [12.3, 0.40], [12.55, 0.72], [12.4, 1.05]], [[12.35, 0.0], [12.35, -0.38], [12.6, -0.70], [12.45, -1.02]], [[11.7, 0.0], [11.35, 0.20], [11.1, -0.12], [10.7, 0.14], [10.3, 0.0]], [[11.35, 0.18], [11.2, 0.55], [10.95, 0.80]], [[11.1, -0.10], [11.0, -0.50], [10.7, -0.78]],
		[[12.85, 0.05], [12.8, 0.45], [13.0, 0.75]], [[12.85, 0.0], [12.85, -0.42], [13.05, -0.72]]]
	for l: Array in lines:                     # [along the body, round it from the middle of her belly (radians)]
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		var wid := PackedFloat32Array()
		var ws := []
		for j in (l.size() - 1) * 3 + 1:
			var q := j / 3
			var t := (j % 3) / 3.0
			var A: Array = l[q]
			var B: Array = l[mini(q + 1, l.size() - 1)]
			var u := lerpf(float(A[0]), float(B[0]), t)
			var an := lerpf(float(A[1]), float(B[1]), t)
			var fr := _body_at(u)
			var r: Vector3 = fr[3]
			var o := (-(fr[2] as Vector3) * cos(an) * r.z + (fr[4] as Vector3) * sin(an) * r.x)
			var nn := (-(fr[2] as Vector3) * cos(an) / r.z + (fr[4] as Vector3) * sin(an) / r.x).normalized()
			pts.append((fr[0] as Vector3) + o * 1.02)
			nrm.append(nn)
			wid.append((0.26 if j % 3 == 0 else 0.17) * (1.0 - 0.6 * float(j) / ((l.size() - 1) * 3)))
			ws.append(M.chain_w(cp, co, fr[0], 1.0))
		M.ribbon(b, pts, nrm, wid, 0.05, Color(1.0, 0.80, 0.34), CRACK, ws)
	# ---- head
	var H: Vector3 = g["Head"]
	var J: Vector3 = H + ((g["Jaw"] as Vector3) - H) / BIG
	b.push(Transform3D(Basis.from_scale(Vector3.ONE * BIG), H * (1.0 - BIG)))
	b.rigid(bi["Head"])
	b.use("scale")
	b.raw(FLANK, 0.40)
	var hp := PackedVector3Array()
	var hr := PackedVector3Array()
	for e: Array in HEAD_TAB:
		hp.append(H + Vector3(0, float(e[1]), float(e[0])))
		hr.append(Vector3(float(e[2]), float(e[3]), float(e[4])))
	var hpaint := func(_f: float, _p: Vector3, o: Vector3, up: Vector3) -> Color:
		var d := o.dot(up)
		return FLANK.lerp(BACK, smoothstep(0.1, 0.8, d)).lerp(BELLY, smoothstep(-0.4, -0.9, d))
	M.tube(b, hp, hr, Vector3.UP, 26, 4, 2.2, [], 1.0, 0.1, 0.12, hpaint)
	for sx: float in [-1.0, 1.0]:                        # brows, cheeks
		b.raw(BACK, 0.4)
		M.blob(b, H + Vector3(sx * 0.44, 0.52, -0.72), Vector3(0.22, 0.13, 0.52), Basis(Vector3.FORWARD, sx * 0.35) * Basis(Vector3.RIGHT, 0.16), 14, 7)
		b.raw(FLANK, 0.4)
		M.blob(b, H + Vector3(sx * 0.50, 0.02, -0.05), Vector3(0.26, 0.34, 0.50), Basis.IDENTITY, 12, 7)
	b.use("horn")
	b.raw(Color(1.0, 0.74, 0.10), 0.08, 0.0, 0.45)
	for sx: float in [-1.0, 1.0]:
		M.blob(b, H + Vector3(sx * 0.50, 0.30, -0.80), Vector3(0.14, 0.16, 0.18), Basis.IDENTITY, 14, 8)
	b.raw(Color(0.02, 0.01, 0.01), 0.08)
	for sx: float in [-1.0, 1.0]:
		b.push_at(H + Vector3(sx * 0.612, 0.30, -0.845), Basis(Vector3.UP, -sx * 1.05))
		b.bbox(Vector3.ZERO, Vector3(0.045, 0.23, 0.06), 0.015)
		b.pop()
	b.use("scale")
	b.raw(BACK.lerp(FLANK, 0.4), 0.42)
	for side: String in ["L", "R"]:
		b.rigid(bi["Lid" + side])
		M.blob(b, H + ((g["Lid" + side] as Vector3) - H) / BIG, Vector3(0.175, 0.20, 0.225), Basis.IDENTITY, 14, 8)
	b.rigid(bi["Head"])
	# her crown: two long horns, two shorter ones, one in the middle; and a fan of small ones behind her jaw
	b.use("horn")
	b.raw(HORN, 0.32)
	for sx: float in [-1.0, 1.0]:
		M.horn(b, PackedVector3Array([H + Vector3(sx * 0.36, 0.48, 0.10), H + Vector3(sx * 0.62, 1.02, 0.62), H + Vector3(sx * 0.78, 1.36, 1.50), H + Vector3(sx * 0.70, 1.62, 2.55)]), 0.20, 0.02, 10)
		M.horn(b, PackedVector3Array([H + Vector3(sx * 0.54, 0.34, 0.12), H + Vector3(sx * 0.98, 0.62, 0.55), H + Vector3(sx * 1.26, 0.72, 1.25)]), 0.13, 0.015, 8)
		for i in 3:
			M.horn(b, PackedVector3Array([H + Vector3(sx * 0.52, 0.02 - i * 0.14, 0.22), H + Vector3(sx * (0.86 - i * 0.08), -0.04 - i * 0.20, 0.62), H + Vector3(sx * (1.02 - i * 0.14), -0.02 - i * 0.24, 1.02 - i * 0.12)]), 0.075 - i * 0.012, 0.01, 7)
		M.horn(b, PackedVector3Array([H + Vector3(sx * 0.18, 0.12, -2.05), H + Vector3(sx * 0.24, 0.30, -1.98)]), 0.06, 0.01, 6)
	M.horn(b, PackedVector3Array([H + Vector3(0, 0.56, -0.20), H + Vector3(0, 1.02, 0.12), H + Vector3(0, 1.36, 0.70)]), 0.13, 0.015, 8)
	b.raw(Color(0.05, 0.03, 0.03), 0.6)
	for sx: float in [-1.0, 1.0]:
		M.blob(b, H + Vector3(sx * 0.13, 0.02, -2.60), Vector3(0.055, 0.04, 0.05), Basis.IDENTITY, 8, 4)
	b.raw(TOOTH, 0.25)
	var z := -2.45
	var n := 0
	while z < -0.55:
		for sx: float in [-1.0, 1.0]:
			var t0 := H + Vector3(sx * _tab(HEAD_TAB, z, 2) * 0.82, _tab(HEAD_TAB, z, 1) - _tab(HEAD_TAB, z, 4) * 0.78, z)
			M.cone(b, t0 + Vector3(0, 0.05, 0), t0 + Vector3(0, -0.24 if n % 3 == 0 else -0.15, 0), 0.055, 6)
		z += 0.17
		n += 1
	b.use("skin")
	b.raw(MOUTH, 0.5)
	b.m2 = 1.0
	M.blob(b, H + Vector3(0, -0.12, -1.25), Vector3(0.36, 0.08, 1.15), Basis.IDENTITY, 14, 6)
	b.m2 = 0.0
	b.rigid(bi["Jaw"])
	b.use("scale")
	b.raw(FLANK, 0.4)
	var jp := PackedVector3Array()
	var jr := PackedVector3Array()
	for e: Array in JAW_TAB:
		jp.append(J + Vector3(0, float(e[1]), float(e[0])))
		jr.append(Vector3(float(e[2]), float(e[3]), float(e[4])))
	M.tube(b, jp, jr, Vector3.UP, 22, 4, 2.2, [], 1.0, 0.0, 0.10, hpaint, func(_f: float, _p: Vector3, o: Vector3) -> Vector2: return Vector2(0.0, smoothstep(-0.2, -0.7, o.y)))
	b.use("horn")
	b.raw(TOOTH, 0.25)
	z = -2.05
	while z < -0.35:
		for sx: float in [-1.0, 1.0]:
			var t1 := J + Vector3(sx * _tab(JAW_TAB, z, 2) * 0.80, _tab(JAW_TAB, z, 1) + _tab(JAW_TAB, z, 3) * 0.7, z)
			M.cone(b, t1 - Vector3(0, 0.04, 0), t1 + Vector3(0, 0.15, 0), 0.045, 6)
		z += 0.2
	b.use("skin")
	b.raw(MOUTH, 0.5)
	b.m2 = 1.0
	M.blob(b, J + Vector3(0, 0.02, -0.95), Vector3(0.34, 0.08, 0.95), Basis.IDENTITY, 14, 6)
	b.raw(Color(0.55, 0.13, 0.10), 0.35)
	M.blob(b, J + Vector3(0, 0.09, -0.85), Vector3(0.17, 0.06, 0.78), Basis.IDENTITY, 12, 6)
	b.m2 = 0.0
	b.pop()
	# ---- legs
	for side: String in ["L", "R"]:
		var sx := -1.0 if side == "L" else 1.0
		for q: Array in [["Shoulder", "Elbow", "Hand", 1.0], ["Leg", "Knee", "Foot", 1.22]]:
			var A: Vector3 = g[q[0] + side]
			var B: Vector3 = g[q[1] + side]
			var C: Vector3 = g[q[2] + side]
			var k: float = q[3]
			b.use("scale")
			b.raw(FLANK, 0.42)
			var lp := func(_f: float, _p: Vector3, o: Vector3) -> Color:
				return FLANK.lerp(BACK, smoothstep(0.2, 0.9, o.dot(Vector3(sx, 0.5, 0).normalized()))).lerp(BELLY, 0.7 * smoothstep(0.3, 0.9, -o.x * sx))
			M.tube(b, PackedVector3Array([A + Vector3(0, 0.55, 0), A, A.lerp(B, 0.5), B, B.lerp(C, 0.45), C + Vector3(0, 0.25, 0), C + Vector3(0, -0.05, 0)]),
				PackedVector3Array([Vector3(0.55, 0.7, 0.7) * k, Vector3(0.68, 0.86, 0.86) * k, Vector3(0.54, 0.64, 0.62) * k, Vector3(0.36, 0.42, 0.42) * k, Vector3(0.36, 0.40, 0.40) * k, Vector3(0.27, 0.30, 0.30) * k, Vector3(0.28, 0.32, 0.32) * k]),
				Vector3.FORWARD, 18, 3, 2.0, [PackedVector3Array([A + Vector3(0, 0.5, 0), A, B, C]), PackedInt32Array([bi[q[0] + side], bi[q[0] + side], bi[q[1] + side], bi[q[2] + side]])], 0.55, 0.0, 0.0, lp)
			b.rigid(bi[q[2] + side])
			b.raw(FLANK.lerp(BACK, 0.4), 0.45)
			M.blob(b, C + Vector3(0, -0.18, -0.12), Vector3(0.40, 0.26, 0.55) * k, Basis.IDENTITY, 14, 7)
			for t in 4:
				var d := Vector3((t - 1.5) * 0.42, 0, -1.0).normalized() if t < 4 else Vector3.BACK
				var o := C + Vector3((t - 1.5) * 0.22 * k, -0.22, -0.35 * k)
				b.use("scale")
				b.raw(FLANK.lerp(BACK, 0.3), 0.45)
				M.tube(b, PackedVector3Array([o, o + d * 0.42 * k + Vector3(0, 0.02, 0), o + d * 0.78 * k + Vector3(0, -0.10, 0)]), PackedVector3Array([Vector3(0.17, 0.17, 0.15) * k, Vector3(0.145, 0.15, 0.13) * k, Vector3(0.10, 0.10, 0.09) * k]), Vector3.UP, 8, 2)
				b.use("horn")
				b.raw(CLAW, 0.3)
				M.horn(b, PackedVector3Array([o + d * 0.72 * k + Vector3(0, -0.07, 0), o + d * 0.98 * k + Vector3(0, -0.06, 0), o + d * 1.14 * k + Vector3(0, -0.22, 0)]), 0.095 * k, 0.012, 7)
	# ---- the end of her tail: a blade like a leaf
	b.rigid(bi["Tail6"])
	b.use("membrane")
	b.raw(SKIN, 0.5)
	b.m1 = 0.35
	var tip := TAIL_TIP
	for sx: float in [-1.0, 1.0]:
		var leaf := [tip + Vector3(0, 0.05, -2.0), tip + Vector3(sx * 0.95, 0.05, -0.95), tip + Vector3(sx * 0.74, 0.05, 0.25), tip + Vector3(0, 0.05, 1.9)]
		for i in 3:
			b.tri(tip + Vector3(0, 0.07, -0.4), leaf[i], leaf[i + 1], Vector3.UP)
	# ---- wings
	for side: String in ["L", "R"]:
		_wing(b, side, g, bi)
	var sk := M.skin_mesh(root, "dragon", b, bones)
	sk.name = "Skeleton"
	# ---- the game's nodes
	var C2: Vector3 = g["Chest"]
	M.mark(root, "CamTarget", bi["Chest"], C2, C2 + Vector3(0, 0.6, 0))
	M.mark(root, "Mouth", bi["Head"], H, H + Vector3(0, -0.20, -2.45) * BIG)
	M.mark(root, "Claws", bi["Chest"], C2, C2 + Vector3(0, -3.4, -1.0))
	M.hit(root, "Head", bi["Head"], H, H + Vector3(0, 0.1, 0.2), H + Vector3(0, 0.0, -2.4), 0.84)
	M.hit(root, "NeckB", bi["Neck2"], g["Neck2"], g["Neck2"], g["Head"], 0.70)
	M.hit(root, "NeckA", bi["Neck1"], g["Neck1"], g["Neck1"], g["Neck2"], 0.98)
	M.hit(root, "Chest", bi["Chest"], C2, C2 + Vector3(0, -0.45, -1.15), C2 + Vector3(0, -0.45, -1.15), 1.42, true)
	M.hit(root, "Body", bi["Spine"], g["Spine"], Vector3(0, 4.7, -1.4), Vector3(0, 4.35, 1.6), 1.42)
	M.hit(root, "Rump", bi["Hips"], g["Hips"], g["Hips"], g["Hips"] + Vector3(0, -0.1, 1.2), 1.3)
	M.hit(root, "TailA", bi["Tail1"], g["Tail1"], g["Tail1"], g["Tail2"], 0.92)
	M.hit(root, "TailB", bi["Tail2"], g["Tail2"], g["Tail2"], g["Tail3"], 0.70)
	M.hit(root, "TailC", bi["Tail3"], g["Tail3"], g["Tail3"], g["Tail4"], 0.52)
	M.hit(root, "TailD", bi["Tail4"], g["Tail4"], g["Tail4"], g["Tail5"], 0.42)
	for side: String in ["L", "R"]:
		M.hit(root, "Thigh" + side, bi["Leg" + side], g["Leg" + side], g["Leg" + side], g["Knee" + side], 0.72)
		M.hit(root, "Shin" + side, bi["Knee" + side], g["Knee" + side], g["Knee" + side], g["Foot" + side], 0.45)
		M.hit(root, "Arm" + side, bi["Shoulder" + side], g["Shoulder" + side], g["Shoulder" + side], g["Elbow" + side], 0.60)
		M.hit(root, "Fore" + side, bi["Elbow" + side], g["Elbow" + side], g["Elbow" + side], g["Hand" + side], 0.42)
		M.hit(root, "WingA" + side, bi["Wing" + side + "1"], g["Wing" + side + "1"], g["Wing" + side + "1"], g["Wing" + side + "2"], 0.75)          # (bigger than the bone: the sheet behind it counts, too)
		M.hit(root, "WingB" + side, bi["Wing" + side + "2"], g["Wing" + side + "2"], g["Wing" + side + "2"], g["Wing" + side + "3"], 0.85)
		var W: Vector3 = g["Wing" + side + "3"]
		var f: Vector3 = FINGERS[1] * Vector3(-1.0 if side == "L" else 1.0, 1, 1)
		M.hit(root, "WingC" + side, bi["Wing" + side + "b"], W, W + f * 0.12, W + f * 0.72, 1.15)
	return root


## One wing: the arm, three fingers, and the sheet between them.
static func _wing(b: M.SB, side: String, g: Dictionary, bi: Dictionary) -> void:
	var sx := -1.0 if side == "L" else 1.0
	var m := Vector3(sx, 1, 1)
	var S: Vector3 = g["Wing" + side + "1"]
	var E: Vector3 = g["Wing" + side + "2"]
	var W: Vector3 = g["Wing" + side + "3"]
	var b1: int = bi["Wing" + side + "1"]
	var b2: int = bi["Wing" + side + "2"]
	var b3: int = bi["Wing" + side + "3"]
	var bf := [bi["Wing" + side + "a"], bi["Wing" + side + "b"], bi["Wing" + side + "c"]]
	var chest: int = bi["Chest"]
	b.use("scale")
	b.raw(FLANK, 0.42)
	var lp := func(_f: float, _p: Vector3, o: Vector3) -> Color: return FLANK.lerp(BACK, smoothstep(0.0, 0.9, o.y))
	M.tube(b, PackedVector3Array([S - Vector3(sx * 0.5, 0.35, 0), S, S.lerp(E, 0.5), E, E.lerp(W, 0.5), W]), PackedVector3Array([Vector3(0.62, 0.62, 0.62), Vector3(0.52, 0.50, 0.50), Vector3(0.36, 0.36, 0.36), Vector3(0.29, 0.29, 0.29), Vector3(0.24, 0.24, 0.24), Vector3(0.21, 0.21, 0.21)]),
		Vector3.UP, 14, 3, 2.0, [PackedVector3Array([S, E, W]), PackedInt32Array([b1, b2, b3])], 0.5, 0.0, 0.1, lp)
	b.use("horn")
	b.rigid(b3)
	b.raw(HORN, 0.3)
	M.horn(b, PackedVector3Array([W + Vector3(sx * 0.02, 0.05, -0.1), W + Vector3(sx * 0.20, 0.10, -0.62), W + Vector3(sx * 0.10, -0.12, -1.02)]), 0.13, 0.015, 8)
	for i in 3:
		var F: Vector3 = FINGERS[i] * m
		var d := F.normalized()
		b.rigid(bf[i])
		b.use("scale")
		b.raw(FLANK.lerp(BACK, 0.35), 0.42)
		var bow := Vector3(0, 0.10, -0.18 if i == 0 else 0.0)
		M.tube(b, PackedVector3Array([W, W + F * 0.35 + bow, W + F * 0.7 + bow * 0.8, W + F]), PackedVector3Array([Vector3(0.19, 0.19, 0.19), Vector3(0.13, 0.13, 0.13), Vector3(0.09, 0.09, 0.09), Vector3(0.025, 0.025, 0.025)]), Vector3.UP, 9, 4)
		b.use("horn")
		b.raw(HORN, 0.3)
		M.horn(b, PackedVector3Array([W + F * 0.985, W + F + d * 0.45]), 0.045, 0.008, 6)
	# the sheet: patches between two fingers, and one from the last finger to her side
	b.use("membrane")
	b.raw(SKIN, 0.55)
	b.m2 = 0.0
	var n := 10
	var mm := 7
	for i in 2:
		var A: Vector3 = FINGERS[i] * m
		var B: Vector3 = FINGERS[i + 1] * m
		var grid := []
		for r in n + 1:
			var row := PackedVector3Array()
			var u := float(r) / n
			for c in mm + 1:
				var v := float(c) / mm
				var edge := 1.0 - 0.20 * sin(PI * v) * smoothstep(0.3, 1.0, u)          # its edge hangs in a curve from tip to tip
				var p := W + (A.lerp(B, v)) * u * edge + Vector3(0, 0.10 * sin(PI * minf(1.0, u * 1.2)) * (1.0 - sin(PI * v)) - 0.16 * sin(PI * v) * u, 0)
				row.append(p)
				b.pskin4[p] = [bf[i], bf[i + 1], b3, 0, (1.0 - v), v, 0.0, 0.0]
				b.pcol[p] = _sheet(u, v)
				b.pmask[p] = Vector2(u, 0)
			grid.append(row)
		_patch(b, grid)
	var Fc: Vector3 = FINGERS[2] * m
	var hip := Vector3(sx * 1.05, 4.75, 2.2)                      # where it's grown onto her side
	var grid2 := []
	n = 14
	for r in n + 1:
		var u := float(r) / n                                      # from her side (0) to the last finger (1)
		var top: Vector3 = (S - Vector3(sx * 0.1, 0.2, 0)).lerp(E, u / 0.52) if u < 0.52 else E.lerp(W, (u - 0.52) / 0.48)
		var end := hip.lerp(W + Fc, u) + Vector3(0, 0, -1.9 * sin(PI * u))
		var arm2 := smoothstep(0.44, 0.60, u)
		var row := PackedVector3Array()
		for c in mm + 1:
			var v := float(c) / mm
			var p := top.lerp(end, v) + Vector3(0, -0.30 * sin(PI * v) * sin(PI * u), 0)
			row.append(p)
			var low := v * v * (3.0 - 2.0 * v)
			var f3 := smoothstep(0.0, 1.0, u)
			b.pskin4[p] = [b1, b2, chest, bf[2], (1.0 - low) * (1.0 - arm2), (1.0 - low) * arm2, low * (1.0 - f3), low * f3] if u < 0.999 else [b3, bf[2], 0, 0, 0.0, 1.0, 0.0, 0.0]
			b.pcol[p] = _sheet(v, u)
			b.pmask[p] = Vector2(v, 0)
		grid2.append(row)
	_patch(b, grid2)
	b.pskin4 = {}
	b.clear_maps()


## Dark near the bones, brighter in the middle, and burnt at the edge.
static func _sheet(u: float, v: float) -> Color:
	var c := SKIN.lerp(Color(0.80, 0.24, 0.06), 0.65 * sin(PI * v) * smoothstep(0.05, 0.6, u))
	return c.lerp(Color(0.20, 0.05, 0.03), 0.65 * smoothstep(0.82, 1.0, u))


static func _patch(b: M.SB, grid: Array) -> void:
	for r in grid.size() - 1:
		var a: PackedVector3Array = grid[r]
		var c: PackedVector3Array = grid[r + 1]
		for i in a.size() - 1:
			b.tri(a[i], c[i], c[i + 1], Vector3.UP)
			b.tri(a[i], c[i + 1], a[i + 1], Vector3.UP)


# ================================================================= animation
static func bind(a: Dictionary) -> void:
	a["open_acts"] = []
	a["body"] = [["Root", "root", "rootr"], ["Hips", "hips", "hipsr"], ["Spine", "", "spine"], ["Chest", "", "chest"], ["Neck1", "", "neck1"], ["Neck2", "", "neck2"], ["Neck3", "", "neck3"], ["Head", "", "head"]]
	a["limbs"] = [
		M.limb(a, "ShoulderL", "ElbowL", "HandL", "hl", "pl", "hal", Vector3(0, 0, 1), true),
		M.limb(a, "ShoulderR", "ElbowR", "HandR", "hr", "pr", "har", Vector3(0, 0, 1), true),
		M.limb(a, "LegL", "KneeL", "FootL", "fl", "kl", "ftl", Vector3(0, 0, -1), true),
		M.limb(a, "LegR", "KneeR", "FootR", "fr", "kr", "ftr", Vector3(0, 0, -1), true)]
	var bi: Dictionary = a["bi"]
	a["tailb"] = [bi["Tail1"], bi["Tail2"], bi["Tail3"], bi["Tail4"], bi["Tail5"], bi["Tail6"]]
	a["wph"] = 0.0
	a["amp"] = 0.0


static func _zero6() -> PackedVector3Array:
	var t := PackedVector3Array()
	t.resize(6)
	return t


## wing: [flap (tips up +), how far it's folded 0..1, bend at the elbow, bend at the wrist, sweep back, twist]
static func _stand() -> Dictionary:
	return {"root": Vector3.ZERO, "rootr": Vector3.ZERO, "hips": Vector3(0, 4.2, 2.6), "hipsr": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO,
		"neck1": Vector3.ZERO, "neck2": Vector3.ZERO, "neck3": Vector3(-0.30, 0, 0), "head": Vector3(0.10, 0, 0), "jaw": 0.0,
		"hl": Vector3(-1.35, 0.45, -2.5), "hr": Vector3(1.35, 0.45, -2.5), "pl": Vector3(-0.25, 0, 1), "pr": Vector3(0.25, 0, 1),
		"fl": Vector3(-1.45, 0.45, 2.9), "fr": Vector3(1.45, 0.45, 2.9), "kl": Vector3(-0.25, 0, -1), "kr": Vector3(0.25, 0, -1),
		"hal": 0.0, "har": 0.0, "ftl": 0.0, "ftr": 0.0, "tail": _zero6(), "heat": 0.0,
		"flap": 0.0, "fold": 1.0, "elbow": 0.0, "wrist": 0.0, "sweep": 0.0, "twist": 0.0}


static func _loco(a: Dictionary, c: Dictionary, dt: float, ev: Array) -> Dictionary:
	var spd := absf(float(c["speed"]))
	a["mv"] = move_toward(a["mv"], clampf(maxf(spd, absf(float(c["turn"])) * 3.0) / 1.2, 0.0, 1.0), dt * 2.0)
	var mv: float = a["mv"]
	var f := clampf(spd / 3.6, 0.42, 1.2)
	var S := spd / f
	var duty := 0.66
	var lp := M.walk(a, c, dt, f * (0.6 + 0.4 * mv), [0.0, 0.5, 0.75, 0.25], ev)
	var ph: float = a["ph"]
	var clock: float = c["clock"]
	var P := _stand()
	var breathe := sin(clock * 1.4)
	var sw := sin(TAU * ph)
	P["hips"] = Vector3(0.14 * sw * mv, 4.2 + 0.03 * breathe - 0.08 * mv + 0.07 * mv * sin(2.0 * TAU * ph), 2.6)
	P["hipsr"] = Vector3(0.02 * mv * cos(2.0 * TAU * ph), 0.06 * sw * mv + float(c["turn"]) * 0.10, 0.04 * sw * mv)
	P["spine"] = Vector3(0.012 * breathe, -0.05 * sw * mv, 0)
	P["chest"] = Vector3(0.018 * breathe, -0.05 * sw * mv, -0.03 * sw * mv)
	P["neck1"] = Vector3(0.04 * sin(clock * 0.7), 0.06 * sin(clock * 0.4) * (1.0 - mv) + 0.04 * sw * mv, 0)
	P["neck2"] = Vector3(0.05 * sin(clock * 0.7 - 0.6), 0.08 * sin(clock * 0.4 - 0.5) * (1.0 - mv), 0)
	P["neck3"] = Vector3(-0.30 + 0.05 * sin(clock * 0.7 - 1.2), 0.08 * sin(clock * 0.4 - 1.0) * (1.0 - mv), 0)
	P["head"] = Vector3(0.10 + 0.03 * sin(clock * 0.9), 0.05 * sin(clock * 0.5), 0.03 * sin(clock * 0.6))
	P["jaw"] = 0.03 + 0.02 * breathe
	var tail := PackedVector3Array()
	for i in 6:
		tail.append(Vector3(0.02 * sin(clock * 0.8 - 0.5 * i), 0.10 * sin(clock * 0.6 - 0.6 * i) * (1.0 - 0.4 * mv) + 0.08 * mv * sin(TAU * ph - 0.7 * i), 0))
	P["tail"] = tail
	var home := [P["hl"], P["hr"], P["fl"], P["fr"]]
	var keys := ["hl", "hr", "fl", "fr"]
	var turns := ["hal", "har", "ftl", "ftr"]
	for i in 4:
		P[keys[i]] = M.gait(home[i], lp[i], duty, S, 0.85 * mv)
		P[turns[i]] = -0.5 * sin(PI * clampf((lp[i] - duty) / (1.0 - duty), 0.0, 1.0)) * mv
	P["flap"] = 0.03 * breathe
	return P


## In the air: neck and tail stretched out, legs along her body, wings beating (or still).
static func _air(a: Dictionary, c: Dictionary, dt: float, ev: Array) -> Dictionary:
	var st: Dictionary = c["st"]
	var clock: float = c["clock"]
	var beat := float(st.get("beat", 1.0))
	a["amp"] = move_toward(a["amp"], beat, dt * 1.6)
	var amp: float = a["amp"]
	var was: float = a["wph"]
	a["wph"] = fmod(was + dt * (0.55 + 0.50 * amp), 1.0)
	var ph: float = a["wph"]
	if amp > 0.35 and was < 0.25 and ph >= 0.25 and float(st.get("fly", 0.0)) > 0.5:
		ev.append("beat")
	var up := cos(TAU * ph)                                    # +1 wings up, -1 down
	var down := sin(TAU * ph)                                  # > 0 on the way down
	var P := M.over(_stand(), {"hips": Vector3(0, 4.2 - 0.55 * amp * up, 2.6), "hipsr": Vector3(-0.02 - 0.05 * amp * down, 0, 0), "spine": Vector3(0.02, 0, 0), "chest": Vector3(0.05 * amp * down, 0, 0),
		"neck1": Vector3(-0.50, 0, 0), "neck2": Vector3(-0.36, 0.05 * sin(clock * 0.9), 0), "neck3": Vector3(-0.22, 0.05 * sin(clock * 0.9 - 0.5), 0), "head": Vector3(0.78 - 0.05 * amp * down, 0, 0), "jaw": 0.06,
		"hl": Vector3(-1.05, 3.05, -1.6), "hr": Vector3(1.05, 3.05, -1.6), "pl": Vector3(-0.3, -0.2, 1), "pr": Vector3(0.3, -0.2, 1), "hal": -1.1, "har": -1.1,
		"fl": Vector3(-1.15, 3.35, 5.6), "fr": Vector3(1.15, 3.35, 5.6), "kl": Vector3(-0.5, -0.6, -0.4), "kr": Vector3(0.5, -0.6, -0.4), "ftl": -1.9, "ftr": -1.9,
		"fold": 0.0, "flap": lerpf(0.10 + 0.03 * sin(clock * 1.3), 0.12 + 0.62 * up, amp), "elbow": lerpf(0.05, 0.16 - 0.34 * down, amp), "wrist": lerpf(0.06, 0.10 - 0.42 * down, amp),
		"sweep": lerpf(0.06, 0.05 + 0.10 * maxf(0.0, -down), amp), "twist": -0.10 * down * amp})
	var tail := PackedVector3Array()
	for i in 6:
		tail.append(Vector3(0.05 + 0.10 * sin(TAU * ph - 0.7 * i - 0.8) * (0.4 + 0.6 * amp), 0.05 * sin(clock * 0.9 - 0.6 * i), 0))
	P["tail"] = tail
	var dive := float(st.get("dive", 0.0))
	if dive > 0.0:
		P = M.mix(P, M.over(P, {"flap": 0.42, "elbow": 0.20, "wrist": -0.30, "sweep": 0.85, "fold": 0.18, "neck1": Vector3(-0.62, 0, 0), "head": Vector3(0.85, 0, 0),
			"hl": Vector3(-0.8, 2.4, -3.4), "hr": Vector3(0.8, 2.4, -3.4), "hal": -0.5, "har": -0.5}), dive)
	var land := float(st.get("land", 0.0))
	if land > 0.0:                                             # she sits up in the air and brakes
		var quick := sin(clock * 7.5)
		P = M.mix(P, M.over(P, {"hipsr": Vector3(0.62, 0, 0), "chest": Vector3(0.05, 0, 0), "neck1": Vector3(-0.50, 0, 0), "neck2": Vector3(-0.42, 0, 0), "neck3": Vector3(-0.36, 0, 0), "head": Vector3(0.34, 0, 0), "jaw": 0.3,
			"flap": 0.25 + 0.38 * quick, "elbow": 0.12 - 0.12 * quick, "wrist": 0.15 - 0.22 * quick, "sweep": -0.22, "twist": 0.45,
			"fl": Vector3(-1.6, 0.9, 1.5), "fr": Vector3(1.6, 0.9, 1.5), "ftl": -0.3, "ftr": -0.3, "kl": Vector3(-0.3, 0, -1), "kr": Vector3(0.3, 0, -1), "hl": Vector3(-1.5, 4.0, -3.6), "hr": Vector3(1.5, 4.0, -3.6), "hal": -0.6, "har": -0.6}), land)
	var hold := float(st.get("hold", 0.0))
	if hold > 0.0:
		P = M.mix(P, M.over(P, {"hl": Vector3(-0.42, 1.95, -3.3), "hr": Vector3(0.42, 1.95, -3.3), "hal": 0.3, "har": 0.3}), hold)
	return P


static func _whip(tt: float, w: float, L: float) -> float:
	var s0 := maxf(w - 0.18, 0.05)
	if tt < s0:
		return smoothstep(0.0, s0, tt)
	if tt < w + 0.18:
		var u := (tt - s0) / (w + 0.18 - s0)
		return 1.0 - 2.0 * (u * u * (3.0 - 2.0 * u))
	return -1.0 + smoothstep(w + 0.18, L, tt)


static func _action(c: Dictionary, P0: Dictionary, fly: float) -> Dictionary:
	var t: float = c["t"]
	var w: float = c["wind"]
	var L: float = c["len"]
	match str(c["act"]):
		"breath":
			var stop := minf(w + float(c["time"]), L - 0.45)
			var rear := M.over(P0, {"hips": Vector3(0, 4.1, 2.9), "hipsr": Vector3(0.10, 0, 0), "chest": Vector3(0.12, 0, 0), "neck1": Vector3(0.36, 0, 0), "neck2": Vector3(0.24, 0, 0), "neck3": Vector3(-0.10, 0, 0), "head": Vector3(-0.35, 0, 0), "jaw": 0.12, "heat": 0.7,
				"fold": 0.45, "flap": 0.55, "elbow": 0.1})
			var blast := M.over(P0, {"hips": Vector3(0, 3.9, 2.3), "hipsr": Vector3(-0.04, 0, 0), "chest": Vector3(-0.04, 0, 0), "neck1": Vector3(-0.42, 0, 0), "neck2": Vector3(-0.40, 0, 0), "neck3": Vector3(-0.42, 0, 0), "head": Vector3(0.72, 0, 0), "jaw": 0.72, "heat": 1.0,
				"fold": 0.35, "flap": 0.42})
			var P := M.keys([[0.0, P0], [0.82 * w, rear], [w, blast, 1], [maxf(stop, w + 0.05), blast], [L, P0]], t)
			if t > w and t < stop:
				P["neck2"] = (P["neck2"] as Vector3) + Vector3(0, 0.12 * sin((t - w) * 2.6), 0)
				P["neck3"] = (P["neck3"] as Vector3) + Vector3(0, 0.14 * sin((t - w) * 2.6 - 0.5), 0)
			return P
		"strafe":                                                 # in the air, looking down past her own feet
			var down := M.over(P0, {"neck1": Vector3(-0.78, 0, 0), "neck2": Vector3(-0.62, 0, 0), "neck3": Vector3(-0.40, 0, 0), "head": Vector3(0.62, 0, 0), "jaw": 0.70, "heat": 1.0})
			return M.keys([[0.0, P0], [w * 0.8, M.over(P0, {"neck1": Vector3(-0.2, 0, 0), "heat": 0.6, "jaw": 0.2})], [w, down, 1], [L - 0.4, down], [L, P0]], t)
		"tail":
			var W := _whip(t, w, L)
			var P := P0.duplicate()
			P["hipsr"] = (P0["hipsr"] as Vector3) + Vector3(0, -0.42 * W, 0.05 * W)
			P["spine"] = (P0["spine"] as Vector3) + Vector3(0, -0.10 * W, 0)
			P["neck1"] = (P0["neck1"] as Vector3) + Vector3(0, 0.30 * W, 0)
			P["neck2"] = (P0["neck2"] as Vector3) + Vector3(0, 0.16 * W, 0)
			P["fold"] = 0.7
			P["flap"] = 0.2
			var tl := PackedVector3Array()
			for i in 6:
				var wi := _whip(t - 0.06 * (i + 1), w, L)
				tl.append(Vector3(-0.03 * absf(wi), 0.36 * wi, 0))
			P["tail"] = tl
			return P
		"wings":                                                  # up on her hind legs, and both wings come down in front
			var up := M.over(P0, {"hips": Vector3(0, 3.7, 2.2), "hipsr": Vector3(0.72, 0, 0), "spine": Vector3(0.10, 0, 0), "chest": Vector3(0.06, 0, 0), "neck1": Vector3(-0.28, 0, 0), "neck2": Vector3(-0.30, 0, 0), "neck3": Vector3(-0.34, 0, 0), "head": Vector3(0.10, 0, 0), "jaw": 0.4,
				"hl": Vector3(-1.7, 4.4, -2.6), "hr": Vector3(1.7, 4.4, -2.6), "hal": -0.7, "har": -0.7, "fl": Vector3(-1.7, 0.45, 2.6), "fr": Vector3(1.7, 0.45, 2.6), "fold": 0.0, "flap": 0.85, "elbow": 0.15, "wrist": 0.25, "sweep": 0.25, "tail": _tail(-0.52)})
			var hit := M.over(P0, {"hips": Vector3(0, 3.8, 2.2), "hipsr": Vector3(0.10, 0, 0), "neck1": Vector3(-0.40, 0, 0), "neck2": Vector3(-0.30, 0, 0), "head": Vector3(0.4, 0, 0), "jaw": 0.6, "fold": 0.0, "flap": -0.42, "elbow": -0.30, "wrist": -0.38, "sweep": -0.62})
			return M.keys([[0.0, P0], [0.6 * w, up], [0.9 * w, up], [w, hit, 1], [w + 0.35, hit], [L, P0]], t)
		"roar":
			if fly > 0.5:
				var cry := M.over(P0, {"neck1": Vector3(-0.1, 0, 0), "neck2": Vector3(0.1, 0, 0), "head": Vector3(0.7, 0, 0), "jaw": 0.8, "heat": 0.5})
				return M.keys([[0.0, P0], [w, cry, 2], [L - 0.5, cry], [L, P0]], t)
			var in_ := M.over(P0, {"hips": Vector3(0, 3.9, 2.8), "neck1": Vector3(-0.2, 0, 0), "head": Vector3(-0.1, 0, 0), "fold": 0.6})
			var out := M.over(P0, {"hips": Vector3(0, 3.8, 2.3), "hipsr": Vector3(0.66, 0, 0), "spine": Vector3(0.12, 0, 0), "chest": Vector3(0.12, 0, 0), "neck1": Vector3(-0.10, 0, 0), "neck2": Vector3(-0.05, 0, 0), "neck3": Vector3(0.0, 0, 0), "head": Vector3(-0.05, 0, 0), "jaw": 0.85, "heat": 0.7,
				"hl": Vector3(-2.0, 4.6, -2.9), "hr": Vector3(2.0, 4.6, -2.9), "hal": -0.9, "har": -0.9, "fl": Vector3(-1.75, 0.45, 2.5), "fr": Vector3(1.75, 0.45, 2.5), "fold": 0.0, "flap": 0.34, "elbow": 0.12, "wrist": 0.16, "sweep": -0.10, "twist": 0.25, "tail": _tail(-0.50)})
			var P := M.keys([[0.0, P0], [0.55 * w, in_], [w, out, 2], [L - 0.6, out], [L, P0]], t)
			if t > w and t < L - 0.5:
				P["head"] = (P["head"] as Vector3) + Vector3(0.03 * sin(t * 12.0), 0.10 * sin(t * 5.0), 0.05 * sin(t * 9.0))
				P["flap"] = float(P["flap"]) + 0.05 * sin(t * 9.0)
			return P
	return P0


## The tail when her hips are pitched by `pitch` (nose up +): it stays on the ground behind her.
static func _tail(pitch: float) -> PackedVector3Array:
	var t := _zero6()
	for i in 6:
		t[i] = Vector3(-pitch if i == 0 else (0.05 if i < 3 else 0.03), 0, 0)
	return t


## The turn that takes something lying along `d` (its top up) to lie along `t`, its top looking to `n`.
static func _lay(d: Vector3, t: Vector3, n: Vector3) -> Basis:
	var f := func(y: Vector3, up: Vector3) -> Basis:
		y = y.normalized()
		var x := up.cross(y).normalized()
		return Basis(x, y, x.cross(y))
	return (f.call(t, n) as Basis) * (f.call(d, Vector3.UP) as Basis).transposed()


static func _wing_pose(a: Dictionary, P: Dictionary) -> void:
	var bi: Dictionary = a["bi"]
	var rest: Array[Vector3] = a["rest"]
	var f := clampf(float(P["fold"]), 0.0, 1.0)
	var lift := float(P["flap"])
	for sx: float in [-1.0, 1.0]:
		var n := "WingL" if sx < 0.0 else "WingR"
		var m := Vector3(sx, 1, 1)
		# open: angles
		var q := [Basis(Vector3.BACK, sx * lift) * Basis(Vector3.UP, -sx * float(P["sweep"])) * Basis(Vector3.RIGHT, float(P["twist"])), Basis(Vector3.BACK, sx * float(P["elbow"])), Basis(Vector3.BACK, sx * float(P["wrist"]))]
		# folded: the elbow back at her hip, the wrist up at her shoulder again, the fingers back along her side
		if f > 0.0:
			var out := Vector3(0.88, 0.42, 0.0) * m
			var up := 0.10 * sin(float(a["clock"]) * 1.4) * 0.3
			var R1 := _lay(rest[bi[n + "2"]], Vector3(0.22, 0.02 + up, 0.97) * m, out)
			var R2 := _lay(rest[bi[n + "3"]], Vector3(0.06, 0.40 + up, -0.91) * m, out)
			var R3 := _lay(FINGERS[0] * m, Vector3(0.02, -0.40, 0.92) * m, out)
			var w := [R1, R1.transposed() * R2, R2.transposed() * R3]
			for i in 3:
				q[i] = Basis(Quaternion((q[i] as Basis).orthonormalized()).slerp(Quaternion((w[i] as Basis).orthonormalized()), f))
		for i in 3:
			M.pose_bone(a, bi[n + str(i + 1)], rest[bi[n + str(i + 1)]], Quaternion((q[i] as Basis).orthonormalized()))
		var fan := [0.0, 0.52, 1.0]                               # and close like a fan
		for i in 3:
			var b: int = bi[n + ["a", "b", "c"][i]]
			M.pose_bone(a, b, rest[b], Quaternion(Basis(Vector3.UP, sx * float(fan[i]) * f) * Basis(Vector3.BACK, sx * lerpf(float(P["wrist"]) * 0.18 * i, 0.0, f))))


static func pose(a: Dictionary, c: Dictionary, dt: float, ev: Array) -> void:
	var st: Dictionary = c["st"]
	var clock: float = c["clock"]
	var fly := clampf(float(st.get("fly", 0.0)), 0.0, 1.0)
	var P := _loco(a, c, dt, ev)
	var wing := float(st.get("wing", 0.0))
	if wing > 0.0:
		P["fold"] = 1.0 - wing
		P["flap"] = 0.30 + 0.04 * sin(clock * 1.3)
		P["elbow"] = 0.10
	if fly > 0.0:
		P = M.mix(P, _air(a, c, dt, ev), fly)
	if float(c["aw"]) > 0.0:
		P = M.mix(P, _action(c, P, fly), float(c["aw"]))
	var lk := 1.0 - 0.8 * float(c["aw"]) if str(c["act"]) in ["roar", "wings", "tail"] else 1.0
	P["neck1"] = (P["neck1"] as Vector3) + Vector3(0, float(c["ly"]) * 0.30, 0) * lk
	P["neck2"] = (P["neck2"] as Vector3) + Vector3(float(c["lp"]) * 0.25, float(c["ly"]) * 0.30, 0) * lk
	P["head"] = (P["head"] as Vector3) + Vector3(float(c["lp"]) * 0.6, float(c["ly"]) * 0.40, 0) * lk
	var fl: float = c["flinch"]
	if fl > 0.001:
		P["neck1"] = (P["neck1"] as Vector3) + Vector3(0.14, 0.10, 0) * fl
		P["head"] = (P["head"] as Vector3) + Vector3(-0.10, 0.20, 0.1) * fl
	var sit := float(st.get("sit", 0.0))
	if sit > 0.0:                                              # soaked: she sits like a dog that has fallen into a pond, and coughs up steam
		var hack := pow(maxf(0.0, sin(clock * 4.6)), 3.0)
		var shake := 0.10 * sin(clock * 24.0) * maxf(0.0, sin(clock * 0.9 + 1.0))
		P = M.mix(P, M.over(_stand(), {"hips": Vector3(0, 2.15, 2.9), "hipsr": Vector3(0.62, shake * 0.3, shake), "spine": Vector3(0.10, 0, 0), "chest": Vector3(0.05 - 0.06 * hack, 0, shake), "neck1": Vector3(0.02 - 0.10 * hack, 0.10 * sin(clock * 1.1), 0), "neck2": Vector3(-0.38 - 0.12 * hack, 0.10 * sin(clock * 1.1 - 0.6), 0),
			"neck3": Vector3(-0.62 - 0.10 * hack, 0, 0), "head": Vector3(0.05 + 0.20 * hack, 0.15 * sin(clock * 1.7), 0.18 * sin(clock * 1.3)), "jaw": 0.10 + 0.40 * hack,
			"hl": Vector3(-1.7, 0.45, -1.6), "hr": Vector3(1.7, 0.45, -1.6), "fl": Vector3(-2.2, 0.45, 1.5), "fr": Vector3(2.2, 0.45, 1.5), "kl": Vector3(-0.8, 0.5, -1), "kr": Vector3(0.8, 0.5, -1),
			"fold": 0.10, "flap": -0.12 + 0.05 * sin(clock * 1.9), "elbow": -0.42, "wrist": -0.30, "sweep": 0.42, "tail": _tail(0.62)}), sit)
	var bow := float(st.get("bow", 0.0))
	if bow > 0.0:                                              # her head comes right down to you
		P = M.mix(P, M.over(P, {"hips": Vector3(0, 4.05, 2.8), "hipsr": Vector3(-0.10, 0, 0), "chest": Vector3(-0.16, 0, 0), "neck1": Vector3(-0.80, 0, 0), "neck2": Vector3(-0.60, 0, 0), "neck3": Vector3(-0.22, 0, 0), "head": Vector3(1.38 + 0.03 * sin(clock), 0, 0.10 * sin(clock * 0.7)), "jaw": 0.04, "heat": 0.0,
			"hl": Vector3(-1.6, 0.45, -3.2), "hr": Vector3(1.6, 0.45, -3.2)}), bow)
	var hold := float(st.get("hold", 0.0)) * (1.0 - fly)
	if hold > 0.0:                                             # she holds something to her chest with one hand
		P = M.mix(P, M.over(P, {"hr": Vector3(0.35, 2.4, -4.1), "har": 0.5}), hold)
	a["flare"] = 0.0
	a["heat"] = float(P["heat"])
	a["mouth_tilt"] = float(P["jaw"]) * 0.5
	M.body(a, P, a["body"])
	var tb: Array = a["tailb"]
	var rest: Array[Vector3] = a["rest"]
	var tail: PackedVector3Array = P["tail"]
	var trail: Array = st.get("trail", [])
	for i in 6:
		var e := tail[i]
		if i < trail.size():
			e.y += float(trail[i]) * (1.0 - fly)
		M.pose_bone(a, tb[i], rest[tb[i]], Quaternion.from_euler(e))
	M.jaw(a, "Jaw", float(P["jaw"]) * 0.78)
	var lid := clampf(float(st.get("lid", 0.0)), 0.0, 1.0)
	for nm: String in ["LidL", "LidR"]:
		var lb: int = a["bi"][nm]
		M.pose_bone(a, lb, rest[lb] + Vector3(0, 0.23, 0.10) * BIG * (1.0 - lid), Quaternion.IDENTITY)
	_wing_pose(a, P)
	M.limbs(a, P)


# ---------------------------------------------------------------- what Scorn stole
## Her egg, 1.05 m high: dark shell with a glow in its cracks. (egg.get_child(0) as GeometryInstance3D) "glow" = how warm it is.
static func make_egg() -> Node3D:
	var n := Node3D.new()
	n.name = "Egg"
	var b := M.SB.new()
	b.use("scale")
	b.raw(Color(0.50, 0.22, 0.10), 0.35)
	var prof := PackedVector2Array()
	for i in 17:
		var t := -PI * 0.5 + PI * i / 16.0
		prof.append(Vector2(cos(t) * 0.40 * (1.0 - 0.14 * sin(t)), 0.52 + sin(t) * 0.52))
	prof[0].x = 0.0
	prof[16].x = 0.0
	b.push(Transform3D(Basis(), Vector3.ZERO))
	b.lathe(prof, 26, true, 80.0)
	b.pop()
	b.use("glow")
	b.raw(CRACK, 0.3)
	for k in 5:
		var a0 := TAU * k / 5.0
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		var wid := PackedFloat32Array()
		var ws := []
		for i in 8:
			var t := -0.9 + 0.27 * i
			var an := a0 + (0.20 if i % 2 == 0 else -0.14) + 0.03 * i
			var r := cos(t) * 0.40 * (1.0 - 0.14 * sin(t))
			pts.append(Vector3(cos(an) * r, 0.52 + sin(t) * 0.52, sin(an) * r) * 1.004)
			nrm.append(Vector3(cos(an) * cos(t), sin(t), sin(an) * cos(t)).normalized())
			wid.append(0.055 * sin(PI * (i + 0.4) / 8.0))
			ws.append([0, 0, 0.0])
		M.ribbon(b, pts, nrm, wid, 0.012, Color(1.0, 0.80, 0.34), CRACK, ws)
	var m := MeshInstance3D.new()
	m.mesh = b.commit("egg")
	M.dress_mesh(m, "dragon", false)
	n.add_child(m)
	return n
