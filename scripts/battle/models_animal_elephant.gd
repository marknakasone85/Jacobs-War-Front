extends RefCounted
## An Asian elephant in a cloth and rope harness: small ears, two bumps on its forehead, a trunk that never keeps still.
## 2.6 m at the shoulder. st: speed (it only ever walks), turn; push (true: head down, forehead against it, trunk curled
## away, leaning in), trumpet (true: trunk up).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const SKIN := Color(0.47, 0.44, 0.425)
const PINK := Color(0.70, 0.565, 0.505)
const DARK := Color(0.27, 0.25, 0.245)
const GAIT := {"h": 1.62, "smax": 1.25, "lift": 0.20, "heel": 0.42, "fold": 0.55, "trot": 90.0, "gal": 99.0, "duty": [0.68, 0.5, 0.4], "stride": 0.92}
const FF := Vector3(0.44, 0.12, -0.80)
const HF := Vector3(0.42, 0.12, 0.97)
const TRUNK := [Vector3(0, 2.02, -1.98), Vector3(0, 1.66, -2.17), Vector3(0, 1.28, -2.255), Vector3(0, 0.92, -2.27), Vector3(0, 0.60, -2.25), Vector3(0, 0.36, -2.29)]

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("elephant", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "pu": 0.0, "tr": 0.0})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 1.75, 0.15), 0.6)
	r.bone("Hips", "Root", Vector3(0, 1.80, 0.75), 0.5)
	r.bone("Chest", "Root", Vector3(0, 1.80, -0.45), 0.5)
	r.bone("Neck", "Chest", Vector3(0, 2.05, -1.05), 0.35)
	r.bone("Head", "Neck", Vector3(0, 2.15, -1.38), 0.25)
	r.bone("Jaw", "Head", Vector3(0, 1.82, -1.62), 0.10)
	for i in 6:
		r.bone("Trunk%d" % (i + 1), "Head" if i == 0 else "Trunk%d" % i, TRUNK[i], 0.24 - i * 0.03)
	r.pair("Ear%s", "Head", Vector3(0.43, 2.25, -1.60), 0.12)
	r.pair("Lobe%s", "Ear%s", Vector3(0.66, 2.05, -1.27), 0.20)
	r.pair("Lid%s", "Head", Vector3(0.38, 2.2, -1.8))
	r.bone("Tail1", "Hips", Vector3(0, 2.12, 1.45), 0.14)
	r.bone("Tail2", "Tail1", Vector3(0, 1.72, 1.62), 0.12)
	r.bone("Tail3", "Tail2", Vector3(0, 1.30, 1.65), 0.12)
	r.pair("LegF%s", "Chest", Vector3(0.44, 1.62, -0.70), 0.32)
	r.pair("ShinF%s", "LegF%s", Vector3(0.45, 1.02, -0.64), 0.18)
	r.pair("FootF%s", "ShinF%s", Vector3(0.44, 0.34, -0.76), 0.12)
	r.pair("ToeF%s", "FootF%s", FF, 0.08)
	r.pair("LegH%s", "Hips", Vector3(0.38, 1.66, 0.86), 0.34)
	r.pair("ShinH%s", "LegH%s", Vector3(0.42, 0.98, 0.74), 0.20)
	r.pair("FootH%s", "ShinH%s", Vector3(0.42, 0.36, 0.98), 0.12)
	r.pair("ToeH%s", "FootH%s", HF, 0.08)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# a round back, highest in the middle, and a big belly
	s.egg("Root", Vector3(0, 1.74, 0.16), Vector3(0.74, 0.78, 1.10), 0.2)
	s.egg("Chest", Vector3(0, 1.76, -0.58), Vector3(0.64, 0.74, 0.66), 0.35)
	s.egg("Hips", Vector3(0, 1.80, 0.86), Vector3(0.62, 0.70, 0.62), 0.35)
	s.tube(["Chest", "Root", "Hips"], [Vector3(0, 2.38, -0.75), Vector3(0, 2.52, -0.20), Vector3(0, 2.50, 0.40), Vector3(0, 2.18, 1.20)], [0.10, 0.11, 0.11, 0.09], 0.30)
	s.egg2("LegF%s", Vector3(0.40, 1.62, -0.72), Vector3(0.25, 0.46, 0.34), 0.25)
	s.egg2("LegH%s", Vector3(0.36, 1.45, 0.80), Vector3(0.28, 0.50, 0.42), 0.25)
	s.tube("Neck", [Vector3(0, 1.98, -0.85), Vector3(0, 2.15, -1.45)], [0.52, 0.42], 0.25, Vector3(0.92, 1, 1))
	# the head: a tall forehead with two bumps, hollow temples, full cheeks
	s.egg("Head", Vector3(0, 2.26, -1.60), Vector3(0.40, 0.46, 0.40), 0.12)
	s.egg2("Head", Vector3(0.155, 2.60, -1.58), Vector3(0.19, 0.20, 0.23), 0.12)
	s.egg2("Head", Vector3(0.24, 2.00, -1.66), Vector3(0.20, 0.29, 0.27), 0.12)
	s.egg("Head", Vector3(0, 2.22, -1.88), Vector3(0.24, 0.34, 0.20), 0.14)
	s.carve2("Head", Vector3(0.42, 2.36, -1.66), Vector3(0.10, 0.15, 0.12), 0.12)
	s.egg2("Head", Vector3(0.265, 2.245, -1.825), Vector3(0.09, 0.05, 0.09), 0.06)
	s.tube(["Trunk1", "Trunk2", "Trunk3", "Trunk4", "Trunk5", "Trunk6"], TRUNK + [Vector3(0, 0.255, -2.40)], [0.275, 0.205, 0.160, 0.128, 0.104, 0.088, 0.068], 0.10)
	s.egg2("Head", Vector3(0.165, 1.90, -1.93), Vector3(0.085, 0.14, 0.09), 0.08)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 1.80, -1.60), Vector3(0, 1.64, -1.84), Vector3(0, 1.60, -1.96)], [0.20, 0.105, 0.040], 0.03)
	s.part = 0
	for q: Array in [["Ear%s", Vector3(0.60, 2.20, -1.36), Vector3(0.045, 0.36, 0.30)], ["Lobe%s", Vector3(0.72, 2.06, -1.18), Vector3(0.042, 0.36, 0.24)], ["Lobe%s", Vector3(0.655, 1.80, -1.27), Vector3(0.040, 0.24, 0.19)]]:
		s.egg2(q[0], q[1], q[2], 0.07, Vector3(0.12, 0.60, 0.05))
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.44, 1.55, -0.70), Vector3(0.45, 1.02, -0.66), Vector3(0.44, 0.36, -0.76), Vector3(0.44, 0.10, -0.77)], [0.29, 0.215, 0.180, 0.205], 0.16)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.38, 1.50, 0.82), Vector3(0.42, 0.98, 0.76), Vector3(0.42, 0.38, 0.95), Vector3(0.42, 0.10, 0.93)], [0.35, 0.225, 0.170, 0.195], 0.16)
	s.tube("Tail1", [Vector3(0, 2.16, 1.36), Vector3(0, 1.96, 1.50)], [0.13, 0.075], 0.14)
	var nz := FastNoiseLite.new()
	nz.seed = 33
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 2.2, p.y * 2.2, p.z * 2.2)
		var c := SKIN.lerp(DARK, 0.30 * Kit.ss(-0.2, 0.5, w))
		c = c.lerp(Color(0.56, 0.47, 0.37), 0.35 * (1.0 - Kit.ss(0.25, 0.95, p.y + 0.2 * w)))    # dust on its legs
		# pink freckles on the trunk, the forehead and the edges of the ears: only Asian elephants have them
		var fr := Kit.ss(0.05, 0.45, nz.get_noise_3d(p.x * 13.0, p.y * 13.0, p.z * 13.0) + 0.15)
		var where := 0.0
		if p.z < -1.75:
			where = 0.55 * Kit.ss(1.95, 2.10, -p.z) + 0.12
		if absf(p.x) > 0.50 and p.z < -0.95:
			where = 0.85 * Kit.ss(0.60, 0.92, absf(p.x) + (2.0 - p.y) * 0.35)
		c = c.lerp(PINK, fr * where)
		return Color(c.r, c.g, c.b, 0.9)
	s.flow = func(p: Vector3) -> Vector3:
		return Vector3(0, -1.0, 0.3)
	s.ao = 0.22
	s.ao_dark = 0.45
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-1.02, 0.12, -2.55), Vector3(1.02, 2.95, -1.12))
	s.mesh(g, Kit.box(Vector3(-0.92, -0.10, -1.45), Vector3(0.92, 2.80, 1.70)), 0.128, [Kit.box(Vector3(-1.1, 0.0, -2.7), Vector3(1.1, 3.0, -1.25))])
	s.mesh(g, head, 0.0770)
	s.mesh(g, Kit.box(Vector3(-0.28, 1.45, -2.08), Vector3(0.28, 2.05, -1.35)), 0.060, [], 1)
	# face
	g.eyes(s, "Head", "Lid%s", Vector3(1.4, 2.20, -2.35), Vector3(0.1, 2.175, -1.66), 0.050, Vector3(1.0, 0.0, -0.72), Color(0.62, 0.36, 0.13), Color(0.36, 0.33, 0.32, 0.5), Color(0.22, 0.16, 0.13), 0.42, 0.46, 0.35)
	for sx: float in [-1.0, 1.0]:
		var e := r.at[r.id("Lid" + ("L" if sx < 0.0 else "R"))]
		g.on("Lid" + ("L" if sx < 0.0 else "R"), 0.1)
		var fw := Vector3(sx, 0, -0.72).normalized()
		var sd := Vector3(sx * 0.72, 0, 1.0).normalized()
		for i in 5:
			var q := (i - 2) * 0.40
			var o := fw * cos(q) + sd * sin(q)
			g.tube([e + o * 0.055 + Vector3(0, 0.014, 0), e + o * 0.083 + Vector3(0, 0.008, 0), e + o * 0.106 + Vector3(0, -0.006, 0)], [0.0035, 0.0028, 0.0008], Color(0.10, 0.08, 0.07), 4)
		# short tusks
		g.on("Head", 0.55).tube([Vector3(sx * 0.165, 1.86, -1.96), Vector3(sx * 0.185, 1.70, -2.09), Vector3(sx * 0.195, 1.60, -2.24), Vector3(sx * 0.190, 1.56, -2.40)], [0.050, 0.046, 0.038, 0.012], Color(0.93, 0.88, 0.74), 9)
	# the finger at the end of the trunk
	g.on("Trunk6", 0.15).egg(Vector3(0, 0.292, -2.455), Vector3(0.026, 0.022, 0.040), Color(0.66, 0.50, 0.45), 8, 5)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.022, 0.246, -2.462), Vector3(0.016, 0.018, 0.012), Color(0.14, 0.09, 0.09), 7, 4)
	# toenails
	for f: Array in [["ToeF", FF], ["ToeH", HF]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.25)
			var c: Vector3 = f[1]
			for i in 5:
				var an := (i - 2) * 0.50
				var rr := 0.182 if str(f[0]) == "ToeF" else 0.172
				var z := c.z + (0.03 if str(f[0]) == "ToeF" else -0.04)
				g.egg(Vector3(sx * c.x + sin(an) * rr, 0.052, z - cos(an) * rr), Vector3(0.044, 0.046, 0.024), Color(0.74, 0.67, 0.57), 8, 5, Vector3(0, -an, 0))
	g.rope(["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"], [Vector3(0, 2.06, 1.44), Vector3(0, 1.90, 1.545), Vector3(0, 1.70, 1.62), Vector3(0, 1.50, 1.645), Vector3(0, 1.28, 1.65), Vector3(0, 1.02, 1.635)],
		[0.085, 0.066, 0.052, 0.044, 0.036, 0.028], [Color(SKIN.r, SKIN.g, SKIN.b, 0.9)], 9, 0.06)
	# hair at the end of the tail
	g.on("Tail3", 0.05)
	for i in 9:
		var an := TAU * i / 9.0
		var o := Vector3(cos(an) * 0.4, 0, sin(an))
		g.tube([Vector3(0, 1.06, 1.635) + o * 0.022, Vector3(0, 0.88, 1.63) + o * 0.060, Vector3(0, 0.70, 1.62) + o * 0.035], [0.012, 0.012, 0.002], Color(0.10, 0.09, 0.09), 4)
	# the harness: a thick cloth, rope round the belly, the chest and under the tail
	var blue := Color(0.11, 0.33, 0.44)
	var gold := Color(0.86, 0.62, 0.20)
	var rope := Color(0.70, 0.57, 0.38)
	s.cloth(g, Vector3(0, 1.78, -0.62), Vector3(0, 1.78, 0.82), Vector2(-1.32, 1.32), 0.030, 12, 16, func(u: float, v: float) -> Color:
		var e := minf(minf(u, 1.0 - u) * 1.44, minf(v, 1.0 - v) * 2.0)
		var c := gold if e < 0.17 else blue
		return Color(c.r, c.g, c.b, 0.35))
	for z: float in [-0.36, 0.52]:
		s.strap(g, Vector3(0, 1.74, z), Vector3(0, 0, 1), 0.075, 0.062, rope, 30)
	s.strap(g, Vector3(0, 1.72, -0.78), Vector3(0, 0.62, -0.60), 0.075, 0.050, rope, 26, Vector2(1.22, TAU - 1.22))
	s.strap(g, Vector3(0, 1.95, 0.98), Vector3(0, 0.80, 0.62), 0.065, 0.045, rope, 26, Vector2(1.30, TAU - 1.30))
	# a pad on the forehead, for pushing
	s.cloth(g, Vector3(0, 2.52, -1.52), Vector3(0, 2.08, -1.72), Vector2(-0.62, 0.62), 0.035, 5, 8, func(u: float, v: float) -> Color:
		var c := gold if minf(minf(u, 1.0 - u) * 0.8, minf(v, 1.0 - v)) < 0.11 else blue
		return Color(c.r, c.g, c.b, 0.35))
	s.strap(g, Vector3(0, 2.30, -1.48), Vector3(0, 0.45, -1.0), 0.05, 0.030, rope, 28, Vector2(0, TAU), Vector3.UP, "Head")
	s.free()
	return [r, g.commit(), Kit.material({"strand": 45.0, "hair": 0.16, "clump": 0.8, "wrinkle": 1.0})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 0.35)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var pu := Kit.ease_to(a["pu"], 1.0 if bool(st.get("push", false)) else 0.0, dt, 2.2)
	a["pu"] = pu
	var tr := Kit.ease_to(a["tr"], 1.0 if bool(st.get("trumpet", false)) else 0.0, dt, 2.8)
	a["tr"] = tr
	var c: float = a["c"]
	var bend: float = a["bend"]
	var br := sin(t * 1.1 + sd)
	var effort := pu * sin(t * 2.6)
	# heavy: it rolls from side to side and dips at every step
	ps.turn(0, -0.075 * pu + 0.012 * effort, 0.0, 0.035 * sin(c) * mw - bend * 0.04 * mw + 0.010 * sin(t * 0.5 + sd) * (1.0 - mw),
		Vector3(0.045 * sin(c) * mw + 0.03 * sin(t * 0.5 + sd) * (1.0 - mw), -0.030 * mw * cos(2.0 * c) - 0.03 * mw - 0.07 * pu + 0.008 * br, -0.10 * pu - 0.02 * effort))
	ps.turn(r.id("Hips"), 0.02 * sin(2.0 * c) * mw, 0.045 * sin(c) * mw - bend * 0.15, 0.03 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.006 * br, -0.035 * sin(c) * mw + bend * 0.2, -0.025 * sin(c) * mw)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var nod := sin(2.0 * c + 0.8) * mw
	ps.turn(r.id("Neck"), 0.03 * nod - 0.20 * pu + 0.12 * tr + lp * 0.3 - 0.03 * mw, ly * 0.4 + bend * 0.4, -0.02 * sin(c) * mw)
	ps.turn(r.id("Head"), -0.02 * nod - 0.22 * pu + 0.03 * effort + 0.16 * tr + lp * 0.4 + 0.012 * br, ly * 0.6 + bend * 0.3 + 0.03 * sin(c + 0.5) * mw, 0.03 * sin(t * 0.41 + sd))
	ps.turn(r.id("Jaw"), -0.06 * maxf(0.0, sin(t * 1.9 + sd)) * (1.0 - pu) - 0.30 * tr)
	# the trunk: a slow wave runs down it, and it swings with the steps
	for i in 6:
		var f := i / 5.0
		var lag := i * 0.55
		var side := (0.05 + 0.05 * f) * sin(t * 0.9 + sd - lag) * (1.0 - 0.5 * mw) + (0.05 + 0.03 * f) * sin(c - lag * 0.8) * mw
		var fore := (0.03 + 0.07 * f) * sin(t * 0.67 + sd * 2.0 - lag) + (0.04 + 0.02 * f) * sin(2.0 * c - lag) * mw
		var curl := smoothstep(0.55, 1.0, sin(t * 0.29 + sd)) * (0.05 + 0.40 * f * f) * (1.0 - pu)
		var x := fore + curl
		x = lerpf(x, [-0.25, -0.40, -0.55, -0.62, -0.70, -0.60][i] as float, pu * 0.95)      # pushing: rolled up under its chin
		x = lerpf(x, [0.85, 0.55, 0.40, 0.30, 0.20, 0.10][i] as float, tr)
		ps.turn(r.id("Trunk%d" % (i + 1)), x, side * 0.6 * (1.0 - pu), side * (1.0 - 0.8 * pu))
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl := 0.5 + 0.5 * sin(t * (1.6 + 1.1 * mw) + sd + 0.25 * sx)
		fl = fl * fl * (0.55 + 0.45 * smoothstep(-0.4, 0.4, sin(t * 0.36 + sd)))
		var spread := lerpf(0.50 * fl, -0.10 + 0.06 * effort, pu) + 0.55 * tr
		ps.turn(r.id("Ear" + side), 0.0, sg * spread, 0.0)
		ps.turn(r.id("Lobe" + side), 0.0, sg * (0.30 * sin(t * (1.6 + 1.1 * mw) + sd + 0.25 * sx - 0.9) * (0.4 + 0.6 * fl)), sg * 0.05 * fl)
		ps.turn(r.id("Lid" + side), -0.95 * float(a["blink"]) - 0.22 * pu)
	var tw := sin(t * 1.5 + sd)
	ps.turn(r.id("Tail1"), -0.05 * mw - 0.25 * pu, 0.0, 0.16 * tw + 0.10 * sin(c) * mw)
	ps.turn(r.id("Tail2"), -0.15 * pu, 0.0, 0.18 * sin(t * 1.5 + sd - 0.7))
	ps.turn(r.id("Tail3"), 0.0, 0.0, 0.24 * sin(t * 1.5 + sd - 1.4))
	var legs: Array = a["legs"]
	for k in 4:
		var y: float = a["fy"][k]
		var back := (0.10 if k < 2 else 0.22) * pu
		Kit.plant(ps, legs[k], Vector3(0, y, float(a["fz"][k]) + back), a["fp"][k], 0.0 if y < 0.02 else 0.9)
