extends RefCounted
## A Japanese snow monkey: thick grey-beige fur, a bare red face, clever hands. 0.5 m at the shoulder, 0.6 m sitting.
## st: speed, turn; sit (true / false; without it, it sits down by itself after standing a while), hold (true: a ring of
## keys in its right hand; it runs on three legs then), alert (true: up on its hind legs, looking).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const FUR := Color(0.68, 0.605, 0.50)
const PALE := Color(0.84, 0.78, 0.68)
const SHADE := Color(0.47, 0.405, 0.325)
const RED := Color(0.86, 0.40, 0.36)
const HAND := Color(0.47, 0.29, 0.25)
const GAIT := {"h": 0.36, "smax": 0.40, "lift": 0.055, "heel": 0.6, "fold": 0.6, "trot": 1.7, "gal": 3.2}
const FF := Vector3(0.105, 0.020, -0.185)
const HF := Vector3(0.095, 0.020, 0.120)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("snow_monkey", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "sit": 0.0, "ho": 0.0, "up": 0.0})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.375, 0.030), 0.10)
	r.bone("Hips", "Root", Vector3(0, 0.365, 0.140), 0.09)
	r.bone("Chest", "Root", Vector3(0, 0.390, -0.090), 0.09)
	r.bone("Neck", "Chest", Vector3(0, 0.435, -0.175), 0.06)
	r.bone("Head", "Neck", Vector3(0, 0.490, -0.222), 0.05)
	r.bone("Jaw", "Head", Vector3(0, 0.478, -0.270), 0.02)
	r.pair("Ear%s", "Head", Vector3(0.074, 0.512, -0.235), 0.01)
	r.pair("Lid%s", "Head", Vector3(0.022, 0.52, -0.31))
	r.bone("Tail1", "Hips", Vector3(0, 0.410, 0.235), 0.04)
	r.pair("LegF%s", "Chest", Vector3(0.092, 0.395, -0.130), 0.06)
	r.pair("ShinF%s", "LegF%s", Vector3(0.115, 0.225, -0.090), 0.04)
	r.pair("FootF%s", "ShinF%s", Vector3(0.105, 0.052, -0.135), 0.025)
	r.pair("ToeF%s", "FootF%s", FF, 0.02)
	r.pair("LegH%s", "Hips", Vector3(0.075, 0.345, 0.145), 0.07)
	r.pair("ShinH%s", "LegH%s", Vector3(0.112, 0.205, 0.040), 0.045)
	r.pair("FootH%s", "ShinH%s", Vector3(0.095, 0.052, 0.205), 0.025)
	r.pair("ToeH%s", "FootH%s", HF, 0.02)
	r.bone("Keys", "ToeFR", Vector3(0.105, 0.004, -0.200))
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# a round furry ball on short legs
	s.egg("Chest", Vector3(0, 0.385, -0.085), Vector3(0.112, 0.120, 0.125), 0.04)
	s.egg("Root", Vector3(0, 0.375, 0.040), Vector3(0.115, 0.118, 0.140), 0.06)
	s.egg("Hips", Vector3(0, 0.370, 0.145), Vector3(0.108, 0.112, 0.105), 0.06)
	s.egg2("LegF%s", Vector3(0.088, 0.370, -0.125), Vector3(0.050, 0.085, 0.060), 0.04)
	s.egg2("LegH%s", Vector3(0.082, 0.305, 0.120), Vector3(0.055, 0.090, 0.085), 0.04, Vector3(-0.5, 0, 0))
	s.tube("Neck", [Vector3(0, 0.405, -0.130), Vector3(0, 0.485, -0.215)], [0.090, 0.072], 0.05)
	# the head: a big ruff, a flat face, a short muzzle
	s.egg("Head", Vector3(0, 0.518, -0.235), Vector3(0.082, 0.078, 0.076), 0.03)
	s.egg2("Head", Vector3(0.050, 0.485, -0.240), Vector3(0.050, 0.062, 0.052), 0.03)
	s.egg("Head", Vector3(0, 0.507, -0.285), Vector3(0.046, 0.047, 0.030), 0.015)
	s.egg("Head", Vector3(0, 0.485, -0.312), Vector3(0.031, 0.025, 0.031), 0.016)
	s.tube("Head", [Vector3(-0.030, 0.534, -0.303), Vector3(0, 0.531, -0.310), Vector3(0.030, 0.534, -0.303)], [0.0085, 0.0095, 0.0085], 0.012)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 0.472, -0.275), Vector3(0, 0.4685, -0.316)], [0.026, 0.0185], 0.01)
	s.part = 0
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.092, 0.385, -0.125), Vector3(0.115, 0.225, -0.090), Vector3(0.105, 0.056, -0.132), Vector3(0.105, 0.026, -0.170)], [0.056, 0.044, 0.027, 0.0205], 0.03)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.075, 0.335, 0.140), Vector3(0.112, 0.205, 0.045), Vector3(0.095, 0.056, 0.198), Vector3(0.095, 0.026, 0.120)], [0.068, 0.050, 0.030, 0.0220], 0.03)
	s.tube("Tail1", [Vector3(0, 0.405, 0.225), Vector3(0, 0.415, 0.290)], [0.034, 0.020], 0.03)
	var nz := FastNoiseLite.new()
	nz.seed = 26
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 18.0, p.y * 18.0, p.z * 18.0)
		var c := FUR.lerp(SHADE, Kit.ss(-0.1, 0.5, w + 0.35 * maxf(n.y, 0.0)) * 0.65)
		c = c.lerp(PALE, 0.65 * Kit.ss(0.15, 0.7, -n.y))
		if p.z < -0.255 and p.y > 0.44:
			var e := Vector2(p.x / (0.0445 + 0.006 * Kit.ss(0.50, 0.53, p.y)), (p.y - 0.500) / 0.0475).length()
			var f := (1.0 - Kit.ss(0.90, 1.02, e + w * 0.05)) * Kit.ss(0.05, 0.35, -n.z)
			var red := RED.lerp(Color(0.91, 0.55, 0.49), Kit.ss(0.302, 0.335, -p.z) * 0.8)
			red = red.lerp(Color(0.72, 0.29, 0.27), (1.0 - Kit.ss(0.010, 0.022, Vector2(absf(p.x) - 0.021, p.y - 0.519).length())) * 0.65)
			c = c.lerp(PALE, Kit.ss(1.5, 1.1, e) * 0.5)
			c = c.lerp(red, f)
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.05, f))
		if p.z < -0.25 and p.y > 0.42:
			c = c.lerp(PALE, 0.5)
		if p.y < 0.050:
			c = c.lerp(HAND, 1.0 - Kit.ss(0.036, 0.048, p.y))
			return Color(c.r, c.g, c.b, Kit.ss(0.034, 0.050, p.y))
		# a bare red seat: every snow monkey has one
		if p.z > 0.20 and p.y < 0.40 and p.y > 0.28 and absf(p.x) < 0.050:
			c = c.lerp(RED, (1.0 - Kit.ss(0.026, 0.042, Vector2(p.x, p.y - 0.350).length())) * 0.8)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -0.19 and p.y > 0.43:
			return Vector3(p.x * 1.2, (p.y - 0.505) * 1.2, 0.045)
		if p.y < 0.26:
			return Vector3(signf(p.x) * 0.1, -1.0, 0.3)
		return Vector3(p.x * 4.0, -0.75, 0.8)
	s.ao = 0.035
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.108, 0.415, -0.355), Vector3(0.108, 0.610, -0.170))
	s.mesh(g, Kit.box(Vector3(-0.19, -0.006, -0.245), Vector3(0.19, 0.56, 0.325)), 0.0275, [Kit.box(Vector3(-0.12, 0.435, -0.5), Vector3(0.12, 0.8, -0.190))])
	s.mesh(g, head, 0.0125)
	s.mesh(g, Kit.box(Vector3(-0.034, 0.440, -0.340), Vector3(0.034, 0.505, -0.245)), 0.0115, [], 1)
	s.locks(g, 820, func(p: Vector3, n: Vector3) -> float:
		if p.z < -0.17 and p.y > 0.43:
			var e := Vector2(p.x / 0.0445, (p.y - 0.500) / 0.0475).length()
			return 0.0 if (e < 1.10 and p.z < -0.255) else 0.030
		if p.y < 0.055:
			return 0.0
		if p.y < 0.25:
			return 0.030
		return 0.044, 19, 0.30)
	# the face
	g.eyes(s, "Head", "Lid%s", Vector3(0.0260, 0.5195, -0.60), Vector3(0.0200, 0.5195, -0.29), 0.0098, Vector3(0.20, 0.0, -1.0), Color(0.80, 0.50, 0.16), Color(0.80, 0.42, 0.37), Color(0.24, 0.12, 0.06), 0.42, 0.55, 0.30)
	g.on("Head", 0.25)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.0050, 0.4975, -0.3370), Vector3(0.0032, 0.0026, 0.0026), Color(0.20, 0.05, 0.05), 6, 4, Vector3(0, 0, sx * 0.5))
	var line := []
	var rad := []
	for i in 9:
		var f := (i - 4) / 4.0
		line.append(s.hit(Vector3(f * 0.0250, 0.4745 + 0.0070 * f * f, -0.6), Vector3(0, 0, 1)) + Vector3(0, 0, -0.0003))
		rad.append(lerpf(0.0015, 0.0009, absf(f)))
	g.on("Head", 0.15).tube(line, rad, Color(0.36, 0.10, 0.10), 5)
	for sx: float in [-1.0, 1.0]:
		g.on("Ear" + ("L" if sx < 0.0 else "R"), 0.1)
		g.egg(Vector3(sx * 0.0845, 0.517, -0.238), Vector3(0.0065, 0.0190, 0.0140), Color(0.80, 0.42, 0.37), 10, 6, Vector3(0, sx * 0.5, sx * -0.15))
	# fingers and thumbs, toes
	for f: Array in [["ToeF", FF, 0.0090, 0.034], ["ToeH", HF, 0.0090, 0.036]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.2)
			var c: Vector3 = f[1]
			for i in 4:
				var q := i - 1.5
				var x := sx * c.x + q * float(f[2])
				var z := c.z + absf(q) * 0.0030
				g.tube([Vector3(x, 0.018, z + 0.006), Vector3(x + q * 0.0012, 0.0150, z - float(f[3]) * 0.55), Vector3(x + q * 0.0018, 0.0070, z - float(f[3]))], [0.0062, 0.0055, 0.0032], HAND, 6)
			g.tube([Vector3(sx * (c.x - 0.013), 0.018, c.z + 0.028), Vector3(sx * (c.x - 0.026), 0.012, c.z + 0.010)], [0.0066, 0.0040], HAND, 6)
	# the ring of keys
	var ring := Vector3(0.105, -0.040, -0.204)
	var brass := Color(1.0, 0.76, 0.20)
	var steel := Color(0.80, 0.82, 0.85)
	g.on("Keys", 0.75)
	for i in 14:
		var a0 := TAU * i / 14.0
		var a1 := TAU * (i + 1) / 14.0
		g.tube([ring + Vector3(cos(a0), sin(a0), 0) * 0.045, ring + Vector3(cos(a1), sin(a1), 0) * 0.045], [0.0042, 0.0042], steel, 5, Vector3.ZERO, 1.0, false)
	for i in 3:
		var an := (i - 1) * 0.55
		var d := Vector3(sin(an), -cos(an), 0)
		var sd := Vector3(cos(an), sin(an), 0)
		var o := ring + d * 0.045 + Vector3(0, 0, (i - 1) * 0.008)
		var col := brass if i != 1 else steel
		for j in 10:
			var a0 := TAU * j / 10.0
			var a1 := TAU * (j + 1) / 10.0
			g.tube([o + d * 0.013 + (d * cos(a0) + sd * sin(a0)) * 0.0150, o + d * 0.013 + (d * cos(a1) + sd * sin(a1)) * 0.0150], [0.0045, 0.0045], col, 4, Vector3.ZERO, 1.0, false)
		g.tube([o + d * 0.026, o + d * 0.092], [0.0052, 0.0052], col, 6)
		g.box(o + d * 0.084 + sd * 0.0105, Vector3(0.018, 0.0085, 0.0060), col, Vector3(0, 0, an), 0.1)
		g.box(o + d * 0.068 + sd * 0.0085, Vector3(0.014, 0.0080, 0.0060), col, Vector3(0, 0, an), 0.1)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 260.0, "hair": 0.60, "clump": 1.0})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 0.85)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var alert := bool(st.get("alert", false)) and mw < 0.2
	var want := bool(st.get("sit", float(a["still"]) > 2.0)) and mw < 0.2 and not alert
	var sit := Kit.ease_to(a["sit"], 1.0 if want else 0.0, dt, 4.0 if want else 7.0)
	a["sit"] = sit
	var up := Kit.ease_to(a["up"], 1.0 if alert else 0.0, dt, 5.0)
	a["up"] = up
	var ho := Kit.ease_to(a["ho"], 1.0 if bool(st.get("hold", false)) else 0.0, dt, 6.0)
	a["ho"] = ho
	var s2 := sit * sit * (3.0 - 2.0 * sit)
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var br := sin(t * (2.2 + 2.5 * mw) + sd)
	var bend: float = a["bend"]
	var bob := 0.006 * mw * (1.0 - trot) * -cos(2.0 * c) + 0.014 * trot * cos(2.0 * c - 2.2) + 0.040 * gal * cos(c + 1.2)
	ps.turn(0, 0.20 * gal * -cos(c - 0.9) + 1.00 * s2 + 1.12 * up, 0.0, -bend * 0.12 * mw + 0.03 * sin(c) * mw,
		Vector3(0, bob - 0.012 * mw - 0.165 * s2 + 0.055 * up + 0.0015 * br, 0.040 * s2 + 0.070 * up))
	ps.turn(r.id("Hips"), -0.20 * gal * sin(c) + 0.10 * s2 - 0.05 * up, 0.09 * sin(c) * mw * (1.0 - gal) - bend * 0.3, 0.05 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.16 * gal * sin(c) - 0.12 * s2 + 0.010 * br, -0.07 * sin(c) * mw * (1.0 - gal) + bend * 0.35, -0.04 * sin(c) * mw)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	# looks at what it's holding, then up again to see if anybody noticed
	var peek := ho * s2 * smoothstep(-0.1, 0.25, sin(t * 0.8 + sd))
	ps.turn(r.id("Neck"), 0.06 * mw - 0.45 * s2 - 0.50 * up + 0.03 * sin(2.0 * c + 0.7) * mw + lp * 0.4 - 0.15 * peek, (ly * 0.45) * (1.0 - peek) + bend * 0.4 - 0.10 * peek, 0.0)
	ps.turn(r.id("Head"), 0.06 * mw - 0.42 * s2 - 0.55 * up - 0.03 * sin(2.0 * c + 0.7) * mw + lp * 0.8 - 0.22 * peek, (ly * 0.65) * (1.0 - peek) - 0.12 * peek, 0.14 * sin(t * 0.53 + sd) * (1.0 - mw))
	var chat := maxf(0.0, sin(t * 0.6 + sd) - 0.75) * 4.0 * (1.0 - mw)
	ps.turn(r.id("Jaw"), -0.13 * chat * (0.5 + 0.5 * sin(t * 13.0)))
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		ps.turn(r.id("Ear" + side), 0.0, sg * 0.35 * fl, 0.0)
		ps.turn(r.id("Lid" + side), -1.05 * float(a["blink"]) - 0.12 * peek)
	ps.turn(r.id("Tail1"), -0.3 * mw - 0.2 * s2, 0.12 * sin(t * 1.9 + sd))
	var legs: Array = a["legs"]
	for k: int in [2, 3, 0, 1]:            # legs first: the hands may rest on the knees
		var sg := -1.0 if k % 2 == 0 else 1.0
		var l: PackedInt32Array = legs[k]
		var at := Vector3(0, a["fy"][k], a["fz"][k])
		var tip: float = a["fp"][k]
		if k >= 2:
			at += Vector3(sg * 0.030, 0, -0.215) * s2 + Vector3(sg * 0.010, 0, -0.030) * up
			Kit.plant(ps, l, at, tip + 0.10 * s2, 0.0 if at.y < 0.004 else 0.8, sg * 0.55 * s2)
			continue
		var p := r.at[l[3]] + at
		var q := Quaternion(Vector3.RIGHT, tip)
		# sitting: hands on its knees. Standing up: hands hang in front
		var knee := ps.p[(legs[k + 2] as PackedInt32Array)[1]]
		p = p.lerp(knee + Vector3(sg * -0.030, 0.012, -0.125), s2)
		q = q.slerp(Quaternion.from_euler(Vector3(-0.95, sg * 0.30, 0)), s2)
		p = p.lerp(Vector3(sg * 0.085, 0.300, -0.130), up)
		q = q.slerp(Quaternion.from_euler(Vector3(-1.2, sg * 0.2, 0)), up)
		if k == 1 and ho > 0.001:
			var lift := Vector3(0.085, 0.250, -0.275) if s2 < 0.5 and up < 0.5 else Vector3(0.080, 0.375, -0.245)
			lift = Vector3(0.085, 0.215 + bob, -0.290).lerp(Vector3(0.075, 0.360 + 0.012 * sin(t * 1.4), -0.235), maxf(s2, up))
			p = p.lerp(lift, ho)
			q = q.slerp(Quaternion.from_euler(Vector3(0.15, 0.35, -0.15)), ho)
		# elbows down and a little out when it sits or stands up; on all fours they bend as they were made
		Kit.hold(ps, l, p, q, Vector3(sg * 0.55, -0.8, 0.35) if maxf(s2, up) > 0.5 else Vector3.ZERO)
	# the keys hang straight down, and swing
	var kb := r.id("Keys")
	ps.spin(kb, ps.q[r.parent[kb]].inverse() * Quaternion.from_euler(Vector3(0.10 * sin(t * 4.1), 0.45, 0.16 * sin(t * 5.3) + 0.25 * sin(2.0 * c) * mw)))
	ps.scale(kb, Vector3.ONE * maxf(0.001, ho))
