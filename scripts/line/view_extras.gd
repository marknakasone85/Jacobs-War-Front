extends RefCounted
## The small things on you in the first-person view (viewmodel.gd): the field knife and the watch.

const Mats := preload("res://scripts/line/view_mats.gd")
const VM := preload("res://scripts/line/view_mesh.gd")
const O = VM.Outline

static var _made := {}


static func _node(name_: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.set_surface_override_material(0, Mats.gun())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	mi.extra_cull_margin = 4.0
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi


# ================================================================= the knife
## A plain field knife. Its length runs along -Z (the point), the cutting edge faces down, the origin is the middle of
## the grip. Dark blade, ground bright from the middle down, with a groove along it.
static func knife() -> MeshInstance3D:
	if not _made.has("knife"):
		_made["knife"] = _knife_mesh()
	return _node("Knife", _made["knife"])


static func _knife_mesh() -> ArrayMesh:
	var b := VM.VB.new()
	# grip: an oval handle of black rubber with finger swells and rings cut round it
	b.mat(Color(0.075, 0.073, 0.070), 0.78, 0.0, 1.0, 0.35)
	var outs := []
	var fr: Array[Transform3D] = []
	var n := 25
	for i in n:
		var t := float(i) / (n - 1)
		var f := lerpf(-0.0560, 0.0560, t)
		var swell := 0.0012 * sin(t * PI * 3.0 - 0.5) + 0.0022 * smoothstep(0.80, 1.0, t) + 0.0030 * smoothstep(0.22, 0.0, t)
		var ring := -0.0011 if (i % 3 == 1 and i > 3 and i < n - 3) else 0.0
		outs.append(O.oval(0.0205 + swell * 1.3 + ring * 2.0, 0.0285 + swell * 2.2 + ring * 2.0, 16, 2.5))
		fr.append(Transform3D(Basis.IDENTITY, Vector3(0, -0.0008 * sin(t * PI), -f)))
	b.loft(outs, fr, 0.001, 0.001)
	# steel cap at the back, with a hole and a loop of cord; the guard in front
	b.steel(1.35)
	b.along(O.oval(0.0215, 0.0320, 16, 2.6), -0.0660, -0.0560, 0.0022, 0.0005)
	b.along(O.make([Vector2(-0.0085, -0.0285), Vector2(0.0085, -0.0285), Vector2(0.0095, -0.0100), Vector2(0.0095, 0.0120), Vector2(0.0075, 0.0225), Vector2(-0.0075, 0.0225), Vector2(-0.0095, 0.0120), Vector2(-0.0095, -0.0100)], 0.0035, 2), 0.0558, 0.0622, 0.0012, 0.0012)
	b.slot(Vector3(0, -0.0225, -0.0622), Vector3.FORWARD, Vector3.UP, 0.0055, 0.0055, 0.0010)
	b.slot(Vector3(0, -0.0225, -0.0558), Vector3.BACK, Vector3.UP, 0.0055, 0.0055, 0.0010)
	b.mat(Color(0.30, 0.29, 0.20), 0.9, 0.0, 0.9, 0.0)
	b.sweep(PackedVector3Array([Vector3(0.0070, 0.0, 0.0610), Vector3(0.0085, -0.0030, 0.0720), Vector3(0.0060, -0.0120, 0.0850), Vector3(0.0, -0.0200, 0.0900), Vector3(-0.0060, -0.0150, 0.0850), Vector3(-0.0085, -0.0040, 0.0720), Vector3(-0.0070, 0.0, 0.0610)]), O.oval(0.0030, 0.0030, 7), Vector3.UP)
	# the blade: [forward, back's height, edge's height, thickness]
	var st := [[0.0610, 0.0120, -0.0125, 0.0044], [0.0740, 0.0122, -0.0128, 0.0044], [0.0780, 0.0123, -0.0138, 0.0044], [0.1050, 0.0124, -0.0139, 0.0044], [0.1350, 0.0124, -0.0140, 0.0043], [0.1650, 0.0123, -0.0140, 0.0042],
		[0.1760, 0.0116, -0.0138, 0.0040], [0.1880, 0.0098, -0.0132, 0.0036], [0.2000, 0.0070, -0.0120, 0.0031], [0.2120, 0.0034, -0.0100, 0.0025], [0.2220, -0.0002, -0.0075, 0.0017], [0.2310, -0.0040, -0.0043, 0.0004]]
	var rows := []
	for s: Array in st:
		var f := float(s[0])
		var top := float(s[1])
		var low := float(s[2])
		var h := float(s[3]) * 0.5
		var ground := smoothstep(0.0735, 0.0785, f)          # square by the guard, ground from there on
		var mid := lerpf(low, lerpf(low, top, 0.50), ground)
		var lip := lerpf(low, low + (mid - low) * 0.16, ground)
		rows.append([Vector3(h, top, -f), Vector3(h, mid, -f), Vector3(lerpf(h, h * 0.22, ground), lip, -f), Vector3(lerpf(h, 0.0, ground), low, -f)])
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var c: Array = rows[i + 1]
		for side: float in [1.0, -1.0]:
			var m := Vector3(side, 1, 1)
			for k in 3:
				match k:
					0:
						b.mat(Color(0.215, 0.212, 0.208), 0.36, 0.85, 0.25, 1.0)          # dark, brushed flat
					1:
						b.mat(Color(0.60, 0.60, 0.595), 0.24, 0.96, 0.10, 0.0)          # ground bright
					2:
						b.mat(Color(0.86, 0.86, 0.85), 0.14, 0.98, 0.0, 0.0)           # the cutting edge itself
				var p0: Vector3 = (a[k] as Vector3) * m
				var p1: Vector3 = (a[k + 1] as Vector3) * m
				var p2: Vector3 = (c[k + 1] as Vector3) * m
				var p3: Vector3 = (c[k] as Vector3) * m
				var nr := (p1 - p0).cross(p3 - p0)
				if nr.length_squared() < 1e-16:
					nr = Vector3(side, 0, 0)
				nr = nr.normalized()
				if nr.x * side < 0.0:
					nr = -nr
				b.quad(p0, p1, p2, p3, nr, nr, nr, nr)
				if k == 0:
					# a bright line where the grind begins
					b.mat(Color(0.7, 0.7, 0.69), 0.2, 0.95, 0.0, 0.0)
					var up := Vector3(side * 0.00025, 0, 0)
					var w := Vector3(0, 0.00035, 0)
					if i >= 2:
						b.quad(p1 + up - w, p1 + up + w, p2 + up + w, p2 + up - w, nr, nr, nr, nr)
		b.mat(Color(0.235, 0.232, 0.228), 0.34, 0.88, 0.2, 1.0)
		var t0: Vector3 = a[0]
		var t1: Vector3 = c[0]
		var nt := Vector3(0, t0.z - t1.z, t1.y - t0.y).normalized()
		if nt.y < 0.0:
			nt = -nt
		b.quad(Vector3(-t0.x, t0.y, t0.z), t0, t1, Vector3(-t1.x, t1.y, t1.z), nt, nt, nt, nt, 0.7)
		if i < 2:
			var e0: Vector3 = a[3]
			var e1: Vector3 = c[3]
			b.quad(Vector3(-e0.x, e0.y, e0.z), e0, e1, Vector3(-e1.x, e1.y, e1.z), Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, 0.4)
	b.mat(Color(0.215, 0.212, 0.208), 0.36, 0.85, 0.25, 1.0)
	for side: float in [1.0, -1.0]:
		var nx := Vector3(side, 0, 0)
		b.slot(Vector3(side * 0.0022, 0.0076, -0.1180), nx, Vector3.FORWARD, 0.0760, 0.0036, 0.0009, 0.05)
		b.scuffs(Vector3(side * 0.0022, 0.0045, -0.120), nx, Vector3(0, 0.15, 1), 0.080, 0.006, 5, _dice(5 + int(side)), 0.0003)
		b.mat(Color(0.5, 0.49, 0.47), 0.5, 0.2, 0.0, 0.0)
		b.digits("07", Vector3(side * 0.0022, -0.0015, -0.0680), nx, Vector3(0, 0, side), 0.0042)
		b.mat(Color(0.215, 0.212, 0.208), 0.36, 0.85, 0.25, 1.0)
	# notches for the thumb
	b.black()
	for i in 7:
		b.box(Vector3(0, 0.0123, -0.0645 - i * 0.0022), Vector3(0.0046, 0.0009, 0.0009), 0.0)
	return b.commit("knife")


static func _dice(n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = n
	return r


# ================================================================= the watch
## A field watch worn on the inside of the left wrist, over the cuff, where you see it while you hold a gun. Space of the
## forearm's end (view_hand.gd `wrist`): +Z towards the elbow, -Y the palm's side, +X the thumb's (12 o'clock).
static func watch() -> MeshInstance3D:
	if not _made.has("watch"):
		_made["watch"] = _watch_mesh()
	var mi := _node("Watch", _made["watch"])
	mi.set_surface_override_material(1, Mats.effect("watch"))
	return mi


static func _watch_mesh() -> ArrayMesh:
	const Z := 0.0465
	const RX := 0.0405
	const RY := 0.0342
	var b := VM.VB.new()
	# strap: woven, with a keeper
	b.mat(Color(0.105, 0.112, 0.090), 0.88, 0.0, 1.0, 0.3)
	for i in 32:
		var a0 := TAU * i / 32.0
		var a1 := TAU * (i + 1) / 32.0
		var n0 := Vector3(cos(a0) / RX, sin(a0) / RY, 0).normalized()
		var n1 := Vector3(cos(a1) / RX, sin(a1) / RY, 0).normalized()
		var p0 := Vector3(cos(a0) * RX, sin(a0) * RY, Z)
		var p1 := Vector3(cos(a1) * RX, sin(a1) * RY, Z)
		var h := Vector3(0, 0, 0.0090)
		var t := 0.0012
		b.quad(p0 - h + n0 * t, p1 - h + n1 * t, p1 + h + n1 * t, p0 + h + n0 * t, n0, n1, n1, n0)
		for s: float in [-1.0, 1.0]:
			b.quad(p0 + h * s + n0 * t, p1 + h * s + n1 * t, p1 + h * s - n1 * 0.0020, p0 + h * s - n0 * 0.0020, Vector3(0, 0, s), Vector3(0, 0, s), Vector3(0, 0, s), Vector3(0, 0, s), 0.4)
	b.mat(Color(0.08, 0.08, 0.075), 0.7, 0.0, 0.6, 0.4)
	b.box(Vector3(0.0225, -0.0296, Z), Vector3(0.0050, 0.0050, 0.0205), 0.0010)
	b.box(Vector3(-0.0225, -0.0296, Z), Vector3(0.0050, 0.0050, 0.0205), 0.0010)
	# case, bezel with notches, crown
	b.steel(1.5)
	b.lathe(Vector3(0, -0.0325, Z), Vector3.DOWN, [Vector2(0, 0), Vector2(0.0180, 0), Vector2(0.0188, 0.0016), Vector2(0.0188, 0.0052), Vector2(0.0176, 0.0062), Vector2(0.0176, 0.0082), Vector2(0.0166, 0.0092), Vector2(0.0156, 0.0092), Vector2(0.0153, 0.0082)], 36, 0.0004)
	b.black(0.6)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		b.at(Vector3(cos(a) * 0.0176, -0.0397, Z + sin(a) * 0.0176), Basis(Vector3.UP, -a))
		b.box(Vector3.ZERO, Vector3(0.0008, 0.0018, 0.0013), 0.0)
		b.pop()
	b.steel(1.7)
	b.lathe(Vector3(0, -0.0360, Z - 0.0186), Vector3.FORWARD, [Vector2(0.0018, 0), Vector2(0.0018, 0.0008), Vector2(0.0027, 0.0010), Vector2(0.0027, 0.0034), Vector2(0.0020, 0.0038), Vector2(0, 0.0038)], 12, 0.0003)
	for s: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			b.box(Vector3(s * 0.0190, -0.0335, Z + q * 0.0098), Vector3(0.0080, 0.0042, 0.0030), 0.0010)
	var m := b.commit("watch")
	# the dial under its glass: drawn by the shader
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 32:
		for k: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * (i + 1) / 32.0), Vector2.from_angle(TAU * i / 32.0)]:
			# up on the dial is +X, right is -Z
			v.append(Vector3(k.y * 0.0154, -0.0325 - 0.0085, Z - k.x * 0.0154))
			nr.append((Vector3.DOWN + Vector3(k.y, 0, -k.x) * 0.12).normalized())
			uv.append(k * 0.5 + Vector2(0.5, 0.5))
	var flip := (v[1] - v[0]).cross(v[2] - v[0]).dot(Vector3.DOWN) > 0.0
	if flip:
		for i in range(0, v.size(), 3):
			var t := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = t
			var u := uv[i + 1]
			uv[i + 1] = uv[i + 2]
			uv[i + 2] = u
			var w := nr[i + 1]
			nr[i + 1] = nr[i + 2]
			nr[i + 2] = w
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
