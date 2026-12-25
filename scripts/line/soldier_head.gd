extends RefCounted
## Heads (soldier_model.gd): faces, eyes, hair, beards, ears, helmets, caps and scarves, and the closed masks of
## Scorn's side. A face starts as a plain skull shape and is modelled like clay: brow, nose, cheeks, lips and chin are
## pushed out or in, each by its own soft touch, and every person has their own numbers for that. Eyelids, brows and lips
## are thin pieces laid on the finished face, so they stay sharp.
## Head space: the joint on top of the neck is the origin (1.53 m above the ground), the face looks to -Z.

const R := preload("res://scripts/line/soldier_rig.gd")
const M := preload("res://scripts/line/soldier_mesh.gd")
const Body := preload("res://scripts/line/soldier_body.gd")

const UP := Vector3(0, 1.53, 0)
const EYE := Vector3(0.0315, 0.1330, -0.0755)
const EYE_R := 0.0128

## The people on our side. skin, hair, iris; w: how wide the face is, jaw: how wide the jaw, chin: how long, nose: how
## big, nw: how wide, lips: how full, brow: how heavy, age 0..1; f: a woman; cut: how the hair is worn; beard: 0 none,
## 0.3 stubble, 1 full.
const PEOPLE := [
	{"name": "a", "skin": Color(0.80, 0.60, 0.48), "hair": Color(0.27, 0.17, 0.10), "iris": Color(0.30, 0.42, 0.50), "w": 1.0, "jaw": 1.02, "chin": 0.0, "nose": 1.0, "nw": 1.0, "lips": 0.9, "brow": 1.0, "age": 0.25, "f": false, "cut": "short", "beard": 0.35, "mo": 0.0, "tall": 1.0, "body": "m"},
	{"name": "b", "skin": Color(0.66, 0.46, 0.34), "hair": Color(0.09, 0.06, 0.05), "iris": Color(0.26, 0.15, 0.08), "w": 0.97, "jaw": 0.90, "chin": 0.1, "nose": 0.82, "nw": 0.95, "lips": 1.25, "brow": 0.5, "age": 0.1, "f": true, "cut": "bun", "beard": 0.0, "mo": 0.0, "tall": 0.955, "body": "f"},
	{"name": "c", "skin": Color(0.36, 0.235, 0.165), "hair": Color(0.045, 0.036, 0.032), "iris": Color(0.16, 0.09, 0.05), "w": 1.03, "jaw": 1.04, "chin": 0.0, "nose": 1.0, "nw": 1.28, "lips": 1.35, "brow": 0.9, "age": 0.2, "f": false, "cut": "short", "beard": 0.0, "mo": 0.0, "tall": 1.02, "body": "b"},
	{"name": "d", "skin": Color(0.78, 0.60, 0.44), "hair": Color(0.05, 0.045, 0.045), "iris": Color(0.17, 0.10, 0.06), "w": 1.04, "jaw": 0.97, "chin": -0.1, "nose": 0.84, "nw": 1.1, "lips": 1.0, "brow": 0.45, "age": 0.1, "f": false, "cut": "short", "beard": 0.0, "mo": 0.0, "tall": 0.965, "body": "s"},
	{"name": "e", "skin": Color(0.86, 0.66, 0.55), "hair": Color(0.50, 0.24, 0.10), "iris": Color(0.24, 0.40, 0.26), "w": 0.96, "jaw": 0.89, "chin": 0.0, "nose": 0.80, "nw": 0.88, "lips": 1.1, "brow": 0.5, "age": 0.1, "f": true, "cut": "braid", "beard": 0.0, "mo": 0.0, "freckles": 1.0, "tall": 0.965, "body": "f"},
	{"name": "f", "skin": Color(0.70, 0.50, 0.37), "hair": Color(0.10, 0.07, 0.055), "iris": Color(0.25, 0.15, 0.08), "w": 1.05, "jaw": 1.05, "chin": 0.1, "nose": 1.16, "nw": 1.05, "lips": 0.95, "brow": 1.25, "age": 0.4, "f": false, "cut": "short", "beard": 1.0, "mo": 1.0, "tall": 1.0, "body": "b"},
	{"name": "g", "skin": Color(0.44, 0.29, 0.20), "hair": Color(0.05, 0.04, 0.035), "iris": Color(0.18, 0.10, 0.05), "w": 0.99, "jaw": 0.92, "chin": 0.0, "nose": 0.86, "nw": 1.18, "lips": 1.4, "brow": 0.5, "age": 0.1, "f": true, "cut": "bun", "beard": 0.0, "mo": 0.0, "tall": 0.985, "body": "f"},
	{"name": "h", "skin": Color(0.76, 0.55, 0.42), "hair": Color(0.46, 0.44, 0.42), "iris": Color(0.32, 0.42, 0.46), "w": 1.0, "jaw": 1.03, "chin": 0.12, "nose": 1.14, "nw": 1.05, "lips": 0.8, "brow": 1.2, "age": 0.9, "f": false, "cut": "short", "beard": 0.12, "mo": 1.0, "tall": 1.0, "body": "m"},
]


## One face: at() gives a point of the skin.
class Face extends RefCounted:
	var d: Dictionary
	var p: Body.Prof
	var dabs := []                  # [centre x, y, 1/size x, 1/size y, push x, y, z, both sides]

	func _init(who: Dictionary) -> void:
		d = who
		var w: float = d["w"]
		var j: float = d["jaw"]
		var ch: float = d["chin"] * 0.01
		var fem := 1.0 if d["f"] else 0.0
		# height, half width, front, back, how round the front is (1 = ellipse, less = flatter)
		p = Body.Prof.new([
			[0.008 - ch, 0.004, 0.066, -0.040, 0.95], [0.011 - ch, 0.023 * j, 0.078, -0.018, 0.92], [0.018 - ch, 0.0375 * j, 0.0855, 0.000, 0.90], [0.031, 0.0505 * j, 0.0890, 0.016, 0.88], [0.046, 0.0590 * j, 0.0885, 0.040, 0.84],
			[0.065, 0.0650 * (w + j) * 0.5, 0.0885, 0.062, 0.79], [0.090, 0.0695 * w, 0.0880, 0.080, 0.76], [0.118, 0.0730 * w, 0.0872, 0.092, 0.75], [0.145, 0.0750 * w, 0.0890, 0.098, 0.79],
			[0.170, 0.0760, 0.0905, 0.100, 0.84], [0.195, 0.0740, 0.0870, 0.099, 0.90], [0.216, 0.0665, 0.0765, 0.090, 0.95], [0.234, 0.0520, 0.0585, 0.072, 1.0], [0.246, 0.0310, 0.0350, 0.044, 1.0], [0.250, 0.002, 0.002, 0.004, 1.0]])
		var br: float = d["brow"]
		var age: float = d["age"]
		# the sockets, the brow, the cheekbones, the hollows under them
		dab(0.0315, 0.1335, 0.0205, 0.0135, Vector3(0, 0, 0.0095))
		dab(0.0180, 0.1370, 0.0080, 0.0120, Vector3(0, 0, 0.0040))
		dab(0.0300, 0.1545, 0.0240, 0.0075, Vector3(0, 0, -0.0036 * br - 0.0010))
		dab(0.0, 0.1545, 0.0120, 0.0090, Vector3(0, 0, -0.0016 * br), false)
		dab(0.0440, 0.1085, 0.0190, 0.0130, Vector3(0.0022, 0, -0.0052))
		dab(0.0260, 0.0980, 0.0130, 0.0140, Vector3(0, 0, -0.0030 - 0.0010 * fem))
		dab(0.0480, 0.0720, 0.0150, 0.0190, Vector3(-0.0030 * (1.0 - fem * 0.5), 0, 0.0025))
		# round the mouth, the chin
		dab(0.0, 0.0640, 0.0260, 0.0180, Vector3(0, 0, -0.0055), false)
		dab(0.0, 0.0455, 0.0190, 0.0050, Vector3(0, 0, 0.0036), false)
		dab(0.0, 0.0275, 0.0170, 0.0105, Vector3(0, 0, -0.0055), false)
		if not d["f"]:
			dab(0.0120, 0.0210, 0.0100, 0.0100, Vector3(0, 0, -0.0016))
			dab(0.0500, 0.0350, 0.0140, 0.0140, Vector3(0.0028, 0, -0.0010))
		# laughter lines from the nose to the corners of the mouth
		dab(0.0245, 0.0790, 0.0038, 0.0110, Vector3(0, 0, 0.0011 + 0.0016 * age))
		dab(0.0265, 0.0640, 0.0034, 0.0045, Vector3(0, 0, 0.0016))

	func dab(x: float, y: float, sx: float, sy: float, push: Vector3, both := true) -> void:
		dabs.append([x, y, 1.0 / sx, 1.0 / sy, push, both])

	## u: once round from the back of the head (0) over the person's right (0.25), the face (0.5) ... ; y: height.
	func at(u: float, y: float) -> Vector3:
		var t := TAU * u
		var s := sin(t)
		var c := -cos(t)                       # 1 = front
		var e: float = p.at(y, 3) if c > 0.0 else 1.0
		var x := p.at(y, 0) * signf(s) * pow(absf(s), e)
		var z := -(p.at(y, 1) if c > 0.0 else p.at(y, 2)) * signf(c) * pow(absf(c), e if c > 0.0 else 1.0)
		var o := Vector3(x, y, z)
		# the underside of the jaw climbs from the chin to the ear
		var under := smoothstep(0.075, 0.0, y)
		o.y += under * clampf(z + 0.066, 0.0, 0.10) * 0.55
		return clay(o) if z < -0.012 else o

	func front(x: float, y: float) -> Vector3:
		var a := p.at(y, 0)
		var q := clampf(absf(x) / maxf(a, 0.001), 0.0, 0.995)
		var e := p.at(y, 3)
		var s := pow(q, 1.0 / e)
		var z := -p.at(y, 1) * pow(sqrt(maxf(1.0 - s * s, 0.0)), e)
		return clay(Vector3(x, y, z))

	func clay(o: Vector3) -> Vector3:
		var x := absf(o.x)
		var sd := signf(o.x)
		var r := o
		for q: Array in dabs:
			var a: float = (x - q[0]) * q[2]
			var b: float = (o.y - q[1]) * q[3]
			var g := a * a + b * b
			if g < 5.0:
				var v: Vector3 = q[4]
				g = exp(-g)
				r.x += v.x * g * sd
				r.y += v.y * g
				r.z += v.z * g
		r.z += nose(x, o.y)
		return r

	## The colour of the skin at a point (alpha: how much light gets there).
	func tone(px: float, y: float, z: float) -> Color:
		var skin: Color = d["skin"]
		var hair: Color = d["hair"]
		var beard: float = d["beard"]
		var x := absf(px)
		var c := skin
		if z >= 0.0:
			return Color(c.r, c.g, c.b, 1.0)
		# warm cheeks, nose and chin; a little darker round the eyes
		var warm := 0.75 * exp(-pow((x - 0.042) / 0.017, 2.0) - pow((y - 0.098) / 0.016, 2.0)) + 0.7 * exp(-pow(x / 0.013, 2.0) - pow((y - 0.093) / 0.010, 2.0)) + 0.25 * exp(-pow(x / 0.018, 2.0) - pow((y - 0.026) / 0.012, 2.0))
		c = _tint(c, 1.0 + 0.02 * warm, 1.0 - 0.085 * warm, 1.0 - 0.09 * warm)
		var eye := exp(-pow((x - 0.031) / 0.020, 2.0) - pow((y - 0.131) / 0.013, 2.0))
		c = _tint(c, 1.0 - 0.10 * eye, 1.0 - 0.17 * eye, 1.0 - 0.17 * eye)
		if float(d.get("freckles", 0.0)) > 0.0 and y > 0.085 and y < 0.128:
			var sp := sin(px * 1410.0) * sin(y * 1270.0 + px * 500.0)
			c = c.lerp(_tint(c, 0.80, 0.66, 0.55), smoothstep(0.35, 0.9, sp) * 0.7)
		var ns := exp(-pow((x - 0.0072) / 0.0034, 2.0) - pow((y - 0.0832) / 0.0024, 2.0))
		c = c.lerp(_tint(skin, 0.42, 0.29, 0.26), ns * 0.85)
		# a shaved or growing beard
		if beard > 0.0:
			var bd := smoothstep(0.074, 0.056, y) + exp(-pow(x / 0.030, 2.0) - pow((y - 0.0755) / 0.0055, 2.0)) * 0.9
			bd = maxf(bd, smoothstep(0.056, 0.066, x) * smoothstep(0.125, 0.09, y) * 0.9)
			bd *= 1.0 - 0.85 * exp(-pow(x / 0.022, 2.0) - pow((y - 0.0605) / 0.0060, 2.0))
			c = c.lerp(hair.lerp(skin, 0.35), clampf(bd, 0.0, 1.0) * minf(beard * 0.9, 0.55))
		# shade that belongs to the shape: the sockets, under the nose
		var a := 1.0 - 0.26 * exp(-pow((x - 0.021) / 0.010, 2.0) - pow((y - 0.140) / 0.010, 2.0)) - 0.25 * exp(-pow(x / 0.014, 2.0) - pow((y - 0.081) / 0.0035, 2.0))
		return Color(c.r, c.g, c.b, a)

	func _tint(q: Color, r: float, g: float, bl: float) -> Color:
		return Color(clampf(q.r * r, 0, 1), clampf(q.g * g, 0, 1), clampf(q.b * bl, 0, 1))

	## The nose: a ridge that grows from between the eyes, a round tip, wings and the dip under it.
	func nose(x: float, y: float) -> float:
		var big: float = d["nose"]
		var nw: float = d["nw"]
		if y > 0.158 or y < 0.074 or x > 0.030:
			return 0.0
		var t := clampf((0.150 - y) / 0.058, 0.0, 1.0)
		var h := lerpf(0.0035, 0.0205, pow(t, 1.45)) * big
		h *= smoothstep(0.0795, 0.0885, y) * smoothstep(0.160, 0.146, y)
		var w := lerpf(0.0075, 0.0108, t) * lerpf(1.0, nw, t)
		var o := -h * exp(-pow(x / w, 2.4))
		# wings
		var a := (x - 0.0118 * nw) / 0.0062
		var b := (y - 0.0905) / 0.0066
		o -= 0.0105 * big * exp(-a * a - b * b)
		# the round tip
		a = x / 0.0080
		b = (y - 0.0960) / 0.0085
		o -= 0.0030 * big * exp(-a * a - b * b)
		return o


static func _tint(a: Color, r: float, g: float, b: float) -> Color:
	return Color(clampf(a.r * r, 0, 1), clampf(a.g * g, 0, 1), clampf(a.b * b, 0, 1))


## The whole head of one of our people. o: what else is on it (see soldier_model.gd): "helmet", "cap", "hood"...
static func head(b, d: Dictionary, covered := true, ears := true) -> Face:
	var f := Face.new(d)
	b.rigid(R.NECK)
	b.xf = Transform3D(Basis.IDENTITY, UP)
	_skin(b, f, covered)
	for sx: float in [-1.0, 1.0]:
		_eye(b, f, sx)
		_brow(b, f, sx)
		if ears:
			_ear(b, f, sx)
	_lips(b, f)
	if str(d["cut"]) != "bald":
		_hair(b, f, covered)
	if float(d["beard"]) > 0.8:
		_beard(b, f)
	if float(d["mo"]) > 0.0:
		_moustache(b, f)
	b.xf = Transform3D.IDENTITY
	return f


static func _ear(b, f: Face, sx: float) -> void:
	var skin: Color = f.d["skin"]
	b.mat(M.SKIN, _tint(skin, 1.0, 0.90, 0.87), 0.5)
	b.lods([2, 2], [])
	var pts := [Vector2(-0.004, 0.028), Vector2(0.002, 0.036), Vector2(0.012, 0.038), Vector2(0.021, 0.031), Vector2(0.025, 0.018), Vector2(0.023, 0.004), Vector2(0.017, -0.008), Vector2(0.011, -0.018), Vector2(0.004, -0.024), Vector2(-0.002, -0.021), Vector2(-0.004, -0.012)]
	var rows := []
	for q: Array in [[1.0, 0.000], [1.07, 0.011], [0.90, 0.0145], [0.68, 0.0085], [0.40, 0.0035], [0.10, 0.0040]]:
		var r := PackedVector3Array()
		for p: Vector2 in pts:
			var z := 0.006 + (p.x - 0.006) * float(q[0])
			var y := 0.114 + (p.y - 0.004) * float(q[0])
			var on := f.at(0.25, y)
			r.append(Vector3(sx * (absf(on.x) - 0.0075 + float(q[1]) + maxf(z - 0.004, 0.0) * 0.30), y, z + 0.004))
		rows.append(r)
	b.paint = func(_p: Vector3, i: int, _j: int) -> void:
		b.ao = [0.8, 1.0, 1.0, 0.75, 0.55, 0.5][i]
	b.grid(rows, false, Vector3(sx, 0, 0))
	b.paint = Callable()


## Hair follows the skull, a few millimetres off it. covered: only what shows under a helmet or a cap.
static func _hair(b, f: Face, covered: bool) -> void:
	var d := f.d
	var col: Color = d["hair"]
	var fem: bool = d["f"]
	b.mat(M.HAIR, col, 0.62)
	b.lods([2, 2], [6, 2])
	# where the hair begins: over the forehead, down before the ears, over them, down behind them to the neck
	var edge := Body.Prof.new([[0.0, 0.203], [0.055, 0.200], [0.105, 0.186], [0.140, 0.158], [0.165, 0.128], [0.185, 0.104 if not fem else 0.112], [0.205, 0.106 if not fem else 0.114], [0.222, 0.142], [0.250, 0.156], [0.300, 0.150], [0.330, 0.105], [0.37, 0.062], [0.43, 0.047], [0.5, 0.044]])
	var top := 0.215 if covered else 0.2502
	var th := 0.0055 if fem else 0.0048
	var rows := []
	var n := 36
	var vs := [0.0, 0.03, 0.12, 0.28, 0.50, 0.75, 1.0] if covered else [0.0, 0.03, 0.12, 0.26, 0.42, 0.58, 0.74, 0.88, 0.96, 1.0]
	for i in vs.size():
		var r := PackedVector3Array()
		for j in n:
			var u := j / float(n) - 0.5
			var y0 := edge.at(absf(u))
			var y := lerpf(y0, top, vs[i])
			var p := f.at(0.5 - u, y)
			var out := Vector3(p.x, 0.0, p.z).normalized()
			var o: float = -0.0008 if i == 0 else (th * (0.62 if i == 1 else 1.0) + 0.0011 * sin(u * 150.0 + y * 90.0))
			if not covered and y > 0.2:
				p.y += th * smoothstep(0.2, 0.25, y)
			r.append(p + out * o)
		rows.append(r)
	b.grid(rows, true)
	match str(d["cut"]):
		"bun":
			b.lods([2, 2], [])
			b.ball(Vector3(0, 0.082, 0.112), Vector3(0.036, 0.034, 0.027), 12, 7)
			b.mat(M.CLOTH, Color(0.12, 0.25, 0.52), 0.8)
			b.turn(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.083, 0.094)), [Vector2(0.020, -0.004), Vector2(0.026, 0.0), Vector2(0.020, 0.004)], 10)
		"braid":
			# a plait down the back of the jacket
			b.lods([2, 2], [])
			for s in 3:
				var path := PackedVector3Array()
				var rad := []
				for i in 19:
					var t := i / 18.0
					var a := t * 15.0 + TAU * s / 3.0
					path.append(Vector3(sin(a) * 0.0085, lerpf(0.085, -0.150, t) + 0.01 * sin(t * PI), 0.097 + 0.014 * sin(t * PI * 0.9) + 0.015 * t + cos(a) * 0.0050))
					rad.append(lerpf(0.0110, 0.0058, t))
				b.skin = func(p: Vector3, _i: int, _j: int) -> void:
					b.two(R.SPINE, R.NECK, smoothstep(1.42, 1.58, p.y))
				b.cord(path, rad, 6)
			b.mat(M.CLOTH, Color(0.12, 0.25, 0.52), 0.8)
			b.rigid(R.SPINE)
			b.ball(Vector3(0, -0.150, 0.1125), Vector3(0.0095, 0.007, 0.0095), 8, 4)
			b.mat(M.HAIR, col, 0.6)
			b.cord(PackedVector3Array([Vector3(0, -0.150, 0.1125), Vector3(0, -0.172, 0.114), Vector3(0, -0.195, 0.112)]), [0.007, 0.009, 0.002], 6)
			b.rigid(R.NECK)


static func _beard(b, f: Face) -> void:
	b.mat(M.HAIR, f.d["hair"], 0.7)
	b.lods([2, 2], [])
	var rows := []
	var vs := [0.0, 0.10, 0.28, 0.48, 0.68, 0.86, 0.96, 1.0]
	var up := Body.Prof.new([[0.0, 0.049], [0.030, 0.049], [0.048, 0.0605], [0.07, 0.072], [0.10, 0.079], [0.15, 0.094], [0.19, 0.118], [0.21, 0.125]])
	for i in vs.size():
		var r := PackedVector3Array()
		for j in 27:
			var u := lerpf(-0.205, 0.205, j / 26.0)
			var y := lerpf(0.0085, up.at(absf(u)), vs[i])
			var p := f.at(0.5 - u, y)
			var w: float = [0.4, 0.9, 1.0, 1.0, 0.9, 0.62, 0.25, -0.1][i] * smoothstep(0.205, 0.17, absf(u))
			var out := Vector3(p.x * 0.9, -0.045 * (1.0 - float(vs[i])), p.z).normalized()
			r.append(p + out * (w * (0.0078 + 0.0012 * sin(u * 170.0)) - 0.0004))
		rows.append(r)
	b.grid(rows, false, Vector3.FORWARD)


static func _moustache(b, f: Face) -> void:
	b.mat(M.HAIR, f.d["hair"], 0.7)
	b.lods([2, 1], [])
	var rows := []
	for k in 5:
		var r := PackedVector3Array()
		for i in 13:
			var t := i / 6.0 - 1.0
			var a := absf(t)
			var big: float = f.d["mo"]
			var y0 := 0.0675 - (0.0065 + 0.0050 * (big - 1.0)) * a * a
			var y1 := 0.0790 - 0.0095 * pow(a, 1.6) + 0.004 * (big - 1.0) * a
			var q := f.front(t * 0.0290 * lerpf(1.0, big, 0.55), lerpf(y0, y1, k / 4.0))
			q.z -= ([-0.0003, 0.0048, 0.0060, 0.0042, -0.0004][k] as float) * (1.0 - pow(a, 3.0)) * big
			r.append(q)
		rows.append(r)
	b.grid(rows, false, Vector3.FORWARD)


## The two villains with faces, as on the wall map (wall_map.gd). brows: [the person's left, right].
const MARSHAL := {"name": "marshal", "skin": Color(0.68, 0.46, 0.33), "hair": Color(0.085, 0.065, 0.055), "iris": Color(0.2, 0.12, 0.07), "w": 1.10, "jaw": 1.12, "chin": -0.1, "nose": 1.20, "nw": 1.25, "lips": 0.9, "brow": 1.3, "age": 0.7, "f": false, "cut": "short", "beard": 0.25, "mo": 1.65, "smile": -0.4, "tall": 0.985, "body": "b"}
const BOSS := {"name": "boss", "skin": Color(0.80, 0.64, 0.56), "hair": Color(0.10, 0.10, 0.105), "iris": Color(0.42, 0.46, 0.50), "w": 0.90, "jaw": 0.86, "chin": 1.05, "nose": 1.12, "nw": 0.82, "lips": 0.55, "brow": 1.0, "age": 1.0, "f": false, "cut": "bald", "beard": 0.0, "mo": 0.0, "smile": -0.35, "lids": 0.78, "tall": 1.045, "body": "s",
	"brows": [Color(0.07, 0.065, 0.065), Color(0.93, 0.93, 0.92)]}


const FALCONER := {"name": "falconer", "skin": Color(0.74, 0.54, 0.42), "hair": Color(0.30, 0.20, 0.12), "iris": Color(0.36, 0.30, 0.14), "w": 0.94, "jaw": 0.93, "chin": 0.3, "nose": 1.32, "nw": 0.88, "lips": 0.7, "brow": 1.2, "age": 0.6, "f": false, "cut": "short", "beard": 0.3, "mo": 0.0, "smile": -0.2, "tall": 1.02, "body": "s"}
const COLONEL := {"name": "colonel", "skin": Color(0.70, 0.50, 0.36), "hair": Color(0.56, 0.54, 0.51), "iris": Color(0.22, 0.14, 0.08), "w": 1.06, "jaw": 1.04, "chin": 0.2, "nose": 1.18, "nw": 1.15, "lips": 0.9, "brow": 1.4, "age": 1.0, "f": false, "cut": "short", "beard": 1.0, "mo": 1.25, "smile": 0.0, "tall": 0.97, "body": "b"}

const ADMIRAL := {"name": "admiral", "skin": Color(0.72, 0.53, 0.43), "hair": Color(0.80, 0.79, 0.76), "iris": Color(0.26, 0.34, 0.42), "w": 1.02, "jaw": 1.06, "chin": 0.5, "nose": 1.22, "nw": 1.05, "lips": 0.7, "brow": 1.5, "age": 1.0, "f": false, "cut": "short", "beard": 0.0, "mo": 1.5, "smile": -0.25, "tall": 1.0, "body": "b"}


## A white officer's cap: a wide flat top, a dark band with gold braid, a shiny black peak.
static func officer_cap(b, top: Color, band: Color) -> void:
	b.rigid(R.NECK)
	var at := Transform3D(Basis(Vector3.RIGHT, 0.09), UP + Vector3(0.0, 0.176, 0.006))
	var ringed := func(list: Array) -> Array:
		var rows := []
		for q: Array in list:                              # [half width, how much longer than wide, height, front up]
			var r := PackedVector3Array()
			for j in 32:
				var t := TAU * j / 32.0
				r.append(at * Vector3(sin(t) * float(q[0]), float(q[2]) + maxf(cos(t), 0.0) * float(q[3]), -cos(t) * (float(q[0]) + float(q[1]))))
			rows.append(r)
		return rows
	b.mat(M.CLOTH, band, 0.8, 0.1)
	b.lods([2, 1], [])
	b.grid(ringed.call([[0.0830, 0.021, -0.012, 0.0], [0.0860, 0.021, -0.010, 0.0], [0.0865, 0.021, 0.026, 0.0]]), true)
	b.mat(M.CLOTH, top, 0.85, 0.15)
	b.lods([2, 2], [4, 3])
	b.grid(ringed.call([[0.0865, 0.021, 0.026, 0.0], [0.105, 0.018, 0.040, 0.010], [0.121, 0.014, 0.056, 0.020], [0.123, 0.013, 0.062, 0.022], [0.118, 0.013, 0.067, 0.022], [0.070, 0.010, 0.069, 0.014], [0.004, 0.001, 0.069, 0.006]]), true)
	b.mat(M.METAL, Color(0.82, 0.64, 0.23), 0.3)
	b.lods([2, 1], [])
	b.grid(ringed.call([[0.0868, 0.021, 0.001, 0.0], [0.0890, 0.021, 0.003, 0.0], [0.0890, 0.021, 0.008, 0.0], [0.0868, 0.021, 0.010, 0.0]]), true)
	b.ball(at * Vector3(0.0, 0.022, -0.1105), Vector3(0.015, 0.017, 0.006), 12, 6)          # a badge: a plain gold shield
	b.mat(M.HARD, Color(0.02, 0.02, 0.022), 0.18)
	var peak := []
	for q: Array in [[0.0, 0.0], [0.45, -0.007], [1.0, -0.021], [1.0, -0.0245], [0.45, -0.0105], [0.0, -0.0035]]:
		var r := PackedVector3Array()
		for j in 17:
			var t := lerpf(-1.12, 1.12, j / 16.0)
			var out := float(q[0]) * 0.052 * pow(cos(t * 1.36), 0.7)
			r.append(at * Vector3(sin(t) * (0.0862 + out * 0.8), -0.007 + float(q[1]) * cos(t * 1.2), -cos(t) * (0.107 + out)))
		peak.append(r)
	b.lods([2, 1], [])
	b.grid(peak, false, Vector3.UP)


## A leather flying helmet, its flaps down over the ears and buckled under the chin, goggles pushed up.
static func flying_helmet(b, f: Face) -> void:
	var d := Dome.new([[0.0, 0.186], [0.10, 0.180], [0.155, 0.150], [0.185, 0.085], [0.22, 0.060], [0.30, 0.062], [0.36, 0.055], [0.5, 0.050]])
	d.a = 0.0865
	d.f = 0.1005
	d.k = 0.1090
	d.h = 0.1130
	d.flare = 0.001
	_shell(b, d, M.LEATHER, Color(0.17, 0.095, 0.050), 0.6, 0.5, 32, 0.005)
	b.rigid(R.NECK)
	b.mat(M.LEATHER, Color(0.17, 0.095, 0.050), 0.6, 0.2)
	b.lods([4, 2], [])
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for q: Vector2 in [Vector2(0.200, 0.074), Vector2(0.150, 0.046), Vector2(0.090, 0.030), Vector2(0.040, 0.0235), Vector2(-0.006, 0.0225)]:
			var p := f.at(0.5 - s * q.x, q.y)
			var o := Vector3(p.x, 0.0, p.z).normalized()
			pts.append(p + o * 0.004 + UP)
			ups.append(o)
		b.strap(pts, ups, 0.019, 0.0026)
	goggles(b, d, Color(0.10, 0.065, 0.04))


## A wide straw hat.
static func straw_hat(b) -> void:
	b.rigid(R.NECK)
	var straw := Color(0.72, 0.60, 0.36)
	b.mat(M.WEB, straw, 0.95, 0.15)
	b.lods([2, 2], [4, 3])
	var rows := []
	for q: Array in [[0.0, 0.270, 0.0], [0.045, 0.271, 0.0], [0.068, 0.265, 0.0], [0.078, 0.240, 0.0], [0.084, 0.200, 0.0], [0.090, 0.184, 0.0], [0.115, 0.178, 0.3], [0.160, 0.172, 0.7], [0.202, 0.168, 1.0], [0.205, 0.164, 1.0], [0.160, 0.167, 0.7], [0.100, 0.173, 0.2], [0.082, 0.178, 0.0]]:
		var r := PackedVector3Array()
		for j in 32:
			var t := TAU * j / 32.0
			var w: float = q[2]
			r.append(UP + Vector3(sin(t) * float(q[0]), float(q[1]) + w * (0.022 * pow(absf(sin(t)), 2.0) - 0.014 * absf(cos(t)) + 0.004 * sin(t * 5.0)), -cos(t) * (float(q[0]) * 1.03 + (0.016 if float(q[0]) > 0.03 else 0.0)) + 0.002))
		rows.append(r)
	b.grid(rows, true)
	b.mat(M.CLOTH, Color(0.10, 0.09, 0.08), 0.8)
	b.lods([2, 1], [])
	rows = []
	for q: Array in [[0.0895, 0.187], [0.0905, 0.190], [0.0870, 0.216], [0.0850, 0.218]]:
		var r := PackedVector3Array()
		for j in 32:
			var t := TAU * j / 32.0
			r.append(UP + Vector3(sin(t) * float(q[0]), q[1], -cos(t) * (float(q[0]) * 1.03 + 0.016) + 0.002))
		rows.append(r)
	b.grid(rows, true)


## Dark glasses.
static func shades(b, f: Face) -> void:
	b.rigid(R.NECK)
	b.xf = Transform3D(Basis.IDENTITY, UP)
	b.lods([2, 2], [])
	for s: float in [-1.0, 1.0]:
		b.mat(M.HARD, Color(0.03, 0.03, 0.03), 0.35)
		b.pad(Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)).rotated(Vector3.UP, -s * 0.16), Vector3(s * 0.0325, 0.1320, -0.0850)), 0.0560, 0.0400, 0.0060, 0.014, 0.10)
		b.mat(M.GLASS, Color(0.012, 0.014, 0.020), 0.05)
		b.pad(Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)).rotated(Vector3.UP, -s * 0.16), Vector3(s * 0.0325, 0.1320, -0.0885)), 0.0500, 0.0340, 0.0045, 0.012, 0.25)
		b.mat(M.HARD, Color(0.03, 0.03, 0.03), 0.35)
		b.cord(PackedVector3Array([Vector3(s * 0.058, 0.140, -0.082), Vector3(s * 0.074, 0.139, -0.050), Vector3(s * 0.0795, 0.136, 0.010)]), 0.0024, 5)
	b.cord(PackedVector3Array([Vector3(-0.010, 0.139, -0.0935), Vector3(0.0, 0.141, -0.0985), Vector3(0.010, 0.139, -0.0935)]), 0.0024, 5)
	b.xf = Transform3D.IDENTITY


## A beret, pulled down to his right, with a badge.
static func beret(b, col: Color) -> void:
	b.rigid(R.NECK)
	b.mat(M.CLOTH, col, 0.95, 0.35)
	b.lods([2, 2], [4, 3])
	var rows := []
	var at := Transform3D(Basis(Vector3.BACK, -0.17) * Basis(Vector3.RIGHT, 0.10), UP + Vector3(0.0, 0.180, 0.006))
	for q: Array in [[0.0, 0.004, 0.0], [0.0, 0.010, 0.0], [0.9, 0.024, 0.004], [1.0, 0.040, 0.012], [0.93, 0.058, 0.016], [0.70, 0.072, 0.016], [0.36, 0.079, 0.014], [0.06, 0.080, 0.012], [0.0, 0.080, 0.012]]:
		var r := PackedVector3Array()
		var k: float = q[0]
		for j in 28:
			var t := TAU * j / 28.0
			var out := sin(t)                            # it hangs over on his right
			var low: bool = float(q[1]) < 0.02
			var w := 0.0825 if low else (0.100 + 0.030 * maxf(out, 0.0) + 0.004 * sin(t * 3.0)) * k
			var l := 0.1035 if low else (0.116 + 0.004 * sin(t * 4.0 + 1.0)) * k
			r.append(at * Vector3(out * w + (0.0 if low else float(q[2])), float(q[1]) - (0.0 if low else 0.030 * maxf(out, 0.0) * k), -cos(t) * l))
		rows.append(r)
	b.grid(rows, true)
	b.mat(M.LEATHER, Color(0.05, 0.045, 0.045), 0.6)
	rows = []
	for q: Array in [[0.0835, -0.012], [0.0855, -0.010], [0.0855, 0.006], [0.0835, 0.009]]:
		var r := PackedVector3Array()
		for j in 28:
			var t := TAU * j / 28.0
			r.append(at * Vector3(sin(t) * float(q[0]), q[1], -cos(t) * (float(q[0]) + 0.021)))
		rows.append(r)
	b.lods([2, 1], [])
	b.grid(rows, true)
	b.mat(M.METAL, Color(0.80, 0.62, 0.22), 0.3)
	b.ball(at * Vector3(-0.030, 0.028, -0.110), Vector3(0.011, 0.013, 0.005), 10, 5)


## A black collar that stands up to the chin, open in front.
static func high_collar(b, col: Color) -> void:
	b.mat(M.CLOTH, col, 0.9, 0.1)
	b.lods([2, 2], [4, 3])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.SPINE, R.NECK, smoothstep(1.49, 1.60, p.y) * 0.35)
	var rows := []
	for q: Array in [[1.462, 0.118, 0.0], [1.500, 0.098, 0.0], [1.545, 0.094, 0.6], [1.590, 0.100, 1.0], [1.593, 0.0965, 1.0], [1.545, 0.088, 0.6], [1.500, 0.086, 0.0]]:
		var r := PackedVector3Array()
		for j in 27:
			var u := lerpf(0.012, 0.988, j / 26.0)
			var a := TAU * u
			var near := minf(u, 1.0 - u)
			var fr := smoothstep(0.11, 0.0, near)
			var side := exp(-pow((near - 0.17) / 0.085, 2.0))
			r.append(Vector3(sin(a) * (float(q[1]) + 0.010 * side * float(q[2])), float(q[0]) + float(q[2]) * (0.026 * side - 0.062 * fr), -cos(a) * float(q[1]) * 1.02 + 0.010 - 0.010 * fr * float(q[2])))
		rows.append(r)
	b.grid(rows, false, Vector3.BACK)
	b.skin = Callable()


# ================================================================= what they wear on their heads
## A helmet or the crown of a cap. v: 0 = the rim, 1 = the top.
class Dome extends Body.Surf:
	var rim: Body.Prof
	var a := 0.103
	var f := 0.1195
	var k := 0.127
	var y0 := 0.150
	var h := 0.128
	var zc := 0.004
	var flare := 0.004
	var pw := 1.0
	var grow := 0.0
	var bone := R.NECK

	func _init(rims: Array) -> void:
		rim = Body.Prof.new(rims)

	func at(u: float, v: float) -> Vector3:
		var q := fposmod(u, 1.0)
		var t := TAU * u
		var ry := rim.at(minf(q, 1.0 - q))
		var a0 := (ry - y0) / h
		if a0 > 0.0:
			a0 = asin(minf(a0, 0.99))
		var g := lerpf(a0, PI * 0.5, v)
		var r := 1.0
		var y := y0 + h * g
		if g > 0.0:
			r = pow(maxf(cos(g), 0.0), pw)
			y = y0 + h * sin(g)
		var o := (grow + flare * smoothstep(0.16, 0.0, v)) * minf(r * 4.0, 1.0)
		var c := cos(t)
		return Vector3((a * r + o) * sin(t), y + grow * smoothstep(0.6, 1.0, v), -((f if c > 0.0 else k) * r + o) * c + zc) + UP

	func bones(b, _p: Vector3, _u: float, _v: float) -> void:
		b.rigid(bone)


const RIM := [[0.0, 0.1755], [0.06, 0.174], [0.12, 0.166], [0.165, 0.150], [0.20, 0.139], [0.25, 0.134], [0.30, 0.130], [0.34, 0.112], [0.40, 0.094], [0.5, 0.088]]


static func _shell(b, d: Dome, kind: int, col: Color, rough: float, fold: float, n := 32, wall := 0.007) -> void:
	b.mat(kind, col, rough, fold)
	Body.sheet(b, d, [0.0, 0.045, 0.11, 0.20, 0.31, 0.43, 0.56, 0.69, 0.82, 0.93, 1.0], n, [2, [0, 2, 4, 6, 8, 10]], [4, [0, 4, 7, 10]])
	# the rim rolls in, and it's dark inside
	var rows := []
	for q: Array in [[0.0, 0.0, 0.0], [0.35, -0.004, 0.0], [1.0, -0.002, 0.0], [1.3, 0.0, 0.05], [1.4, 0.0, 0.30]]:
		var r := PackedVector3Array()
		for j in n:
			var u := j / float(n)
			var p := d.at(u, float(q[2]))
			var out := Vector3(p.x, 0, p.z - d.zc).normalized()
			r.append(p - out * wall * float(q[0]) + Vector3(0, float(q[1]), 0))
		rows.append(r)
	b.mat(M.HARD, Color(0.07, 0.07, 0.07), 0.85)
	b.lods([2, [0, 2, 4]], [])
	b.rigid(d.bone)
	b.grid(rows, true, Vector3.DOWN)


static func helmet(b, k: Dictionary) -> Dome:
	var d := Dome.new(RIM)
	_shell(b, d, k.get("cover", M.CAMO), k.get("cover_col", Color.WHITE), 0.88, 0.12)
	# our colour round it, so you see from every side who's a friend
	b.mat(M.TEAM, Color.WHITE, 0.8, 0.06)
	b.lods([2, 1], [4, [0, 2, 4]])
	ring(b, d, 0.075, 0.175, 0.0030, 32)
	# rails at the sides, the plate in front, a patch behind
	b.lods([2, 2], [])
	for s: float in [-1.0, 1.0]:
		b.mat(M.HARD, Color(0.085, 0.085, 0.085), 0.6)
		Body.lay(b, d, s * 0.185, s * 0.315, 0.020, 0.072, 0.0070, 6, 1, 0.2)
		b.mat(M.METAL, Color(0.32, 0.32, 0.31), 0.45)
		for q: float in [0.205, 0.295]:
			b.ball(d.at(s * q, 0.046) + d.normal(s * q, 0.046) * 0.0060, Vector3.ONE * 0.0040, 5, 3)
	b.mat(M.HARD, Color(0.085, 0.085, 0.085), 0.6)
	Body.lay(b, d, -0.036, 0.036, 0.21, 0.40, 0.0065, 3, 3, 0.25)
	b.mat(M.HARD, Color(0.05, 0.05, 0.05), 0.5)
	Body.lay(b, d, -0.018, 0.018, 0.25, 0.36, 0.0105, 2, 2, 0.2)
	b.mat(M.WEB, k.get("web", Color(0.30, 0.25, 0.17)), 0.9)
	Body.lay(b, d, 0.44, 0.56, 0.24, 0.52, 0.0045, 4, 3, 0.2)
	return d


## A band that goes all the way round.
static func ring(b, d: Body.Surf, v0: float, v1: float, th: float, n: int) -> void:
	var rows := []
	var vs := [v0, lerpf(v0, v1, 0.06), lerpf(v0, v1, 0.5), lerpf(v0, v1, 0.94), v1]
	var off := [-0.001, th, th * 1.15, th, -0.001]
	for i in 5:
		var r := PackedVector3Array()
		for j in n:
			r.append(d.at(d.seam + float(j) / n, vs[i]) + d.normal(d.seam + float(j) / n, vs[i]) * float(off[i]))
		rows.append(r)
	b.skin = func(p: Vector3, i: int, j: int) -> void:
		d.bones(b, p, d.seam + float(j) / n, vs[i])
	b.grid(rows, true)
	b.skin = Callable()


## Straps from the helmet's sides that meet at the ear and run under the chin, with a cup on it.
static func chin_strap(b, f: Face, d: Dome, col := Color(0.16, 0.14, 0.11)) -> void:
	b.rigid(R.NECK)
	for s: float in [-1.0, 1.0]:
		var skin := func(u: float, y: float, o: float) -> Vector3:
			var p := f.at(0.5 - s * u, y)
			return p + Vector3(p.x, 0.0, p.z).normalized() * o + UP
		var meet: Vector3 = skin.call(0.205, 0.078, 0.004)
		var paths := [[d.at(s * 0.150, 0.01) - Vector3(s * 0.007, 0.0, 0.0), skin.call(0.172, 0.118, 0.005), meet], [d.at(s * 0.330, 0.01) - Vector3(s * 0.006, 0, 0.003), skin.call(0.285, 0.092, 0.006), meet],
			[meet, skin.call(0.165, 0.053, 0.0035), skin.call(0.110, 0.035, 0.0035), skin.call(0.055, 0.0255, 0.0038), skin.call(-0.006, 0.0235, 0.0042 + 0.0004 * s)]]
		b.mat(M.WEB, col, 0.9)
		b.lods([4, 2], [])
		for path: Array in paths:
			var pts := PackedVector3Array()
			var ups := PackedVector3Array()
			for p: Vector3 in path:
				pts.append(p)
				ups.append(Vector3(p.x, 0, p.z).normalized())
			b.strap(pts, ups, 0.0125, 0.0018)
		b.mat(M.HARD, Color(0.06, 0.06, 0.06), 0.5)
		b.pad(Transform3D(Basis(Vector3.UP, s * PI * 0.5), meet), 0.017, 0.019, 0.005, 0.004)


## Ear cups with a little microphone on an arm.
static func headset(b, f: Face, col := Color(0.12, 0.125, 0.11)) -> void:
	b.rigid(R.NECK)
	b.lods([2, 2], [4, 3])
	for s: float in [-1.0, 1.0]:
		b.mat(M.HARD, col, 0.55)
		var at := Vector3(s * 0.076, 0.110, 0.012) + UP
		var bs := Basis(Vector3.UP, s * PI * 0.5 + s * -0.12)
		b.turn(Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5), at), [Vector2(0.030, 0.0), Vector2(0.034, 0.006), Vector2(0.033, 0.015), Vector2(0.027, 0.0225), Vector2(0.013, 0.025), Vector2(0.0, 0.0252)], 14, Vector2(0.86, 1.12))
	b.mat(M.HARD, Color(0.05, 0.05, 0.05), 0.6)
	b.lods([], [])
	var q := f.front(0.030, 0.058) + UP
	b.cord(PackedVector3Array([Vector3(-0.094, 0.098, -0.004) + UP, Vector3(-0.091, 0.082, -0.030) + UP, Vector3(-0.070, 0.068, -0.066) + UP, Vector3(-0.036, q.y - UP.y, q.z - 0.013 - UP.z) + UP]), 0.0024, 5)
	b.ball(Vector3(-0.034, q.y, q.z - 0.0125), Vector3(0.0085, 0.0062, 0.0062), 8, 5)


## Goggles pushed up on the helmet.
static func goggles(b, d: Dome, web := Color(0.11, 0.11, 0.10)) -> void:
	b.mat(M.WEB, web, 0.85)
	b.lods([2, 1], [])
	ring(b, d, 0.235, 0.36, 0.0052, 28)
	b.mat(M.HARD, Color(0.055, 0.055, 0.055), 0.75)
	b.lods([2, 2], [4, 2])
	Body.lay(b, d, -0.128, 0.128, 0.17, 0.54, 0.0215, 10, 4, 0.16, 0.10, 0.012)
	b.mat(M.GLASS, Color(0.05, 0.045, 0.03), 0.06)
	Body.lay(b, d, -0.110, 0.110, 0.215, 0.495, 0.0262, 10, 4, 0.20, 0.06, 0.006)


## The scout's cap: soft crown, a seam round it, a curved peak.
static func cap(b, _k: Dictionary) -> Dome:
	var d := Dome.new([[0.0, 0.176], [0.12, 0.174], [0.20, 0.163], [0.25, 0.158], [0.32, 0.148], [0.5, 0.135]])
	d.a = 0.0895
	d.f = 0.1055
	d.k = 0.1125
	d.h = 0.1145
	d.pw = 0.86
	d.flare = 0.001
	_shell(b, d, M.CAMO, Color.WHITE, 0.92, 0.22, 32, 0.004)
	b.mat(M.TEAM, Color.WHITE, 0.8, 0.06)
	b.lods([2, 1], [4, [0, 2, 4]])
	ring(b, d, 0.05, 0.22, 0.0024, 32)
	b.mat(M.CAMO, Color(0.92, 0.92, 0.92), 0.9, 0.05)
	b.rigid(R.NECK)
	b.lods([2, 2], [4, 2])
	# the peak, top and underside in one sheet
	var rows := []
	for q: Array in [[0.0, 0.0], [0.35, 0.0], [0.72, 0.0], [0.97, 0.0], [1.0, -0.0016], [0.97, -0.0034], [0.6, -0.0034], [0.0, -0.0034]]:
		var r := PackedVector3Array()
		for j in 15:
			var t := j / 7.0 - 1.0
			var p := d.at(t * 0.165, 0.03)
			var out := Vector3(t * 0.30, 0.0, -1.0).normalized()
			var l := 0.068 * sqrt(maxf(1.0 - pow(absf(t), 2.6), 0.0)) * float(q[0])
			r.append(p + out * l + Vector3(0, float(q[1]) - 0.24 * l - 0.010 * t * t * float(q[0]) + 0.003, 0))
		rows.append(r)
	b.grid(rows, false, Vector3(0, 0.3, -1))
	b.mat(M.CAMO, Color(0.9, 0.9, 0.9), 0.9)
	b.ball(UP + Vector3(0, 0.2655, 0.004), Vector3(0.007, 0.004, 0.007), 8, 4)
	return d


## A cloth wound round the neck, in thick soft turns.
static func scarf(b, col: Color, camo := false) -> void:
	b.mat(M.CAMO if camo else M.CLOTH, col, 0.95, 0.65)
	b.lods([2, 2], [4, 3])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.SPINE, R.NECK, smoothstep(1.47, 1.585, p.y) * 0.75)
	for w: Array in [[1.487, 0.096, 0.030, 0.0], [1.527, 0.083, 0.026, 1.7]]:
		var rows := []
		for i in 9:
			var a := lerpf(-0.75, PI + 0.55, i / 8.0)
			var r := PackedVector3Array()
			for j in 28:
				var t := TAU * j / 28.0
				var fr := maxf(cos(t), 0.0)
				var wave := 1.0 + 0.16 * sin(t * 3.0 + a * 2.0 + float(w[3])) + 0.10 * sin(t * 7.0 - a * 3.0 + float(w[3]))
				var th: float = float(w[2]) * wave
				var rr: float = float(w[1]) + cos(a) * th * 0.8 + fr * 0.012
				r.append(Vector3(sin(t) * rr, float(w[0]) + sin(a) * th * 0.95 - fr * 0.020 + 0.006 * sin(t * 2.0 + float(w[3])), -cos(t) * rr * 0.92 + 0.012))
			rows.append(r)
		b.grid(rows, true)
	# the end hangs down in front in a soft triangle
	var rows2 := []
	for i in 8:
		var t := i / 7.0
		var r := PackedVector3Array()
		for j in 11:
			var q := j / 5.0 - 1.0
			var w := lerpf(0.115, 0.006, pow(t, 1.15))
			r.append(Vector3(q * w, 1.487 - t * 0.145 + 0.018 * q * q * (1.0 - t), -0.108 - 0.040 * sin(minf(t * 1.6, 1.0) * PI * 0.5) + 0.030 * q * q + 0.007 * sin(q * 7.0 + t * 3.0) * (1.0 - t * 0.6)))
		rows2.append(r)
	b.skin = Callable()
	b.rigid(R.SPINE)
	b.lods([2, 2], [])
	b.grid(rows2, false, Vector3.FORWARD)


# ================================================================= Scorn's army
const S_BLACK := Color(0.055, 0.056, 0.060)
const S_ARMOUR := Color(0.175, 0.181, 0.190)
const S_PALE := Color(0.74, 0.755, 0.765)


## The smooth head under a mask. v: height over the neck's joint.
class Skull extends Body.Surf:
	var p: Body.Prof
	var grow := 0.0

	func _init() -> void:
		p = Body.Prof.new([[-0.060, 0.062, 0.058, 0.062, 0.010], [-0.020, 0.060, 0.056, 0.062, 0.010], [0.004, 0.061, 0.066, 0.064, 0.006], [0.022, 0.064, 0.082, 0.072, 0.000], [0.050, 0.070, 0.0925, 0.084, 0.000], [0.090, 0.0755, 0.0975, 0.097, 0.000], [0.130, 0.0790, 0.0985, 0.103, 0.000],
			[0.170, 0.0790, 0.0955, 0.104, 0.000], [0.205, 0.0720, 0.0845, 0.094, 0.000], [0.232, 0.054, 0.0625, 0.072, 0.0], [0.248, 0.030, 0.034, 0.040, 0.0], [0.254, 0.001, 0.001, 0.001, 0.0]])

	func at(u: float, v: float) -> Vector3:
		var t := TAU * u
		var c := cos(t)
		return Vector3((p.at(v, 0) + grow) * sin(t), v, -((p.at(v, 1) if c > 0.0 else p.at(v, 2)) + grow) * c + p.at(v, 3)) + UP

	func bones(b, q: Vector3, _u: float, _v: float) -> void:
		b.two(R.SPINE, R.NECK, smoothstep(1.475, 1.555, q.y))


## A closed plate over the whole face: no eyes, no mouth, a faint keel down the middle and one pale line on it.
static func mask(b) -> void:
	var s := Skull.new()
	# a tight black hood underneath
	b.mat(M.CLOTH, S_BLACK, 0.95, 0.25)
	Body.sheet(b, s, [-0.060, -0.035, -0.010, 0.010, 0.030, 0.055, 0.085, 0.120, 0.155, 0.185, 0.210, 0.232, 0.247, 0.254], 24, [2, 2], [4, [0, 4, 7, 10, 13]])
	b.skin = Callable()
	b.rigid(R.NECK)
	var plate := func(q: float, w: float, o: float) -> Vector3:
		# q -1 .. 1 across, w -1 .. 1 up: a tall rounded shield, narrower at the chin
		var qq := q * (1.0 - 0.16 * pow(absf(w), 5.0)) * lerpf(0.86, 1.0, smoothstep(-1.0, 0.1, w))
		var ww := w * (1.0 - 0.20 * pow(absf(q), 3.0))
		var v := lerpf(0.004, 0.199, ww * 0.5 + 0.5)
		var u := qq * 0.232
		var p := s.at(u, v)
		var nr := Vector3(p.x, 0.0, p.z).normalized()
		var keel := 0.0062 * exp(-pow(q / 0.30, 2.0)) * (1.0 - 0.55 * absf(w + 0.1)) + 0.0025 * exp(-pow((w - 0.36) / 0.10, 2.0)) * (1.0 - q * q)
		return p + nr * (o + keel)
	var rows := []
	var m := 18
	var n := 15
	for i in n + 1:
		var r := PackedVector3Array()
		for j in m + 1:
			var edge := i == 0 or j == 0 or i == n or j == m
			var q := (absf(j - m * 0.5) - 1.0) / (m * 0.5 - 1.0) * signf(j - m * 0.5) if not edge or j > 0 and j < m else signf(j - m * 0.5)
			if j == m / 2:
				q = 0.0
			var w := clampf((i - n * 0.5) / (n * 0.5 - 1.0), -1.0, 1.0)
			r.append(plate.call(clampf(q, -1.0, 1.0), w, -0.004 if edge else 0.0085))
		rows.append(r)
	b.mat(M.HARD, Color(0.052, 0.053, 0.057), 0.52)
	b.lods([2, [0, 1, 4, 7, 10, 13, 14, 15]], [6, [0, 4, 8, 12, 15]])
	b.grid(rows, false, Vector3.FORWARD)
	# the line, and three narrow slots each side to breathe through
	b.mat(M.HARD, S_PALE, 0.7)
	b.lods([4, 3], [4, 7])
	rows = []
	for i in 15:
		var w := lerpf(-0.93, 0.95, i / 14.0)
		var r := PackedVector3Array()
		for q: Array in [[-0.030, 0.0080], [-0.024, 0.0096], [0.0, 0.0099], [0.024, 0.0096], [0.030, 0.0080]]:
			r.append(plate.call(float(q[0]), w, float(q[1])))
		rows.append(r)
	b.grid(rows, false, Vector3.FORWARD)
	b.mat(M.HARD, Color(0.012, 0.012, 0.013), 0.95)
	b.lods([], [])
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			rows = []
			for e: Array in [[-0.012, 0.0084], [0.0, 0.0092], [0.012, 0.0084]]:
				var r := PackedVector3Array()
				for t: float in [0.0, 0.5, 1.0]:
					r.append(plate.call(sx * lerpf(0.30, 0.50 - k * 0.04, t), -0.42 - k * 0.095 + float(e[0]) + t * 0.05, float(e[1])))
				rows.append(r)
			b.grid(rows, false, Vector3.FORWARD)


static func scorn(b, cls: String) -> void:
	mask(b)
	b.rigid(R.NECK)
	match cls:
		"heavy":
			# a low broad dome that sits in an armoured collar
			var d := Dome.new([[0.0, 0.182], [0.12, 0.178], [0.22, 0.150], [0.30, 0.120], [0.5, 0.100]])
			d.a = 0.112
			d.f = 0.124
			d.k = 0.128
			d.h = 0.118
			d.flare = 0.006
			_shell(b, d, M.HARD, S_ARMOUR, 0.48, 0.0)
			b.mat(M.HARD, S_BLACK, 0.6)
			b.lods([2, 1], [])
			ring(b, d, 0.03, 0.10, 0.0028, 32)
			b.mat(M.HARD, S_ARMOUR, 0.5)
			b.lods([2, 1], [5, 2])
			b.rigid(R.SPINE)
			var rows := []
			for q: Array in [[0.402, 0.430, 0.182, 0.158], [0.450, 0.470, 0.186, 0.166], [0.500, 0.590, 0.170, 0.168], [0.530, 0.655, 0.160, 0.166], [0.536, 0.663, 0.153, 0.160], [0.528, 0.655, 0.147, 0.154], [0.470, 0.560, 0.150, 0.150]]:
				var r := PackedVector3Array()
				for j in 30:
					var t := TAU * j / 30.0
					var bk := 0.5 - 0.5 * cos(t)
					r.append(Vector3(sin(t) * float(q[2]), 1.03 + lerpf(q[0], q[1], bk * bk), -cos(t) * float(q[3]) + 0.006))
				rows.append(r)
			b.grid(rows, true)
		"engineer":
			# a hood tight on the skull, and a crest swept back from the brow
			var d := Dome.new([[0.0, 0.196], [0.10, 0.190], [0.17, 0.150], [0.25, 0.060], [0.32, 0.010], [0.5, -0.005]])
			d.a = 0.0905
			d.f = 0.1075
			d.k = 0.1130
			d.h = 0.116
			d.flare = 0.003
			_shell(b, d, M.CAMO, Color(0.78, 0.78, 0.78), 0.95, 0.35, 28, 0.005)
			b.rigid(R.NECK)
			b.mat(M.HARD, S_ARMOUR, 0.45)
			var rows := []
			for q: Array in [[-0.036, -0.026, 0.86], [-0.032, 0.014, 0.94], [-0.017, 0.034, 1.0], [0.0, 0.041, 1.02], [0.017, 0.034, 1.0], [0.032, 0.014, 0.94], [0.036, -0.026, 0.86]]:
				var r := PackedVector3Array()
				for i in 15:
					var t := i / 14.0
					var a := lerpf(0.80, PI - 0.34, t)
					var o: float = float(q[1]) * (0.55 + 0.75 * t) * minf(minf(t * 7.0, (1.0 - t) * 9.0) + 0.05, 1.0)
					var wide: float = float(q[0]) * lerpf(0.62, 1.0, smoothstep(0.0, 0.5, t))
					r.append(UP + Vector3(wide, 0.150 + sin(a) * (0.116 + o), -cos(a) * ((0.1075 if a < PI * 0.5 else 0.113) + o) + 0.004))
				rows.append(r)
			b.lods([2, 2], [3, 5])
			b.grid(rows, false, Vector3.UP)
		"assault":
			# a plain round cap of steel, no brim
			var d := Dome.new([[0.0, 0.186], [0.10, 0.182], [0.18, 0.168], [0.25, 0.146], [0.33, 0.126], [0.5, 0.110]])
			d.a = 0.097
			d.f = 0.112
			d.k = 0.118
			d.h = 0.123
			d.flare = 0.003
			_shell(b, d, M.HARD, S_ARMOUR, 0.48, 0.0)
			b.mat(M.HARD, S_BLACK, 0.7)
			b.lods([2, 1], [])
			ring(b, d, 0.0, 0.055, 0.0032, 32)
		"scout":
			# a loose hood that falls back in folds, and a short cape on the shoulders
			b.mat(M.CAMO, Color(0.74, 0.74, 0.74), 0.95, 0.55)
			b.lods([2, 2], [4, 3])
			var rows := []
			var L := [[1.485, 0.125, 0.115, 0.016, 0.30, 0.0], [1.525, 0.112, 0.118, 0.018, 0.42, 0.0], [1.575, 0.108, 0.126, 0.018, 0.50, 0.0], [1.630, 0.107, 0.132, 0.016, 0.54, 0.0], [1.680, 0.105, 0.134, 0.012, 0.55, 0.0], [1.706, 0.103, 0.133, 0.009, 0.42, 0.0], [1.726, 0.100, 0.132, 0.006, 0.20, 0.0], [1.738, 0.097, 0.131, 0.005, 0.0, 0.0], [1.756, 0.090, 0.125, 0.007, 0.0, 0.0], [1.780, 0.072, 0.108, 0.016, 0.0, 0.0], [1.803, 0.044, 0.076, 0.036, 0.0, 0.0], [1.812, 0.018, 0.036, 0.066, 0.0, 0.0], [1.813, 0.001, 0.002, 0.085, 0.0, 0.0]]
			b.skin = func(p: Vector3, _i: int, _j: int) -> void:
				b.two(R.SPINE, R.NECK, smoothstep(1.49, 1.585, p.y))
			for inner in 2:
				rows = []
				for q: Array in L:
					var r := PackedVector3Array()
					for j in 25:
						var t := lerpf(float(q[4]), TAU - float(q[4]), j / 24.0)
						var fold := 1.0 + 0.030 * sin(t * 6.0 + float(q[0]) * 38.0) * float(q[0] < 1.76) - 0.045 * inner
						r.append(Vector3(sin(t) * float(q[1]) * fold, float(q[0]) - 0.004 * inner, -cos(t) * float(q[2]) * fold + float(q[3])))
					rows.append(r)
				if inner == 1:
					b.mat(M.CLOTH, Color(0.10, 0.10, 0.105), 1.0)
					b.lods([], [])
					rows.reverse()
				var cen := UP + Vector3(0, 0.12, 0)
				var first: int = b.v.size()
				var i0: int = b.ix[0].size()
				b.grid(rows, false, Vector3.BACK)
				if inner == 1:                 # this side looks inwards
					for i in range(first, b.v.size()):
						if (b.n[i] as Vector3).dot(b.v[i] - cen) > 0.0:
							b.n[i] = -b.n[i]
					var ix: PackedInt32Array = b.ix[0]
					for i in range(i0, ix.size(), 3):
						var w := ix[i + 1]
						ix[i + 1] = ix[i + 2]
						ix[i + 2] = w
					b.ix[0] = ix
			b.skin = Callable()
static func _skin(b, f: Face, covered: bool) -> void:
	var d := f.d
	var skin: Color = d["skin"]
	# columns: close together on the face, wide apart behind
	var us := PackedFloat32Array()
	for q: float in [0.0, 0.07, 0.14, 0.20, 0.25, 0.285, 0.315, 0.340, 0.362, 0.382, 0.400, 0.416, 0.431, 0.445, 0.458, 0.470, 0.481, 0.4905]:
		us.append(q)
	us.append(0.5)
	for i in range(17, 0, -1):
		us.append(1.0 - us[i])
	var ys := [0.008, 0.011, 0.015, 0.020, 0.025, 0.031, 0.038, 0.044, 0.050, 0.056, 0.062, 0.068, 0.074, 0.079, 0.084, 0.089, 0.094, 0.099, 0.105, 0.111, 0.117, 0.123, 0.129, 0.135, 0.141, 0.147, 0.153, 0.160, 0.168, 0.180, 0.195, 0.212, 0.230, 0.243, 0.250]
	var rows := []
	for y: float in ys:
		if covered and y > 0.2:                     # nobody sees the top of a head under a helmet
			break
		var r := PackedVector3Array()
		for u in us:
			r.append(f.at(u, y))
		rows.append(r)
	b.mat(M.SKIN, skin, 0.52)
	var up := UP
	b.paint = func(q: Vector3, _i: int, _j: int) -> void:
		var c := f.tone(q.x, q.y - up.y, q.z)
		b.col = c
		b.ao = c.a
	b.lods([2, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34]], [4, [0, 4, 9, 14, 17, 21, 26, 30, 32, 34]])
	b.hole = func(p: Vector3) -> bool:              # room for the eyes
		var a := (absf(p.x) - EYE.x) / 0.0215
		var q := (p.y - UP.y - EYE.y) / 0.0132
		return p.z < -0.03 and a * a + q * q < 1.0
	b.grid(rows, true)
	b.hole = Callable()
	b.paint = Callable()
	# the neck
	b.mat(M.SKIN, _tint(skin, 0.95, 0.92, 0.91), 0.55)
	var nk := 0.88 if d["f"] else 1.0
	rows = []
	for q: Array in [[-0.055, 0.058, 0.055, 0.012], [-0.02, 0.0535, 0.052, 0.012], [0.02, 0.052, 0.050, 0.014], [0.055, 0.052, 0.050, 0.020], [0.09, 0.050, 0.046, 0.030]]:
		var r := PackedVector3Array()
		for j in 14:
			var t := TAU * j / 14.0
			r.append(Vector3(sin(t) * float(q[1]) * nk, q[0], cos(t) * float(q[2]) * nk + float(q[3])))
		rows.append(r)
	b.lods([2, 2], [])
	b.skin = func(p: Vector3, _i: int, _j: int) -> void:
		b.two(R.SPINE, R.NECK, smoothstep(1.475, 1.57, p.y))
	b.grid(rows, true)
	b.rigid(R.NECK)


## The ball, and lids that follow its curve: the opening is an almond, a little higher outside than inside.
static func _eye(b, f: Face, sx: float) -> void:
	var d := f.d
	var skin: Color = d["skin"]
	var fem: bool = d["f"]
	var c := Vector3(EYE.x * sx, EYE.y, -0.0692)
	# the ball
	b.mat(M.EYE, d["iris"], 0.1)
	b.lods([2, 2], [])
	var rows := []
	var first: int = b.v.size()
	for i in 6:
		var a := i / 5.0 * 1.15
		var r := PackedVector3Array()
		for j in 12:
			var t := TAU * j / 12.0
			r.append(c + Vector3(cos(t) * sin(a), sin(t) * sin(a), -cos(a)) * EYE_R)
		rows.append(r)
	b.grid(rows, true, Vector3.FORWARD)
	for i in range(first, b.v.size()):            # the iris is painted by the shader, from here
		var q: Vector3 = b.v[i] - UP - c
		b.uv[i] = Vector2(q.x * sx * -1.0 * sx, q.y) / 0.0060
	# the lids: from the edge of the opening (on the ball) out to the skin round the socket
	var half := 0.0148
	var top := (0.0060 if fem else 0.0050) * float(d.get("lids", 1.0))
	var bot := 0.0049
	var tilt := 0.0012
	var n := 20
	rows = []
	for kk in 6:
		var k := kk - 1                              # (-1: the edge goes in behind the ball, pink in the corners)
		var r := PackedVector3Array()
		for j in n:
			var t := TAU * j / n
			var x := cos(t)
			var y := sin(t)
			# the almond
			var ex := x * half
			var ey := (y * top if y > 0.0 else y * bot) * pow(maxf(1.0 - pow(absf(x), 2.4), 0.0), 0.25 if absf(y) < 0.3 else 0.12) + x * tilt
			if k < 3:
				var lift: float = [-0.0016, 0.0004, 0.0013, 0.0016][kk]
				var m: float = [0.88, 1.0, 1.10, 1.22][kk]
				var px := ex * m
				var py := ey * m + (0.0006 if k == 2 and y > 0.0 else 0.0)
				var rr := EYE_R + lift
				var zz := sqrt(maxf(rr * rr - px * px - py * py, 0.00001))
				if absf(px) > 0.0105:
					zz = minf(zz, sqrt(maxf(rr * rr - 0.0105 * 0.0105 - py * py, 0.00001)) - (absf(px) - 0.0105) * 0.9)
				r.append(c + Vector3(px * sx, py, -zz))
			else:
				# out to the skin round the socket
				var g: Vector2 = [Vector2(0.0205, 0.0104), Vector2(0.0250, 0.0152)][k - 3]
				var px := x * g.x
				var py := y * g.y * (1.0 if y > 0.0 else 0.92) + 0.0004
				var q := f.front(EYE.x + px, EYE.y + py)
				q.x *= sx
				if k == 3:
					var on := (rows[3] as PackedVector3Array)[j]
					q.z = lerpf(on.z, q.z, 0.62) + (0.0010 if y > 0.2 else 0.0)
				else:
					q.z += 0.0009
				r.append(q)
		rows.append(r)
	b.mat(M.SKIN, skin, 0.5)
	var lash: Color = (d["hair"] as Color).darkened(0.55)
	b.paint = func(p: Vector3, i: int, j: int) -> void:
		var y := sin(TAU * j / n)
		var on := f.tone(p.x, p.y - UP.y, p.z)
		b.ao = on.a
		if i == 0:
			b.col = _tint(skin, 0.80, 0.50, 0.47)
			b.ao = 0.7
		elif i == 1:
			b.col = lash if y > 0.02 else _tint(skin, 0.78, 0.58, 0.54)
			b.ao = 0.8
		elif i == 2:
			b.col = skin.lerp(lash, 0.92 if fem else 0.8) if y > 0.02 else _tint(skin, 0.94, 0.78, 0.74)
		elif i == 3:
			b.col = _tint(on, 0.96, 0.92, 0.91)
			b.ao = on.a * (0.80 if y > 0.25 else 0.97)
		else:
			b.col = on
	b.lods([2, 2], [])
	b.grid(rows, true, Vector3.FORWARD)
	b.paint = Callable()


static func _brow(b, f: Face, sx: float) -> void:
	var d := f.d
	var fem: bool = d["f"]
	var br: float = d["brow"]
	var bc: Color = (d["brows"] as Array)[0 if sx < 0.0 else 1] if d.has("brows") else (d["hair"] as Color).darkened(0.15)
	b.mat(M.HAIR, bc, 0.8)
	b.lods([2, 2], [])
	var rows := []
	var th := (0.0030 if fem else 0.0044) * (0.85 + 0.2 * br)
	for k in 4:
		var r := PackedVector3Array()
		for i in 9:
			var t := i / 8.0
			var x := lerpf(0.0105 if not fem else 0.0125, 0.0480, t)
			var y := 0.1512 + 0.0042 * sin(minf(t * 1.35, 1.0) * PI * 0.62) - 0.0070 * pow(t, 3.0) + (0.0020 if fem else 0.0)
			var w := th * sin(PI * lerpf(0.10, 0.97, pow(t, 0.72)))
			y += w * ([-1.0, -0.4, 0.4, 1.0][k] as float)
			var q := f.front(x, y)
			q.x *= sx
			r.append(q + Vector3(0, 0, -(0.0021 if k == 1 or k == 2 else -0.0003)))
		rows.append(r)
	b.grid(rows, false, Vector3.FORWARD)


static func _lips(b, f: Face) -> void:
	var d := f.d
	var skin: Color = d["skin"]
	var full: float = d["lips"]
	var fem: bool = d["f"]
	var red := _tint(skin, 0.86, 0.68, 0.66) if not fem else _tint(skin, 0.88, 0.64, 0.63)
	var half := 0.0245
	b.lods([2, 1], [])
	for up_ in 2:
		var rows := []
		for k in 5:
			var r := PackedVector3Array()
			for i in 13:
				var t := i / 6.0 - 1.0
				var a := absf(t)
				var x := t * half
				var line := 0.0608 + 0.0044 * float(d.get("smile", 1.0)) * a * a                  # a mouth that smiles a little
				var tall := 0.0
				if up_ == 1:
					tall = 0.0066 * full * (1.0 - pow(a, 1.9)) - 0.0011 * exp(-pow(t / 0.14, 2.0))
				else:
					tall = -0.0078 * full * (1.0 - pow(a, 2.3))
				var s: float = [0.0, 0.25, 0.55, 0.85, 1.0][k]
				var q := f.front(x, line + tall * s)
				var out: float = [0.0, 0.0030, 0.0036, 0.0016, -0.0004][k] * (1.0 - pow(a, 3.0)) * lerpf(0.8, 1.15, clampf(full - 0.6, 0.0, 1.0))
				if up_ == 0:
					out *= 1.15
				q.z -= out + (0.0006 if k < 4 else 0.0)
				r.append(q)
			rows.append(r)
		b.mat(M.SKIN, red, 0.42)
		b.paint = func(_p: Vector3, i: int, _j: int) -> void:
			b.col = _tint(red, 0.42, 0.30, 0.30) if i == 0 else (red if i < 4 else red.lerp(skin, 0.6))
			b.ao = 0.6 if i == 0 else 1.0
		b.grid(rows, false, Vector3.FORWARD)
		b.paint = Callable()
