extends "res://scripts/line/view_guns.gd"
## Everything you can put on a gun (arms.gd PARTS), in the space of view_guns.gd: suppressors, brakes, sights, the front grip,
## the laser, the 40 mm launcher. put_on() adds them to a gun that has just been built and moves its muzzle, its sights and
## the left hand to where they are now. Long magazines are part of the guns themselves. stand() is the gun for a shop window.

const L := Vector3(-1, 0, 0)
const R := Vector3(1, 0, 0)

## [height of the bore, where it begins, length, radius, the hole's radius]
const CAN := {"rifle": [0.0600, 0.4980, 0.1720, 0.0188, 0.0042], "smg": [0.0550, 0.3340, 0.1700, 0.0200, 0.0054], "sniper": [0.0620, 0.6320, 0.2150, 0.0225, 0.0050],
	"pistol": [0.0345, 0.1580, 0.1400, 0.0160, 0.0052], "p45": [0.0355, 0.1530, 0.1480, 0.0168, 0.0064], "p57": [0.0365, 0.1560, 0.1420, 0.0158, 0.0036]}
const BRAKE := {"rifle": [0.0600, 0.4980, 0.0820, 0.0150, 0.0044], "mg": [0.0660, 0.5720, 0.0940, 0.0178, 0.0052], "sniper": [0.0620, 0.6320, 0.0960, 0.0190, 0.0052]}
## Top of the rail, the middle of the sight along it.
const RAIL := {"rifle": [0.0915, 0.086], "smg": [0.0830, 0.062], "mg": [0.1040, 0.092], "shotgun": [0.0890, 0.062], "sniper": [0.0870, 0.090]}
## The little red dot: the face it stands on, its middle, the part that carries it, how far your eye is behind it.
const DOT := {"pistol": [0.0485, -0.0120, "Bolt", 0.285], "p45": [0.0486, -0.0180, "Bolt", 0.285], "p57": [0.0506, -0.0140, "Bolt", 0.290], "wheel": [0.0735, 0.0160, "", 0.320]}
## The laser: middle of its box, the face it's clamped to (a direction).
const LASER := {"rifle": [0.0, 0.1015, 0.370, Vector3.DOWN], "smg": [0.0, 0.0862, 0.222, Vector3.DOWN], "shotgun": [-0.0225, 0.0520, 0.490, Vector3.RIGHT], "pistol": [0.0, -0.0036, 0.106, Vector3.UP], "p45": [0.0, -0.0050, 0.099, Vector3.UP], "p57": [0.0, -0.0062, 0.115, Vector3.UP]}
## The launcher's tube: its height, how thick it is, where it begins and ends, and how far it slides open.
const T_Y := 0.0020
const T_R := 0.0262
const T_BACK := 0.2380
const T_END := 0.4420
const T_OPEN := 0.1080
const GREEN := Color(0.25, 1.0, 0.35)


static func put_on(k: Kit, id: String, spec: Dictionary) -> void:
	var gun := id if id != "gl40" else "rifle"
	match k.on("muzzle"):
		"suppressor":
			var c: Array = CAN[gun]
			_can(k.part("Body"), c[0], c[1], c[2], c[3], c[4])
			spec["muzzle"] = at(0, c[0], float(c[1]) + float(c[2]) + 0.0005)
		"brake":
			if gun == "wheel":
				spec["muzzle"] = _wheel_brake(k.part("Body"))
			else:
				var c: Array = BRAKE[gun]
				_brake(k.part("Body"), c[0], c[1], c[2], c[3], c[4])
				spec["muzzle"] = at(0, c[0], float(c[1]) + float(c[2]) + 0.0005)
	match k.on("optic"):
		"holo":
			_holo(k, gun, spec)
		"x3":
			_x3(k, gun, spec)
		"x10":
			_x10(k, spec)
		"dot":
			_dot(k, gun, spec)
	if ZOOM.has(k.on("optic")):
		spec["zoom"] = ZOOM[k.on("optic")]
	if k.on("laser") != "":
		_laser(k, gun, spec)
	match k.on("under"):
		"grip":
			_front_grip(k.part("Body"), gun, spec)
		"gl40":
			_launcher40(k, id == "gl40", spec)


static func _dark(b: VB, s := 1.0) -> void:           # the hard matt coat of sights and suppressors
	b.mat(Color(0.112 * s, 0.112 * s, 0.114 * s), 0.52, 0.45, 0.40, 0.75)


static func _earth(b: VB, s := 1.0) -> void:          # dark earth paint on metal
	b.mat(Color(0.330 * s, 0.280 * s, 0.205 * s), 0.55, 0.25, 0.5, 0.8)


# ================================================================= muzzles
## A suppressor: a knurled collar, a long tube with three rings cut round it, flats for a spanner at the end.
static func _can(b: VB, y: float, f: float, l: float, r: float, bore: float) -> void:
	var dice := _dice(int(r * 100000.0))
	_dark(b)
	var st := [[f, r * 0.26], [f + 0.0002, r * 0.66], [f + 0.0030, r * 0.80], [f + 0.0170, r * 0.80], [f + 0.0200, r]]
	for q: float in [0.30, 0.52, 0.74]:
		var g := f + l * q
		st.append_array([[g, r], [g + 0.0006, r - 0.0011], [g + 0.0034, r - 0.0011], [g + 0.0040, r]])
	st.append_array([[f + l - 0.0080, r], [f + l, r - 0.0034]])
	_barrel(b, y, st, bore, 32)
	for i in 26:
		b.at(at(0, y, f + 0.0100), Basis(Vector3.BACK, TAU * i / 26.0))
		b.box(Vector3(r * 0.80, 0, 0), Vector3(0.0014, 0.0022, 0.0120), 0.0005)
		b.pop()
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var nr := Vector3(cos(a), sin(a), 0)
		b.slot(at(0, y, f + l - 0.0130) + nr * r, nr, Vector3.FORWARD, 0.0110, 0.0050, 0.0009, 0.03)
	# what it's for, in small numbers; the paint gone where it has rubbed
	var n1 := Vector3(-0.86, 0.51, 0)
	_etch(b, "30-8", at(0, y, f + l * 0.42) + n1 * (r + 0.0002), n1, Vector3.BACK, 0.0048, Color(0.55, 0.54, 0.50))
	for i in 5:
		var a := 1.7 + i * 0.36
		var nr := Vector3(cos(a), sin(a), 0)
		b.scuffs(at(0, y, f + l * (0.42 + 0.10 * (i % 4))) + nr * (r + 0.0001), nr, Vector3(0, 0, 1), l * 0.22, 0.004, 2, dice, 0.0005)
	b.rub(at(0, y + r, f + l * 0.86), Vector3.UP, Vector3.BACK, l * 0.20, 0.008, 0.9)


## A muzzle brake: two big chambers open to both sides, small holes on top that push the muzzle down.
static func _brake(b: VB, y: float, f: float, l: float, r: float, bore: float) -> void:
	b.steel(1.0)
	var h := r * 0.86
	b.lathe(at(0, y, f), Vector3.FORWARD, [Vector2(r * 0.55, 0), Vector2(r * 0.70, 0.0012), Vector2(r * 0.70, l * 0.22)], 24, 0.0006)
	var o := O.make([v2(-r, y - h * 0.55), v2(-r * 0.62, y - h), v2(r * 0.62, y - h), v2(r, y - h * 0.55), v2(r, y + h * 0.55), v2(r * 0.62, y + h), v2(-r * 0.62, y + h), v2(-r, y + h * 0.55)], 0.0020, 2)
	b.along(o, f + l * 0.18, f + l, 0.0016, 0.0022)
	var ch := l * 0.30
	for i in 2:
		var c := f + l * (0.40 + 0.36 * i)
		for s: float in [-1.0, 1.0]:
			b.port(at(s * r, y, c), Vector3(s, 0, 0), Vector3.FORWARD, ch, h * 1.02, 0.0018, 0.004)
			# the bullet's own pipe shows in the middle of the chamber, bright from the heat
			b.bare(0.55)
			b.box(at(s * (r - 0.0002), y, c), Vector3(0.0009, bore * 1.5, ch * 0.80), 0.0002)
			b.steel(1.0)
			b.lathe(at(s * r * 0.36, y + h, c), Vector3.UP, [Vector2(0.0019, 0.0), Vector2(0.0017, 0.0003)], 10, 0.0)
			b.slot(at(s * r * 0.34, y + h, c), Vector3.UP, Vector3.FORWARD, 0.0042, 0.0034, 0.0006, 0.004)
	b.bare(0.75)
	b.lathe(at(0, y, f + l - 0.0002), Vector3.FORWARD, [Vector2(h * 0.62, 0), Vector2(bore + 0.0006, 0.0002), Vector2(bore, -0.0008)], 24, 0.0)
	b.black()
	b.lathe(at(0, y, f + l + 0.0002), Vector3.FORWARD, [Vector2(bore, 0), Vector2(0, 0.0001)], 20, 0.0)
	b.steel(1.0)
	b.scuffs(at(0, y + h, f + l * 0.58), Vector3.UP, Vector3(0, 0, 1), l * 0.6, r * 0.9, 5, _dice(int(l * 10000.0)), 0.0005)


## The revolver's: the barrel goes on, with slits on both sides of the front sight that throw the fire up.
static func _wheel_brake(b: VB) -> Vector3:
	const F0 := 0.2620
	const F1 := 0.3130
	const Y := 0.0520
	b.mat(Color(0.500, 0.497, 0.490), 0.31, 0.94, 0.22, 0.30)
	b.along(O.make([v2(-0.0088, 0.0355), v2(0.0088, 0.0355), v2(0.0128, 0.0415), v2(0.0150, 0.0480), v2(0.0150, 0.0580), v2(0.0106, 0.0665), v2(0.0064, 0.0700), v2(-0.0064, 0.0700), v2(-0.0106, 0.0665), v2(-0.0150, 0.0580), v2(-0.0150, 0.0480), v2(-0.0128, 0.0415)], 0.0035, 3), F0 + 0.0022, F1, 0.0014, 0.0040)
	b.groove([at(-0.0151, 0.0490, F0 + 0.0060), at(-0.0151, 0.0570, F0 + 0.0060)], L, 0.0010)
	for i in 3:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0126, 0.0620, F0 + 0.0160 + i * 0.0110), Vector3(s * 0.888, 0.460, 0), Vector3(-s * 0.460, 0.888, 0), 0.0100, 0.0058, 0.0010, 0.004)
	b.bare(1.0)
	b.lathe(at(0, Y, F1 - 0.0002), Vector3.FORWARD, [Vector2(0.0100, 0), Vector2(0.0092, 0.0012), Vector2(0.0076, 0.0006), Vector2(0.0070, -0.0008)], 26, 0.0002)
	b.black()
	b.lathe(at(0, Y, F1 + 0.0002), Vector3.FORWARD, [Vector2(0.0071, 0), Vector2(0, 0.0001)], 20, 0.0)
	return at(0, Y, F1 + 0.0008)


# ================================================================= sights
## A rail for a sight on a gun that has none: the machine gun's cover.
static func _under(k: Kit, gun: String) -> VB:
	if gun != "mg":
		return k.part("Body")
	var c := k.part("Cover")
	c.alloy(0.95)
	c.box(at(0, 0.0972, 0.110), Vector3(0.0180, 0.0050, 0.1300), 0.0010)
	c.rail(0.0450, 0.1740, 0.1040, 0.0212, 0.0070)
	return c


## Open red dot: a wide window with a ring and a dot, on a low box with two buttons that face you.
static func _holo(k: Kit, gun: String, spec: Dictionary) -> void:
	var b := _under(k, gun)
	var y0: float = RAIL[gun][0]
	var f: float = RAIL[gun][1]
	const W := 0.0390
	const H := 0.0305
	var cy := y0 + 0.0165 + 0.0022 + H * 0.5
	# the box: battery in front, sloping up to the window
	_dark(b)
	b.side([v2(f - 0.0430, y0 - 0.0010), v2(f - 0.0430, y0 + 0.0120), v2(f - 0.0390, y0 + 0.0165), v2(f + 0.0330, y0 + 0.0165), v2(f + 0.0400, y0 + 0.0120), v2(f + 0.0420, y0 - 0.0010)], 0.0330, 0.0022, 0.003, 3)
	b.wear = 0.45
	_hood(b, at(0, cy, f + 0.0080), W, H, 0.0300, 0.0023, 0.0052)
	# cheeks that guard the window, each with a hole through it and a cap screw
	for s: float in [-1.0, 1.0]:
		_dark(b, 0.95)
		b.side([v2(f - 0.0130, y0 + 0.0060), v2(f - 0.0080, cy + 0.0080), v2(f + 0.0000, cy + 0.0160), v2(f + 0.0180, cy + 0.0160), v2(f + 0.0260, cy + 0.0020), v2(f + 0.0290, y0 + 0.0060)], 0.0026, 0.0009, 0.003, 2, s * (W * 0.5 + 0.0033))
		b.slot(at(s * (W * 0.5 + 0.0046), cy + 0.0020, f + 0.0080), Vector3(s, 0, 0), Vector3(0, 0.5, -1), 0.0180, 0.0080, 0.0012, 0.03)
		b.steel(1.3)
		b.screw(at(s * (W * 0.5 + 0.0046), y0 + 0.0110, f + 0.0220), Vector3(s, 0, 0), 0.0030, 0.0010)
		b.screw(at(s * (W * 0.5 + 0.0046), y0 + 0.0110, f - 0.0060), Vector3(s, 0, 0), 0.0030, 0.0010)
	# clamp: a lever on the left, a nut on the right
	b.steel(1.0)
	b.box(at(0, y0 - 0.0025, f), Vector3(0.0268, 0.0062, 0.0560), 0.0014)
	b.box(at(-0.0152, y0 - 0.0010, f - 0.0060), Vector3(0.0034, 0.0066, 0.0300), 0.0012)
	b.lathe(at(-0.0135, y0 - 0.0010, f + 0.0100), L, [Vector2(0.0050, 0), Vector2(0.0050, 0.0040), Vector2(0.0040, 0.0050), Vector2(0, 0.0050)], 16, 0.0006)
	b.lathe(at(0.0130, y0 - 0.0010, f), R, [Vector2(0.0056, 0), Vector2(0.0056, 0.0050), Vector2(0, 0.0050)], 6, 0.0006)
	# the face you look at: two rubber buttons, up and down, and a number
	var back := f - 0.0430
	b.rubber(1.5)
	for s: float in [-1.0, 1.0]:
		b.lathe(at(s * 0.0085, y0 + 0.0065, back + 0.0004), Vector3.BACK, [Vector2(0.0042, 0), Vector2(0.0040, 0.0014), Vector2(0.0028, 0.0020), Vector2(0, 0.0021)], 16, 0.0003)
	b.mat(Color(0.62, 0.61, 0.58), 0.6, 0.0, 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		b.box(at(s * 0.0085, y0 + 0.0065, back - 0.0018), Vector3(0.0030, 0.0006, 0.0003), 0.0)
		if s > 0.0:
			b.box(at(s * 0.0085, y0 + 0.0065, back - 0.0018), Vector3(0.0006, 0.0030, 0.0003), 0.0)
	_dark(b)
	_etch(b, "35", at(-0.0166, y0 + 0.0090, f - 0.0240), L, Vector3.BACK, 0.0050)
	b.lathe(at(0.0, y0 + 0.0064, f + 0.0405), Vector3.FORWARD, [Vector2(0.0070, 0), Vector2(0.0070, 0.0050), Vector2(0.0058, 0.0062), Vector2(0, 0.0060)], 20, 0.0006)
	b.groove([at(-0.0040, y0 + 0.0064, f + 0.0466), at(0.0040, y0 + 0.0064, f + 0.0466)], Vector3.FORWARD, 0.0012)
	(spec["glass"] as Array if spec.has("glass") else _new_glass(spec)).append([at(0, cy, f + 0.0100), W, H, 1, Color(1.0, 0.12, 0.05), false] + (["Cover"] if gun == "mg" else []))
	spec["sight"] = at(0, cy, f - 0.0070)
	spec["front"] = at(0, cy, f + 0.0230)
	spec["eye"] = {"mg": 0.190, "shotgun": 0.190}.get(gun, 0.190)


static func _new_glass(spec: Dictionary) -> Array:
	spec["glass"] = []
	return spec["glass"]


## The 3x sight: a short thick prism scope with a glowing red thread on its back, rubber round the eyepiece.
static func _x3(k: Kit, gun: String, spec: Dictionary) -> void:
	var b := _under(k, gun)
	var y0: float = RAIL[gun][0]
	var f: float = float(RAIL[gun][1]) - 0.0560
	var y := y0 + 0.0345
	# rubber eyepiece, the ring that turns the light up, body, objective
	b.rubber(1.5)
	b.lathe(at(0, y, f), Vector3.FORWARD, [Vector2(0.0150, 0.0060), Vector2(0.0155, 0.0), Vector2(0.0190, 0.0), Vector2(0.0200, 0.0030), Vector2(0.0200, 0.0110), Vector2(0.0180, 0.0140)], 30, 0.0009)
	_dark(b, 1.15)
	b.lathe(at(0, y, f + 0.0130), Vector3.FORWARD, [Vector2(0.0172, 0), Vector2(0.0192, 0.0006), Vector2(0.0192, 0.0090), Vector2(0.0172, 0.0098)], 30, 0.0005)
	for i in 22:
		b.at(at(0, y, f + 0.0180), Basis(Vector3.BACK, TAU * i / 22.0))
		b.box(Vector3(0.0193, 0, 0), Vector3(0.0014, 0.0024, 0.0074), 0.0005)
		b.pop()
	_dark(b)
	b.along(O.make([v2(-0.0130, y - 0.0230), v2(0.0130, y - 0.0230), v2(0.0212, y - 0.0130), v2(0.0212, y + 0.0110), v2(0.0130, y + 0.0205), v2(-0.0130, y + 0.0205), v2(-0.0212, y + 0.0110), v2(-0.0212, y - 0.0130)], 0.0050, 3), f + 0.0220, f + 0.0840, 0.0030, 0.0034)
	b.lathe(at(0, y, f + 0.0820), Vector3.FORWARD, [Vector2(0.0180, 0), Vector2(0.0186, 0.0060), Vector2(0.0222, 0.0180), Vector2(0.0228, 0.0220), Vector2(0.0228, 0.0420), Vector2(0.0204, 0.0420), Vector2(0.0198, 0.0300)], 32, 0.0009)
	# caps on top and at the side, their coins' slots; the light thread
	for q: Array in [[at(0, y + 0.0190, f + 0.0600), Vector3.UP], [at(0.0200, y - 0.0010, f + 0.0600), R]]:
		_dark(b, 1.2)
		b.lathe(q[0], q[1], [Vector2(0.0092, 0), Vector2(0.0092, 0.0060), Vector2(0.0080, 0.0072), Vector2(0, 0.0072)], 24, 0.0006)
		b.black()
		var u: Vector3 = Vector3.RIGHT if (q[1] as Vector3).y > 0.5 else Vector3.UP
		var top: Vector3 = (q[0] as Vector3) + (q[1] as Vector3) * 0.00735
		var sd: Vector3 = (q[1] as Vector3).cross(u) * 0.0008
		b.flat(top - u * 0.0062 - sd, top + u * 0.0062 - sd, top + u * 0.0062 + sd, top - u * 0.0062 + sd, q[1])
	_dark(b, 0.9)
	b.box(at(0, y + 0.0205, f + 0.0360), Vector3(0.0070, 0.0034, 0.0220), 0.0010)
	b.mat(Color(1.0, 0.16, 0.10), 0.18, 0.0, 0.0, 0.0)
	b.cyl(at(0, y + 0.0222, f + 0.0268), at(0, y + 0.0222, f + 0.0452), 0.0014, 10, 0.0002)
	# mount: a waist, two clamps with screws
	_dark(b)
	b.side([v2(f + 0.0280, y0 - 0.0010), v2(f + 0.0320, y - 0.0200), v2(f + 0.0780, y - 0.0200), v2(f + 0.0820, y0 - 0.0010)], 0.0200, 0.0018, 0.003, 2)
	for q: float in [0.0360, 0.0720]:
		b.steel(1.0)
		b.box(at(0, y0 - 0.0022, f + q), Vector3(0.0266, 0.0064, 0.0150), 0.0014)
		b.lathe(at(0.0128, y0 - 0.0018, f + q), R, [Vector2(0.0052, 0), Vector2(0.0052, 0.0052), Vector2(0, 0.0052)], 6, 0.0006)
		b.steel(1.3)
		b.slotted(at(-0.0133, y0 - 0.0018, f + q), L, 0.0036, 0.0010, q * 40.0)
	_etch(b, "3-32", at(-0.0214, y - 0.0010, f + 0.0560), L, Vector3.BACK, 0.0066, Color(0.60, 0.58, 0.54))
	_dark(b)
	b.scuffs(at(-0.0172, y + 0.0158, f + 0.0550), Vector3(-0.757, 0.653, 0), Vector3(0, 0.1, 1), 0.050, 0.008, 6, _dice(33), 0.0005)
	_lenses(b, y, f + 0.0050, 0.0152, f + 0.1140, 0.0200)
	spec["sight"] = at(0, y, f)
	spec["front"] = at(0, y, f + 0.1200)
	spec["eye"] = 0.078
	spec["scope"] = "x3"


## Both ends of a scope: dark coated glass, blue behind, violet and green in front.
static func _lenses(b: VB, y: float, f0: float, r0: float, f1: float, r1: float) -> void:
	b.black(0.3)
	b.cyl(at(0, y, f0), at(0, y, f0 + 0.0004), r0, 26, 0.0)
	b.mat(Color(0.035, 0.045, 0.085), 0.05, 0.55, 0.0, 0.0)
	b.lathe(at(0, y, f0), Vector3.BACK, [Vector2(r0, 0.0), Vector2(r0 * 0.73, 0.0014), Vector2(r0 * 0.39, 0.0021), Vector2(0, 0.0024)], 28, 0.0)
	b.black(0.3)
	b.cyl(at(0, y, f1 - 0.0006), at(0, y, f1), r1, 26, 0.0)
	b.mat(Color(0.040, 0.075, 0.060), 0.05, 0.6, 0.0, 0.0)
	b.lathe(at(0, y, f1), Vector3.FORWARD, [Vector2(r1, 0), Vector2(r1 * 0.72, 0.0024), Vector2(r1 * 0.36, 0.0036), Vector2(0, 0.0040)], 28, 0.0)
	b.mat(Color(0.110, 0.045, 0.120), 0.05, 0.6, 0.0, 0.0)
	b.lathe(at(0, y, f1 + 0.0004), Vector3.FORWARD, [Vector2(r1 * 0.80, 0.0018), Vector2(r1 * 0.42, 0.0034), Vector2(r1 * 0.20, 0.0038)], 28, 0.0)


## The 10x scope: long, painted like the stock, a big front lens with a sunshade, tall turrets, a wheel at the side.
static func _x10(k: Kit, spec: Dictionary) -> void:
	var b := k.part("Body")
	const Y := 0.1330
	var dice := _dice(10)
	_earth(b)
	b.lathe(at(0, Y, -0.0720), Vector3.FORWARD, [Vector2(0.0190, 0.005), Vector2(0.0196, 0.0), Vector2(0.0228, 0.0), Vector2(0.0236, 0.0140), Vector2(0.0236, 0.0560), Vector2(0.0196, 0.0720), Vector2(0.0170, 0.0800), Vector2(0.0170, 0.2220), Vector2(0.0215, 0.2440), Vector2(0.0330, 0.2860),
		Vector2(0.0330, 0.3260)], 34, 0.0010)
	_dark(b, 1.1)
	b.lathe(at(0, Y, 0.2520), Vector3.FORWARD, [Vector2(0.0326, 0), Vector2(0.0346, 0.0006), Vector2(0.0346, 0.0560), Vector2(0.0322, 0.0560), Vector2(0.0310, 0.0060)], 34, 0.0009)
	for q in 3:
		b.lathe(at(0, Y, 0.2660 + q * 0.0130), Vector3.FORWARD, [Vector2(0.0345, 0), Vector2(0.0352, 0.0006), Vector2(0.0352, 0.0022), Vector2(0.0345, 0.0028)], 34, 0.0003)
	# power ring
	_dark(b, 1.15)
	b.lathe(at(0, Y, -0.0400), Vector3.FORWARD, [Vector2(0.0234, 0), Vector2(0.0250, 0.0005), Vector2(0.0250, 0.0170), Vector2(0.0234, 0.0176)], 32, 0.0006)
	for q in 24:
		b.at(at(0, Y, -0.0315), Basis(Vector3.BACK, TAU * q / 24.0))
		b.box(Vector3(0.0251, 0, 0), Vector3(0.0018, 0.0030, 0.0150), 0.0006)
		b.pop()
	b.box(at(-0.0180, Y + 0.0205, -0.0315), Vector3(0.0070, 0.0110, 0.0080), 0.0018, 2)
	# turrets on a square block, the focus wheel on the left
	_earth(b, 0.95)
	b.box(at(0, Y, 0.0760), Vector3(0.0370, 0.0370, 0.0380), 0.0070, 3)
	_dark(b, 1.15)
	b.lathe(at(0, Y + 0.0170, 0.0760), Vector3.UP, [Vector2(0.0145, 0), Vector2(0.0145, 0.0080), Vector2(0.0135, 0.0086), Vector2(0.0135, 0.0250), Vector2(0.0120, 0.0268), Vector2(0, 0.0268)], 26, 0.0008)
	b.lathe(at(0.0170, Y, 0.0760), R, [Vector2(0.0140, 0), Vector2(0.0140, 0.0070), Vector2(0.0128, 0.0076), Vector2(0.0128, 0.0200), Vector2(0.0114, 0.0216), Vector2(0, 0.0216)], 26, 0.0008)
	b.lathe(at(-0.0170, Y, 0.0760), L, [Vector2(0.0150, 0), Vector2(0.0150, 0.0060), Vector2(0.0205, 0.0066), Vector2(0.0205, 0.0140), Vector2(0.0190, 0.0152), Vector2(0, 0.0152)], 30, 0.0008)
	for q in 26:
		var a := TAU * q / 26.0
		b.at(at(0, Y + 0.0372, 0.0760), Basis(Vector3.UP, a))
		b.box(Vector3(0.0134, 0, 0), Vector3(0.0013, 0.0080, 0.0014), 0.0004)
		b.pop()
		b.at(at(-0.0273, Y, 0.0760), Basis(R, a))
		b.box(Vector3(0, 0.0204, 0), Vector3(0.0068, 0.0016, 0.0024), 0.0005)
		b.pop()
	b.mat(Color(0.70, 0.69, 0.65), 0.6, 0.0, 0.0, 0.0)
	for q in 10:
		var a := TAU * q / 10.0
		var r3 := Vector3(sin(a), 0, cos(a))
		b.digits(str(q), at(0, Y + 0.0296, 0.0760) + r3 * 0.01355, r3, Vector3(cos(a), 0, -sin(a)), 0.0046)
	for q in 5:
		var a := 0.85 + q * 0.42
		var r3 := Vector3(cos(a), sin(a), 0)
		b.digits(["6", "8", "10", "12", "14"][4 - q], at(0, Y, -0.0520) + r3 * 0.02375, r3, Vector3(sin(a), -cos(a), 0), 0.0050)
	b.digits("50", at(-0.0325, Y + 0.0006, 0.0760), L, Vector3.BACK, 0.0080)
	b.mat(Color(0.90, 0.30, 0.08), 0.5, 0.0, 0.0, 0.0)
	b.box(at(0, Y + 0.0184, 0.0540), Vector3(0.0011, 0.0011, 0.0080), 0.0)
	# rings
	b.steel(1.0)
	for f: float in [0.0220, 0.1220]:
		b.lathe(at(0, Y, f), Vector3.FORWARD, [Vector2(0.0168, 0), Vector2(0.0212, 0), Vector2(0.0212, 0.0220), Vector2(0.0168, 0.0220)], 26, 0.0008)
		b.box(at(0, 0.1010, f + 0.0110), Vector3(0.0262, 0.0300, 0.0220), 0.0022)
		for s: float in [-1.0, 1.0]:
			b.steel(1.0)
			b.box(at(s * 0.0212, Y, f + 0.0110), Vector3(0.0090, 0.0120, 0.0220), 0.0016)
			b.steel(1.3)
			for q: float in [0.0055, 0.0165]:
				b.screw(at(s * 0.0212, Y + 0.0060, f + q), Vector3.UP, 0.0025, 0.0012)
		b.steel(1.0)
		b.lathe(at(0.0131, 0.0880, f + 0.0110), R, [Vector2(0.0054, 0), Vector2(0.0054, 0.0076), Vector2(0, 0.0076)], 6, 0.0006)
	# a level bubble between the rings: a sniper's little helper
	_dark(b)
	b.box(at(0, Y - 0.0210, 0.1040), Vector3(0.0220, 0.0080, 0.0100), 0.0014)
	b.mat(Color(0.62, 0.90, 0.20), 0.08, 0.1, 0.0, 0.0)
	b.cyl(at(-0.0080, Y - 0.0180, 0.0988), at(0.0080, Y - 0.0180, 0.0988), 0.0024, 10, 0.0004)
	_earth(b)
	b.scuffs(at(-0.0290, Y + 0.0160, 0.2330), Vector3(-0.86, 0.51, 0), Vector3(0, 0.1, 1), 0.030, 0.008, 6, dice, 0.0006)
	b.scuffs(at(-0.0150, Y + 0.0082, 0.1700), Vector3(-0.88, 0.48, 0), Vector3(0, 0, 1), 0.050, 0.003, 4, dice)
	_lenses(b, Y, -0.0670, 0.0192, 0.2560, 0.0312)
	spec["sight"] = at(0, Y, -0.0680)
	spec["front"] = at(0, Y, 0.2500)
	spec["eye"] = 0.070
	spec["scope"] = "x10"


## The little red dot for pistols: a plate, a low lamp behind, a small round-cornered window in front of it.
static func _dot(k: Kit, gun: String, spec: Dictionary) -> void:
	var d: Array = DOT[gun]
	var on: String = d[2]
	var b := k.part(on if on != "" else "Body")
	var y0: float = d[0]
	var f: float = d[1]
	const W := 0.0235
	const H := 0.0190
	var cy := y0 + 0.0052 + 0.0019 + H * 0.5
	_dark(b)
	b.side([v2(f - 0.0230, y0 - 0.0006), v2(f - 0.0230, y0 + 0.0072), v2(f - 0.0200, y0 + 0.0088), v2(f - 0.0090, y0 + 0.0080), v2(f - 0.0040, y0 + 0.0052), v2(f + 0.0220, y0 + 0.0052), v2(f + 0.0230, y0 - 0.0006)], 0.0242, 0.0012, 0.0018, 2)
	b.wear = 0.45
	_hood(b, at(0, cy, f + 0.0130), W, H, 0.0110, 0.0019, 0.0056)
	for s: float in [-1.0, 1.0]:
		_dark(b)
		b.side([v2(f - 0.0060, y0 + 0.0020), v2(f + 0.0070, cy + 0.0060), v2(f + 0.0100, cy + 0.0060), v2(f + 0.0180, y0 + 0.0020)], 0.0017, 0.0006, 0.002, 2, s * (W * 0.5 + 0.0011))
		b.steel(1.4)
		b.screw(at(s * 0.0076, y0 + 0.0082, f - 0.0150), Vector3.UP, 0.0021, 0.0007)
		b.rubber(1.6)
		b.lathe(at(s * 0.0121, y0 + 0.0040, f - 0.0130), Vector3(s, 0, 0), [Vector2(0.0026, 0), Vector2(0.0024, 0.0009), Vector2(0, 0.0011)], 12, 0.0002)
	# the lamp, and two dots on the back in case the battery is empty
	b.mat(Color(0.30, 0.02, 0.02), 0.1, 0.0, 0.0, 0.0)
	b.lathe(at(0, y0 + 0.0064, f - 0.0060), Vector3(0, 0.5, -0.87), [Vector2(0.0017, 0), Vector2(0.0012, 0.0008), Vector2(0, 0.0010)], 12, 0.0)
	b.mat(Color(0.93, 0.92, 0.86), 0.45, 0.0, 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		b.lathe(at(s * 0.0050, y0 + 0.0052, f - 0.0229), Vector3.BACK, [Vector2(0.0010, 0), Vector2(0.0010, 0.0003), Vector2(0, 0.0003)], 10, 0.0)
	_dark(b)
	_etch(b, "6", at(0, y0 + 0.0040, f - 0.0230), Vector3.BACK, Vector3.RIGHT, 0.0028)
	(spec["glass"] as Array if spec.has("glass") else _new_glass(spec)).append([at(0, cy, f + 0.0140), W, H, 0, Color(1.0, 0.12, 0.05), false] + ([on] if on != "" else []))
	spec["sight"] = at(0, cy, f + 0.0075)
	spec["front"] = at(0, cy, f + 0.0185)
	spec["eye"] = d[3]
	if spec.has("slide_hand") and on != "":
		# it's in the way of the hand that racks the slide: take the slide in front of it
		var go := Vector3(0, -0.0010, -0.0540)
		spec["slide_hand"] = Transform3D(Basis.IDENTITY, go) * (spec["slide_hand"] as Transform3D)
		spec["slide_shape"] = [Hand.shape(at(0, 0.0350, 0.055), Vector3(0.0128, 0.0136, 0.070), 0.004)]


# ================================================================= laser, grip
static func _laser(k: Kit, gun: String, spec: Dictionary) -> void:
	var b := k.part("Body")
	var q: Array = LASER[gun]
	var c := at(q[0], q[1], q[2])
	var foot: Vector3 = q[3]
	var small := gun in ["pistol", "p45", "p57"]
	var len_ := 0.0400 if small else 0.0460
	var w := 0.0205 if small else 0.0215
	var h := 0.0150 if small else 0.0145
	if gun == "p45":                                      # it has no rail of its own
		b.mat(Color(0.232, 0.234, 0.218), 0.46, 0.80, 0.42, 1.0)
		b.box(at(0, 0.0062, 0.1000), Vector3(0.0170, 0.0060, 0.0360), 0.0010)
	_dark(b, 1.05)
	b.box(c, Vector3(w, h, len_), 0.0026, 2)
	b.groove([c + Vector3(-w * 0.5, -h * 0.20, len_ * 0.40), c + Vector3(-w * 0.5, -h * 0.20, -len_ * 0.40)], L, 0.0009)
	# clamp to what it sits on
	b.steel(1.0)
	if absf(foot.y) > 0.5:
		b.box(c + foot * (h * 0.5 + 0.0010), Vector3(w * 1.12 if not small else w * 0.90, 0.0050, len_ * 0.62), 0.0012)
		b.lathe(c + foot * (h * 0.5 + 0.0004) + Vector3(w * 0.52, 0, 0), R, [Vector2(0.0036, 0), Vector2(0.0036, 0.0034), Vector2(0, 0.0034)], 6, 0.0004)
	else:
		b.box(c + foot * (w * 0.5 + 0.0020), Vector3(0.0080, h * 0.8, len_ * 0.50), 0.0012)
		b.screw(c + Vector3(-w * 0.5, h * 0.22, len_ * 0.22), L, 0.0022, 0.0008)
		b.screw(c + Vector3(-w * 0.5, h * 0.22, -len_ * 0.22), L, 0.0022, 0.0008)
	# the eye it shines out of, a second one with a dull cap, the switch you see from behind
	var fr := c + Vector3(0, 0, -len_ * 0.5)
	_dark(b, 1.3)
	for s: float in [-1.0, 1.0]:
		b.lathe(fr + Vector3(s * w * 0.23, 0, 0.0006), Vector3.FORWARD, [Vector2(0.0042, 0), Vector2(0.0042, 0.0034), Vector2(0.0034, 0.0038), Vector2(0.0030, 0.0020)], 18, 0.0004)
	b.mat(GREEN, 0.05, 0.0, 0.0, 0.0)
	b.lathe(fr + Vector3(-w * 0.23, 0, -0.0012), Vector3.FORWARD, [Vector2(0.0031, 0), Vector2(0.0018, 0.0010), Vector2(0, 0.0013)], 16, 0.0)
	b.mat(Color(0.03, 0.03, 0.05), 0.06, 0.4, 0.0, 0.0)
	b.lathe(fr + Vector3(w * 0.23, 0, -0.0012), Vector3.FORWARD, [Vector2(0.0031, 0), Vector2(0.0018, 0.0008), Vector2(0, 0.0010)], 16, 0.0)
	b.rubber(1.8)
	b.box(c + Vector3(0, 0, len_ * 0.5 + 0.0008), Vector3(w * 0.62, h * 0.52, 0.0026), 0.0010)
	b.mat(GREEN, 0.3, 0.0, 0.0, 0.0)
	b.box(c + Vector3(-w * 0.38, h * 0.26, len_ * 0.5 + 0.0002), Vector3(0.0022, 0.0022, 0.0008), 0.0002)
	b.mat(Color(0.80, 0.66, 0.10), 0.6, 0.0, 0.0, 0.0)
	if foot.y < 0.5:                                      # a yellow warning triangle: don't look into it
		var up := Vector3.UP if absf(foot.y) > 0.5 else L
		var fw := Vector3.FORWARD
		var sd := up.cross(fw)
		var tc := c + up * ((h if absf(foot.y) > 0.5 else w) * 0.5 + 0.0002) + Vector3(0, 0, 0.004)
		b.tri(tc + fw * 0.0055, tc - fw * 0.0035 + sd * 0.0052, tc - fw * 0.0035 - sd * 0.0052, up, up, up)
	spec["laser"] = fr + Vector3(-w * 0.23, 0, -0.0030)


## A front grip: a round-backed handle under the fore-end, with swells for the fingers.
static func _front_grip(b: VB, gun: String, spec: Dictionary) -> void:
	var f := 0.2900 if gun == "rifle" else 0.2320
	var y := 0.0310 if gun == "rifle" else 0.0135
	b.alloy(0.95)
	b.side([v2(f - 0.0280, y - 0.0060), v2(f - 0.0260, y + 0.0030), v2(f + 0.0260, y + 0.0030), v2(f + 0.0280, y - 0.0060), v2(f + 0.0190, y - 0.0140), v2(f - 0.0190, y - 0.0140)], 0.0250, 0.0026, 0.004, 2)
	b.steel(1.3)
	for s: float in [-1.0, 1.0]:
		b.screw(at(s * 0.0125, y - 0.0040, f + 0.0180), Vector3(s, 0, 0), 0.0030, 0.0010)
		b.screw(at(s * 0.0125, y - 0.0040, f - 0.0180), Vector3(s, 0, 0), 0.0030, 0.0010)
	b.poly(1.05)
	_grip(b, v2(f, y - 0.0080), v2(f - 0.0040, y - 0.1000), 0.0310, 0.0370, false)
	for i in 9:                                            # rings all round it
		var u := 0.16 + i * 0.078
		b.at(at(0, lerpf(y - 0.0080, y - 0.1000, u), f - 0.0040 * u))
		b.loft([O.oval(0.0332 + 0.0050 * sin(u * PI) * 0.4, 0.0398 + 0.0022 * sin(u * PI), 20, 2.9)], [Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.0016, 0)), Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, -0.0016, 0))], 0.0007, 0.0007)
		b.pop()
	b.rubber(1.4)
	b.lathe(at(0, y - 0.0995, f - 0.0040), Vector3.DOWN, [Vector2(0.0160, 0), Vector2(0.0170, 0.0020), Vector2(0.0160, 0.0062), Vector2(0.0100, 0.0082), Vector2(0, 0.0084)], 22, 0.0008)
	var go := Vector3(0, y - 0.0260, -(f - 0.1980))
	spec["hand_l"] = Transform3D(Basis.IDENTITY, go) * hold(at(-0.0170, -0.0180, 0.1860), Vector3(0.30, 0.06, -1), Vector3(-1.0, 0.0, -0.20), true)
	spec["shape_l"] = [Hand.shape(at(0, -0.0240, 0.1960) + go, Vector3(0.0170, 0.060, 0.0202), 0.012, Basis(Vector3.RIGHT, -0.04))]
	var th := _wrap(0.1970, 0.0010, 0.0165, 0.0192, 1.0)
	for i in 3:
		th[i] = (th[i] as Vector3) + go
	spec["thumb_l"] = th
	spec.erase("lie")


# ================================================================= the 40 mm launcher
## A fat short round, its base at p, lying along -Z.
static func _shell40(b: VB, p: Vector3, whole: bool) -> void:
	b.mat(Color(0.62, 0.60, 0.55), 0.36, 0.85, 0.25, 0.7)
	b.lathe(p, Vector3.FORWARD, [Vector2(0, 0.0012), Vector2(0.0070, 0.0012), Vector2(0.0074, 0), Vector2(0.0212, 0), Vector2(0.0212, 0.0026), Vector2(0.0196, 0.0034), Vector2(0.0200, 0.0060), Vector2(0.0200, 0.0460)] + ([] if whole else [Vector2(0.0186, 0.0460), Vector2(0.0184, 0.0080), Vector2(0, 0.0080)]), 30, 0.0006)
	b.mat(Color(0.72, 0.56, 0.34), 0.3, 0.9, 0.0, 0.0)
	b.lathe(p + Vector3(0, 0, -0.0010), Vector3.BACK, [Vector2(0.0052, 0), Vector2(0.0050, 0.0004), Vector2(0, 0.0003)], 16, 0.0)
	if not whole:
		return
	b.olive(1.15)
	b.lathe(p, Vector3.FORWARD, [Vector2(0.0194, 0.0455), Vector2(0.0203, 0.0470), Vector2(0.0203, 0.0620)], 30, 0.0003)
	b.mat(Color(0.80, 0.63, 0.20), 0.34, 0.75, 0.2, 0.5)
	b.lathe(p, Vector3.FORWARD, [Vector2(0.0203, 0.0620), Vector2(0.0199, 0.0700), Vector2(0.0182, 0.0790), Vector2(0.0146, 0.0880), Vector2(0.0092, 0.0950), Vector2(0.0060, 0.0970), Vector2(0, 0.0974)], 30, 0.0002)
	b.mat(Color(0.12, 0.11, 0.07), 0.6, 0.0, 0.0, 0.0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.6
		var nr := Vector3(cos(a), sin(a), 0)
		b.digits("40", p + nr * 0.0204 + Vector3(0, 0, -0.0545), nr, Vector3.BACK if nr.x < 0.0 else Vector3.FORWARD, 0.0070)


## The launcher under the rifle. out: it's what you're holding, so its tube moves, its sight stands up and the shells are there;
## otherwise it's only one more thing on the rifle.
static func _launcher40(k: Kit, out: bool, spec: Dictionary) -> void:
	var b := k.part("Body")
	var dice := _dice(40)
	# the back: a breech block with its trigger, held to the fore-end by two straps
	b.alloy(1.0)
	b.side([v2(0.1880, 0.0330), v2(0.1860, 0.0120), v2(0.1880, -0.0100), v2(0.1960, -0.0220), v2(0.2330, -0.0245), v2(0.2360, -0.0200), v2(0.2360, 0.0330)], 0.0340, 0.0030, 0.005, 3)
	b.lathe(at(0, T_Y, 0.2300), Vector3.FORWARD, [Vector2(0.0240, 0), Vector2(0.0258, 0.0010), Vector2(0.0258, 0.0066), Vector2(0.0244, 0.0076), Vector2(0, 0.0076)], 34, 0.0006)
	b.along(O.make([v2(-0.0080, 0.0255), v2(0.0080, 0.0255), v2(0.0110, 0.0320), v2(-0.0110, 0.0320)], 0.001), 0.2300, 0.4380, 0.0010, 0.0020)
	for f: float in [0.2060, 0.4280]:
		b.steel(1.0)
		b.along(O.make([v2(-0.0140, 0.0260), v2(0.0140, 0.0260), v2(0.0252, 0.0420), v2(0.0252, 0.0580), v2(0.0215, 0.0580), v2(0.0215, 0.0430), v2(0.0115, 0.0300), v2(-0.0115, 0.0300), v2(-0.0215, 0.0430), v2(-0.0215, 0.0580), v2(-0.0252, 0.0580), v2(-0.0252, 0.0420)], 0.0016, 2), f - 0.0070, f + 0.0070, 0.0010, 0.0010)
		b.steel(1.3)
		for s: float in [-1.0, 1.0]:
			b.screw(at(s * 0.0252, 0.0500, f), Vector3(s, 0, 0), 0.0034, 0.0012)
	b.bare(0.7)
	b.lathe(at(0, T_Y, 0.2374), Vector3.FORWARD, [Vector2(0.0030, 0), Vector2(0.0028, 0.0006), Vector2(0, 0.0007)], 12, 0.0)
	# trigger, guard, safety
	b.poly()
	_guard(b, [v2(0.1960, -0.0180), v2(0.1945, -0.0330), v2(0.1985, -0.0470), v2(0.2080, -0.0530), v2(0.2220, -0.0530), v2(0.2310, -0.0470), v2(0.2340, -0.0330), v2(0.2330, -0.0200)], 0.0120, 0.0036)
	b.steel(1.2)
	var path := PackedVector3Array()
	for i in 7:
		var u := i / 6.0
		path.append(at(0, lerpf(-0.0200, -0.0440, u), 0.2170 - 0.0055 * sin(u * PI * 0.8) + 0.0040 * u))
	b.sweep(path, O.rect(0.0036, 0.0086, 0.0010), Vector3.RIGHT, 0.0006)
	b.lathe(at(-0.0168, -0.0060, 0.2080), L, [Vector2(0.0060, 0), Vector2(0.0060, 0.0026), Vector2(0, 0.0026)], 16, 0.0006)
	b.box(at(-0.0198, -0.0060, 0.2130), Vector3(0.0034, 0.0050, 0.0170), 0.0012)
	b.mat(Color(0.72, 0.10, 0.06), 0.6, 0.0, 0.0, 0.0)
	b.box(at(-0.0172, -0.0135, 0.2080), Vector3(0.0004, 0.0018, 0.0024), 0.0)
	b.steel(1.15)
	b.box(at(-0.0182, 0.0150, 0.2240), Vector3(0.0040, 0.0110, 0.0190), 0.0014)                    # the catch that lets the tube go
	b.ribs(at(-0.0203, 0.0150, 0.2240), L, Vector3.FORWARD, 0.0150, 0.0080, 6, 0.0006)
	# the tube: thick steel, a ribbed sleeve for your hand, a hole you could put a lemon in
	var t := k.part("Tube", at(0, T_Y, T_BACK)) if out else b
	t.steel(0.95)
	t.lathe(at(0, T_Y, T_BACK), Vector3.FORWARD, [Vector2(0.0206, 0.0040), Vector2(0.0212, 0.0), Vector2(0.0250, 0.0), Vector2(0.0250, 0.0160), Vector2(0.0236, 0.0170), Vector2(0.0236, T_END - T_BACK - 0.0180), Vector2(0.0256, T_END - T_BACK - 0.0164), Vector2(0.0256, T_END - T_BACK - 0.0016), Vector2(0.0240, T_END - T_BACK), Vector2(0.0212, T_END - T_BACK), Vector2(0.0204, T_END - T_BACK - 0.0016), Vector2(0.0204, T_END - T_BACK - 0.0500)], 36, 0.0008)
	t.black()
	t.lathe(at(0, T_Y, T_END - 0.0480), Vector3.FORWARD, [Vector2(0.0206, 0), Vector2(0, 0.0004)], 28, 0.0)
	t.lathe(at(0, T_Y, T_BACK + 0.0300), Vector3.BACK, [Vector2(0.0208, 0), Vector2(0.0208, 0.0270)], 28, 0.0)
	t.lathe(at(0, T_Y, T_BACK + 0.0300), Vector3.BACK, [Vector2(0.0208, 0), Vector2(0, 0.0004)], 28, 0.0)
	t.bare(0.45)
	for i in 6:                                            # rifling in the mouth
		var a := TAU * i / 6.0
		t.at(at(0, T_Y, T_END - 0.0150), Basis(Vector3.BACK, a))
		t.box(Vector3(0.0203, 0, 0), Vector3(0.0010, 0.0050, 0.0250), 0.0004)
		t.pop()
	t.poly(1.1)
	var prof := [Vector2(0.0234, 0.0)]
	for i in 11:
		var z := 0.0010 + i * 0.0104
		prof.append_array([Vector2(T_R, z), Vector2(T_R, z + 0.0068), Vector2(T_R - 0.0018, z + 0.0076), Vector2(T_R - 0.0018, z + 0.0096)])
	prof.append(Vector2(0.0234, 0.1156))
	t.lathe(at(0, T_Y, 0.2640), Vector3.FORWARD, prof, 34, 0.0007)
	t.mat(Color(0.80, 0.63, 0.20), 0.5, 0.0, 0.3, 0.5)
	t.lathe(at(0, T_Y, T_END - 0.0410), Vector3.FORWARD, [Vector2(0.02375, 0), Vector2(0.02375, 0.0050)], 36, 0.0)
	var n1 := Vector3(-0.90, 0.436, 0)
	t.steel(0.95)
	_etch(t, "40", at(0, T_Y, T_END - 0.0270) + n1 * 0.02365, n1, Vector3.BACK, 0.0060)
	t.rub(at(0, T_Y, T_END - 0.0090) + Vector3(0, -0.0256, 0), Vector3.DOWN, Vector3.RIGHT, 0.024, 0.012, 1.0)
	for i in 4:
		var a := 2.5 + i * 0.35
		var nr := Vector3(cos(a), sin(a), 0)
		t.scuffs(at(0, T_Y, T_END - 0.0090) + nr * 0.0257, nr, Vector3(0, 0, 1), 0.012, 0.008, 3, dice, 0.0005)
	# the left hand holds the sleeve
	spec["hand_l"] = hold(at(-0.0100, T_Y - T_R - 0.0030, 0.3180), Vector3(0.80, 0.14, -0.62), Vector3(-0.34, -1.0, 0.05), true)
	spec["shape_l"] = [Hand.shape(at(0, T_Y, 0.3200), Vector3(T_R, T_R, 0.0580), T_R - 0.001)]
	spec["lie"] = [T_R, 1.0]
	_leaf(b, out, spec)
	if not out:
		return
	spec["muzzle"] = at(0, T_Y, T_END + 0.0010)
	spec["seat"] = at(0, T_Y, T_BACK + 0.0010)
	spec["tube_travel"] = T_OPEN
	spec["spare"] = ["Round40"]
	spec["scope"] = ""
	spec["zoom"] = 1.25
	var far := Vector3(0.0, -1.0, 0.0)
	_shell40(k.part("Round40", far), far, true)
	spec["more_hands"] = {"round40": [hold(Vector3(-0.0050, -0.0235, -0.0330), Vector3(0.62, 0.42, -0.66), Vector3(-0.50, -0.86, -0.10), true, Vector3(0.0, -0.0180, -0.066)), [Hand.shape(Vector3(0, 0, -0.0500), Vector3(0.0203, 0.0203, 0.0480), 0.019)]]}


## The leaf sight on the left of the rail: folded down on the rifle, up when the launcher is in your hand. A ladder with a notch
## behind, a post with an orange tip in front of it.
static func _leaf(b: VB, up: bool, spec: Dictionary) -> void:
	const X := -0.0335
	const F := 0.1560
	const Y := 0.1240
	b.steel(1.1)
	b.box(at(-0.0170, 0.0868, F + 0.0180), Vector3(0.0130, 0.0070, 0.0560), 0.0014)
	for f: float in [F, F + 0.0360]:
		b.box(at(-0.0265, 0.0868, f), Vector3(0.0180, 0.0056, 0.0090), 0.0012)
		b.lathe(at(X - 0.0090, 0.0868, f), R, [Vector2(0, 0), Vector2(0.0032, 0), Vector2(0.0032, 0.0180), Vector2(0, 0.0180)], 12, 0.0005)
	b.steel(1.0)
	if not up:                                             # both lie flat, forwards
		b.box(at(X, 0.0905, F + 0.0160), Vector3(0.0170, 0.0026, 0.0300), 0.0008)
		b.box(at(X, 0.0905, F + 0.0480), Vector3(0.0060, 0.0026, 0.0240), 0.0008)
		return
	# the ladder
	for s: float in [-1.0, 1.0]:
		b.box(at(X + s * 0.0076, 0.1090, F), Vector3(0.0022, 0.0400, 0.0026), 0.0005)
	b.box(at(X, 0.1290, F), Vector3(0.0174, 0.0024, 0.0026), 0.0005)
	b.box(at(X, 0.0930, F), Vector3(0.0174, 0.0060, 0.0030), 0.0006)
	for i in 4:
		b.box(at(X, 0.1000 + i * 0.0052, F), Vector3(0.0140, 0.0009, 0.0016), 0.0002)
	for s: float in [-1.0, 1.0]:                           # the bar with the notch
		b.box(at(X + s * 0.0048, Y - 0.0012, F), Vector3(0.0056, 0.0052, 0.0022), 0.0004)
	b.box(at(X, Y - 0.0030, F), Vector3(0.0060, 0.0018, 0.0022), 0.0003)
	b.mat(Color(0.93, 0.92, 0.86), 0.45, 0.0, 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		b.box(at(X + s * 0.0032, Y - 0.0008, F - 0.0012), Vector3(0.0010, 0.0036, 0.0002), 0.0)
	for i in 3:
		b.digits(str(i + 1), at(X + 0.0076, 0.1022 + i * 0.0052, F - 0.0014), Vector3.BACK, Vector3.RIGHT, 0.0020)
	# the post
	b.steel(1.0)
	b.side([v2(F + 0.0330, 0.0880), v2(F + 0.0390, 0.0880), v2(F + 0.0376, 0.1200), v2(F + 0.0344, 0.1200)], 0.0036, 0.0006, 0.001, 1, X)
	b.box(at(X, 0.1215, F + 0.0360), Vector3(0.0016, 0.0046, 0.0024), 0.0003)
	for s: float in [-1.0, 1.0]:
		b.side([v2(F + 0.0320, 0.0900), v2(F + 0.0400, 0.0900), v2(F + 0.0385, 0.1250), v2(F + 0.0335, 0.1250)], 0.0018, 0.0006, 0.002, 2, X + s * 0.0068)
	b.mat(Color(1.0, 0.36, 0.06), 0.4, 0.0, 0.0, 0.0)
	b.lathe(at(X, Y - 0.0006, F + 0.0344), Vector3.BACK, [Vector2(0.0015, 0), Vector2(0.0015, 0.0006), Vector2(0, 0.0007)], 12, 0.0001)
	spec["sight"] = at(X, Y, F)
	spec["front"] = at(X, Y, F + 0.0352)
	spec["eye"] = 0.230


# ================================================================= for a shop window
## A gun on its own (view_guns.gd display). It waits for the background worker if it hasn't been made yet. `made` says when it's
## there; its real size is the meta "size" (x wide, y high, z long).
class Stand extends Node3D:
	signal made
	var gun := ""
	var fill: Callable
	var ready_: Callable
	var ask: Callable
	var stop: Callable
	var _t := 0.0

	func _process(dt: float) -> void:
		if has_meta("size"):                 # (it was there from the start)
			set_process(false)
			return
		if ready_.call(gun):
			set_process(false)
			fill.call(self, gun)
			made.emit()
			return
		_t -= dt
		if _t < 0.0:
			_t = 0.5
			ask.call(gun)

	func _exit_tree() -> void:
		if not has_meta("size"):
			stop.call()


static func stand(k: String, at_once: bool) -> Node3D:
	var s := Stand.new()
	s.name = "Gun_" + k.replace("+", "_")
	s.gun = k
	s.ready_ = func(n: String) -> bool: return ready(n)
	s.fill = func(node: Node3D, n: String) -> void: _fill(node, n)
	s.ask = func(n: String) -> void: prepare([n], true)
	s.stop = func() -> void: pause()
	if at_once or ready(k):
		_fill(s, k)
	else:
		prepare([k], true)
	return s


static func _fill(node: Node3D, k: String) -> void:
	var sp := _spec_of(k)
	var root := Node3D.new()
	root.name = "Gun"
	node.add_child(root)
	var parts := _nodes(sp, root, Mats.loose())
	var box := AABB()
	var first := true
	for n: String in parts:
		var mi: MeshInstance3D = parts[n]
		mi.layers = 1
		mi.extra_cull_margin = 0.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for c in mi.get_children():            # (the rounds of a belt)
			if c is MeshInstance3D:
				c.layers = 1
				c.extra_cull_margin = 0.0
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if not mi.visible or mi.mesh.get_surface_count() == 0:
			continue
		var bb := mi.mesh.get_aabb()
		bb.position += mi.position
		box = bb if first else box.merge(bb)
		first = false
	for g: Array in sp.get("glass", []):
		var p := _pane(g)
		for c: GeometryInstance3D in p.get_children():
			c.layers = 1
			c.extra_cull_margin = 0.0
			if c.get_index() == 0:
				c.material_override = _glass()
			else:
				c.visible = false                          # the dot only shows to the eye behind it
		_pane_on(sp, root, parts, g, p)
	root.position = -box.get_center()
	node.set_meta("size", box.size)


static var _clear: ShaderMaterial


## The sights' glass in ordinary depth.
static func _glass() -> ShaderMaterial:
	if _clear == null:
		var s := Shader.new()
		s.code = Mats.GLASS.replace("%COMMON%", Mats.COMMON).replace("%PROJECT%", "")
		_clear = ShaderMaterial.new()
		_clear.shader = s
	return _clear
