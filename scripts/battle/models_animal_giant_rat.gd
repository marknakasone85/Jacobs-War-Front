extends RefCounted
## An African giant pouched rat, as big as a cat, in a small orange harness: the kind that really sniffs out land mines.
## Body 0.37 m, tail 0.42 m (dark, with a white end). st: speed (scurries), turn, sniff (true: nose down, working along the
## ground), alert (true: sits up on its hind legs: it has found something). Standing still, it stops and tests the air.

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const COAT := Color(0.47, 0.375, 0.285)
const BELLY := Color(0.91, 0.87, 0.80)
const PINK := Color(0.86, 0.62, 0.57)
const DARK := Color(0.19, 0.15, 0.125)
const GAIT := {"h": 0.088, "smax": 0.125, "lift": 0.022, "heel": 0.7, "fold": 0.8, "trot": 0.8, "gal": 1.8}
const FF := Vector3(0.033, 0.007, -0.084)
const HF := Vector3(0.046, 0.007, 0.062)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("giant_rat", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "up": 0.0, "sn": 0.0, "air": 0.0, "nt": 1.5})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.100, 0.015), 0.045)
	r.bone("Hips", "Root", Vector3(0, 0.104, 0.075), 0.04)
	r.bone("Chest", "Root", Vector3(0, 0.096, -0.050), 0.04)
	r.bone("Neck", "Chest", Vector3(0, 0.104, -0.100), 0.03)
	r.bone("Head", "Neck", Vector3(0, 0.116, -0.142), 0.02)
	r.bone("Nose", "Head", Vector3(0, 0.114, -0.215), 0.02)
	r.bone("Jaw", "Head", Vector3(0, 0.103, -0.175), 0.008)
	r.pair("Ear%s", "Head", Vector3(0.026, 0.142, -0.146), 0.01)
	r.pair("Lid%s", "Head", Vector3(0.026, 0.13, -0.19))
	r.bone("Tail1", "Hips", Vector3(0, 0.088, 0.145), 0.03)
	for i in 6:
		r.bone("Tail%d" % (i + 2), "Tail%d" % (i + 1), Vector3(0, [0.060, 0.034, 0.018, 0.012, 0.010, 0.009][i], 0.200 + i * 0.062), 0.03)
	r.pair("LegF%s", "Chest", Vector3(0.029, 0.082, -0.066), 0.02)
	r.pair("ShinF%s", "LegF%s", Vector3(0.036, 0.048, -0.046), 0.012)
	r.pair("FootF%s", "ShinF%s", Vector3(0.034, 0.018, -0.068), 0.008)
	r.pair("ToeF%s", "FootF%s", FF, 0.008)
	r.pair("LegH%s", "Hips", Vector3(0.036, 0.088, 0.080), 0.03)
	r.pair("ShinH%s", "LegH%s", Vector3(0.050, 0.050, 0.048), 0.015)
	r.pair("FootH%s", "ShinH%s", Vector3(0.047, 0.018, 0.100), 0.008)
	r.pair("ToeH%s", "FootH%s", HF, 0.008)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	s.egg("Chest", Vector3(0, 0.094, -0.055), Vector3(0.047, 0.050, 0.068), 0.02)
	s.egg("Root", Vector3(0, 0.103, 0.012), Vector3(0.055, 0.060, 0.078), 0.03)
	s.egg("Hips", Vector3(0, 0.103, 0.078), Vector3(0.060, 0.064, 0.070), 0.03)
	s.tube("Neck", [Vector3(0, 0.098, -0.085), Vector3(0, 0.114, -0.142)], [0.043, 0.036], 0.02)
	# a long pointed face with full cheeks
	s.egg("Head", Vector3(0, 0.1205, -0.166), Vector3(0.0335, 0.0320, 0.042), 0.014)
	s.egg2("Head", Vector3(0.0195, 0.1040, -0.172), Vector3(0.0215, 0.0235, 0.032), 0.012)
	s.tube(["Head", "Nose"], [Vector3(0, 0.1170, -0.190), Vector3(0, 0.1130, -0.222), Vector3(0, 0.1090, -0.252)], [0.0265, 0.0180, 0.0110], 0.012)
	s.egg2("Nose", Vector3(0.0065, 0.1035, -0.240), Vector3(0.0090, 0.0090, 0.0130), 0.006)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 0.0970, -0.180), Vector3(0, 0.0945, -0.228)], [0.0130, 0.0055], 0.004)
	s.part = 0
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.029, 0.082, -0.062), Vector3(0.036, 0.048, -0.046), Vector3(0.034, 0.020, -0.067), Vector3(0.033, 0.010, -0.082)], [0.023, 0.0145, 0.0085, 0.0085], 0.012)
	s.egg2("LegH%s", Vector3(0.038, 0.074, 0.072), Vector3(0.026, 0.044, 0.044), 0.015, Vector3(-0.35, 0, 0))
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.036, 0.085, 0.078), Vector3(0.050, 0.050, 0.050), Vector3(0.047, 0.020, 0.096), Vector3(0.046, 0.010, 0.064)], [0.034, 0.022, 0.0110, 0.0095], 0.012)
	s.egg("Hips", Vector3(0, 0.092, 0.140), Vector3(0.020, 0.020, 0.026), 0.02)
	var nz := FastNoiseLite.new()
	nz.seed = 6
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 45.0, p.y * 45.0, p.z * 45.0)
		var c := COAT.lerp(DARK, 0.45 * Kit.ss(0.125, 0.170, p.y) + 0.20 * w)
		var line := 0.083 if p.z > -0.10 else 0.1005
		var pale := 1.0 - Kit.ss(line - 0.004, line + 0.004, p.y + w * 0.006)
		if p.z > 0.05 and p.y > 0.028:
			pale *= 1.0 - Kit.ss(0.030, 0.040, absf(p.x))
		if p.y < 0.030:
			pale = 1.0
		c = c.lerp(BELLY, pale)
		if p.z < -0.17:
			# dark round the eyes, a pink nose
			c = c.lerp(DARK, (1.0 - Kit.ss(0.010, 0.020, Vector3(absf(p.x) - 0.026, p.y - 0.130, p.z + 0.190).length())) * 0.75)
			c = c.lerp(PINK, Kit.ss(0.240, 0.256, -p.z) * 0.8)
		if p.y < 0.016:
			c = c.lerp(PINK, 0.55)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -0.14:
			return Vector3(p.x * 6.0, (p.y - 0.11) * 8.0, 1.0)
		return Vector3(p.x * 3.0, -0.4, 1.0)
	s.ao = 0.018
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.055, 0.070, -0.270), Vector3(0.055, 0.170, -0.118))
	s.mesh(g, Kit.box(Vector3(-0.085, -0.004, -0.160), Vector3(0.085, 0.185, 0.175)), 0.0135, [Kit.box(Vector3(-0.1, 0.03, -0.4), Vector3(0.1, 0.3, -0.129))])
	s.mesh(g, head, 0.0078)
	s.mesh(g, Kit.box(Vector3(-0.020, 0.075, -0.240), Vector3(0.020, 0.115, -0.160)), 0.0062, [], 1)
	s.locks(g, 620, func(p: Vector3, n: Vector3) -> float:
		if p.y < 0.035 or p.z < -0.155:
			return 0.0
		return 0.020, 8, 0.22)
	# big thin ears
	for sx: float in [-1.0, 1.0]:
		g.on("Ear" + ("L" if sx < 0.0 else "R"), 0.15)
		var rot := Vector3(-0.15, sx * -0.55, sx * -0.42)
		var c := Vector3(sx * 0.0375, 0.1625, -0.1440)
		g.egg(c, Vector3(0.0215, 0.0270, 0.0036), Color(0.36, 0.27, 0.24), 14, 7, rot)
		g.egg(c + Vector3(0.0, -0.001, -0.0024), Vector3(0.0165, 0.0215, 0.0030), Color(0.76, 0.54, 0.49), 12, 6, rot)
	# nose, whiskers, teeth, black bead eyes
	g.on("Nose", 0.5).egg(Vector3(0, 0.1105, -0.2625), Vector3(0.0068, 0.0055, 0.0050), Color(0.90, 0.50, 0.50), 10, 6)
	for sx: float in [-1.0, 1.0]:
		g.on("Nose", 0.3).egg(Vector3(sx * 0.0034, 0.1092, -0.2666), Vector3(0.0014, 0.0012, 0.0008), Color(0.30, 0.08, 0.08), 5, 4)
		for i in 5:
			var p := Vector3(sx * 0.0125, 0.1075 - (i % 3) * 0.0025, -0.240 + i * 0.0035)
			var d := Vector3(sx * 1.0, 0.28 - i * 0.16, 0.10 + i * 0.13).normalized()
			g.tube([p, p + d * 0.034, p + d * 0.066 - Vector3(0, 0.008, 0)], [0.0007, 0.0006, 0.0002], Color(0.88, 0.85, 0.80), 3, Vector3.ZERO, 1.0, false)
		g.on("Nose", 0.4).box(Vector3(sx * 0.0019, 0.0955, -0.2475), Vector3(0.0034, 0.0085, 0.0024), Color(0.95, 0.83, 0.55), Vector3.ZERO, 0.2)
	g.eyes(s, "Head", "Lid%s", Vector3(0.20, 0.140, -0.240), Vector3(0.0, 0.1275, -0.186), 0.0088, Vector3(1.0, 0.12, -0.70), Color(0.10, 0.06, 0.05), Color(0.24, 0.17, 0.14), Color(0.05, 0.03, 0.03), 0.9, 0.80, 0.25)
	# the tail: dark, then white
	var tb := ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Tail7"]
	var dk := Color(0.27, 0.22, 0.20)
	var wh := Color(0.93, 0.87, 0.82)
	g.rope(tb, [Vector3(0, 0.092, 0.130), Vector3(0, 0.086, 0.150), Vector3(0, 0.060, 0.200), Vector3(0, 0.034, 0.262), Vector3(0, 0.018, 0.324), Vector3(0, 0.012, 0.386), Vector3(0, 0.010, 0.448), Vector3(0, 0.009, 0.510), Vector3(0, 0.008, 0.575)],
		[0.0165, 0.0135, 0.0112, 0.0098, 0.0086, 0.0074, 0.0060, 0.0046, 0.0012], [dk, dk, dk, dk, dk, wh, wh, wh, wh], 8, 0.2)
	# fingers and toes
	for f: Array in [["ToeF", FF, 4, 0.0056, 0.014], ["ToeH", HF, 5, 0.0052, 0.018]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.2)
			var c: Vector3 = f[1]
			var n: int = f[2]
			for i in n:
				var q := i - (n - 1) * 0.5
				var x := sx * c.x + q * float(f[3])
				var z := c.z - 0.002 + absf(q) * 0.0016
				g.tube([Vector3(x, 0.007, z), Vector3(x + q * 0.0010, 0.0065, z - float(f[4]) * 0.6), Vector3(x + q * 0.0018, 0.0025, z - float(f[4]))], [0.0034, 0.0027, 0.0010], PINK, 5)
	# the harness
	var web := Color(0.95, 0.40, 0.08)
	s.strap(g, Vector3(0, 0.102, -0.096), Vector3(0, -0.55, 1.0), 0.011, 0.0055, web, 24)
	s.strap(g, Vector3(0, 0.100, -0.006), Vector3(0, 0.0, 1.0), 0.011, 0.0070, web, 26)
	for i in 4:
		var z0 := -0.070 + i * 0.0160
		var z1 := z0 + 0.0165
		var p0 := s.hit(Vector3(0, 0.4, z0), Vector3.DOWN) + Vector3(0, 0.0065, 0)
		var p1 := s.hit(Vector3(0, 0.4, z1), Vector3.DOWN) + Vector3(0, 0.0065, 0)
		g.on("Chest" if i < 3 else "Root", 0.12).box((p0 + p1) * 0.5, Vector3(0.012, 0.003, p0.distance_to(p1) + 0.003), web, Vector3(asin((p0.y - p1.y) / p0.distance_to(p1)), 0, 0), 0.2)
	var top := s.hit(Vector3(0, 0.4, -0.022), Vector3.DOWN) + Vector3(0, 0.012, 0)
	g.on("Root", 0.75)
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		g.tube([top + Vector3(cos(a0), sin(a0), 0) * 0.0062, top + Vector3(cos(a1), sin(a1), 0) * 0.0062], [0.0013, 0.0013], Color(0.80, 0.81, 0.84), 4, Vector3.ZERO, 1.0, false)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 480.0, "hair": 0.62, "clump": 0.8})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 0.8)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var sp: float = a["sp"]
	var alert := bool(st.get("alert", false)) and sp < 0.3
	var up := Kit.ease_to(a["up"], 1.0 if alert else 0.0, dt, 6.0)
	a["up"] = up
	var sn := Kit.ease_to(a["sn"], 1.0 if bool(st.get("sniff", false)) and not alert else 0.0, dt, 5.0)
	a["sn"] = sn
	# stops, and tests the air with its nose up
	a["nt"] = float(a["nt"]) - dt
	if float(a["nt"]) < -2.2:
		a["nt"] = randf_range(0.8, 3.0)
	var air := Kit.ease_to(a["air"], 1.0 if (float(a["nt"]) < 0.0 and mw < 0.3 and sn < 0.3) else 0.0, dt, 6.0)
	a["air"] = air * (1.0 - up)
	air = a["air"]
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var br := sin(t * (5.0 + 4.0 * mw) + sd)
	var bend: float = a["bend"]
	var u2 := up * up * (3.0 - 2.0 * up)
	var bob := 0.004 * mw * cos(2.0 * c - 2.0) * (1.0 - gal) + 0.012 * gal * cos(c + 1.2)
	ps.turn(0, 1.12 * u2 + 0.10 * air - 0.06 * sn + 0.20 * gal * -cos(c - 0.9) + 0.02 * br * u2, 0.0, -bend * 0.15 * mw + 0.02 * sin(c) * mw,
		Vector3(0, bob - 0.004 * mw - 0.012 * sn + 0.030 * u2 + 0.0008 * br, 0.046 * u2))
	ps.turn(r.id("Hips"), -0.18 * gal * sin(c) - 0.12 * u2, 0.10 * sin(c) * mw * (1.0 - gal) - bend * 0.35, 0.05 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.16 * gal * sin(c) + 0.08 * u2 + 0.10 * air + 0.008 * br, -0.08 * sin(c) * mw * (1.0 - gal) + bend * 0.45, -0.04 * sin(c) * mw)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var side_sweep := 0.35 * sin(t * 2.4 + sd) * sn
	ps.turn(r.id("Neck"), -0.45 * u2 + 0.28 * air - 0.42 * sn + 0.04 * sin(2.0 * c + 0.8) * mw + lp * 0.3, ly * 0.4 + bend * 0.4 + side_sweep * 0.6, 0.0)
	var whiff := sin(t * 27.0) * (0.35 + 0.65 * smoothstep(-0.2, 0.3, sin(t * 2.1 + sd)))
	ps.turn(r.id("Head"), -0.62 * u2 + 0.32 * air - 0.12 * sn + lp * 0.7 + 0.012 * whiff * (1.0 - mw), ly * 0.6 + side_sweep * 0.6, 0.10 * sin(t * 0.6 + sd) * (1.0 - mw))
	ps.turn(r.id("Nose"), 0.07 * whiff * (1.0 - 0.5 * mw), 0.05 * sin(t * 19.0 + 1.0) * (1.0 - 0.5 * mw))
	ps.turn(r.id("Jaw"), 0.02 - 0.02 * whiff)
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		ps.turn(r.id("Ear" + side), 0.30 * gal - 0.12 * u2, sg * (0.25 * sin(t * 1.3 + sd + sx * 2.0) * (1.0 - mw)), sg * (0.20 * fl - 0.15 * mw * gg * 0.5))
		ps.turn(r.id("Lid" + side), -1.2 * float(a["blink"]))
	# the tail trails, swings to balance, and lies flat behind it when it sits up
	for i in 7:
		var f := i / 6.0
		var lift := (0.10 if i < 2 else 0.03) * mw * minf(gg, 1.5)
		var x := -lift - 0.02 * mw
		if i == 0:
			x += -1.12 * u2 + 0.05 * u2 - 0.10 * air
		elif i == 1:
			x += 0.30 * u2
		elif i == 2:
			x += 0.16 * u2
		elif i == 3:
			x += 0.10 * u2
		var y := (0.10 + 0.10 * f) * sin(t * 0.9 + sd - i * 0.7) * (1.0 - 0.6 * mw) + 0.12 * sin(c - i * 0.8) * mw - bend * 0.12
		ps.turn(r.id("Tail%d" % (i + 1)), x, y)
	var legs: Array = a["legs"]
	for k in 4:
		var at := Vector3(0, a["fy"][k], a["fz"][k]) * (1.0 - u2)
		var tip: float = float(a["fp"][k]) * (1.0 - u2)
		if k < 2:
			var sg := -1.0 if k == 0 else 1.0
			var rub := sin(t * 9.0) * smoothstep(0.3, 0.6, sin(t * 0.7 + sd)) * 0.006
			at += Vector3(-sg * 0.021, 0.150 + rub * sg, 0.040) * u2 + Vector3(0, 0.0, 0.004) * sn
			tip += -1.15 * u2
		else:
			at += Vector3((0.008 if k == 3 else -0.008), 0, -0.014) * u2
		Kit.plant(ps, legs[k], at, tip, 0.0 if at.y < 0.002 else 0.9)
