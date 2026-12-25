extends RefCounted
## A polar bear: huge, yellowish white, a long neck and a small flat head, paws like dinner plates. About 1.4 m at the back.
## st: speed, turn; roar (true: rises on its hind legs a little, mouth wide open; false: comes down again).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const COAT := Color(0.93, 0.895, 0.80)
const SHADE := Color(0.84, 0.74, 0.55)
const BLACK := Color(0.05, 0.045, 0.045)
const GAIT := {"h": 1.0, "smax": 0.95, "lift": 0.15, "heel": 0.5, "fold": 0.6, "trot": 2.8, "gal": 5.2, "duty": [0.68, 0.5, 0.36]}
const FF := Vector3(0.27, 0.055, -0.60)
const HF := Vector3(0.26, 0.055, 0.50)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("polar_bear", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "ro": 0.0})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.98, 0.05), 0.30)
	r.bone("Hips", "Root", Vector3(0, 1.02, 0.45), 0.28)
	r.bone("Chest", "Root", Vector3(0, 0.96, -0.32), 0.28)
	r.bone("Neck", "Chest", Vector3(0, 1.06, -0.70), 0.20)
	r.bone("Neck2", "Neck", Vector3(0, 1.14, -0.97), 0.16)
	r.bone("Head", "Neck2", Vector3(0, 1.21, -1.18), 0.08)
	r.bone("Jaw", "Head", Vector3(0, 1.165, -1.26), 0.03)
	r.pair("Ear%s", "Head", Vector3(0.098, 1.325, -1.19), 0.03)
	r.pair("Lid%s", "Head", Vector3(0.06, 1.27, -1.38))
	r.bone("Tail1", "Hips", Vector3(0, 1.06, 0.84), 0.06)
	r.pair("LegF%s", "Chest", Vector3(0.23, 0.94, -0.52), 0.16)
	r.pair("ShinF%s", "LegF%s", Vector3(0.28, 0.60, -0.42), 0.10)
	r.pair("FootF%s", "ShinF%s", Vector3(0.27, 0.19, -0.50), 0.07)
	r.pair("ToeF%s", "FootF%s", FF, 0.06)
	r.pair("LegH%s", "Hips", Vector3(0.20, 0.98, 0.48), 0.18)
	r.pair("ShinH%s", "LegH%s", Vector3(0.27, 0.58, 0.34), 0.12)
	r.pair("FootH%s", "ShinH%s", Vector3(0.26, 0.17, 0.64), 0.07)
	r.pair("ToeH%s", "FootH%s", HF, 0.06)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	s.egg("Chest", Vector3(0, 0.93, -0.36), Vector3(0.31, 0.36, 0.42), 0.1)
	s.egg("Root", Vector3(0, 0.93, 0.08), Vector3(0.35, 0.37, 0.50), 0.2)
	s.egg("Hips", Vector3(0, 1.02, 0.48), Vector3(0.33, 0.35, 0.38), 0.2)
	s.egg2("LegF%s", Vector3(0.19, 0.95, -0.50), Vector3(0.14, 0.29, 0.22), 0.12)
	s.egg2("LegH%s", Vector3(0.21, 0.80, 0.48), Vector3(0.16, 0.31, 0.27), 0.12)
	s.tube(["Neck", "Neck2"], [Vector3(0, 1.00, -0.58), Vector3(0, 1.12, -0.94), Vector3(0, 1.20, -1.17)], [0.29, 0.205, 0.150], 0.14, Vector3(0.92, 1, 1))
	# a long, flat head
	s.egg("Head", Vector3(0, 1.230, -1.25), Vector3(0.128, 0.112, 0.17), 0.07)
	s.egg2("Head", Vector3(0.066, 1.185, -1.26), Vector3(0.068, 0.078, 0.11), 0.05)
	s.tube("Head", [Vector3(0, 1.215, -1.36), Vector3(0, 1.190, -1.55)], [0.083, 0.062], 0.06, Vector3(0.98, 0.95, 1))
	s.egg2("Head", Vector3(0.030, 1.165, -1.535), Vector3(0.036, 0.042, 0.07), 0.03)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 1.145, -1.22), Vector3(0, 1.128, -1.495)], [0.066, 0.036], 0.016)
	s.part = 0
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.23, 0.92, -0.50), Vector3(0.28, 0.60, -0.42), Vector3(0.27, 0.20, -0.50), Vector3(0.27, 0.09, -0.54)], [0.175, 0.135, 0.110, 0.105], 0.09)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.20, 0.95, 0.48), Vector3(0.27, 0.58, 0.35), Vector3(0.26, 0.19, 0.62), Vector3(0.26, 0.09, 0.53)], [0.20, 0.155, 0.110, 0.105], 0.09)
	s.paw("ToeF%s", FF, Vector3(0.125, 0.058, 0.13), 5, 0.048, Vector3(0.029, 0.042, 0.052), 0.11, 0.04)
	s.paw("ToeH%s", HF, Vector3(0.115, 0.058, 0.15), 5, 0.044, Vector3(0.027, 0.040, 0.050), 0.125, 0.04)
	s.egg("Tail1", Vector3(0, 0.99, 0.86), Vector3(0.055, 0.10, 0.055), 0.05)
	var nz := FastNoiseLite.new()
	nz.seed = 9
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 2.5, p.y * 2.5, p.z * 2.5)
		var y := Kit.ss(-0.1, 0.5, w + 0.25 * (1.0 - Kit.ss(0.2, 0.7, p.y)) + (0.35 if n.y < -0.4 else 0.0))
		var c := COAT.lerp(SHADE, y * 0.55)
		if p.z < -1.2 and p.y > 1.0:
			var ax := absf(p.x)
			c = COAT.lerp(SHADE, 0.10)
			# thin dark skin round the eyes and along the lips, black at the nose
			c = c.lerp(BLACK, (1.0 - Kit.ss(0.017, 0.030, Vector3(ax - 0.066, p.y - 1.268, p.z + 1.385).length())) * 0.8)
			c = c.lerp(Color(0.13, 0.10, 0.10), (1.0 - Kit.ss(0.004, 0.012, absf(p.y - 1.137 - (p.z + 1.4) * 0.05))) * Kit.ss(1.33, 1.40, -p.z) * 0.85)
			c = c.lerp(Color(0.30, 0.27, 0.25), Kit.ss(1.555, 1.61, -p.z) * 0.7)
			if s.making == 1 and n.y > 0.30:
				return Color(0.55, 0.20, 0.22, 0.0)      # inside the mouth, on the jaw
			return Color(c.r, c.g, c.b, 0.75)
		var j := nz.get_noise_3d(p.x * 16.0, p.y * 16.0, p.z * 16.0) * 0.04
		return Color(c.r + j, c.g + j, c.b + j, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -1.18:
			return Vector3(p.x * 3.0, (p.y - 1.2) * 2.0, 1.0)
		if p.y < 0.62:
			return Vector3(0, -1.0, 0.2)
		return Vector3(p.x * 1.2, -0.6, 1.0)
	s.ao = 0.11
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.24, 1.0, -1.68), Vector3(0.24, 1.46, -1.10))
	var cover: Array = [head.grow(-0.06)]
	var feet: Array = []
	for f: Vector3 in [FF, HF]:
		for sx: float in [-1.0, 1.0]:
			feet.append(Kit.box(Vector3(sx * f.x - 0.16, -0.02, f.z - 0.22), Vector3(sx * f.x + 0.16, 0.20, f.z + 0.19)))
			cover.append(Kit.box(Vector3(sx * f.x - 0.30, -0.3, f.z - 0.4), Vector3(sx * f.x + 0.30, 0.135, f.z + 0.4)))
	s.mesh(g, Kit.box(Vector3(-0.52, -0.05, -1.30), Vector3(0.52, 1.50, 1.05)), 0.096, cover)
	s.mesh(g, head, 0.035)
	s.mesh(g, Kit.box(Vector3(-0.10, 1.03, -1.58), Vector3(0.10, 1.26, -1.12)), 0.030, [], 1)
	for sx: float in [-1.0, 1.0]:
		g.on("Ear" + ("L" if sx < 0.0 else "R"), 0.04)
		g.egg(Vector3(sx * 0.108, 1.342, -1.19), Vector3(0.046, 0.050, 0.024), Color(COAT.r, COAT.g, COAT.b, 0.9), 12, 7, Vector3(0, sx * -0.25, sx * -0.35))
		g.egg(Vector3(sx * 0.110, 1.344, -1.207), Vector3(0.028, 0.032, 0.014), Color(0.46, 0.38, 0.33, 0.5), 10, 6, Vector3(0, sx * -0.25, sx * -0.35))
	for b: AABB in feet:
		s.mesh(g, b, 0.040)
	s.locks(g, 500, func(p: Vector3, n: Vector3) -> float:
		if p.y < 0.17 or p.z < -1.27:
			return 0.0
		if p.y < 0.6:
			return 0.075 if n.z > 0.2 else 0.045
		if n.y < -0.2:
			return 0.11
		return 0.07, 5, 0.22)
	g.on("Head", 0.8).egg(Vector3(0, 1.205, -1.602), Vector3(0.036, 0.027, 0.022), BLACK, 12, 7)
	g.on("Head", 0.3)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.016, 1.200, -1.6195), Vector3(0.008, 0.007, 0.005), Color(0.0, 0.0, 0.0), 6, 4)
	g.eyes(s, "Head", "Lid%s", Vector3(0.30, 1.268, -1.80), Vector3(0.045, 1.262, -1.36), 0.0185, Vector3(0.62, 0.02, -1.0), Color(0.24, 0.13, 0.06), Color(0.12, 0.10, 0.09), Color(0.10, 0.07, 0.06), 0.62, 0.62, 0.5)
	# the mouth: seen when it roars
	g.on("Jaw", 0.45).egg(Vector3(0, 1.146, -1.38), Vector3(0.038, 0.012, 0.11), Color(0.36, 0.13, 0.15), 10, 5)
	g.on("Jaw", 0.5).tube([Vector3(0, 1.200, -1.28), Vector3(0, 1.193, -1.38), Vector3(0, 1.176, -1.465)], [0.024, 0.029, 0.016], Color(0.66, 0.34, 0.42), 8, Vector3.UP, 0.4)
	g.on("Head", 0.45).egg(Vector3(0, 1.142, -1.42), Vector3(0.040, 0.012, 0.12), Color(0.48, 0.17, 0.19), 10, 5)
	var tooth := Color(0.96, 0.93, 0.84)
	for sx: float in [-1.0, 1.0]:
		g.on("Head", 0.6).tube([Vector3(sx * 0.034, 1.146, -1.545), Vector3(sx * 0.034, 1.112, -1.548)], [0.0085, 0.001], tooth, 6)
		g.on("Jaw", 0.6).tube([Vector3(sx * 0.024, 1.138, -1.500), Vector3(sx * 0.026, 1.178, -1.508)], [0.0075, 0.001], tooth, 6)
		for i in 3:
			g.on("Head", 0.6).egg(Vector3(sx * (0.007 + i * 0.008), 1.135, -1.568 + i * 0.004), Vector3(0.004, 0.009, 0.004), tooth, 5, 4)
			g.on("Jaw", 0.6).egg(Vector3(sx * (0.006 + i * 0.006), 1.153, -1.515 + i * 0.003), Vector3(0.003, 0.008, 0.003), tooth, 5, 4)
	g.claws("ToeF%s", FF, 5, 0.048, Vector3(0.029, 0.042, 0.052), 0.11, 0.055, 0.011, Color(0.10, 0.09, 0.08))
	g.claws("ToeH%s", HF, 5, 0.044, Vector3(0.027, 0.040, 0.050), 0.125, 0.045, 0.010, Color(0.10, 0.09, 0.08))
	s.free()
	return [r, g.commit(), Kit.material({"strand": 85.0, "hair": 0.42, "clump": 0.9})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 0.6)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var ro := Kit.ease_to(a["ro"], 1.0 if bool(st.get("roar", false)) else 0.0, dt, 4.5)
	a["ro"] = ro
	var up := ro * ro * (3.0 - 2.0 * ro) * (1.0 - 0.7 * mw)
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var walk := mw * (1.0 - trot) * (1.0 - gal)
	var br := sin(t * (1.5 + 2.0 * mw) + sd)
	var bend: float = a["bend"]
	var bob := -0.020 * walk * cos(2.0 * c) + 0.035 * trot * cos(2.0 * c - 2.2) + 0.085 * gal * cos(c + 1.2)
	ps.turn(0, 0.14 * gal * -cos(c - 0.9) + 0.42 * up, 0.0, -bend * 0.08 * mw + 0.035 * sin(c) * walk,
		Vector3(0.02 * sin(c) * walk, bob - 0.03 * mw + 0.006 * br + 0.06 * up, 0.10 * up))
	ps.turn(r.id("Hips"), -0.12 * gal * sin(c) - 0.20 * up, 0.07 * sin(c) * (walk + trot) - bend * 0.25, 0.05 * sin(c) * walk)
	ps.turn(r.id("Chest"), 0.10 * gal * sin(c) + 0.10 * up + 0.006 * br, -0.06 * sin(c) * (walk + trot) + bend * 0.35, -0.045 * sin(c) * walk)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var shake := up * 0.09 * sin(t * 7.0)
	# the head swings low and slow when it walks
	ps.turn(r.id("Neck"), -0.16 * mw + 0.05 * walk * sin(2.0 * c + 0.6) - 0.10 * up + lp * 0.4, ly * 0.35 + 0.05 * sin(c + 0.6) * walk + bend * 0.4 + shake * 0.5, 0.0)
	ps.turn(r.id("Neck2"), -0.04 * mw - 0.26 * up + lp * 0.3, ly * 0.4 + 0.05 * sin(c + 0.2) * walk + bend * 0.4 + shake, 0.0)
	ps.turn(r.id("Head"), 0.16 * mw - 0.05 * walk * sin(2.0 * c + 0.6) - 0.06 * up + lp * 0.4, ly * 0.4, 0.05 * sin(t * 0.4 + sd) * (1.0 - mw) + shake)
	var pant := maxf(smoothstep(0.2, 0.7, sin(t * 0.33 + sd)) * 0.5, gal)
	ps.turn(r.id("Jaw"), -0.10 * pant * (1.0 + 0.3 * sin(t * 11.0)) - (0.62 + 0.05 * sin(t * 23.0)) * up)
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		ps.turn(r.id("Ear" + side), 0.0, sg * (-0.5 * up + 0.35 * fl), sg * -0.25 * up)
		ps.turn(r.id("Lid" + side), -1.15 * float(a["blink"]) - 0.12 * up)
	ps.turn(r.id("Tail1"), 0.1 * sin(2.0 * c) * mw, 0.25 * sin(t * 1.7 + sd) * (1.0 - mw))
	var legs: Array = a["legs"]
	for k in 4:
		var at := Vector3(0, a["fy"][k], a["fz"][k])
		var tip: float = a["fp"][k]
		if k < 2:
			# up on its hind legs: the front paws leave the ground and paw the air
			var pw := sin(t * 5.0 + k * PI) * 0.06
			at += Vector3(0, 0.52 + pw, -0.16 + pw) * up
			tip += (-0.75 + pw * 2.0) * up
		else:
			at += Vector3((0.05 if k == 3 else -0.05), 0, -0.02) * up
		Kit.plant(ps, legs[k], at, tip, 0.0 if at.y < 0.02 else 0.85)
