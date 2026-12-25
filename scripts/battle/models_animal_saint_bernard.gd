extends RefCounted
## A Saint Bernard: big, shaggy, white and red-brown, with a little red-and-white first-aid barrel on its collar.
## 0.80 m at the shoulder. st: speed, turn; sit (true / false; without it, it sits down by itself after standing a while),
## alert (true: up on its feet, ears forward, a bark now and then: it has found somebody).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const WHITE := Color(0.95, 0.92, 0.87)
const RED := Color(0.60, 0.29, 0.13)
const DARK := Color(0.20, 0.115, 0.08)
const GAIT := {"h": 0.60, "smax": 0.62, "lift": 0.10, "heel": 0.55, "fold": 0.75, "trot": 2.2, "gal": 5.0}

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("saint_bernard", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "sit": 0.0, "al": 0.0, "bark": 2.0})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.58, 0.02), 0.16)
	r.bone("Hips", "Root", Vector3(0, 0.60, 0.26), 0.14)
	r.bone("Chest", "Root", Vector3(0, 0.58, -0.16), 0.14)
	r.bone("Neck", "Chest", Vector3(0, 0.68, -0.34), 0.12)
	r.bone("Head", "Neck", Vector3(0, 0.92, -0.55), 0.06)
	r.bone("Jaw", "Head", Vector3(0, 0.905, -0.62), 0.02)
	r.bone("Tongue", "Jaw", Vector3(0, 0.885, -0.74), 0.01)
	r.pair("Ear%s", "Head", Vector3(0.095, 1.025, -0.60), 0.025)
	r.pair("Lid%s", "Head", Vector3(0.048, 0.99, -0.70))
	r.bone("Barrel", "Neck", Vector3(0, 0.70, -0.60))
	r.bone("Tail1", "Hips", Vector3(0, 0.69, 0.42), 0.05)
	r.bone("Tail2", "Tail1", Vector3(0, 0.55, 0.52), 0.05)
	r.bone("Tail3", "Tail2", Vector3(0, 0.40, 0.555), 0.05)
	r.bone("Tail4", "Tail3", Vector3(0, 0.27, 0.575), 0.05)
	r.pair("LegF%s", "Chest", Vector3(0.125, 0.57, -0.29), 0.09)
	r.pair("ShinF%s", "LegF%s", Vector3(0.135, 0.38, -0.205), 0.05)
	r.pair("FootF%s", "ShinF%s", Vector3(0.135, 0.13, -0.235), 0.035)
	r.pair("ToeF%s", "FootF%s", Vector3(0.135, 0.035, -0.275), 0.03)
	r.pair("LegH%s", "Hips", Vector3(0.105, 0.58, 0.28), 0.10)
	r.pair("ShinH%s", "LegH%s", Vector3(0.13, 0.38, 0.165), 0.06)
	r.pair("FootH%s", "ShinH%s", Vector3(0.13, 0.205, 0.365), 0.035)
	r.pair("ToeH%s", "FootH%s", Vector3(0.13, 0.035, 0.32), 0.03)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# the body: deep chest, broad back
	s.egg("Chest", Vector3(0, 0.555, -0.22), Vector3(0.192, 0.240, 0.26), 0.05)
	s.egg("Root", Vector3(0, 0.562, 0.06), Vector3(0.185, 0.202, 0.28), 0.10)
	s.egg("Hips", Vector3(0, 0.600, 0.27), Vector3(0.168, 0.172, 0.20), 0.10)
	s.egg("Chest", Vector3(0, 0.50, -0.38), Vector3(0.10, 0.15, 0.09), 0.08)
	s.egg2("LegF%s", Vector3(0.112, 0.57, -0.29), Vector3(0.09, 0.17, 0.13), 0.06)
	s.egg2("LegH%s", Vector3(0.112, 0.49, 0.26), Vector3(0.088, 0.18, 0.145), 0.06, Vector3(0.25, 0, 0))
	# neck and ruff
	s.tube("Neck", [Vector3(0, 0.62, -0.28), Vector3(0, 0.80, -0.44), Vector3(0, 0.92, -0.545)], [0.18, 0.165, 0.135], 0.08)
	s.egg("Neck", Vector3(0, 0.71, -0.45), Vector3(0.13, 0.15, 0.11), 0.06)
	# head: broad skull, a clear step down to a short deep muzzle, hanging lips
	s.egg("Head", Vector3(0, 0.990, -0.605), Vector3(0.124, 0.108, 0.122), 0.05)
	s.egg2("Head", Vector3(0.070, 0.935, -0.625), Vector3(0.060, 0.070, 0.080), 0.04)
	s.tube("Head", [Vector3(0, 0.945, -0.69), Vector3(0, 0.938, -0.800)], [0.078, 0.066], 0.035, Vector3(1.05, 0.86, 1.0))
	s.egg2("Head", Vector3(0.043, 0.884, -0.775), Vector3(0.034, 0.056, 0.064), 0.022)
	s.egg2("Head", Vector3(0.052, 1.026, -0.690), Vector3(0.036, 0.026, 0.032), 0.03)
	s.carve("Head", Vector3(0, 1.045, -0.735), Vector3(0.012, 0.05, 0.05), 0.03)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 0.885, -0.645), Vector3(0, 0.862, -0.795)], [0.044, 0.034], 0.010)
	s.part = 0
	s.tube2("Ear%s", [Vector3(0.098, 1.045, -0.60), Vector3(0.140, 1.01, -0.605), Vector3(0.157, 0.945, -0.615), Vector3(0.153, 0.870, -0.62)], [0.034, 0.050, 0.055, 0.032], 0.02, Vector3(0.42, 1, 1))
	# legs like posts, big paws
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.125, 0.55, -0.28), Vector3(0.135, 0.38, -0.21), Vector3(0.135, 0.13, -0.235), Vector3(0.135, 0.055, -0.255)], [0.094, 0.074, 0.062, 0.059], 0.04)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.105, 0.56, 0.27), Vector3(0.13, 0.385, 0.175), Vector3(0.13, 0.205, 0.355), Vector3(0.13, 0.055, 0.33)], [0.105, 0.084, 0.056, 0.056], 0.04)
	for f: Array in [["ToeF%s", 0.135, -0.275], ["ToeH%s", 0.13, 0.32]]:
		s.egg2(f[0], Vector3(f[1], 0.036, f[2]), Vector3(0.059, 0.038, 0.066), 0.02)
		for i in 4:
			var x := (i - 1.5) * 0.029
			s.egg2(f[0], Vector3(float(f[1]) + x, 0.028, float(f[2]) - 0.052 + absf(i - 1.5) * 0.010), Vector3(0.0175, 0.028, 0.031), 0.008)
	s.tube(["Tail1", "Tail2", "Tail3", "Tail4"], [Vector3(0, 0.69, 0.41), Vector3(0, 0.55, 0.52), Vector3(0, 0.40, 0.555), Vector3(0, 0.27, 0.58), Vector3(0, 0.185, 0.64)], [0.048, 0.052, 0.058, 0.048, 0.014], 0.05)

	var nz := FastNoiseLite.new()
	nz.seed = 4
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 5.0, p.y * 5.0, p.z * 5.0)
		var c := WHITE
		var ax := absf(p.x)
		var red := 0.0
		var dark := 0.0
		if p.z < -0.50 and p.y > 0.80:
			# the head: red sides, a white blaze up the middle, a white muzzle, dark round the eyes and on the ears
			red = Kit.ss(0.018, 0.034, ax - 0.012 * w - maxf(0.0, -p.z - 0.70) * 0.45) * (1.0 - Kit.ss(0.715, 0.75, -p.z + w * 0.01)) * Kit.ss(0.875, 0.91, p.y + ax * 0.15)
			dark = (1.0 - Kit.ss(0.026, 0.048, Vector2(ax - 0.058, p.y - 0.992).length())) * Kit.ss(0.64, 0.67, -p.z)
			dark = maxf(dark, Kit.ss(0.124, 0.140, ax) * 0.85)
			red = maxf(red, dark)
			if s.making == 1 and n.y > 0.30:
				return Color(0.48, 0.17, 0.18, 0.0)      # inside the mouth, on the jaw
		else:
			# a red-brown cloak over the back, white collar, chest and legs
			var edge := 0.50 + 0.10 * w + 0.06 * sin(p.z * 9.0)
			red = Kit.ss(edge - 0.02, edge + 0.02, p.y) * Kit.ss(-0.31, -0.27, p.z + 0.09 * w - (p.y - 0.6) * 0.25)
			if p.z > 0.40:
				red *= Kit.ss(0.30, 0.38, p.y + 0.04 * w)
			var white_patch := Kit.ss(0.26, 0.32, nz.get_noise_3d(p.x * 3.0 + 5.0, p.y * 3.0, p.z * 3.6))
			red *= 1.0 - white_patch * 0.9
			dark = red * Kit.ss(0.70, 0.78, p.y) * 0.35
		c = c.lerp(RED, red).lerp(DARK, dark)
		var j := nz.get_noise_3d(p.x * 30.0, p.y * 30.0, p.z * 30.0) * 0.05
		return Color(c.r + j, c.g + j, c.b + j, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -0.56 and p.y > 0.84:
			return Vector3(p.x * 4.0, (p.y - 0.96) * 2.5 + 0.1, 1.0)
		if p.y < 0.40:
			return Vector3(0, -1.0, 0.25)
		if p.z < -0.34:
			return Vector3(p.x, -1.0, 0.5)
		return Vector3(p.x * 1.5, -0.55, 1.0)
	s.ao = 0.055

	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.22, 0.79, -0.92), Vector3(0.22, 1.14, -0.50))
	var paws: Array = []
	for f: Array in [[0.135, -0.275], [0.13, 0.32]]:
		for sx: float in [-1.0, 1.0]:
			paws.append(Kit.box(Vector3(sx * float(f[0]) - 0.075, -0.01, float(f[1]) - 0.115), Vector3(sx * float(f[0]) + 0.075, 0.115, float(f[1]) + 0.085)))
	var cover: Array = [head.grow(-0.03)]
	for b: AABB in paws:
		cover.append(AABB(b.position - Vector3(0, 0.1, 0), b.size + Vector3(0, 0.1 - 0.03, 0)))
	s.mesh(g, Kit.box(Vector3(-0.27, -0.02, -0.70), Vector3(0.27, 1.0, 0.70)), 0.054, cover)
	s.mesh(g, head, 0.0220)
	s.mesh(g, Kit.box(Vector3(-0.07, 0.80, -0.86), Vector3(0.07, 0.95, -0.58)), 0.0185, [], 1)
	for b: AABB in paws:
		s.mesh(g, b, 0.0260)
	s.locks(g, 560, func(p: Vector3, n: Vector3) -> float:
		if p.y < 0.13:
			return 0.0
		if p.z < -0.55 and p.y > 0.80:
			return 0.022 if absf(p.x) > 0.13 else (0.024 if p.z > -0.62 and p.y < 0.92 else 0.0)
		if p.z > 0.44:
			return 0.075
		if p.z < -0.30 and p.y > 0.42:
			return 0.070
		if n.y < -0.3 and p.y > 0.3:
			return 0.060
		if p.y < 0.42:
			return 0.034 if n.z > 0.2 else 0.018
		return 0.046, 7, 0.32)

	# face
	g.on("Head", 0.75).egg(Vector3(0, 0.968, -0.853), Vector3(0.036, 0.026, 0.024), Color(0.045, 0.04, 0.04), 12, 7)
	g.on("Head", 0.2)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.017, 0.963, -0.8715), Vector3(0.009, 0.007, 0.004), Color(0.005, 0.005, 0.005), 7, 4)
	g.tube([Vector3(0, 0.948, -0.870), Vector3(0, 0.900, -0.858)], [0.003, 0.003], Color(0.05, 0.03, 0.03), 4)
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var e := s.hit(Vector3(sx * 0.056, 0.992, -1.4), Vector3(0, 0, 1))
		var c := e + Vector3(-sx * 0.002, 0, 0.0085)
		r.at[r.id("Lid" + side)] = c
		g.eye("Head", "Lid" + side, c, 0.0195, Vector3(sx * 0.30, 0.03, -1.0), Color(0.50, 0.27, 0.11), Color(0.17, 0.10, 0.075), Color(0.16, 0.10, 0.08), 0.56, 0.70)
	g.on("Tongue", 0.6).tube([Vector3(0, 0.888, -0.72), Vector3(0, 0.892, -0.80), Vector3(0, 0.886, -0.838), Vector3(0, 0.852, -0.858), Vector3(0, 0.812, -0.856)], [0.022, 0.025, 0.026, 0.025, 0.014], Color(0.88, 0.45, 0.47), 8, Vector3(0, 1, 0.3), 0.28)
	g.on("Jaw", 0.3).egg(Vector3(0, 0.886, -0.73), Vector3(0.026, 0.012, 0.05), Color(0.35, 0.12, 0.12), 8, 4)
	# claws
	for f: Array in [["ToeF", 0.135, -0.275], ["ToeH", 0.13, 0.32]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.4)
			for i in 4:
				var x := sx * float(f[1]) + (i - 1.5) * 0.029
				var z := float(f[2]) - 0.080 + absf(i - 1.5) * 0.010
				g.tube([Vector3(x, 0.024, z + 0.008), Vector3(x, 0.010, z - 0.012)], [0.0055, 0.0015], Color(0.12, 0.10, 0.09), 5)
	# collar, and the barrel on it
	var neck := Vector3(0, 0.765, -0.415)
	var ax := Vector3(0, 0.75, -0.62).normalized()
	s.strap(g, neck, ax, 0.040, 0.020, Color(0.36, 0.17, 0.08), 26, Vector2(0, TAU), Vector3.UP, "Neck")
	var out := Vector3(0, -0.62, -0.75).normalized()         # from the neck to the throat's front
	var low := s.hit(neck + out, -out)
	var bc := low + Vector3(0, -0.045, -0.050)
	r.at[r.id("Barrel")] = bc + Vector3(0, 0.06, 0.02)
	var red := Color(0.78, 0.08, 0.07)
	var white := Color(0.94, 0.93, 0.90)
	var hoop := Color(0.72, 0.66, 0.50)
	g.on("Barrel", 0.45)
	var rows := [[-0.088, 0.049, red], [-0.066, 0.056, red], [-0.030, 0.061, white], [0.030, 0.061, red], [0.066, 0.056, red], [0.088, 0.049, red]]
	for i in rows.size() - 1:
		g.tube([bc + Vector3(rows[i][0], 0, 0), bc + Vector3(rows[i + 1][0], 0, 0)], [rows[i][1], rows[i + 1][1]], rows[i][2], 14, Vector3.UP, 1.0, i == 0 or i == 4)
	for x: float in [-0.076, -0.032, 0.032, 0.076]:
		var rr := 0.0645 - absf(x) * 0.13
		g.tube([bc + Vector3(x - 0.005, 0, 0), bc + Vector3(x + 0.005, 0, 0)], [rr, rr], hoop, 14, Vector3.UP, 1.0, true)
	g.box(bc + Vector3(0, -0.062, 0), Vector3(0.018, 0.016, 0.018), hoop)
	for x: float in [-0.045, 0.045]:
		g.tube([bc + Vector3(x, 0.055, 0), low + Vector3(x * 0.8, 0.0, -0.005)], [0.006, 0.006], Color(0.36, 0.17, 0.08), 5)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 150.0, "hair": 0.55, "clump": 0.9})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var mw: float = a["mw"]
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var alert := bool(st.get("alert", false))
	var al := Kit.ease_to(a["al"], 1.0 if alert else 0.0, dt, 5.0)
	a["al"] = al
	var want := bool(st.get("sit", float(a["still"]) > 3.0)) and mw < 0.2 and not alert
	var sit := Kit.ease_to(a["sit"], 1.0 if want else 0.0, dt, 3.2 if want else 6.0)
	a["sit"] = sit
	var c: float = a["c"]
	var gg: float = a["g"]
	var gal := clampf(gg - 1.0, 0.0, 1.0) * mw
	var trot := clampf(gg, 0.0, 1.0) * (1.0 - gal) * mw
	var br := sin(t * (2.0 + 2.5 * mw) + sd)
	# up, down and along with the steps
	var bob := -0.010 * mw * (1.0 - trot) * cos(2.0 * c) + 0.022 * trot * cos(2.0 * c - 2.2) + 0.045 * gal * cos(c + 1.2)
	var pitch := 0.13 * gal * -cos(c - 0.9) + 0.012 * mw * sin(2.0 * c)
	var sit2 := sit * sit * (3.0 - 2.0 * sit)
	ps.turn(0, pitch + 0.66 * sit2 + 0.03 * al, 0.0, -float(a["bend"]) * 0.10 * mw + 0.02 * sin(c) * mw,
		Vector3(0, bob - 0.018 * mw - 0.170 * sit2 + 0.003 * br, 0.03 * sit2))
	ps.turn(r.id("Hips"), -0.10 * gal * sin(c) + 0.16 * sit2, 0.07 * sin(c) * mw * (1.0 - gal) - float(a["bend"]) * 0.25, 0.03 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.08 * gal * sin(c) - 0.14 * sit2 + 0.004 * br, -0.05 * sin(c) * mw * (1.0 - gal) + float(a["bend"]) * 0.35, -0.02 * sin(c) * mw)
	var bark := 0.0
	if al > 0.5:
		a["bark"] = float(a["bark"]) - dt
		if float(a["bark"]) < -0.55:
			a["bark"] = randf_range(0.9, 2.2)
		if float(a["bark"]) < 0.0:
			bark = maxf(0.0, sin(-float(a["bark"]) * TAU / 0.275))
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	ps.turn(r.id("Neck"), 0.05 * sin(2.0 * c + 0.7) * mw - 0.22 * mw * (0.4 + 0.6 * clampf(gg, 0.0, 1.0)) - 0.28 * sit2 + 0.16 * al + lp * 0.5 + 0.10 * bark, ly * 0.5 + float(a["bend"]) * 0.5, 0.0)
	ps.turn(r.id("Head"), -0.04 * sin(2.0 * c + 0.7) * mw + 0.16 * mw - 0.24 * sit2 - 0.10 * al + lp * 0.7 + 0.12 * bark, ly * 0.6, 0.10 * sin(t * 0.31 + sd) * (1.0 - mw))
	# panting: mouth open, tongue out, now and then shut again
	var pant := smoothstep(-0.35, 0.0, sin(t * 0.37 + sd)) * (1.0 - al)
	pant = maxf(pant, trot * 0.9 + gal)
	ps.turn(r.id("Jaw"), -(0.17 + 0.05 * sin(t * 15.0)) * pant - 0.34 * bark)
	ps.turn(r.id("Tongue"), 0.10 * sin(t * 15.0) * pant, 0.05 * sin(t * 2.3), 0.0, Vector3(0, 0, 0.055 * (1.0 - pant)))
	ps.scale(r.id("Tongue"), Vector3.ONE * lerpf(0.55, 1.0, pant))
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		var hop := 0.18 * mw * maxf(0.0, sin(2.0 * c + 0.5)) * clampf(gg, 0.3, 1.0) + 0.35 * gal * maxf(0.0, sin(c + 2.0))
		ps.turn(r.id("Ear" + side), -0.25 * al - 0.10 * mw * gg, 0.0, sg * (0.05 + hop + 0.25 * al + 0.22 * fl))
		ps.turn(r.id("Lid" + side), -0.98 * float(a["blink"]) - 0.10 * sit2)
	ps.turn(r.id("Barrel"), 0.10 * sin(2.0 * c + 2.2) * mw + 0.22 * mw - 0.25 * sit2, 0.0, 0.14 * sin(c + 0.6) * mw)
	# the tail says it all
	var up := 0.75 * trot + 0.35 * mw + 0.55 * al + 0.85 * gal
	var wag := (0.42 + 0.30 * al) * (1.0 - 0.45 * mw) * (0.55 + 0.45 * sin(t * 0.6 + sd))
	var wf := t * (9.5 + 4.0 * al)
	ps.turn(r.id("Tail1"), -up - 0.25 * sit2, wag * sin(wf) + 0.08 * sin(c) * mw, 0.0)
	ps.turn(r.id("Tail2"), -0.20 * up - 0.95 * sit2, wag * 0.7 * sin(wf - 0.7), wag * 0.4 * sin(wf - 0.7))
	ps.turn(r.id("Tail3"), -0.18 * up - 0.10 * sit2, wag * 0.7 * sin(wf - 1.4), wag * 0.4 * sin(wf - 1.4))
	ps.turn(r.id("Tail4"), -0.22 * up, wag * 0.7 * sin(wf - 2.1), 0.0)
	# feet
	var legs: Array = a["legs"]
	for k in 4:
		var hind := k >= 2
		var at := Vector3(0, a["fy"][k], a["fz"][k])
		var tip: float = a["fp"][k]
		if hind:
			at += Vector3((0.035 if k == 3 else -0.035), 0, -0.285) * sit2
			tip += 1.12 * sit2
		else:
			at += Vector3(0, 0, 0.035) * sit2
		if al > 0.01 and bark > 0.0 and not hind:
			at.y += 0.02 * bark
		Kit.plant(ps, legs[k], at, tip, 0.0 if at.y < 0.01 else 0.7, (-0.25 if k == 2 else 0.25) * sit2 if hind else 0.0)
