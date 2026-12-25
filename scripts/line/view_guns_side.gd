extends "res://scripts/line/view_guns.gd"
## The pistols from the armoury (arms.gd SIDES), in the same space and with the same tools as view_guns.gd: Old Faithful (an
## old-school steel .45 with a spur hammer and walnut grips), Needle (5.7 mm: long, light, a smooth cover over its slide) and Big
## Iron (a very big five-shot .500 revolver). They look like what the owner knows (2026-12-25: "match like what the real things
## look like"), but no maker's name or mark is on any of them. Moving parts besides Bolt, Mag and Trigger: Hammer (made cocked,
## the way it rests), and on the revolver Crane, Cyl, Rounds, Empties, Rod, Loader (viewmodel.gd _parts, _reload_wheel).

const L := Vector3(-1, 0, 0)
const R := Vector3(1, 0, 0)

## The revolver: height of the bore, the cylinder's middle, how far out its chambers are, its ends, and the crane's hinge.
const W_BORE := 0.0520
const W_AXIS := 0.0372
const W_OUT := 0.0148
const W_BACK := 0.0305
const W_FRONT := 0.0815
const W_HINGE := Vector3(-0.0115, 0.0145, 0.0)


static func make(k: Kit, id: String) -> Dictionary:
	match id:
		"p45":
			return _p45(k)
		"p57":
			return _p57(k)
	return _wheel(k)


# ================================================================= finishes
static func _park(b: VB, s := 1.0) -> void:           # the grey-green matt coat of old army steel
	b.mat(Color(0.232 * s, 0.234 * s, 0.218 * s), 0.46, 0.80, 0.42, 1.0)


static func _blued(b: VB, s := 1.0) -> void:          # deep blue-black polish
	b.mat(Color(0.125 * s, 0.131 * s, 0.150 * s), 0.25, 0.88, 0.14, 1.0)


static func _stainless(b: VB, s := 1.0) -> void:
	b.mat(Color(0.500 * s, 0.497 * s, 0.490 * s), 0.31, 0.94, 0.22, 0.30)


static func _wood(b: VB, c: Color) -> void:
	b.mat(c, 0.40, 0.0, 0.30, 0.35)


## The grain of the wood: long thin streaks, darker and lighter, laid on a flat face.
static func _grain(b: VB, cen: Vector3, nr: Vector3, dir: Vector3, length: float, width: float, n: int, rng: RandomNumberGenerator) -> void:
	var keep := [b.col, b.rough, b.metal, b.grain, b.wear]
	var base := b.col
	var u := dir.normalized()
	var w := nr.cross(u).normalized()
	var up := nr * 0.00016
	for i in n:
		var l := rng.randf_range(0.18, 0.62) * length
		var p := cen + u * rng.randf_range(-0.5, 0.5) * maxf(length - l, 0.0) + w * rng.randf_range(-0.5, 0.5) * width
		var q := p + w * rng.randf_range(-0.0010, 0.0010)
		var th := rng.randf_range(0.00030, 0.00085)
		b.mat(base.darkened(rng.randf_range(0.30, 0.62)) if rng.randf() < 0.72 else base.lightened(rng.randf_range(0.05, 0.16)), 0.44, 0.0, 0.0, 0.0)
		b.tri(p - u * l * 0.5 + up, q + w * th + up, p + u * l * 0.5 + up, nr, nr, nr)
		b.tri(p - u * l * 0.5 + up, q - w * th + up, p + u * l * 0.5 + up, nr, nr, nr)
	b.mat(keep[0], keep[1], keep[2], keep[3], keep[4])


## A brass or steel dot let into a sight.
static func _bead(b: VB, p: Vector3, r: float, c: Color, metal := 0.0) -> void:
	b.mat(c, 0.35, metal, 0.0, 0.0)
	b.lathe(p, Vector3.BACK, [Vector2(r, 0), Vector2(r * 0.9, 0.0005), Vector2(0, 0.0006)], 12, 0.0001)


## A hammer with a wide spur for the thumb, turned back by lean from upright: its foot is at piv, l long.
static func _hammer(k: Kit, piv: Vector3, l: float, w: float, lean: float) -> VB:
	var h := k.part("Hammer", piv)
	h.at(piv, Basis(Vector3.RIGHT, lean))
	h.steel(1.45)
	# foot, neck, head: the flat face that strikes looks forward
	h.side([v2(-0.0048, -0.0030), v2(-0.0052, l * 0.34), v2(-0.0044, l * 0.62), v2(-0.0060, l * 0.74), v2(-0.0052, l * 0.92), v2(0.0010, l * 0.97), v2(0.0034, l * 0.90), v2(0.0034, l * 0.50), v2(0.0044, l * 0.20), v2(0.0040, -0.0030)], w, 0.0009, 0.0022, 2)
	# the spur: out to the back and up a little, wider than the hammer, ridges across it
	h.side([v2(-0.0030, l * 0.94), v2(-0.0090, l * 0.90), v2(-0.0150, l * 0.93), v2(-0.0172, l * 1.00), v2(-0.0150, l * 1.02), v2(-0.0092, l * 0.99), v2(-0.0010, l * 1.03), v2(0.0008, l * 0.98)], w * 1.35, 0.0009, 0.0014, 2)
	h.steel(1.7)
	for i in 6:
		h.box(at(0, l * (0.998 + 0.004 * absf(i - 2.5) * 0.4), -0.0052 - i * 0.0017), Vector3(w * 1.25, 0.0010, 0.0008), 0.0003)
	h.steel(1.9)
	for s: float in [-1.0, 1.0]:
		h.screw(at(s * w * 0.5, 0.0, 0.0), Vector3(s, 0, 0), 0.0022, 0.0006, false)
	h.pop()
	return h


# ================================================================= Old Faithful, .45
static func _p45(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.0355
	var irons := k.on("optic") == ""
	var dice := _dice(45)
	# the frame: grey army steel, slim, a tail over the web of the hand
	_park(b)
	b.side([v2(-0.030, 0.0100), v2(-0.030, 0.0216), v2(0.1180, 0.0216), v2(0.1205, 0.0172), v2(0.1180, 0.0086), v2(0.0800, 0.0072), v2(0.0715, 0.0036), v2(0.030, 0.0022), v2(0.000, 0.0000), v2(-0.022, 0.0030)], 0.0208, 0.0016, 0.004, 2)
	b.side([v2(-0.0280, 0.0090), v2(-0.0280, 0.0226), v2(-0.0455, 0.0226), v2(-0.0500, 0.0180), v2(-0.0460, 0.0110)], 0.0196, 0.0020, 0.003, 2)
	b.side([v2(-0.0260, 0.0020), v2(-0.0350, 0.0072), v2(-0.0450, 0.0112), v2(-0.0548, 0.0176), v2(-0.0560, 0.0202), v2(-0.0535, 0.0210), v2(-0.0440, 0.0176), v2(-0.0300, 0.0160)], 0.0172, 0.0034, 0.0025, 3)
	b.slot(at(0, 0.0227, -0.0440), Vector3.UP, Vector3.FORWARD, 0.0120, 0.0082, 0.0008)
	_guard(b, [v2(0.0240, 0.003), v2(0.0258, -0.010), v2(0.0330, -0.0205), v2(0.0440, -0.0240), v2(0.0600, -0.0240), v2(0.0705, -0.0205), v2(0.0752, -0.009), v2(0.0765, 0.0085)], 0.0118, 0.0033)
	# the grip: a steel core with ribs in front and behind, walnut on both sides
	const G0 := Vector3(0, -0.0420, 0.0135)
	const TILT := -0.312
	var skin := _grip(b, v2(0.0020, 0.006), v2(-0.0290, -0.0900), 0.0190, 0.0455, false)
	_bars(b, skin, 0.22, 0.86, 90.0, 18, 24.0, 0.0005)
	_bars(b, skin, 0.38, 0.90, 270.0, 15, 24.0, 0.0005)
	b.at(G0, Basis(Vector3.RIGHT, TILT))
	for s: float in [-1.0, 1.0]:
		var sd := Vector3(s, 0, 0)
		_wood(b, Color(0.345, 0.205, 0.115))
		b.side([v2(-0.0178, -0.0440), v2(-0.0200, 0.0100), v2(-0.0170, 0.0300), v2(-0.0050, 0.0360), v2(0.0130, 0.0320), v2(0.0190, 0.0230), v2(0.0185, -0.0440)], 0.0076, 0.0030, 0.004, 3, s * 0.0118)
		_grain(b, Vector3(s * 0.0156, -0.006, 0), sd, Vector3(0, 1, 0.05), 0.066, 0.028, 60, dice)
		# fine chequering above and below, a smooth diamond with the medal between them
		b.mat(Color(0.275, 0.158, 0.085), 0.55, 0.0, 0.2, 0.3)
		for q: float in [-1.0, 1.0]:
			b.knurl(Vector3(s * 0.0156, -0.0065 + q * 0.0185, 0), sd, Vector3.UP, 0.0200, 0.0250, 0.0021, 0.0005)
		b.mat(Color(0.80, 0.62, 0.30), 0.30, 0.95, 0.1, 0.4)
		b.lathe(Vector3(s * 0.0152, -0.0065, 0), sd, [Vector2(0.0062, 0), Vector2(0.0062, 0.0008), Vector2(0.0052, 0.0011), Vector2(0.0050, 0.0008), Vector2(0, 0.0009)], 22, 0.0002)
		b.mat(Color(0.32, 0.22, 0.09), 0.5, 0.6, 0.0, 0.0)
		b.digits("45", Vector3(s * 0.0162, -0.0065, 0), sd, Vector3(0, 0, -s), 0.0046)
		_park(b, 0.95)
		for y: float in [0.0255, -0.0385]:
			b.slotted(Vector3(s * 0.0150, y, 0.0005), sd, 0.0032, 0.0011, 0.5 + s * 0.8 + y * 20.0)
	b.pop()
	# the safety in the back of the grip, which your hand presses in; pins and levers
	_park(b, 1.15)
	b.side([v2(-0.0200, 0.0060), v2(-0.0320, 0.0062), v2(-0.0318, -0.0010), v2(-0.0300, -0.0080), v2(-0.0318, -0.0165), v2(-0.0318, -0.0225), v2(-0.0296, -0.0255), v2(-0.0230, -0.0200)], 0.0112, 0.0022, 0.003, 2)
	b.steel(1.35)
	for q: Vector2 in [v2(-0.0200, 0.0140), v2(0.0100, 0.0125)]:
		for s: float in [-1.0, 1.0]:
			b.screw(at(s * 0.0104, q.y, q.x), Vector3(s, 0, 0), 0.0021, 0.0007, false)
	b.steel(1.15)
	b.lathe(at(-0.0104, 0.0176, 0.0440), L, [Vector2(0.0030, 0), Vector2(0.0030, 0.0024), Vector2(0, 0.0026)], 14, 0.0005)          # the slide stop, its pin and its lever
	b.lathe(at(0.0104, 0.0176, 0.0440), R, [Vector2(0.0026, 0), Vector2(0.0024, 0.0010), Vector2(0, 0.0011)], 14, 0.0003)
	b.side([v2(0.0465, 0.0150), v2(0.0465, 0.0198), v2(0.0260, 0.0206), v2(0.0160, 0.0196), v2(0.0160, 0.0152), v2(0.0260, 0.0158)], 0.0026, 0.0008, 0.002, 2, -0.0118)
	b.ribs(at(-0.0131, 0.0174, 0.0205), L, Vector3.FORWARD, 0.0080, 0.0036, 5, 0.0005)
	b.side([v2(-0.0330, 0.0132), v2(-0.0330, 0.0186), v2(-0.0200, 0.0200), v2(-0.0070, 0.0178), v2(-0.0070, 0.0140), v2(-0.0200, 0.0150)], 0.0030, 0.0009, 0.002, 2, -0.0114)       # the safety, off
	b.ribs(at(-0.0129, 0.0160, -0.0130), L, Vector3.FORWARD, 0.0100, 0.0034, 6, 0.0005)
	b.lathe(at(-0.0118, -0.0085, 0.0225), L, [Vector2(0.0040, 0), Vector2(0.0040, 0.0030), Vector2(0.0032, 0.0036), Vector2(0, 0.0034)], 14, 0.0004)
	b.mat(Color(0.72, 0.10, 0.06), 0.5, 0.0, 0.0, 0.0)
	b.lathe(at(-0.0099, 0.0190, -0.0030), L, [Vector2(0.0013, 0), Vector2(0.0013, 0.0007), Vector2(0, 0.0007)], 10, 0.0)
	# barrel
	b.bare(0.95)
	_barrel(b, BORE, [[0.055, 0.0078], [0.1500 if k.on("muzzle") == "" else 0.1600, 0.0078]], 0.0058, 20)
	b.box(at(0, 0.0400, 0.0700), Vector3(0.0150, 0.0140, 0.0320), 0.0010)
	# the slide: flat sides, a round top, thinner in front of the ejection port
	var t := k.part("Bolt", at(0, BORE, 0.060))
	_blued(t)
	t.along(O.make([v2(-0.0114, 0.0222), v2(0.0114, 0.0222), v2(0.0117, 0.0255), v2(0.0117, 0.0405), v2(0.0100, 0.0457), v2(0.0056, 0.0486), v2(-0.0056, 0.0486), v2(-0.0100, 0.0457), v2(-0.0117, 0.0405), v2(-0.0117, 0.0255)], 0.0025, 3), -0.0400, 0.1130, 0.0016, 0.0016)
	t.along(O.make([v2(-0.0082, 0.0222), v2(0.0082, 0.0222), v2(0.0092, 0.0270), v2(0.0112, 0.0310), v2(0.0112, 0.0400), v2(0.0096, 0.0452), v2(0.0054, 0.0480), v2(-0.0054, 0.0480), v2(-0.0096, 0.0452), v2(-0.0112, 0.0400), v2(-0.0112, 0.0310), v2(-0.0092, 0.0270)], 0.0022, 3), 0.1110, 0.1460, 0.0010, 0.0026)
	for i in 8:
		for s: float in [-1.0, 1.0]:
			t.slot(at(s * 0.01172, 0.0335, -0.0335 + i * 0.0040), Vector3(s, 0, 0), Vector3(0, 1, -0.30), 0.0185, 0.0021, 0.0007, 0.02, 2)
	t.port(at(0.01175, 0.0400, 0.0700), R, Vector3.FORWARD, 0.0360, 0.0100, 0.0010)
	t.port(at(0.0040, 0.0487, 0.0700), Vector3.UP, Vector3.FORWARD, 0.0360, 0.0090, 0.0010)
	t.steel(1.5)
	t.box(at(0.0121, 0.0372, 0.0470), Vector3(0.0009, 0.0030, 0.0170), 0.0004)
	# the bushing round the muzzle and the plug under it
	_park(t)
	t.lathe(at(0, BORE, 0.1440), Vector3.FORWARD, [Vector2(0.0098, 0), Vector2(0.0098, 0.0034), Vector2(0.0080, 0.0040)], 22, 0.0005)
	t.lathe(at(0, 0.0252, 0.1440), Vector3.FORWARD, [Vector2(0.0046, 0), Vector2(0.0046, 0.0028), Vector2(0.0034, 0.0034), Vector2(0.0012, 0.0030), Vector2(0, 0.0030)], 16, 0.0004)
	# sights: a notch behind, a brass bead in front
	_blued(t, 0.8)
	if irons:
		for s: float in [-1.0, 1.0]:
			t.side([v2(-0.0345, 0.0470), v2(-0.0180, 0.0470), v2(-0.0225, 0.0560), v2(-0.0340, 0.0560)], 0.0068, 0.0006, 0.0014, 1, s * 0.0060)
			_bead(t, at(s * 0.0060, 0.0528, -0.0342), 0.0010, Color(0.93, 0.92, 0.86))
			_blued(t, 0.8)
		t.side([v2(-0.0345, 0.0470), v2(-0.0180, 0.0470), v2(-0.0220, 0.0520), v2(-0.0340, 0.0520)], 0.0060, 0.0003, 0.0010)
	t.side([v2(0.1240, 0.0470), v2(0.1430, 0.0470), v2(0.1400, 0.0500), v2(0.1300, 0.0560), v2(0.1262, 0.0560)], 0.0036, 0.0004, 0.0010)
	_bead(t, at(0, 0.0536, 0.1261), 0.0015, Color(0.95, 0.72, 0.28), 0.9)
	_hammer(k, at(0, 0.0165, -0.0460), 0.0250, 0.0072, 0.95)
	# trigger: a long one with three holes, a stop at the bottom
	var tr := k.part("Trigger", at(0, 0.003, 0.0470))
	_park(tr, 0.9)
	tr.side([v2(0.0560, 0.0040), v2(0.0440, 0.0040), v2(0.0425, -0.0050), v2(0.0440, -0.0150), v2(0.0480, -0.0165), v2(0.0500, -0.0110), v2(0.0535, -0.0040)], 0.0066, 0.0010, 0.0015, 2)
	for i in 7:
		tr.box(at(0, -0.0020 - i * 0.0018, 0.0545 - i * 0.00085), Vector3(0.0058, 0.0007, 0.0012), 0.0002)
	var m := k.part("Mag", at(-0.0, -0.040, -0.014))
	_park(m, 0.85)
	_magazine(m, 0.000, 0.004, 0.0150, 0.0330, 0.0950, 0.0, -0.312)
	_round(m, at(0, 0.0085, -0.012), 0.0058, 0.031)
	for q in 5:
		for s: float in [-1.0, 1.0]:
			m.slot(at(s * 0.0076, -0.018 - q * 0.0125, -0.0105 - q * 0.0040), Vector3(s, 0, 0), Vector3.FORWARD, 0.0036, 0.0036, 0.0006)
	# numbers, lines, marks of a long life
	_blued(t)
	_etch(t, "45", at(-0.0117, 0.0350, 0.0300), L, Vector3.BACK, 0.0064, Color(0.62, 0.60, 0.55))
	_etch(t, "0312", at(0.0117, 0.0300, 0.0200), R, Vector3.FORWARD, 0.0034)
	t.groove([at(-0.0117, 0.0262, -0.036), at(-0.0117, 0.0262, 0.110)], L, 0.0007)
	t.groove([at(0.0117, 0.0262, -0.036), at(0.0117, 0.0262, 0.110)], R, 0.0007)
	for s: float in [-1.0, 1.0]:
		t.rub(at(s * 0.0112, 0.0360, 0.1300), Vector3(s, 0, 0), Vector3.UP, 0.016, 0.026, 0.4)          # the holster
		t.rub(at(s * 0.0117, 0.0380, 0.0900), Vector3(s, 0, 0), Vector3.BACK, 0.040, 0.008, 0.8)
		t.scuffs(at(s * 0.0117, 0.0330, 0.0750), Vector3(s, 0, 0), Vector3(0, 0.12, 1), 0.070, 0.010, 7, dice, 0.0004)
	t.rub(at(-0.0117, 0.0340, -0.0200), L, Vector3.BACK, 0.034, 0.020, 0.75)
	_park(b)
	_etch(b, "0045 317", at(0.0104, 0.0145, 0.0930), R, Vector3.FORWARD, 0.0034)
	b.groove([at(-0.0104, 0.0118, 0.0820), at(-0.0104, 0.0118, 0.1130)], L)
	for s: float in [-1.0, 1.0]:
		b.scuffs(at(s * 0.0104, 0.0145, 0.0950), Vector3(s, 0, 0), Vector3(0, 0.2, 1), 0.040, 0.008, 5, dice, 0.0004)
	# the back of the slide: the firing pin in its plate, lines against glare
	_blued(t, 0.85)
	t.groove([at(-0.0075, 0.0440, -0.0400), at(-0.0075, 0.0250, -0.0400)], Vector3.BACK, 0.0007)
	t.groove([at(0.0075, 0.0440, -0.0400), at(0.0075, 0.0250, -0.0400)], Vector3.BACK, 0.0007)
	_park(t, 0.8)
	t.lathe(at(0, 0.0355, -0.0398), Vector3.BACK, [Vector2(0.0042, 0), Vector2(0.0042, 0.0006), Vector2(0.0018, 0.0007), Vector2(0.0016, 0.0012), Vector2(0, 0.0012)], 16, 0.0002)
	return {
		"muzzle": at(0, BORE, 0.1505), "sight": at(0, 0.0545, -0.0342), "front": at(0, 0.0545, 0.1261), "eye": 0.285,
		"eject": at(0.011, 0.045, 0.070), "bolt_travel": 0.037, "hammer": [0.95, 0.60],
		"mag_out": Vector3(0, -0.114, 0.037),
		"hand_r": _on_grip(-0.0120, -0.0340),
		"shape_r": [Hand.shape(at(0, -0.042, -0.012), Vector3(0.0155, 0.058, 0.0235), 0.012, Basis(Vector3.RIGHT, -0.31))],
		"trigger": at(0.001, -0.0080, 0.0485), "beside": at(0.0128, 0.0080, 0.072), "guard": [Hand.shape(at(0, 0.018, 0.05), Vector3(0.0118, 0.016, 0.10), 0.002)],
		"thumb_r": _wrap(-0.0030, -0.0080, 0.0155, 0.0225), "thumbs": {"r_stop": [at(-0.0130, 0.0060, -0.0330), at(-0.0225, 0.0190, -0.0060), at(-0.0200, 0.0215, 0.0190)]},
		"hand_l": hold(at(-0.0250, -0.0460, 0.0160), Vector3(0.46, -0.30, -0.83), Vector3(-0.88, 0.0, -0.10), true),
		"shape_l": [Hand.shape(at(0, -0.042, -0.012), Vector3(0.0155, 0.058, 0.0235), 0.012, Basis(Vector3.RIGHT, -0.31))], "over_right": true, "arms": [Vector3(0.165, -0.200, 0.215), Vector3(-0.165, -0.210, 0.200)],
		"thumb_l": [at(-0.0300, -0.0100, 0.0230), at(-0.0275, -0.0040, 0.0540), at(-0.0240, 0.0030, 0.0780)],
		"mag_hand": hold(at(-0.010, -0.085, -0.020), Vector3(0.62, 0.35, -0.70), Vector3(-0.45, -0.80, -0.15), true),
		"mag_shape": [Hand.shape(at(0, -0.045, -0.016), Vector3(0.0082, 0.0560, 0.0170), 0.004, Basis(Vector3.RIGHT, -0.31))],
		"slide_hand": hold(at(-0.002, 0.0505, -0.006), Vector3(0.86, 0.05, -0.30), Vector3(0.0, 1.0, 0.0), true, Vector3(-0.006, -0.0230, -0.088)),
		"slide_shape": [Hand.shape(at(0, 0.0350, 0.00), Vector3(0.0119, 0.0136, 0.050), 0.004)],
	}


# ================================================================= Needle, 5.7 mm
static func _earth(b: VB, s := 1.0) -> void:          # sand-brown polymer
	b.mat(Color(0.385 * s, 0.325 * s, 0.240 * s), 0.66, 0.0, 1.0, 0.35)


static func _cover(b: VB, s := 1.0) -> void:          # the smooth dark shell over the slide
	b.mat(Color(0.112 * s, 0.112 * s, 0.114 * s), 0.52, 0.0, 0.55, 0.45)


static func _p57(k: Kit) -> Dictionary:
	var b := k.part("Body")
	const BORE := 0.0365
	var irons := k.on("optic") == ""
	var dice := _dice(57)
	# the frame: one long smooth piece of polymer, a rail under its nose, a guard wide enough for a glove
	_earth(b)
	b.side([v2(-0.0400, 0.0130), v2(-0.0360, 0.0222), v2(0.1440, 0.0222), v2(0.1475, 0.0180), v2(0.1445, 0.0085), v2(0.1380, 0.0050), v2(0.0900, 0.0040), v2(0.0800, 0.0026), v2(0.0400, 0.0020), v2(0.0000, 0.0000), v2(-0.0280, 0.0036)], 0.0246, 0.0030, 0.005, 3)
	b.side([v2(-0.0280, 0.0020), v2(-0.0390, 0.0070), v2(-0.0480, 0.0135), v2(-0.0500, 0.0170), v2(-0.0470, 0.0185), v2(-0.0340, 0.0170)], 0.0200, 0.0040, 0.003, 3)
	for i in 4:
		b.slot(at(0, 0.0045, 0.0970 + i * 0.0110), Vector3.DOWN, Vector3.RIGHT, 0.0190, 0.0046, 0.0010, 0.02)
	for s: float in [-1.0, 1.0]:
		b.box(at(s * 0.0118, 0.0088, 0.1170), Vector3(0.0032, 0.0040, 0.0480), 0.0010)
	_guard(b, [v2(0.0200, 0.003), v2(0.0215, -0.012), v2(0.0290, -0.0240), v2(0.0400, -0.0272), v2(0.0660, -0.0272), v2(0.0790, -0.0262), v2(0.0845, -0.0215), v2(0.0850, -0.0090), v2(0.0870, 0.0050)], 0.0118, 0.0036)
	b.ribs(at(0, -0.0165, 0.0869), Vector3(0, 0.02, -1).normalized(), Vector3.UP, 0.014, 0.0100, 6, 0.0005)
	# grip: long and narrow, as deep as the round is long; pebbled where the hand goes
	var skin := _grip(b, v2(-0.0020, 0.006), v2(-0.0265, -0.1050), 0.0282, 0.0520, false)
	const TILT := -0.217
	_pebbles(b, skin, 0.20, 0.88, -50.0, 50.0, 340, dice)
	_pebbles(b, skin, 0.20, 0.88, 130.0, 230.0, 340, dice)
	_pebbles(b, skin, 0.26, 0.86, 74.0, 106.0, 90, dice)
	_bars(b, skin, 0.20, 0.84, 270.0, 19, 19.0, 0.0006)
	_etch(b, "57", at(-0.0141, 0.0020, -0.0075), L, Vector3.BACK, 0.0062, Color(0.17, 0.14, 0.10))
	# the big safety over the trigger, on both sides; slide catch, magazine button, the lever that takes it apart
	b.steel(1.25)
	for s: float in [-1.0, 1.0]:
		b.lathe(at(s * 0.0122, 0.0128, 0.0420), Vector3(s, 0, 0), [Vector2(0.0058, 0), Vector2(0.0058, 0.0022), Vector2(0.0048, 0.0030), Vector2(0, 0.0029)], 18, 0.0005)
		b.side([v2(0.0420, 0.0086), v2(0.0420, 0.0170), v2(0.0560, 0.0168), v2(0.0660, 0.0150), v2(0.0680, 0.0118), v2(0.0640, 0.0096)], 0.0034, 0.0010, 0.002, 2, s * 0.0140)
		b.ribs(at(s * 0.0157, 0.0128, 0.0600), Vector3(s, 0, 0), Vector3.FORWARD, 0.0110, 0.0046, 6, 0.0006)
		b.mat(Color(0.74, 0.10, 0.06), 0.5, 0.0, 0.0, 0.0)
		b.lathe(at(s * 0.0123, 0.0192, 0.0370), Vector3(s, 0, 0), [Vector2(0.0013, 0), Vector2(0.0013, 0.0004), Vector2(0, 0.0004)], 10, 0.0)
		b.steel(1.25)
		b.screw(at(s * 0.0123, 0.0125, 0.0100), Vector3(s, 0, 0), 0.0020, 0.0006, false)
	b.side([v2(0.0010, 0.0150), v2(0.0010, 0.0190), v2(0.0220, 0.0190), v2(0.0240, 0.0164), v2(0.0200, 0.0146)], 0.0026, 0.0008, 0.0014, 2, -0.0134)
	b.lathe(at(-0.0136, -0.0100, 0.0240), L, [Vector2(0.0044, 0), Vector2(0.0044, 0.0026), Vector2(0.0034, 0.0032), Vector2(0, 0.0030)], 14, 0.0004)
	b.side([v2(0.0880, 0.0122), v2(0.0880, 0.0168), v2(0.0960, 0.0168), v2(0.0980, 0.0140), v2(0.0950, 0.0122)], 0.0030, 0.0009, 0.0016, 2, -0.0130)
	# barrel: thin, its tip shows
	b.bare(0.8)
	_barrel(b, BORE, [[0.055, 0.0070], [0.1560 if k.on("muzzle") == "" else 0.1640, 0.0070]], 0.0031, 20)
	b.box(at(0, 0.0400, 0.0640), Vector3(0.0150, 0.0140, 0.0340), 0.0010)
	# the slide under its cover: no corners anywhere, lower towards the muzzle
	var t := k.part("Bolt", at(0, BORE, 0.055))
	_cover(t)
	var outs := []
	var fr: Array[Transform3D] = []
	for q: Array in [[-0.0430, 0.0490, 0.0232, 0.0246], [-0.0380, 0.0506, 0.0228, 0.0262], [0.0900, 0.0506, 0.0228, 0.0262], [0.1200, 0.0498, 0.0230, 0.0256], [0.1400, 0.0482, 0.0244, 0.0240], [0.1500, 0.0464, 0.0262, 0.0216]]:
		var top: float = q[1]
		var low: float = q[2]
		var w: float = q[3]
		outs.append(O.make([v2(-w * 0.5, low), v2(w * 0.5, low), v2(w * 0.5, low + (top - low) * 0.66), v2(w * 0.30, top), v2(-w * 0.30, top), v2(-w * 0.5, low + (top - low) * 0.66)], 0.0046, 4))
		fr.append(Transform3D(Basis.IDENTITY, at(0, 0, q[0])))
	t.loft(outs, fr, 0.0022, 0.0026)
	for i in 10:
		for s: float in [-1.0, 1.0]:
			t.slot(at(s * 0.01312, 0.0325, -0.0350 + i * 0.0034), Vector3(s, 0, 0), Vector3(0, 1, -0.16), 0.0165, 0.0018, 0.0006, 0.02, 2)
	t.port(at(0.0126, 0.0425, 0.0640), Vector3(0.96, 0.28, 0), Vector3.FORWARD, 0.0400, 0.0100, 0.0012)
	t.bare(0.8)
	t.box(at(0.0128, 0.0415, 0.0600), Vector3(0.0010, 0.0060, 0.0240), 0.0004)
	t.steel(1.4)
	t.box(at(0.0136, 0.0378, 0.0370), Vector3(0.0010, 0.0030, 0.0130), 0.0004)
	t.black()
	t.lathe(at(0, BORE, 0.1496), Vector3.FORWARD, [Vector2(0.0090, 0), Vector2(0, 0.0006)], 20, 0.0)
	# steel shows along the bottom of the cover, and in a line down each side
	t.steel(0.9)
	t.box(at(0, 0.0236, 0.0500), Vector3(0.0236, 0.0022, 0.1800), 0.0006)
	_cover(t)
	for s: float in [-1.0, 1.0]:
		t.groove([at(s * 0.0131, 0.0285, 0.0040), at(s * 0.0131, 0.0285, 0.0900), at(s * 0.0128, 0.0290, 0.1200)], Vector3(s, 0, 0), 0.0009)
		t.groove([at(s * 0.0131, 0.0390, 0.0040), at(s * 0.0131, 0.0285, 0.0040)], Vector3(s, 0, 0), 0.0009)
	# sights: a square notch with a screw to turn, a post with a white dot
	t.steel(0.8)
	if irons:
		t.side([v2(-0.0370, 0.0490), v2(-0.0140, 0.0490), v2(-0.0190, 0.0540), v2(-0.0360, 0.0540)], 0.0190, 0.0010, 0.0014, 2)
		for s: float in [-1.0, 1.0]:
			t.side([v2(-0.0360, 0.0530), v2(-0.0260, 0.0530), v2(-0.0300, 0.0592), v2(-0.0356, 0.0592)], 0.0066, 0.0006, 0.0010, 1, s * 0.0059)
			_bead(t, at(s * 0.0059, 0.0560, -0.0360), 0.0011, Color(0.93, 0.92, 0.86))
			t.steel(0.8)
		t.slotted(at(0.0097, 0.0518, -0.0290), R, 0.0018, 0.0006, 0.7)
	t.side([v2(0.1240, 0.0480), v2(0.1420, 0.0474), v2(0.1400, 0.0520), v2(0.1300, 0.0592), v2(0.1268, 0.0592)], 0.0036, 0.0004, 0.0010)
	_bead(t, at(0, 0.0563, 0.1267), 0.0014, Color(0.95, 0.94, 0.88))
	_trigger(k, 0.0510, 0.003, -0.0190)
	var m := k.part("Mag", at(-0.0, -0.040, -0.0125))
	m.poly(1.1)
	_magazine(m, -0.0010, 0.004, 0.0196, 0.0420, 0.1120, 0.0, TILT)
	_round(m, at(0, 0.0082, -0.0205), 0.0040, 0.0400)
	for q in 4:
		for s: float in [-1.0, 1.0]:
			m.slot(at(s * 0.0099, -0.022 - q * 0.0190, -0.0200 - q * 0.0042), Vector3(s, 0, 0), Vector3.FORWARD, 0.0034, 0.0034, 0.0006)
	_etch(m, "20", at(-0.0099, -0.0930, -0.0280), L, Vector3.BACK, 0.0050)
	# marks
	_cover(t)
	_etch(t, "57-28", at(-0.0131, 0.0338, 0.0480), L, Vector3.BACK, 0.0052, Color(0.60, 0.59, 0.55))
	_etch(t, "2 0713", at(0.0131, 0.0262, 0.0200), R, Vector3.FORWARD, 0.0030)
	for s: float in [-1.0, 1.0]:
		t.rub(at(s * 0.0124, 0.0380, 0.1380), Vector3(s, 0, 0), Vector3.UP, 0.016, 0.018, 0.9)
		t.scuffs(at(s * 0.0131, 0.0340, 0.0700), Vector3(s, 0, 0), Vector3(0, 0.12, 1), 0.090, 0.009, 7, dice, 0.0004)
	t.rub(at(-0.0131, 0.0330, -0.0200), L, Vector3.BACK, 0.032, 0.018, 0.7)
	_earth(b)
	b.groove([at(-0.0123, 0.0205, 0.0720), at(-0.0123, 0.0205, 0.1400)], L)
	for s: float in [-1.0, 1.0]:
		b.scuffs(at(s * 0.0123, 0.0160, 0.1150), Vector3(s, 0, 0), Vector3(0, 0.2, 1), 0.050, 0.006, 5, dice, 0.0004)
	# the back of the slide: a steel plate, cut so that it doesn't shine
	t.steel(1.0)
	t.box(at(0, 0.0345, -0.0428), Vector3(0.0130, 0.0150, 0.0010), 0.0008)
	t.steel(1.25)
	t.ribs(at(0, 0.0345, -0.0434), Vector3.BACK, Vector3.UP, 0.0110, 0.0100, 5, 0.0004)
	const PAD := Vector3(0.0150, 0.0640, 0.0262)
	var gc := at(0, -0.0480, -0.0140)
	var gb := Basis(Vector3.RIGHT, TILT)
	return {
		"muzzle": at(0, BORE, 0.1565), "sight": at(0, 0.0576, -0.0360), "front": at(0, 0.0576, 0.1267), "eye": 0.290,
		"eject": at(0.013, 0.045, 0.064), "bolt_travel": 0.034,
		"mag_out": Vector3(0, -0.124, 0.0274),
		"hand_r": _on_grip(-0.0145, -0.0340),
		"shape_r": [Hand.shape(gc, PAD, 0.012, gb)],
		"trigger": at(0.001, -0.0090, 0.0515), "beside": at(0.0150, 0.0090, 0.078), "guard": [Hand.shape(at(0, 0.018, 0.05), Vector3(0.0130, 0.016, 0.11), 0.002)],
		"thumb_r": _wrap(-0.0060, -0.0070, 0.0150, 0.0260),
		"hand_l": hold(at(-0.0245, -0.0470, 0.0170), Vector3(0.46, -0.30, -0.83), Vector3(-0.88, 0.0, -0.10), true),
		"shape_l": [Hand.shape(gc, PAD, 0.012, gb)], "over_right": true, "arms": [Vector3(0.165, -0.200, 0.215), Vector3(-0.165, -0.210, 0.200)],
		"thumb_l": [at(-0.0320, -0.0110, 0.0240), at(-0.0300, -0.0050, 0.0550), at(-0.0265, 0.0020, 0.0790)],
		"mag_hand": hold(at(-0.010, -0.088, -0.020), Vector3(0.62, 0.35, -0.70), Vector3(-0.45, -0.80, -0.15), true),
		"mag_shape": [Hand.shape(at(0, -0.050, -0.0165), Vector3(0.0104, 0.0620, 0.0214), 0.004, gb)],
		"slide_hand": hold(at(-0.002, 0.0530, -0.010), Vector3(0.86, 0.05, -0.30), Vector3(0.0, 1.0, 0.0), true, Vector3(-0.006, -0.0230, -0.088)),
		"slide_shape": [Hand.shape(at(0, 0.0365, 0.00), Vector3(0.0134, 0.0142, 0.050), 0.005)],
	}


# ================================================================= Big Iron, the .500 revolver
## Points of the cylinder's cross-section: round, or with a scoop between every two chambers.
static func _drum(r: float, scoop: float) -> VM.Outline:
	var o := VM.Outline.new()
	const N := 80
	for i in N:
		var a := TAU * i / N
		# chamber 0 is on top; the scoops lie half-way between
		var q := absf(wrapf((a - PI * 0.5) / (TAU / 5.0), -0.5, 0.5)) * 2.0                # 0 at a chamber .. 1 between two
		var rr := r - scoop * smoothstep(0.42, 1.0, q)
		o.p.append(Vector2(cos(a), sin(a)) * rr)
		o.e.append(0)
	for i in N:
		var d := o.p[(i + 1) % N] - o.p[(i - 1 + N) % N]
		o.n.append(Vector2(d.y, -d.x).normalized())
	return o


## A big round, its rim at p, lying along -Z. bullet: not fired yet.
static func _magnum(b: VB, p: Vector3, bullet: bool) -> void:
	const CR := 0.0067
	const CL := 0.0405
	b.brass()
	b.lathe(p, Vector3.FORWARD, [Vector2(0.0030, -0.0012), Vector2(CR * 1.11, -0.0012), Vector2(CR * 1.11, 0.0004), Vector2(CR * 0.96, 0.0008), Vector2(CR, 0.0022), Vector2(CR * 0.985, CL)], 16, 0.0002)
	b.mat(Color(0.80, 0.62, 0.44), 0.26, 0.95, 0.0, 0.0)
	b.lathe(p + Vector3(0, 0, 0.0010), Vector3.BACK, [Vector2(0.0030, 0), Vector2(0.0028, 0.0004), Vector2(0.0010, 0.0003) if bullet else Vector2(0.0010, -0.0004), Vector2(0, 0.0003 if bullet else -0.0006)], 14, 0.0)
	if bullet:
		b.copper()
		b.lathe(p, Vector3.FORWARD, [Vector2(CR * 0.95, CL - 0.0004), Vector2(CR * 0.94, CL + 0.0030), Vector2(CR * 0.72, CL + 0.0085), Vector2(CR * 0.44, CL + 0.0105)], 16, 0.0)
		b.black(0.7)
		b.lathe(p, Vector3.FORWARD, [Vector2(CR * 0.44, CL + 0.0104), Vector2(0, CL + 0.0085)], 12, 0.0)
	else:
		b.mat(Color(0.10, 0.075, 0.05), 0.7, 0.3, 0.0, 0.0)
		b.lathe(p, Vector3.FORWARD, [Vector2(CR * 0.985, CL), Vector2(CR * 0.88, CL), Vector2(CR * 0.86, CL * 0.3), Vector2(0, CL * 0.3)], 14, 0.0)


## Where chamber i is, seen from behind (x right, y up), 0 on top.
static func _chamber(i: int) -> Vector2:
	return Vector2.from_angle(PI * 0.5 + TAU * i / 5.0) * W_OUT


static func _wheel(k: Kit) -> Dictionary:
	var b := k.part("Body")
	var irons := k.on("optic") == ""
	var dice := _dice(500)
	const M := 0.2780                    # the end of the barrel: a hand and a half of steel
	_stainless(b)
	# frame: a strap above the cylinder, a strap below, the wall behind it, the block in front
	b.side([v2(-0.0100, 0.0630), v2(-0.0060, 0.0735), v2(0.0900, 0.0735), v2(0.0940, 0.0700), v2(0.0940, 0.0630)], 0.0186, 0.0024, 0.003, 2)
	b.side([v2(-0.0240, 0.0060), v2(-0.0260, 0.0160), v2(-0.0180, 0.0330), v2(-0.0125, 0.0480), v2(-0.0100, 0.0680), v2(-0.0050, 0.0735), v2(0.0270, 0.0735), v2(0.0270, 0.0110), v2(0.0940, 0.0118), v2(0.0960, 0.0060), v2(0.0860, 0.0022), v2(0.0400, 0.0010), v2(0.0000, 0.0000), v2(-0.0160, 0.0020)], 0.0190, 0.0024, 0.004, 2)
	b.lathe(at(0, W_AXIS, 0.0170), Vector3.FORWARD, [Vector2(0.0120, 0), Vector2(0.0200, 0.0020), Vector2(0.0243, 0.0070), Vector2(0.0243, 0.0118), Vector2(0, 0.0118)], 40, 0.0010)
	b.side([v2(0.0830, 0.0110), v2(0.0935, 0.0080), v2(0.0960, 0.0240), v2(0.0960, 0.0735), v2(0.0880, 0.0735), v2(0.0880, 0.0430), v2(0.0935, 0.0420), v2(0.0935, 0.0150)], 0.0190, 0.0018, 0.002, 2)
	_guard(b, [v2(0.0230, 0.003), v2(0.0240, -0.010), v2(0.0320, -0.0220), v2(0.0430, -0.0258), v2(0.0600, -0.0258), v2(0.0720, -0.0215), v2(0.0775, -0.009), v2(0.0800, 0.0060)], 0.0126, 0.0042)
	# grip: black rubber, a groove for every finger, ribs in the palm; it has a lot to swallow
	var top := v2(-0.0010, 0.0100)
	var bot := v2(-0.0340, -0.0990)
	var gd := at(0, bot.y - top.y, bot.x - top.x).normalized()             # down along it, and square to it, backwards
	var gf := Vector3(0, -gd.z, gd.y).normalized()
	if gf.z < 0.0:
		gf = -gf
	b.rubber(1.55)
	var outs2 := []
	var fr2: Array[Transform3D] = []
	for i in 25:
		var u := i / 24.0
		var dig := 0.0024 * cos((u - 0.13) * TAU * 3.45) * smoothstep(0.06, 0.16, u) * smoothstep(1.0, 0.90, u)
		var dd := 0.0465 - 0.004 * smoothstep(0.25, 0.0, u) + 0.0045 * smoothstep(0.82, 1.0, u) + dig
		outs2.append(O.oval(0.0322 + 0.0030 * sin(u * PI) + 0.0030 * smoothstep(0.8, 1.0, u), dd, 24, 2.7))
		var c2 := top.lerp(bot, u)
		fr2.append(Transform3D(Basis(Vector3.RIGHT, -gf, Vector3.RIGHT.cross(-gf)), at(0, c2.y, c2.x) - gf * dig * 0.5))
	b.loft(outs2, fr2, 0.001, 0.0045)
	var mid := at(0, (top.y + bot.y) * 0.5, (top.x + bot.x) * 0.5)
	b.rubber(1.8)
	var skin := [outs2, fr2]
	_bars(b, skin, 0.16, 0.88, 270.0, 20, 21.0, 0.0008)
	_pebbles(b, skin, 0.36, 0.86, -46.0, 46.0, 260, dice)
	_pebbles(b, skin, 0.36, 0.86, 134.0, 226.0, 260, dice)
	for s: float in [-1.0, 1.0]:
		var sd := Vector3(s, 0, 0)
		_stainless(b, 1.0)
		b.lathe(mid + sd * 0.0166 - gd * 0.026, sd, [Vector2(0.0074, 0), Vector2(0.0074, 0.0010), Vector2(0.0060, 0.0014), Vector2(0.0058, 0.0011), Vector2(0, 0.0012)], 24, 0.0002)
		b.mat(Color(0.10, 0.10, 0.10), 0.5, 0.4, 0.0, 0.0)
		b.digits("5", mid + sd * 0.01785 - gd * 0.026, sd, Vector3(0, 0, -s), 0.0068)
		b.rubber(1.8)
	# screws, the latch that lets the cylinder out
	_stainless(b, 0.85)
	for q: Vector2 in [v2(0.0120, 0.0100), v2(0.0660, 0.0065), v2(0.0020, 0.0560)]:
		b.slotted(at(0.0095, q.y, q.x), R, 0.0030, 0.0008, q.x * 60.0)
	b.steel(1.2)
	b.side([v2(-0.0040, 0.0400), v2(-0.0020, 0.0470), v2(0.0110, 0.0480), v2(0.0130, 0.0430), v2(0.0100, 0.0385)], 0.0040, 0.0011, 0.002, 2, -0.0110)
	b.ribs(at(-0.0131, 0.0432, 0.0045), L, Vector3.FORWARD, 0.0110, 0.0060, 6, 0.0006)
	# the barrel: thick, a full lug under it, a rib with windows on top
	_stainless(b)
	b.along(O.make([v2(-0.0076, 0.0225), v2(0.0076, 0.0225), v2(0.0104, 0.0290), v2(0.0116, 0.0380), v2(0.0142, 0.0470), v2(0.0142, 0.0570), v2(0.0100, 0.0640), v2(0.0066, 0.0665), v2(0.0062, 0.0735), v2(-0.0062, 0.0735), v2(-0.0066, 0.0665), v2(-0.0100, 0.0640), v2(-0.0142, 0.0570), v2(-0.0142, 0.0470), v2(-0.0116, 0.0380), v2(-0.0104, 0.0290)], 0.0040, 3), 0.0950, M - 0.0050 if k.on("muzzle") == "" else M - 0.0150, 0.0014, 0.0040)
	for i in 7:
		for s: float in [-1.0, 1.0]:
			b.slot(at(s * 0.0064, 0.0697, 0.1150 + i * 0.0205), Vector3(s, 0, 0), Vector3.FORWARD, 0.0150, 0.0036, 0.0008, 0.02)
	b.bare(1.0)
	if k.on("muzzle") == "":
		_barrel(b, W_BORE, [[M - 0.0080, 0.0112], [M, 0.0112]], 0.0065, 26)
	else:
		_barrel(b, W_BORE, [[M - 0.0180, 0.0102], [M + 0.0010, 0.0102]], 0.0065, 22)
	b.black()
	b.lathe(at(0, 0.0330, M - 0.0052 if k.on("muzzle") == "" else M - 0.0152), Vector3.FORWARD, [Vector2(0.0040, 0), Vector2(0, 0.0004)], 14, 0.0)
	# sights: an orange ramp in front, a notch you can turn screws on behind
	if irons:
		b.steel(0.85)
		b.box(at(0, 0.0745, 0.0100), Vector3(0.0150, 0.0036, 0.0300), 0.0010)
		for s: float in [-1.0, 1.0]:
			b.box(at(s * 0.0062, 0.0800, -0.0010), Vector3(0.0072, 0.0100, 0.0046), 0.0007)
		b.box(at(0, 0.0770, -0.0010), Vector3(0.0070, 0.0040, 0.0044), 0.0004)
		b.slotted(at(0, 0.0762, 0.0150), Vector3.UP, 0.0026, 0.0007, 0.3)
		b.slotted(at(0.0098, 0.0792, -0.0010), R, 0.0020, 0.0007, 0.9)
		b.mat(Color(0.93, 0.92, 0.86), 0.45, 0.0, 0.0, 0.0)
		b.flat(at(-0.0034, 0.0780, -0.00345), at(-0.0026, 0.0780, -0.00345), at(-0.0026, 0.0838, -0.00345), at(-0.0034, 0.0838, -0.00345), Vector3.BACK)
		b.flat(at(0.0026, 0.0780, -0.00345), at(0.0034, 0.0780, -0.00345), at(0.0034, 0.0838, -0.00345), at(0.0026, 0.0838, -0.00345), Vector3.BACK)
	b.steel(0.85)
	b.side([v2(M - 0.0470, 0.0725), v2(M - 0.0140, 0.0725), v2(M - 0.0160, 0.0800), v2(M - 0.0220, 0.0846), v2(M - 0.0255, 0.0846)], 0.0040, 0.0005, 0.0012)
	b.mat(Color(1.0, 0.33, 0.06), 0.4, 0.0, 0.0, 0.0)
	b.quad(at(-0.0016, 0.0772, M - 0.0393), at(0.0016, 0.0772, M - 0.0393), at(0.0016, 0.0843, M - 0.0264), at(-0.0016, 0.0843, M - 0.0264), Vector3(0, 0.88, 0.47), Vector3(0, 0.88, 0.47), Vector3(0, 0.88, 0.47), Vector3(0, 0.88, 0.47))
	# crane: the arm the cylinder swings out on, and the tube it turns round
	var hinge := Vector3(W_HINGE.x, W_HINGE.y, -0.0880)
	var c := k.part("Crane", hinge)
	_stainless(c, 0.95)
	c.along(O.make([v2(-0.0150, 0.0100), v2(-0.0060, 0.0094), v2(0.0040, 0.0160), v2(0.0082, 0.0300), v2(0.0082, 0.0410), v2(0.0030, 0.0450), v2(-0.0060, 0.0440), v2(-0.0125, 0.0320), v2(-0.0158, 0.0190)], 0.003, 3), 0.0828, 0.0924, 0.0012, 0.0012)
	c.cyl(at(0, W_AXIS, 0.0840), at(0, W_AXIS, 0.0330), 0.0046, 16)
	c.cyl(at(W_HINGE.x, W_HINGE.y, 0.0300), at(W_HINGE.x, W_HINGE.y, 0.0924), 0.0044, 14)
	# the rod that pushes the cases out, and its star
	var axis := at(0, W_AXIS, W_BACK)
	var rod := k.part("Rod", axis)
	rod.bare(1.0)
	rod.cyl(at(0, W_AXIS, W_BACK + 0.004), at(0, W_AXIS, 0.1430), 0.0027, 12)
	rod.cyl(at(0, W_AXIS, 0.1360), at(0, W_AXIS, 0.1450), 0.0042, 14)
	var star := []
	for i in 10:
		var a := PI * 0.5 + TAU * (i + 0.5) / 10.0 - TAU * 0.05
		star.append(Vector2.from_angle(a) * (0.0088 if i % 2 == 0 else 0.0125))
	rod.along(O.make(star, 0.001), W_BACK - 0.0004, W_BACK + 0.0022, 0.0003, 0.0003)
	# the cylinder: chambers all the way through, scoops between them, notches the lock drops into
	var cy := k.part("Cyl", axis)
	_stainless(cy, 0.96)
	cy.at(Vector3(0, W_AXIS, 0))
	var outs := []
	var fr: Array[Transform3D] = []
	for q: Array in [[W_BACK, 0.0], [W_BACK + 0.0200, 0.0], [W_BACK + 0.0230, 0.0012], [W_BACK + 0.0270, 0.0036], [W_BACK + 0.0320, 0.0046], [W_FRONT - 0.0030, 0.0046], [W_FRONT, 0.0046]]:
		outs.append(_drum(0.0242 if float(q[0]) < W_FRONT - 0.001 else 0.0232, q[1]))
		fr.append(Transform3D(Basis.IDENTITY, Vector3(0, 0, -float(q[0]))))
	cy.loft(outs, fr, 0.0010, 0.0008)
	for i in 5:
		var h := _chamber(i)
		# mouth of the chamber in front: a rim, then the dark
		cy.bare(0.9)
		cy.lathe(Vector3(h.x, h.y, -W_FRONT - 0.0002), Vector3.FORWARD, [Vector2(0.0076, 0), Vector2(0.0074, 0.0003), Vector2(0.0068, 0.0001)], 18, 0.0)
		cy.black()
		cy.lathe(Vector3(h.x, h.y, -W_FRONT), Vector3.FORWARD, [Vector2(0.0069, 0.0001), Vector2(0, 0.0001)], 18, 0.0)
		cy.lathe(Vector3(h.x, h.y, -W_BACK + 0.0002), Vector3.BACK, [Vector2(0.0078, 0.0), Vector2(0, 0.0)], 18, 0.0)
		_stainless(cy, 0.96)
		var a := PI * 0.5 + TAU * (i + 0.5) / 5.0
		var nr := Vector3(cos(a), sin(a), 0)
		cy.port(nr * 0.0242 + Vector3(0, 0, -W_BACK - 0.0095), nr, Vector3.FORWARD, 0.0062, 0.0046, 0.0009, 0.04)
		cy.scratch(nr.rotated(Vector3.BACK, 0.10) * 0.0242 + Vector3(0, 0, -W_BACK - 0.0095), nr.rotated(Vector3.BACK, 0.52) * 0.0242 + Vector3(0, 0, -W_BACK - 0.0095), nr.rotated(Vector3.BACK, 0.3), 0.0012, 0.6)
	cy.pop()
	var ro := k.part("Rounds", axis)
	var em := k.part("Empties", axis)
	for i in 5:
		var h := _chamber(i)
		_magnum(ro, Vector3(h.x, W_AXIS + h.y, -W_BACK), true)
		_magnum(em, Vector3(h.x, W_AXIS + h.y, -W_BACK), false)
	# the speed loader waits far away from everything else (or its shade would fall on the gun)
	var far := Vector3(0.0, -1.0, 0.0)
	var lo := k.part("Loader", far)
	lo.poly(1.1)
	lo.lathe(far, Vector3.BACK, [Vector2(0, -0.0010), Vector2(0.0205, -0.0010), Vector2(0.0222, 0.0008), Vector2(0.0222, 0.0090), Vector2(0.0200, 0.0110), Vector2(0.0110, 0.0122), Vector2(0, 0.0122)], 30, 0.0008)
	lo.mat(Color(0.66, 0.13, 0.07), 0.42, 0.7, 0.2, 0.7)
	lo.lathe(far + Vector3(0, 0, 0.0120), Vector3.BACK, [Vector2(0.0086, 0), Vector2(0.0086, 0.0120), Vector2(0.0074, 0.0138), Vector2(0, 0.0138)], 20, 0.0007)
	for i in 14:
		var a := TAU * i / 14.0
		lo.at(far + Vector3(0, 0, 0.0185), Basis(Vector3.BACK, a))
		lo.box(Vector3(0.0087, 0, 0), Vector3(0.0012, 0.0016, 0.0100), 0.0004)
		lo.pop()
	_hammer(k, at(0, 0.0420, -0.0020), 0.0330, 0.0080, 0.92)
	_trigger(k, 0.0480, 0.003, -0.0190)
	# marks: numbers, a ring worn round the cylinder, the holster's polish
	_stainless(b)
	_etch(b, "500", at(-0.0116, 0.0345, 0.1850), Vector3(-0.985, -0.17, 0).normalized(), Vector3.BACK, 0.0104, Color(0.13, 0.125, 0.12))
	_etch(b, "5-0088", at(0.0095, 0.0060, 0.0350), R, Vector3.FORWARD, 0.0034, Color(0.17, 0.165, 0.16))
	for s: float in [-1.0, 1.0]:
		b.scuffs(at(s * 0.0142, 0.0520, 0.1900), Vector3(s, 0, 0), Vector3(0, 0.05, 1), 0.150, 0.008, 10, dice, 0.0004)
		b.groove([at(s * 0.0112, 0.0355, 0.1000), at(s * 0.0112, 0.0355, M - 0.0200)], Vector3(s * 0.98, -0.17, 0), 0.0007)
	b.ribs(at(0, 0.0736, 0.0600), Vector3.UP, Vector3.FORWARD, 0.0500, 0.0090, 22, 0.0003)
	const PAD := Vector3(0.0172, 0.060, 0.0236)
	var gc := at(0, -0.0400, -0.0150)
	var gb := Basis(Vector3.RIGHT, -0.302)
	return {
		"muzzle": at(0, W_BORE, M + 0.0005), "sight": at(0, 0.0830, -0.0034), "front": at(0, 0.0830, M - 0.0280), "eye": 0.320,
		"eject": at(-0.040, 0.030, 0.030), "hammer": [0.92, 0.0], "spare": ["Rod", "Empties", "Loader"],
		"hinge": hinge, "axis": axis, "swing": 1.62,
		"hand_r": _on_grip(-0.0135, -0.0330),
		"shape_r": [Hand.shape(gc, PAD, 0.013, gb)],
		"trigger": at(0.001, -0.0085, 0.0485), "beside": at(0.0125, 0.0085, 0.074), "guard": [Hand.shape(at(0, 0.030, 0.045), Vector3(0.0105, 0.030, 0.07), 0.002)],
		"thumb_r": _wrap(-0.0030, -0.0060, 0.0165, 0.0230), "thumbs": {"r_cock": [at(-0.0060, 0.0240, -0.0440), at(-0.0080, 0.0470, -0.0480), at(-0.0010, 0.0660, -0.0350)], "r_back": [at(-0.0080, 0.0170, -0.0470), at(-0.0110, 0.0330, -0.0600), at(-0.0020, 0.0440, -0.0440)]},
		"hand_l": hold(at(-0.0260, -0.0460, 0.0150), Vector3(0.46, -0.30, -0.83), Vector3(-0.88, 0.0, -0.10), true),
		"shape_l": [Hand.shape(gc, PAD, 0.013, gb)], "over_right": true, "arms": [Vector3(0.165, -0.200, 0.215), Vector3(-0.165, -0.210, 0.200)],
		"thumb_l": [at(-0.0320, -0.0110, 0.0230), at(-0.0290, -0.0040, 0.0540), at(-0.0240, 0.0030, 0.0780)],
		"more_hands": {
			# round the cylinder (where it is when it's open), for pushing it out and shutting it
			"drum": [hold(at(-0.0600, 0.0170, 0.0580), Vector3(0.55, 0.25, -0.80), Vector3(-0.80, -0.55, -0.10), true, Vector3(0.0, -0.0200, -0.070)), [Hand.shape(at(-0.0342, 0.0260, 0.056), Vector3(0.0242, 0.0242, 0.027), 0.023)]],
			# the palm on the end of the rod
			"rod": [hold(at(-0.0370, 0.0240, 0.1500), Vector3(0.82, -0.48, 0.28), Vector3(-0.20, 0.20, -0.95), true, Vector3(0.0, -0.0210, -0.050)), [Hand.shape(at(0, 0.045, 0.165), Vector3(0.0145, 0.030, 0.070), 0.008)]],
			# round the loader from the left, the thumb on its near side; given as if the loader stood in the middle of nowhere
			"loader": [hold(Vector3(-0.0190, 0.0170, 0.0060), Vector3(0.80, 0.52, -0.30), Vector3(-0.55, 0.83, 0.05), true, Vector3(0.0, -0.0190, -0.0900)), [Hand.shape(Vector3(0, 0, 0.0055), Vector3(0.0222, 0.0222, 0.0100), 0.008), Hand.shape(Vector3(0, 0, -0.0250), Vector3(0.0215, 0.0215, 0.0250), 0.0200), Hand.shape(Vector3(0, 0, 0.0190), Vector3(0.0088, 0.0088, 0.0070), 0.004)]],
		},
	}
