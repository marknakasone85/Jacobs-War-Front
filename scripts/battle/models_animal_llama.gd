extends RefCounted
## A llama: white wool with brown patches, a long neck, banana ears with red tassels, and a face that thinks it's better
## than you. 1.15 m at the shoulder, 1.8 m to the ears. st: speed, turn; cross (true: ears back, chin up: about to spit),
## spit (true: ears back, one quick jerk of the head every 1.4 s; the spit itself is the caller's: spat(m) is true in the
## one frame it should fly, mouth(m) is where from), graze (head down).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const WOOL := Color(0.94, 0.91, 0.85)
const BROWN := Color(0.47, 0.28, 0.16)
const DARK := Color(0.17, 0.12, 0.10)
const GAIT := {"h": 0.86, "smax": 0.78, "lift": 0.13, "heel": 0.65, "fold": 1.0, "trot": 2.4, "gal": 5.0, "duty": [0.64, 0.46, 0.32]}
const FF := Vector3(0.135, 0.055, -0.365)
const HF := Vector3(0.130, 0.055, 0.405)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("llama", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "cr": 0.0, "gz": 0.0, "sp_t": -1.0, "spat": false, "chew": 0.0})


static func spat(m: Node3D) -> bool:
	return bool((m.get_meta("an") as Dictionary).get("spat", false))


static func mouth(m: Node3D) -> Vector3:
	var a: Dictionary = m.get_meta("an")
	var ps: Kit.Pose = a["pose"]
	var h := ps.rig.id("Head")
	return m.global_transform * (ps.p[h] + ps.q[h] * Vector3(0, -0.03, -0.29))


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.98, 0.04), 0.22)
	r.bone("Hips", "Root", Vector3(0, 1.00, 0.32), 0.20)
	r.bone("Chest", "Root", Vector3(0, 0.98, -0.20), 0.20)
	r.bone("Neck", "Chest", Vector3(0, 1.05, -0.42), 0.13)
	r.bone("Neck2", "Neck", Vector3(0, 1.27, -0.545), 0.12)
	r.bone("Neck3", "Neck2", Vector3(0, 1.47, -0.595), 0.10)
	r.bone("Head", "Neck3", Vector3(0, 1.63, -0.625), 0.06)
	r.bone("Jaw", "Head", Vector3(0, 1.60, -0.68), 0.02)
	r.pair("Ear%s", "Head", Vector3(0.045, 1.715, -0.615), 0.02)
	r.pair("Lid%s", "Head", Vector3(0.06, 1.68, -0.70))
	r.bone("Tail1", "Hips", Vector3(0, 1.10, 0.56), 0.06)
	r.bone("Tail2", "Tail1", Vector3(0, 1.02, 0.66), 0.05)
	r.pair("LegF%s", "Chest", Vector3(0.125, 0.82, -0.335), 0.09)
	r.pair("ShinF%s", "LegF%s", Vector3(0.135, 0.43, -0.365), 0.04)
	r.pair("FootF%s", "ShinF%s", Vector3(0.135, 0.115, -0.345), 0.03)
	r.pair("ToeF%s", "FootF%s", FF, 0.03)
	r.pair("LegH%s", "Hips", Vector3(0.115, 0.95, 0.34), 0.11)
	r.pair("ShinH%s", "LegH%s", Vector3(0.130, 0.68, 0.255), 0.07)
	r.pair("FootH%s", "ShinH%s", Vector3(0.130, 0.43, 0.435), 0.035)
	r.pair("ToeH%s", "FootH%s", HF, 0.03)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# a round woolly barrel, high behind
	s.egg("Chest", Vector3(0, 0.955, -0.20), Vector3(0.235, 0.265, 0.29), 0.08)
	s.egg("Root", Vector3(0, 0.970, 0.06), Vector3(0.245, 0.260, 0.34), 0.15)
	s.egg("Hips", Vector3(0, 0.995, 0.32), Vector3(0.220, 0.245, 0.26), 0.15)
	s.egg("Chest", Vector3(0, 0.92, -0.40), Vector3(0.14, 0.20, 0.12), 0.10)
	s.egg2("LegF%s", Vector3(0.125, 0.86, -0.31), Vector3(0.085, 0.17, 0.12), 0.06)
	s.egg2("LegH%s", Vector3(0.125, 0.82, 0.31), Vector3(0.105, 0.20, 0.17), 0.08)
	s.tube(["Neck", "Neck2", "Neck3"], [Vector3(0, 0.98, -0.34), Vector3(0, 1.27, -0.535), Vector3(0, 1.47, -0.59), Vector3(0, 1.635, -0.62)], [0.195, 0.128, 0.108, 0.086], 0.12)
	# a narrow face, a long nose, a split lip
	s.egg("Head", Vector3(0, 1.670, -0.655), Vector3(0.078, 0.076, 0.098), 0.035)
	s.egg("Head", Vector3(0, 1.725, -0.625), Vector3(0.060, 0.042, 0.055), 0.03)
	s.tube("Head", [Vector3(0, 1.665, -0.70), Vector3(0, 1.638, -0.855)], [0.056, 0.037], 0.03, Vector3(0.92, 1, 1))
	s.egg2("Head", Vector3(0.017, 1.622, -0.868), Vector3(0.020, 0.026, 0.028), 0.012)
	s.egg2("Head", Vector3(0.050, 1.706, -0.692), Vector3(0.022, 0.016, 0.030), 0.018)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 1.628, -0.690), Vector3(0, 1.605, -0.850)], [0.029, 0.021], 0.012)
	s.part = 0
	s.tube2("Ear%s", [Vector3(0.042, 1.725, -0.615), Vector3(0.072, 1.80, -0.612), Vector3(0.078, 1.865, -0.622), Vector3(0.056, 1.915, -0.640)], [0.024, 0.030, 0.024, 0.006], 0.012, Vector3(0.75, 1, 0.8))
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.125, 0.82, -0.325), Vector3(0.135, 0.43, -0.360), Vector3(0.135, 0.12, -0.345), Vector3(0.135, 0.05, -0.360)], [0.085, 0.050, 0.036, 0.040], 0.05)
	s.egg2("ShinF%s", Vector3(0.135, 0.425, -0.368), Vector3(0.050, 0.060, 0.050), 0.02)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.115, 0.92, 0.33), Vector3(0.130, 0.68, 0.265), Vector3(0.130, 0.43, 0.43), Vector3(0.130, 0.06, 0.402)], [0.125, 0.088, 0.047, 0.037], 0.05)
	for f: Array in [["ToeF%s", FF], ["ToeH%s", HF]]:
		var c: Vector3 = f[1]
		for q: float in [-0.019, 0.019]:
			s.egg2(f[0], Vector3(c.x + q, 0.034, c.z - 0.026), Vector3(0.022, 0.036, 0.050), 0.008)
	s.tube(["Tail1", "Tail2"], [Vector3(0, 1.10, 0.54), Vector3(0, 1.03, 0.65), Vector3(0, 0.90, 0.68)], [0.06, 0.065, 0.02], 0.05)
	var nz := FastNoiseLite.new()
	nz.seed = 21
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 6.0, p.y * 6.0, p.z * 6.0)
		var ax := absf(p.x)
		var b := 0.0
		var d := 0.0
		if p.y > 1.52 and p.z < -0.52:
			# white face and nose, brown round the eyes, cheeks and ears
			b = Kit.ss(0.020, 0.034, ax + w * 0.006) * (1.0 - Kit.ss(0.735, 0.775, -p.z)) * Kit.ss(1.615, 1.64, p.y)
			b = maxf(b, Kit.ss(1.745, 1.765, p.y))
			d = Kit.ss(0.855, 0.885, -p.z) * 0.75
			d = maxf(d, Kit.ss(1.86, 1.91, p.y) * 0.5)
			if s.making == 1 and n.y > 0.35:
				return Color(0.45, 0.17, 0.17, 0.0)
		elif p.y > 0.62:
			# a big brown blanket over the back, a brown band on the neck
			var bk := Kit.ss(0.90, 0.94, p.y + 0.10 * w + 0.05 * sin(p.z * 7.0)) * Kit.ss(-0.27, -0.23, p.z + 0.08 * w) * (1.0 - Kit.ss(0.44, 0.48, p.z + 0.06 * w))
			b = bk
			if p.z < -0.38:
				b = maxf(b, Kit.ss(1.20, 1.23, p.y + 0.05 * w) * (1.0 - Kit.ss(1.36, 1.39, p.y + 0.06 * w)))
		else:
			b = Kit.ss(0.36, 0.40, p.y + 0.05 * w) * (1.0 - Kit.ss(0.50, 0.54, p.y + 0.05 * w)) * 0.85
			d = (1.0 - Kit.ss(0.030, 0.045, p.y)) * 0.9
		var c := WOOL.lerp(BROWN, b).lerp(DARK, d)
		var j := nz.get_noise_3d(p.x * 26.0, p.y * 26.0, p.z * 26.0) * 0.07
		return Color(c.r + j, c.g + j, c.b + j, 1.0 if p.z > -0.70 or p.y < 1.4 else 0.6)
	s.flow = func(p: Vector3) -> Vector3:
		if p.y > 1.58 and p.z < -0.60:
			return Vector3(p.x * 2.0, (p.y - 1.66) * 3.0, 1.0)
		return Vector3(p.x * 1.0, -1.0, 0.35)
	s.ao = 0.075
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.15, 1.52, -0.93), Vector3(0.15, 1.95, -0.50))
	s.mesh(g, Kit.box(Vector3(-0.34, -0.02, -0.76), Vector3(0.34, 1.64, 0.80)), 0.066, [head.grow(-0.035), Kit.box(Vector3(-0.4, -0.3, -0.5), Vector3(0.4, 0.70, -0.24)), Kit.box(Vector3(-0.4, -0.3, 0.18), Vector3(0.4, 0.66, 0.52))])
	s.mesh(g, head, 0.0200)
	s.mesh(g, Kit.box(Vector3(-0.05, 1.56, -0.89), Vector3(0.05, 1.68, -0.62)), 0.0165, [], 1)
	for sx: float in [-1.0, 1.0]:
		s.mesh(g, Kit.box(Vector3(sx * 0.133 - 0.10, -0.01, -0.47), Vector3(sx * 0.133 + 0.10, 0.76, -0.26)), 0.037)
		s.mesh(g, Kit.box(Vector3(sx * 0.133 - 0.11, -0.01, 0.17), Vector3(sx * 0.133 + 0.11, 0.72, 0.54)), 0.039)
	s.locks(g, 480, func(p: Vector3, n: Vector3) -> float:
		if p.y > 1.57:
			return 0.045 if p.y > 1.70 and p.y < 1.775 and p.z > -0.69 and absf(p.x) < 0.055 else 0.0
		if p.y < 0.56:
			return 0.0
		if n.y < -0.3:
			return 0.085
		return 0.066, 11, 0.38)
	# the face
	g.on("Head", 0.35).egg(Vector3(0, 1.650, -0.889), Vector3(0.019, 0.013, 0.010), Color(0.16, 0.11, 0.10), 10, 5)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.013, 1.650, -0.8955), Vector3(0.0065, 0.0045, 0.003), Color(0.02, 0.01, 0.01), 6, 4)
	# half-shut lids: that's the haughty look
	g.eyes(s, "Head", "Lid%s", Vector3(0.40, 1.696, -1.0), Vector3(0.0, 1.688, -0.62), 0.0240, Vector3(0.95, 0.0, -0.75), Color(0.30, 0.17, 0.09), Color(0.30, 0.18, 0.11), Color(0.10, 0.07, 0.06), 0.62, 0.40, 0.45)
	for sx: float in [-1.0, 1.0]:
		var e := r.at[r.id("Lid" + ("L" if sx < 0.0 else "R"))]
		g.on("Lid" + ("L" if sx < 0.0 else "R"), 0.1)
		var fw := Vector3(sx * 0.95, 0, -0.75).normalized()
		var sd := Vector3(sx * 0.75, 0, 0.95).normalized()
		for i in 5:
			var q := (i - 2) * 0.42
			var o := (fw * cos(q) + sd * sin(q))
			var p := e + o * 0.0265 + Vector3(0, 0.010, 0)
			g.tube([p, p + o * 0.014 + Vector3(0, 0.002, 0), p + o * 0.023 + Vector3(0, 0.009, 0)], [0.0022, 0.0016, 0.0004], Color(0.05, 0.03, 0.03), 4)
	g.on("Jaw", 0.3)
	for i in 4:
		g.egg(Vector3((i - 1.5) * 0.008, 1.613, -0.862), Vector3(0.004, 0.010, 0.004), Color(0.93, 0.88, 0.72), 5, 4)
	# a woven halter
	var red := Color(0.75, 0.13, 0.10)
	var gold := Color(0.92, 0.66, 0.16)
	s.strap(g, Vector3(0, 1.640, -0.780), Vector3(0, 0.10, 1.0), 0.018, 0.005, red, 16, Vector2(0, TAU), Vector3.UP, "Head")
	for sx: float in [-1.0, 1.0]:
		g.on("Head", 0.1)
		var pts := []
		for i in 5:
			var f := i / 4.0
			var q := Vector3(0, lerpf(1.640, 1.655, f), lerpf(-0.782, -0.600, f))
			pts.append(s.hit(q + Vector3(sx * 0.4, 0, 0), Vector3(-sx, 0, 0)) + Vector3(sx * 0.004, 0, 0))
		g.tube(pts, [0.007, 0.007, 0.007, 0.007, 0.007], red, 5, Vector3(1, 0, 0), 0.5)
		# tassels in the ears
		var en := "Ear" + ("L" if sx < 0.0 else "R")
		g.on(en, 0.05)
		var q := Vector3(sx * 0.088, 1.80, -0.622)
		g.egg(q, Vector3(0.013, 0.013, 0.013), gold, 8, 5)
		for i in 7:
			var an := TAU * i / 7.0
			g.tube([q, q + Vector3(cos(an) * 0.011 + sx * 0.006, -0.028, sin(an) * 0.011), q + Vector3(cos(an) * 0.016 + sx * 0.008, -0.070, sin(an) * 0.016)], [0.006, 0.0065, 0.003], red if i % 2 == 0 else gold, 4)
	# toenails
	for f: Array in [["ToeF", FF], ["ToeH", HF]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.35)
			var c: Vector3 = f[1]
			for q: float in [-0.019, 0.019]:
				g.egg(Vector3(sx * c.x + q, 0.022, c.z - 0.068), Vector3(0.014, 0.020, 0.016), Color(0.13, 0.10, 0.09), 6, 4)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 110.0, "hair": 0.55, "clump": 1.1})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 0.95)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var spit := bool(st.get("spit", false))
	var cr := Kit.ease_to(a["cr"], 1.0 if spit or bool(st.get("cross", false)) or float(st.get("alarm", 0.0)) > 0.5 else 0.0, dt, 7.0)
	a["cr"] = cr
	var gz := Kit.ease_to(a["gz"], 1.0 if bool(st.get("graze", false)) and mw < 0.3 else 0.0, dt, 2.5)
	a["gz"] = gz
	# one spit: draw back, jerk forward, up again. Once begun it's finished
	var was: float = a["sp_t"]
	var now := was
	if was >= 0.0:
		now += dt
		if now > 1.4:
			now = 0.0 if spit else -1.0
	elif spit:
		now = 0.0
	a["sp_t"] = now
	a["spat"] = was >= 0.0 and was < 0.40 and now >= 0.40
	var back := Kit.ss(0.0, 0.26, now) * (1.0 - Kit.ss(0.33, 0.42, now))
	var jerk := Kit.ss(0.33, 0.42, now) * (1.0 - Kit.ss(0.48, 0.85, now))
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var walk := mw * (1.0 - trot) * (1.0 - gal)
	var br := sin(t * (1.7 + 2.0 * mw) + sd)
	var bend: float = a["bend"]
	var bob := -0.014 * walk * cos(2.0 * c) + 0.030 * trot * cos(2.0 * c - 2.2) + 0.06 * gal * cos(c + 1.2)
	ps.turn(0, 0.11 * gal * -cos(c - 0.9) + 0.01 * mw * sin(2.0 * c), 0.0, -bend * 0.08 * mw + 0.015 * sin(c) * mw, Vector3(0, bob - 0.02 * mw + 0.004 * br, 0))
	ps.turn(r.id("Hips"), -0.08 * gal * sin(c), 0.05 * sin(c) * mw * (1.0 - gal) - bend * 0.2, 0.03 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.06 * gal * sin(c) + 0.004 * br, -0.04 * sin(c) * mw * (1.0 - gal) + bend * 0.25, -0.02 * sin(c) * mw)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var nod := sin(2.0 * c + 0.9)
	ps.turn(r.id("Neck"), -0.14 * mw - 0.12 * gal + 0.045 * nod * mw - 1.30 * gz + 0.10 * cr + 0.22 * back - 0.42 * jerk + 0.02 * sin(t * 0.7 + sd), ly * 0.25 + bend * 0.3, 0.0)
	ps.turn(r.id("Neck2"), -0.05 * mw + 0.02 * nod * mw - 0.55 * gz + 0.06 * cr + 0.24 * back - 0.30 * jerk, ly * 0.35 + bend * 0.3, 0.0)
	ps.turn(r.id("Neck3"), 0.05 * mw - 0.02 * nod * mw + 0.1 * gz + 0.04 * cr + 0.10 * back - 0.12 * jerk, ly * 0.35 + bend * 0.2, 0.0)
	# chin up: it looks down its nose at you
	ps.turn(r.id("Head"), 0.12 + 0.10 * mw - 0.05 * nod * mw + 0.7 * gz + 0.16 * cr + 0.16 * back + 0.36 * jerk + lp * 0.7, ly * 0.45, 0.06 * sin(t * 0.37 + sd * 2.0) * (1.0 - mw))
	# chewing: round and round, sideways
	var chew := smoothstep(-0.3, 0.1, sin(t * 0.43 + sd)) * (1.0 - cr) * (1.0 - 0.7 * mw)
	ps.turn(r.id("Jaw"), -0.06 * chew * (1.0 + sin(t * 7.5)) - 0.30 * jerk, 0.09 * chew * cos(t * 7.5))
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		var turn := sin(t * 0.8 + sd + sx * 2.1) * 0.25 * (1.0 - cr)
		ps.turn(r.id("Ear" + side), 1.15 * cr + 0.25 * gal + 0.05 * nod * mw, turn, sg * (-0.10 - 0.25 * cr + 0.30 * fl) + 0.06 * sin(c) * mw)
		ps.turn(r.id("Lid" + side), -0.95 * float(a["blink"]) - 0.12 * cr + 0.10 * gal)
	ps.turn(r.id("Tail1"), -0.25 * trot - 0.5 * gal - 0.3 * cr, 0.22 * sin(t * 2.6 + sd) * (1.0 - 0.6 * mw))
	ps.turn(r.id("Tail2"), -0.10 * mw, 0.25 * sin(t * 2.6 + sd - 0.7))
	var legs: Array = a["legs"]
	for k in 4:
		var y: float = a["fy"][k]
		Kit.plant(ps, legs[k], Vector3(0, y, a["fz"][k]), a["fp"][k], 0.0 if y < 0.01 else 0.9)
