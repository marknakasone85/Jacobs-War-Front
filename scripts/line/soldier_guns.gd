extends RefCounted
## The guns people carry (soldier_model.gd): the same guns as in your own hands (view_guns.gd), in the same gun space
## (x right, y up, -Z forward, the top of the pistol grip at the origin), with the same outlines but far fewer edges, in
## three levels of detail. HOLD says where the left hand goes; the right one is always on the grip in the same way, so
## one pair of modelled hands fits every gun.

const VM := preload("res://scripts/line/view_mesh.gd")
const VB = VM.VB
const O = VM.Outline
const M := preload("res://scripts/line/soldier_mesh.gd")
const VG := preload("res://scripts/line/view_guns.gd")
const Hand := preload("res://scripts/line/view_hand.gd")

## muzzle: where the barrel ends. l: how far forward and how high the left palm lies on the fore-end. butt: where the
## stock meets the shoulder. sight: height of the sights. at: where the gun is in front of the chest, aiming.
const INFO := {
	"rifle": {"muzzle": Vector3(0, 0.060, -0.567), "l": Vector2(0.238, 0.0275), "sight": 0.1265, "at": Vector3(0.098, 0.040, -0.340)},
	"smg": {"muzzle": Vector3(0, 0.055, -0.367), "l": Vector2(0.200, 0.0110), "sight": 0.115, "at": Vector3(0.096, 0.045, -0.320)},
	"lmg": {"muzzle": Vector3(0, 0.066, -0.649), "l": Vector2(0.250, 0.0135), "sight": 0.118, "at": Vector3(0.102, 0.018, -0.345)},
	"sniper": {"muzzle": Vector3(0, 0.062, -0.709), "l": Vector2(0.245, 0.0140), "sight": 0.127, "at": Vector3(0.098, 0.040, -0.345)},
	"carbine": {"muzzle": Vector3(0, 0.064, -0.567), "l": Vector2(0.246, 0.0100), "sight": 0.108, "at": Vector3(0.098, 0.045, -0.340)},
	"at_rocket": {"muzzle": Vector3(0, 0.092, -0.560), "l": Vector2(0.198, -0.018), "sight": 0.133, "at": Vector3(0.150, 0.075, -0.300)},
	"pistol": {"muzzle": Vector3(0, 0.0345, -0.157), "l": Vector2(0.010, -0.045), "sight": 0.056, "at": Vector3(0.030, 0.085, -0.510)},
	"repair": {"muzzle": Vector3(0, 0.060, -0.340), "l": Vector2(0.150, 0.0100), "sight": 0.10, "at": Vector3(0.080, -0.10, -0.360)},
}
const ALIAS := {"gl40": "rifle", "shotgun": "carbine"}

static var _raw := {}


static func known(id: String) -> bool:
	return INFO.has(ALIAS.get(id, id))


static func info(id: String) -> Dictionary:
	return INFO.get(ALIAS.get(id, id), INFO["rifle"])


## The two hands on a gun, as view_guns.gd puts them there (gun space; hand space as in view_hand.gd).
static func right_hand() -> Transform3D:
	return VG.hold(Vector3(0.0130, -0.040, -0.001), Vector3(-0.08, -0.20, -1.0), Vector3(1.0, 0.0, 0.04), false, Vector3(0.0, -0.0130, -0.058))


static func left_hand(id: String) -> Transform3D:
	var l: Vector2 = info(id)["l"]
	match id:
		"at_rocket":
			return VG.hold(VG.at(-0.0170, l.y, l.x - 0.012), Vector3(0.30, 0.06, -1), Vector3(-1.0, 0.0, -0.20), true)
		"pistol":
			return VG.hold(VG.at(-0.0230, l.y, l.x + 0.006), Vector3(0.46, -0.30, -0.83), Vector3(-0.88, 0.0, -0.10), true)
	return VG.hold(VG.at(-0.010, l.y, l.x), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true)


## Add a gun to a mesh buffer, all three levels, carried by one bone. at: where, in the buffer's space.
static func add(b, id: String, bone: int, at := Transform3D.IDENTITY) -> void:
	id = ALIAS.get(id, id)
	if not INFO.has(id):
		id = "rifle"
	if not _raw.has(id):
		var o := []
		for l in 3:
			var k := G.new(l)
			match id:
				"rifle": _rifle(k)
				"smg": _smg(k)
				"lmg": _lmg(k)
				"sniper": _sniper(k)
				"carbine": _shotgun(k)
				"at_rocket": _launcher(k)
				"pistol": _pistol(k)
				"repair": _torch(k)
			o.append(k.b)
		_raw[id] = o
	b.rigid(bone)
	for l in 3:
		var s: VB = _raw[id][l]
		var first: int = b.v.size()
		var turn := at.basis
		for i in s.v.size():
			var p := s.v[i]
			var n := s.n[i]
			var a := n.abs()
			var uv := Vector2(p.z, p.y) if a.x > a.y and a.x > a.z else (Vector2(p.x, p.z) if a.y > a.z else Vector2(p.x, p.y))
			var t := (Vector3(0, 0, 1) if a.z < 0.9 else Vector3(1, 0, 0))
			t = (t - n * n.dot(t)).normalized()
			var c := s.c[i]
			b.col = Color(c.r, c.g, c.b)
			b.ao = 1.0
			b.rough = s.x[i * 4] / 255.0
			var me := s.x[i * 4 + 1] / 255.0
			b.kind = M.METAL if me > 0.7 else M.HARD
			b.metal = me
			b.fold = 0.0
			b.vert(at * p, turn * n, turn * t, 1.0, uv)
		var ix: PackedInt32Array = b.ix[l]
		for i in s.v.size():
			ix.append(first + i)
		b.ix[l] = ix


## A drawing kit that leaves out more the coarser the level.
class G extends RefCounted:
	var b := VB.new()
	var l := 0

	func _init(level: int) -> void:
		l = level

	func side(pts: Array, w: float, bevel := 0.003, r := 0.004, cx := 0.0) -> void:
		if l == 0:
			b.side(pts, w, bevel, r, 1, cx)
		else:
			b.side(pts, w, 0.0, 0.0, 1, cx)

	func along(pts: Array, f0: float, f1: float, r := 0.003) -> void:
		b.along(O.make(pts, r if l == 0 else 0.0), f0, f1, 0.002 if l == 0 else 0.0, 0.002 if l == 0 else 0.0)

	func box(c: Vector3, s: Vector3, r := 0.002) -> void:
		b.box(c, s, r if l == 0 else 0.0)

	func rod(f0: float, f1: float, y: float, r: float, x := 0.0) -> void:
		b.cyl(VG.at(x, y, f0), VG.at(x, y, f1), r, [12, 6, 3][l], 0.0008 if l == 0 else 0.0)

	func turn(f: float, y: float, prof: Array) -> void:
		b.lathe(VG.at(0, y, f), Vector3.FORWARD, prof, [14, 7, 4][l], 0.0008)

	func grip(top: Vector2, bot: Vector2, w := 0.031, d := 0.044) -> void:
		if l == 2:
			return
		var outs := []
		var fr: Array[Transform3D] = []
		var ax := (bot - top).normalized()
		var n := 5 if l == 0 else 2
		for i in n:
			var t := float(i) / (n - 1)
			var c := top.lerp(bot, t)
			outs.append(O.oval(w + 0.003 * sin(t * PI) + 0.002 * t, d + 0.004 * t, 12 if l == 0 else 6, 2.8))
			var yy := Vector3(0, ax.x, ax.y).normalized()
			fr.append(Transform3D(Basis(Vector3.RIGHT, yy, Vector3.RIGHT.cross(yy)), VG.at(0, c.y, c.x)))
		b.loft(outs, fr, 0.001, 0.003 if l == 0 else 0.0)

	func guard(pts: Array) -> void:
		if l > 0:
			return
		var path := PackedVector3Array()
		for q: Vector2 in pts:
			path.append(VG.at(0, q.y, q.x))
		b.sweep(path, O.rect(0.0110, 0.0032, 0.001), Vector3.UP, 0.0)
		side([Vector2(0.066, 0.002), Vector2(0.073, 0.0), Vector2(0.077, -0.016), Vector2(0.073, -0.019)], 0.006, 0.001, 0.001)

	func slots(x: float, y: float, f0: float, step: float, n: int, len_ := 0.026, w := 0.008) -> void:
		if l > 0:
			return
		for i in n:
			for s: float in [-1.0, 1.0]:
				b.slot(VG.at(s * x, y, f0 + i * step), Vector3(s, 0, 0), Vector3.FORWARD, len_, w, 0.0016, 0.012, 1)

	func magazine(f: float, y: float, w: float, d: float, h: float, lean: float) -> void:
		var n := [6, 3, 2][l] as int
		var fr: Array[Transform3D] = []
		for i in n:
			var t := float(i) / (n - 1)
			var a := lean * t
			var down := Vector3(0, -cos(a), -sin(a))
			var fw := Vector3(0, sin(a), -cos(a))
			fr.append(Transform3D(Basis(fw.cross(down), fw, down), VG.at(0, y - h * t, f + h * lean * t * t * 0.5)))
		b.loft([O.rect(w, d, 0.003 if l == 0 else 0.0)], fr, 0.001, 0.001)
		if l == 0:
			var last := fr[n - 1]
			b.loft([O.rect(w + 0.005, d + 0.006, 0.003)], [last, last * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0095))], 0.0015, 0.002)
			for s: float in [-1.0, 1.0]:
				var path := PackedVector3Array()
				for i in range(1, n):
					path.append(fr[i] * Vector3(s * w * 0.5, 0, 0))
				b.sweep(path, O.rect(0.006, 0.0026, 0.0009), Vector3(s, 0, 0))

	func stock(f0: float, f1: float, top: float, y: float) -> void:
		b.poly()
		side([Vector2(f0, top - 0.003), Vector2(f0 - 0.012, top + 0.002), Vector2(f1, top), Vector2(f1, y - 0.082), Vector2(f1 + 0.018, y - 0.084), Vector2(f1 + 0.036, y - 0.058), Vector2(f0 - 0.030, y - 0.020), Vector2(f0, y - 0.017)], 0.030, 0.005, 0.005)
		b.rubber()
		if l < 2:
			side([Vector2(f1 + 0.001, top + 0.001), Vector2(f1 - 0.013, top - 0.002), Vector2(f1 - 0.013, y - 0.080), Vector2(f1 + 0.001, y - 0.083)], 0.032, 0.004, 0.004)

	## A small sight with a dark window.
	func reflex(f: float, y: float, low: float) -> void:
		b.alloy()
		if l == 2:
			box(VG.at(0, (low + y + 0.0165) * 0.5, f), Vector3(0.032, y + 0.0165 - low, 0.05))
			return
		box(VG.at(0, (low + y - 0.014) * 0.5, f), Vector3(0.022, y - 0.014 - low, 0.040), 0.002)
		along([Vector2(-0.0165, y - 0.016), Vector2(0.0165, y - 0.016), Vector2(0.0175, y + 0.008), Vector2(0.0110, y + 0.0165), Vector2(-0.0110, y + 0.0165), Vector2(-0.0175, y + 0.008)], f - 0.023, f + 0.023)
		b.mat(Color(0.02, 0.035, 0.05), 0.08, 0.3, 0.0, 0.0)
		for q: float in [-0.0236, 0.0236]:
			box(VG.at(0, y - 0.001, f + q), Vector3(0.0265, 0.0245, 0.0012), 0.0005)


static func v2(f: float, y: float) -> Vector2:
	return Vector2(f, y)


static func at(x: float, y: float, f: float) -> Vector3:
	return Vector3(x, y, -f)


static func _rifle(k: G) -> void:
	var b := k.b
	b.alloy()
	k.side([v2(-0.016, 0.004), v2(-0.022, 0.041), v2(0.184, 0.041), v2(0.184, 0.004), v2(0.050, 0.000), v2(0.012, 0.000)], 0.0325, 0.002)
	k.side([v2(0.106, 0.030), v2(0.184, 0.030), v2(0.179, -0.031), v2(0.110, -0.035)], 0.0385, 0.0025)
	k.along([v2(-0.0185, 0.040), v2(0.0185, 0.040), v2(0.0195, 0.070), v2(0.0125, 0.083), v2(-0.0125, 0.083), v2(-0.0195, 0.070)], -0.030, 0.196)
	if k.l == 0:
		b.along(O.make([v2(-0.0076, 0.082), v2(0.0076, 0.082), v2(0.0076, 0.0870), v2(-0.0076, 0.0870)], 0.0), -0.024, 0.432, 0.0, 0.0)
		for i in 15:
			b.along(O.make([v2(-0.0106, 0.0862), v2(0.0106, 0.0862), v2(0.0090, 0.0915), v2(-0.0090, 0.0915)], 0.0), -0.022 + i * 0.030, -0.004 + i * 0.030, 0.0, 0.0)
		b.port(at(0.0196, 0.0590, 0.112), Vector3.RIGHT, Vector3.FORWARD, 0.066, 0.0200, 0.0014)
	k.guard([v2(0.040, 0.001), v2(0.043, -0.012), v2(0.060, -0.0245), v2(0.100, -0.0240), v2(0.110, -0.010)])
	b.poly()
	k.grip(v2(0.020, 0.004), v2(-0.012, -0.096))
	b.alloy(1.02)
	k.along([v2(-0.0110, 0.0310), v2(0.0110, 0.0310), v2(0.0220, 0.0430), v2(0.0220, 0.0690), v2(0.0130, 0.0830), v2(-0.0130, 0.0830), v2(-0.0220, 0.0690), v2(-0.0220, 0.0430)], 0.192, 0.440)
	k.slots(0.0220, 0.0560, 0.230, 0.0440, 5)
	b.steel(0.85)
	k.rod(0.436, 0.510, 0.060, 0.0088)
	k.rod(0.508, 0.566, 0.060, 0.0114)
	if k.l < 2:
		k.box(at(0, 0.0735, 0.461), Vector3(0.012, 0.020, 0.017))
		k.rod(-0.150, -0.028, 0.058, 0.0145)
		k.box(at(0, 0.0965, 0.418), Vector3(0.016, 0.012, 0.024))
	k.stock(-0.072, -0.250, 0.0700, 0.058)
	b.tan_poly(0.62)
	k.magazine(0.144, 0.004, 0.0245, 0.0600, 0.168, 0.40)
	k.reflex(0.086, 0.1265, 0.0915)


static func _smg(k: G) -> void:
	var b := k.b
	b.alloy()
	k.along([v2(-0.0160, 0.032), v2(0.0160, 0.032), v2(0.0185, 0.062), v2(0.0110, 0.076), v2(-0.0110, 0.076), v2(-0.0185, 0.062)], -0.034, 0.262)
	b.poly()
	k.side([v2(-0.030, 0.012), v2(-0.034, 0.034), v2(0.158, 0.034), v2(0.158, 0.012), v2(0.150, 0.002), v2(0.010, 0.000)], 0.0335, 0.0025)
	k.side([v2(0.108, 0.020), v2(0.156, 0.020), v2(0.150, -0.038), v2(0.114, -0.041)], 0.0310, 0.0026)
	k.guard([v2(0.038, 0.001), v2(0.042, -0.012), v2(0.058, -0.0245), v2(0.099, -0.0240), v2(0.112, -0.010)])
	k.grip(v2(0.018, 0.004), v2(-0.014, -0.092))
	b.tan_poly(0.82)
	k.along([v2(-0.0130, 0.0135), v2(0.0130, 0.0135), v2(0.0225, 0.0240), v2(0.0225, 0.0500), v2(0.0200, 0.0560), v2(-0.0200, 0.0560), v2(-0.0225, 0.0500), v2(-0.0225, 0.0240)], 0.160, 0.268)
	b.steel(0.95)
	k.rod(0.258, 0.332, 0.055, 0.0165)
	k.rod(0.330, 0.366, 0.055, 0.0095)
	b.steel(1.1)
	if k.l < 2:
		for s: float in [-1.0, 1.0]:
			k.rod(-0.205, 0.010, 0.048, 0.0040, s * 0.0150)
	b.poly()
	k.side([v2(-0.192, 0.060), v2(-0.208, 0.062), v2(-0.212, -0.030), v2(-0.198, -0.032), v2(-0.194, 0.020)], 0.036, 0.004)
	b.poly(1.2)
	k.magazine(0.132, -0.020, 0.0200, 0.0330, 0.150, 0.10)
	k.reflex(0.060, 0.115, 0.076)


static func _lmg(k: G) -> void:
	var b := k.b
	b.steel(1.0)
	k.side([v2(-0.040, 0.012), v2(-0.046, 0.070), v2(-0.036, 0.080), v2(0.214, 0.078), v2(0.214, 0.018), v2(0.200, 0.006), v2(0.010, 0.000)], 0.0460, 0.003)
	k.guard([v2(0.038, 0.001), v2(0.042, -0.012), v2(0.058, -0.0255), v2(0.099, -0.0250), v2(0.112, 0.004)])
	b.poly()
	k.grip(v2(0.018, 0.004), v2(-0.014, -0.096), 0.0315, 0.0450)
	b.steel(1.05)
	k.along([v2(-0.0240, 0.0775), v2(0.0240, 0.0775), v2(0.0240, 0.0860), v2(0.0170, 0.0960), v2(-0.0170, 0.0960), v2(-0.0240, 0.0860)], 0.020, 0.212)
	b.olive()
	k.box(at(-0.0140, -0.0480, 0.150), Vector3(0.0860, 0.0900, 0.0860), 0.006)
	if k.l == 0:
		b.olive(0.9)
		k.box(at(-0.0140, -0.0050, 0.150), Vector3(0.0900, 0.0120, 0.0900), 0.0035)
		var bp := [v2(-0.0430, 0.000), v2(-0.0470, 0.0240), v2(-0.0450, 0.0480), v2(-0.0340, 0.0690), v2(-0.0140, 0.0770)]
		for q: Vector2 in bp:
			b.brass()
			b.cyl(at(q.x, q.y, 0.118), at(q.x, q.y, 0.166), 0.0060, 6, 0.0)
			b.copper()
			b.cyl(at(q.x, q.y, 0.166), at(q.x, q.y, 0.186), 0.0045, 6, 0.0, 0.001)
	b.poly()
	k.along([v2(-0.0150, 0.0160), v2(0.0150, 0.0160), v2(0.0260, 0.0300), v2(0.0260, 0.0560), v2(0.0180, 0.0620), v2(-0.0180, 0.0620), v2(-0.0260, 0.0560), v2(-0.0260, 0.0300)], 0.218, 0.408)
	b.steel(1.0)
	k.along([v2(-0.0200, 0.0600), v2(0.0200, 0.0600), v2(0.0185, 0.0760), v2(0.0090, 0.0880), v2(-0.0090, 0.0880), v2(-0.0185, 0.0760)], 0.214, 0.410)
	k.slots(0.0260, 0.0430, 0.245, 0.034, 5, 0.022, 0.009)
	b.steel(0.8)
	k.rod(0.400, 0.582, 0.066, 0.0105)
	k.rod(0.580, 0.648, 0.066, 0.0140)
	if k.l < 2:
		k.rod(0.400, 0.492, 0.036, 0.0085)
		k.box(at(0, 0.0560, 0.486), Vector3(0.0180, 0.0600, 0.0200))
		k.side([v2(0.474, 0.078), v2(0.498, 0.078), v2(0.491, 0.118), v2(0.481, 0.118)], 0.0080, 0.001)
		for s: float in [-1.0, 1.0]:
			b.cyl(at(s * 0.0130, 0.0240, 0.455), at(s * 0.0290, 0.0060, 0.232), 0.0055, 8 if k.l == 0 else 4, 0.0)
		k.side([v2(-0.030, 0.078), v2(0.016, 0.078), v2(0.004, 0.112), v2(-0.018, 0.112)], 0.0200, 0.002)
	k.stock(-0.042, -0.255, 0.0720, 0.056)


static func _sniper(k: G) -> void:
	var b := k.b
	b.tan_poly()
	k.side([v2(-0.060, 0.040), v2(-0.034, 0.046), v2(0.410, 0.046), v2(0.424, 0.036), v2(0.410, 0.018), v2(0.190, 0.014), v2(0.178, -0.004), v2(0.096, -0.006), v2(0.010, 0.000), v2(-0.060, 0.012)], 0.0400, 0.006)
	k.slots(0.0200, 0.0325, 0.222, 0.038, 5, 0.029, 0.0072)
	k.guard([v2(0.036, 0.001), v2(0.040, -0.012), v2(0.056, -0.0255), v2(0.092, -0.0240), v2(0.101, -0.002)])
	b.poly()
	k.grip(v2(0.016, 0.004), v2(-0.012, -0.096), 0.0315, 0.0450)
	k.magazine(0.137, 0.004, 0.0250, 0.0640, 0.070, 0.05)
	b.tan_poly()
	k.side([v2(-0.040, 0.044), v2(-0.060, 0.050), v2(-0.248, 0.050), v2(-0.252, -0.034), v2(-0.230, -0.038), v2(-0.190, 0.000), v2(-0.060, 0.012), v2(-0.040, 0.010)], 0.0340, 0.006)
	b.poly()
	if k.l < 2:
		k.side([v2(-0.076, 0.046), v2(-0.082, 0.078), v2(-0.094, 0.084), v2(-0.190, 0.084), v2(-0.200, 0.046)], 0.0300, 0.007)
		b.rubber()
		k.side([v2(-0.247, 0.052), v2(-0.263, 0.050), v2(-0.265, -0.034), v2(-0.250, -0.037)], 0.0360, 0.005)
	b.steel(1.0)
	k.along([v2(-0.0150, 0.0440), v2(0.0150, 0.0440), v2(0.0185, 0.0680), v2(0.0110, 0.0800), v2(-0.0110, 0.0800), v2(-0.0185, 0.0680)], -0.018, 0.196)
	k.rod(0.190, 0.640, 0.062, 0.0112)
	k.rod(0.640, 0.708, 0.062, 0.0140)
	b.bare(0.8)
	if k.l < 2:
		b.cyl(at(0.010, 0.056, 0.028), at(0.0470, 0.032, 0.016), 0.0042, 8 if k.l == 0 else 4, 0.0)
		b.ball(at(0.0530, 0.028, 0.0145), 0.0098, 8 if k.l == 0 else 5, 5 if k.l == 0 else 3)
	b.mat(Color(0.10, 0.10, 0.102), 0.5, 0.35, 0.3, 0.9)
	k.turn(-0.062, 0.127, [Vector2(0.0205, 0.0), Vector2(0.0215, 0.046), Vector2(0.0152, 0.070), Vector2(0.0152, 0.206), Vector2(0.0282, 0.262), Vector2(0.0282, 0.316), Vector2(0.0250, 0.316)])
	if k.l < 2:
		k.box(at(0, 0.127, 0.074), Vector3(0.036, 0.036, 0.032), 0.005)
		b.lathe(at(0, 0.139, 0.074), Vector3.UP, [Vector2(0.0120, 0), Vector2(0.0120, 0.018), Vector2(0, 0.020)], 10 if k.l == 0 else 5, 0.0007)
		b.steel()
		for f: float in [0.036, 0.128]:
			k.box(at(0, 0.0990, f), Vector3(0.0260, 0.0360, 0.0190))
		for s: float in [-1.0, 1.0]:
			b.cyl(at(s * 0.0150, 0.0200, 0.405), at(s * 0.0240, 0.0080, 0.215), 0.0055, 8 if k.l == 0 else 4, 0.0)
	b.mat(Color(0.05, 0.05, 0.10), 0.06, 0.6, 0.0, 0.0)
	b.cyl(at(0, 0.127, 0.2520), at(0, 0.127, 0.2545), 0.0255, [14, 7, 4][k.l], 0.0)


static func _shotgun(k: G) -> void:
	var b := k.b
	b.alloy(1.05)
	k.side([v2(-0.030, 0.012), v2(-0.036, 0.050), v2(-0.022, 0.072), v2(0.000, 0.0820), v2(0.192, 0.0820), v2(0.196, 0.0200), v2(0.186, 0.0100), v2(0.050, 0.0000), v2(0.000, 0.0000)], 0.0360, 0.005)
	if k.l == 0:
		b.port(at(0.0181, 0.0600, 0.122), Vector3.RIGHT, Vector3.FORWARD, 0.070, 0.0220, 0.0016)
	k.guard([v2(0.036, 0.002), v2(0.041, -0.012), v2(0.058, -0.0255), v2(0.097, -0.0235), v2(0.108, 0.004)])
	b.poly()
	k.grip(v2(0.016, 0.006), v2(-0.016, -0.092), 0.0315, 0.0450)
	k.stock(-0.030, -0.250, 0.0640, 0.046)
	if k.l == 0:
		for i in 4:
			b.mat(Color(0.56, 0.065, 0.05), 0.5, 0.0, 0.4, 0.3)
			b.cyl(at(-0.0290, 0.0140, 0.079 + i * 0.0285), at(-0.0290, 0.0620, 0.079 + i * 0.0285), 0.0100, 8, 0.0)
			b.brass()
			b.cyl(at(-0.0290, 0.0620, 0.079 + i * 0.0285), at(-0.0290, 0.0760, 0.079 + i * 0.0285), 0.0104, 8, 0.0)
	b.steel(0.9)
	k.rod(0.190, 0.566, 0.064, 0.0125)
	k.rod(0.190, 0.522, 0.037, 0.0130)
	if k.l < 2:
		k.side([v2(0.476, 0.026), v2(0.494, 0.026), v2(0.494, 0.076), v2(0.476, 0.076)], 0.0240, 0.003)
	b.poly(1.15)
	k.along([v2(-0.0140, 0.0125), v2(0.0140, 0.0125), v2(0.0235, 0.0260), v2(0.0235, 0.0480), v2(0.0180, 0.0560), v2(-0.0180, 0.0560), v2(-0.0235, 0.0480), v2(-0.0235, 0.0260)], 0.222, 0.370)
	b.steel()
	if k.l < 2:
		k.box(at(0, 0.0930, 0.024), Vector3(0.0180, 0.0260, 0.0200))
		k.box(at(0, 0.0800, 0.555), Vector3(0.0040, 0.0120, 0.0100))


static func _launcher(k: G) -> void:
	var b := k.b
	const TY := 0.092
	b.olive(1.3)
	k.turn(-0.420, TY, [Vector2(0.0360, 0.030), Vector2(0.0560, 0.0), Vector2(0.0605, 0.010), Vector2(0.043, 0.085), Vector2(0.043, 0.760), Vector2(0.0475, 0.764), Vector2(0.0475, 0.800), Vector2(0.036, 0.800), Vector2(0.034, 0.60)])
	b.tan_poly(0.8)
	k.turn(0.124, TY, [Vector2(0.043, 0.0), Vector2(0.0495, 0.002), Vector2(0.0495, 0.106), Vector2(0.043, 0.108)])
	b.mat(Color(0.78, 0.62, 0.10), 0.6, 0.0, 0.4, 0.6)
	if k.l < 2:
		k.turn(0.300, TY, [Vector2(0.0432, 0), Vector2(0.0440, 0.001), Vector2(0.0440, 0.0120), Vector2(0.0432, 0.013)])
	b.poly()
	k.side([v2(-0.024, 0.004), v2(-0.026, 0.050), v2(0.104, 0.050), v2(0.110, 0.030), v2(0.100, 0.006)], 0.0310, 0.004)
	k.grip(v2(0.014, 0.006), v2(-0.012, -0.092), 0.0315, 0.0450)
	k.guard([v2(0.034, 0.003), v2(0.038, -0.012), v2(0.056, -0.0265), v2(0.090, -0.0220), v2(0.096, 0.008)])
	k.side([v2(0.170, 0.030), v2(0.168, 0.050), v2(0.226, 0.050), v2(0.226, 0.030), v2(0.200, 0.022)], 0.0270, 0.003)
	k.grip(v2(0.198, 0.026), v2(0.194, -0.074), 0.0310, 0.0370)
	b.rubber(1.2)
	k.side([v2(-0.200, 0.022), v2(-0.206, 0.052), v2(-0.100, 0.052), v2(-0.104, 0.030), v2(-0.140, 0.016), v2(-0.180, 0.012)], 0.0560, 0.008)
	b.steel()
	if k.l < 2:
		k.box(at(-0.060, 0.112, 0.064), Vector3(0.050, 0.014, 0.036))
		k.box(at(-0.082, 0.133, 0.068), Vector3(0.034, 0.034, 0.046), 0.004)
		b.mat(Color(0.02, 0.035, 0.05), 0.08, 0.3, 0.0, 0.0)
		for q: float in [-0.0236, 0.0236]:
			k.box(at(-0.082, 0.133, 0.068 + q), Vector3(0.026, 0.026, 0.0012), 0.0005)
	b.olive(1.35)
	k.turn(0.360, TY, [Vector2(0.0365, 0.0), Vector2(0.0365, 0.080), Vector2(0.0345, 0.106), Vector2(0.0270, 0.144), Vector2(0.0165, 0.178), Vector2(0.0092, 0.190), Vector2(0.0, 0.200)])


static func _pistol(k: G) -> void:
	var b := k.b
	b.poly()
	k.side([v2(-0.036, 0.0120), v2(-0.030, 0.0215), v2(0.134, 0.0215), v2(0.132, 0.0070), v2(0.070, 0.0030), v2(0.000, 0.0000), v2(-0.024, 0.0040)], 0.0250, 0.0024)
	k.guard([v2(0.024, 0.003), v2(0.026, -0.010), v2(0.044, -0.0235), v2(0.072, -0.0195), v2(0.0760, 0.008)])
	k.grip(v2(0.0020, 0.006), v2(-0.0290, -0.0900), 0.0300, 0.0460)
	b.steel(1.0)
	k.along([v2(-0.0128, 0.0220), v2(0.0128, 0.0220), v2(0.0132, 0.0430), v2(0.0092, 0.0485), v2(-0.0092, 0.0485), v2(-0.0132, 0.0430)], -0.034, 0.1530)
	if k.l == 0:
		b.port(at(0.01325, 0.0400, 0.0790), Vector3.RIGHT, Vector3.FORWARD, 0.0320, 0.0090, 0.0010)
	k.rod(0.150, 0.1565, 0.0345, 0.0072)


static func _torch(k: G) -> void:
	var b := k.b
	b.mat(Color(0.70, 0.50, 0.10), 0.5, 0.2, 0.4, 0.8)
	k.side([v2(-0.060, 0.010), v2(-0.064, 0.086), v2(0.130, 0.090), v2(0.140, 0.030), v2(0.030, 0.004)], 0.060, 0.012, 0.010)
	b.poly()
	k.grip(v2(0.018, 0.004), v2(-0.012, -0.096))
	k.along([v2(-0.0130, 0.0125), v2(0.0130, 0.0125), v2(0.0225, 0.0240), v2(0.0225, 0.0500), v2(-0.0225, 0.0500), v2(-0.0225, 0.0240)], 0.120, 0.200)
	b.steel(1.2)
	k.rod(0.130, 0.300, 0.060, 0.013)
	k.rod(0.300, 0.340, 0.060, 0.018)
