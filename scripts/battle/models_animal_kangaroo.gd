extends RefCounted
## A red kangaroo with a small pack in its pouch. 1.6 m when it stands up. st: speed, turn, alert (true: up as tall as it goes,
## ears forward), hop (true: one small hop where it stands; false and true again for the next. Now and then it does one by itself).
## It moves like the real thing (the owner: "all the marsupials kind of jump and hop around, just to be authentic"):
##   from about 1.5 m/s   bounds, both hind feet together: further and flatter when it's faster (4 m and more at 9.5 m/s), forepaws
##                        tucked in, the heavy tail down as the body goes up and up as it comes down
##   below 1.2 m/s        on five legs: forepaws and tail hold it up while both hind legs swing through, then the other way round
## Feet that are down stay where they are at every speed.

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const RED := Color(0.62, 0.35, 0.21)
const PALE := Color(0.88, 0.79, 0.67)
const DARK := Color(0.21, 0.14, 0.11)
const BALL := Vector3(0.135, 0.030, -0.13)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("kangaroo", _made[0], _made[1], _made[2], {"tall": 0.0, "lean": 0.0, "five": 1.0, "pm": 0.0, "hp": -1.0, "asked": false, "want": false, "hop_in": 4.0 + randf() * 8.0,
		"legs": Kit.legs(_made[0], [["LegHL", "ShinHL", "FootHL", "ToeHL"], ["LegHR", "ShinHR", "FootHR", "ToeHR"]])})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.72, 0.12), 0.18)
	r.bone("Spine", "Root", Vector3(0, 0.92, 0.04), 0.16)
	r.bone("Chest", "Spine", Vector3(0, 1.10, -0.02), 0.12)
	r.bone("Neck", "Chest", Vector3(0, 1.24, -0.055), 0.08)
	r.bone("Head", "Neck", Vector3(0, 1.375, -0.10), 0.05)
	r.bone("Jaw", "Head", Vector3(0, 1.355, -0.155), 0.02)
	r.pair("Ear%s", "Head", Vector3(0.040, 1.470, -0.095), 0.02)
	r.pair("Lid%s", "Head", Vector3(0.06, 1.42, -0.18))
	r.pair("Arm%s", "Chest", Vector3(0.115, 1.155, -0.055), 0.05)
	r.pair("Fore%s", "Arm%s", Vector3(0.135, 0.985, -0.075), 0.035)
	r.pair("Hand%s", "Fore%s", Vector3(0.105, 0.865, -0.205), 0.02)
	r.bone("Pack", "Root", Vector3(0, 0.80, -0.16))
	r.bone("Tail1", "Root", Vector3(0, 0.62, 0.27), 0.12)
	r.bone("Tail2", "Tail1", Vector3(0, 0.40, 0.44), 0.10)
	r.bone("Tail3", "Tail2", Vector3(0, 0.21, 0.63), 0.09)
	r.bone("Tail4", "Tail3", Vector3(0, 0.095, 0.86), 0.08)
	r.bone("Tail5", "Tail4", Vector3(0, 0.055, 1.12), 0.07)
	r.pair("LegH%s", "Root", Vector3(0.115, 0.70, 0.09), 0.13)
	r.pair("ShinH%s", "LegH%s", Vector3(0.150, 0.50, -0.145), 0.07)
	r.pair("FootH%s", "ShinH%s", Vector3(0.138, 0.095, 0.165), 0.04)
	r.pair("ToeH%s", "FootH%s", BALL, 0.03)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# shaped like a pear
	s.egg("Root", Vector3(0, 0.74, 0.06), Vector3(0.195, 0.235, 0.205), 0.08)
	s.egg("Spine", Vector3(0, 0.95, 0.015), Vector3(0.150, 0.20, 0.155), 0.12)
	s.egg("Chest", Vector3(0, 1.13, -0.025), Vector3(0.122, 0.15, 0.115), 0.10)
	s.tube("Neck", [Vector3(0, 1.19, -0.045), Vector3(0, 1.36, -0.10)], [0.092, 0.056], 0.07)
	# a deer's face with a long nose
	s.egg("Head", Vector3(0, 1.412, -0.135), Vector3(0.064, 0.066, 0.082), 0.03)
	s.tube("Head", [Vector3(0, 1.400, -0.175), Vector3(0, 1.372, -0.300)], [0.050, 0.031], 0.03, Vector3(0.92, 1, 1))
	s.egg2("Head", Vector3(0.016, 1.360, -0.300), Vector3(0.019, 0.023, 0.028), 0.012)
	s.egg2("Head", Vector3(0.042, 1.437, -0.165), Vector3(0.020, 0.014, 0.026), 0.016)
	s.part = 1
	s.tube("Jaw", [Vector3(0, 1.366, -0.150), Vector3(0, 1.348, -0.276)], [0.031, 0.0165], 0.01)
	s.part = 0
	s.tube2("Ear%s", [Vector3(0.036, 1.468, -0.098), Vector3(0.058, 1.530, -0.096), Vector3(0.070, 1.590, -0.096), Vector3(0.070, 1.638, -0.098)], [0.020, 0.031, 0.028, 0.013], 0.012, Vector3(1, 1, 0.60))
	s.carve2("Ear%s", Vector3(0.060, 1.550, -0.118), Vector3(0.017, 0.050, 0.014), 0.010, Vector3(0, 0, -0.16))
	# small arms, huge legs
	s.tube2(["Arm%s", "Fore%s"], [Vector3(0.105, 1.15, -0.055), Vector3(0.135, 0.985, -0.075), Vector3(0.105, 0.870, -0.200)], [0.052, 0.036, 0.024], 0.04)
	s.egg2("Hand%s", Vector3(0.100, 0.848, -0.222), Vector3(0.023, 0.030, 0.022), 0.012, Vector3(-0.5, 0, 0))
	s.egg2("LegH%s", Vector3(0.135, 0.615, 0.005), Vector3(0.090, 0.165, 0.185), 0.07, Vector3(-0.70, 0, 0))
	s.tube2(["LegH%s", "ShinH%s"], [Vector3(0.120, 0.67, 0.06), Vector3(0.150, 0.50, -0.130), Vector3(0.140, 0.11, 0.155)], [0.130, 0.078, 0.036], 0.05)
	s.tube2(["FootH%s", "ToeH%s"], [Vector3(0.138, 0.055, 0.165), Vector3(0.136, 0.042, -0.02), Vector3(0.135, 0.034, -0.13), Vector3(0.135, 0.026, -0.265)], [0.040, 0.037, 0.034, 0.024], 0.03, Vector3(1, 0.9, 1))
	s.egg2("ToeH%s", Vector3(0.163, 0.024, -0.175), Vector3(0.017, 0.020, 0.055), 0.012)
	s.tube(["Tail1", "Tail2", "Tail3", "Tail4", "Tail5"], [Vector3(0, 0.64, 0.23), Vector3(0, 0.40, 0.44), Vector3(0, 0.21, 0.63), Vector3(0, 0.098, 0.86), Vector3(0, 0.055, 1.12), Vector3(0, 0.040, 1.36)], [0.135, 0.092, 0.075, 0.058, 0.042, 0.016], 0.12)
	# the pouch: a fold across the belly
	s.egg("Root", Vector3(0, 0.735, -0.115), Vector3(0.115, 0.105, 0.075), 0.05)
	s.carve("Root", Vector3(0, 0.850, -0.175), Vector3(0.095, 0.030, 0.050), 0.018, Vector3(0.35, 0, 0))
	var nz := FastNoiseLite.new()
	nz.seed = 14
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 7.0, p.y * 7.0, p.z * 7.0)
		var c := RED
		var ax := absf(p.x)
		var pale := 0.0
		var d := 0.0
		if p.y > 1.31 and p.z < -0.04:
			# a white stripe from the mouth to the eye, dark nose and mouth
			pale = Kit.ss(0.018, 0.028, ax) * (1.0 - Kit.ss(1.385, 1.40, p.y + (p.z + 0.23) * 0.16)) * Kit.ss(0.11, 0.15, -p.z)
			pale = maxf(pale, 1.0 - Kit.ss(1.345, 1.365, p.y + 0.02 * w))
			d = Kit.ss(0.285, 0.312, -p.z) * 0.85
			d = maxf(d, Kit.ss(0.022, 0.030, ax) * (1.0 - Kit.ss(0.004, 0.016, absf(p.y - 1.392 + (p.z + 0.25) * 0.25))) * Kit.ss(0.20, 0.23, -p.z) * 0.55)
			if s.making == 1 and n.y > 0.35:
				return Color(0.45, 0.17, 0.17, 0.0)
			if p.y > 1.50 and n.z < -0.3:
				pale = 0.55
		elif p.y > 0.30 and p.z < 0.16:
			pale = Kit.ss(0.05, 0.42, -n.z + 0.10 * w - Kit.ss(0.10, 0.16, ax) * 0.5) * 0.95
			pale *= 1.0 - 0.85 * Kit.ss(0.085, 0.130, ax) * Kit.ss(0.68, 0.58, p.y)      # its knees are red: they stick up when it crouches
		elif p.y <= 0.30 and p.z < 0.30:
			pale = 0.35 * (1.0 - Kit.ss(0.06, 0.30, p.y))
			d = Kit.ss(0.14, 0.24, -p.z) * 0.8
		if p.z > 0.30:
			pale = maxf(pale, 0.7 * Kit.ss(0.1, 0.8, -n.y))
			d = Kit.ss(1.12, 1.30, p.z) * 0.8
		if p.y < 0.90 and p.y > 0.79 and p.z < -0.16 and ax > 0.08:
			d = 0.0
		c = c.lerp(PALE, pale).lerp(DARK, d)
		if p.y < 0.90 and ax > 0.075 and p.z < -0.19 and p.y > 0.80:
			c = c.lerp(DARK, 0.6)               # hands
		var j := nz.get_noise_3d(p.x * 30.0, p.y * 30.0, p.z * 30.0) * 0.045
		return Color(c.r + j, c.g + j, c.b + j, 0.9)
	s.flow = func(p: Vector3) -> Vector3:
		if p.y > 1.33:
			return Vector3(p.x * 3.0, (p.y - 1.40) * 4.0, 1.0)
		if p.z > 0.32:
			return Vector3(0, -0.4, 1.0)
		return Vector3(p.x, -1.0, 0.15)
	s.ao = 0.06
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.13, 1.29, -0.37), Vector3(0.13, 1.66, -0.02))
	var cover: Array = [Kit.box(Vector3(-0.3, 1.325, -0.5), Vector3(0.3, 1.8, 0.2))]
	var feet: Array = []
	for sx: float in [-1.0, 1.0]:
		feet.append(Kit.box(Vector3(sx * 0.138 - 0.075, -0.01, -0.32), Vector3(sx * 0.138 + 0.075, 0.16, 0.25)))
		cover.append(Kit.box(Vector3(sx * 0.138 - 0.12, -0.2, -0.4), Vector3(sx * 0.138 + 0.12, 0.125, 0.215)))
	s.mesh(g, Kit.box(Vector3(-0.27, -0.02, -0.32), Vector3(0.27, 1.40, 1.42)), 0.045, cover)
	s.mesh(g, head, 0.0165)
	s.mesh(g, Kit.box(Vector3(-0.045, 1.31, -0.31), Vector3(0.045, 1.41, -0.10)), 0.0145, [], 1)
	for b: AABB in feet:
		s.mesh(g, b, 0.024)
	s.locks(g, 420, func(p: Vector3, n: Vector3) -> float:
		if p.y > 1.30 or p.y < 0.25:
			return 0.0
		if p.z < -0.10 and p.y < 0.92 and p.y > 0.60 and absf(p.x) < 0.14:
			return 0.0
		return 0.030 if n.z > -0.3 else 0.036, 3, 0.18)
	# face
	g.on("Head", 0.65).egg(Vector3(0, 1.382, -0.326), Vector3(0.018, 0.014, 0.011), Color(0.06, 0.05, 0.05), 10, 6)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.010, 1.379, -0.3345), Vector3(0.005, 0.004, 0.003), Color(0.0, 0.0, 0.0), 6, 4)
	g.eyes(s, "Head", "Lid%s", Vector3(0.40, 1.428, -0.48), Vector3(0.0, 1.420, -0.10), 0.0190, Vector3(0.90, 0.04, -0.80), Color(0.26, 0.14, 0.07), Color(0.30, 0.18, 0.12), Color(0.08, 0.05, 0.04), 0.66, 0.60, 0.40)
	for sx: float in [-1.0, 1.0]:
		var e := r.at[r.id("Lid" + ("L" if sx < 0.0 else "R"))]
		g.on("Lid" + ("L" if sx < 0.0 else "R"), 0.1)
		var fw := Vector3(sx * 0.90, 0, -0.80).normalized()
		var sd := Vector3(sx * 0.80, 0, 0.90).normalized()
		for i in 4:
			var q := (i - 1.5) * 0.42
			var o := fw * cos(q) + sd * sin(q)
			g.tube([e + o * 0.0205 + Vector3(0, 0.009, 0), e + o * 0.034 + Vector3(0, 0.013, 0)], [0.0018, 0.0004], Color(0.05, 0.03, 0.03), 4)
	# fingers and claws
	for sx: float in [-1.0, 1.0]:
		g.on("Hand" + ("L" if sx < 0.0 else "R"), 0.3)
		for i in 4:
			var x := sx * (0.100 + (i - 1.5) * 0.011)
			g.tube([Vector3(x, 0.832, -0.228), Vector3(x, 0.808, -0.240), Vector3(x, 0.788, -0.236)], [0.0070, 0.0058, 0.0015], Color(0.13, 0.09, 0.08), 5)
		g.on("ToeH" + ("L" if sx < 0.0 else "R"), 0.3)
		g.tube([Vector3(sx * 0.135, 0.030, -0.278), Vector3(sx * 0.135, 0.022, -0.305), Vector3(sx * 0.135, 0.006, -0.325)], [0.014, 0.011, 0.002], Color(0.11, 0.09, 0.08), 6)
		g.tube([Vector3(sx * 0.165, 0.024, -0.222), Vector3(sx * 0.166, 0.006, -0.246)], [0.009, 0.0015], Color(0.11, 0.09, 0.08), 5)
	# the pack that rides in the pouch: canvas, a flap, two straps and a buckle
	var canvas := Color(0.36, 0.38, 0.24)
	var strap := Color(0.46, 0.33, 0.19)
	g.on("Pack", 0.08)
	g.box(Vector3(0, 0.835, -0.170), Vector3(0.130, 0.120, 0.066), canvas, Vector3(-0.10, 0, 0), 0.25)
	g.box(Vector3(0, 0.884, -0.176), Vector3(0.140, 0.034, 0.080), canvas.lightened(0.10), Vector3(-0.10, 0, 0), 0.35)
	for x: float in [-0.036, 0.036]:
		g.box(Vector3(x, 0.868, -0.215), Vector3(0.016, 0.060, 0.007), strap, Vector3(-0.12, 0, 0), 0.2)
		g.on("Pack", 0.6).box(Vector3(x, 0.852, -0.2195), Vector3(0.020, 0.014, 0.006), Color(0.80, 0.70, 0.40), Vector3(-0.12, 0, 0), 0.2)
		g.on("Pack", 0.08)
	g.tube([Vector3(-0.030, 0.902, -0.176), Vector3(-0.022, 0.925, -0.180), Vector3(0.022, 0.925, -0.180), Vector3(0.030, 0.902, -0.176)], [0.006, 0.006, 0.006, 0.006], strap, 6)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 190.0, "hair": 0.34, "clump": 0.7})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt, 1.0)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	var sp: float = a["sp"]
	var mw: float = a["mw"]
	var bend: float = a["bend"]
	# on five legs when it's in no hurry
	var five := Kit.ease_to(a["five"], 1.0 - Kit.ss(1.15, 1.50, sp), dt, 6.0)
	a["five"] = five
	var pm := Kit.ease_to(a["pm"], 1.0 if sp > 0.06 else 0.0, dt, 4.0)      # it gets down and up again without a jerk
	a["pm"] = pm
	var w5 := five * pm * pm * (3.0 - 2.0 * pm)      # how much it goes on five
	var hw := (1.0 - five) * mw            # how much it bounds
	# one step: down (both hind feet stay put), then through the air - or, on five legs, carried by paws and tail
	var f := lerpf(lerpf(1.7, 2.25, Kit.ss(1.2, 5.0, sp)), lerpf(0.80, 1.40, Kit.ss(0.2, 1.1, sp)), five)
	var stride := maxf(sp / f, 0.001)
	var duty := minf(lerpf(lerpf(0.44, 0.27, Kit.ss(1.2, 7.0, sp)), 0.52, five), 0.95 / stride)
	var ph := fposmod(float(a["ph"]) + f * dt * Kit.ss(0.02, 0.12, sp), 1.0)
	a["ph"] = ph
	a["c"] = ph * TAU
	var tf := (1.0 - duty) / f
	var high := 9.8 / 8.0 * tf * tf * 1.35 * (1.0 - five)
	var half := duty * stride * 0.5
	var roll := lerpf(0.90, 0.42, five)     # how far the feet roll over their toes
	var fz := 0.0
	var fy := 0.0
	var fp := 0.0
	var y := 0.0
	var push := 0.0
	var air := 0.0
	var rise := 0.0                        # going up 1 ... coming down -1
	if ph < duty:
		var s := ph / duty
		fz = lerpf(-half, half, s)
		fp = -1.20 * Kit.ss(0.30, 1.0, s) * roll
		push = sin(PI * s)
		y = -0.095 * push * (1.0 - five)
		rise = -cos(PI * s)
	else:
		var s := (ph - duty) / (1.0 - duty)
		air = sin(PI * s)
		y = high * 4.0 * s * (1.0 - s)
		fz = lerpf(half, -half, s * s * (3.0 - 2.0 * s))
		fy = y * 0.92 + lerpf(0.050, 0.045, five) * air
		fp = (-1.20 * (1.0 - Kit.ss(0.0, 0.55, s)) - 0.22 * air) * roll + 0.16 * sin(PI * Kit.ss(0.65, 1.0, s))
		rise = cos(PI * s)
	# ---- one small hop where it stands
	var alert := bool(st.get("alert", false))
	var asked := bool(st.get("hop", false))
	if asked and not bool(a["asked"]):
		a["want"] = true
	a["asked"] = asked
	a["hop_in"] = float(a["hop_in"]) - dt
	var hp: float = a["hp"]
	if hp >= 0.0:
		hp += dt / 0.62
		if hp >= 1.0:
			hp = -1.0
	elif mw < 0.15 and (bool(a["want"]) or (float(a["hop_in"]) < 0.0 and float(a["still"]) > 2.0 and not alert)):
		hp = 0.0
		a["want"] = false
		a["hop_in"] = randf_range(8.0, 18.0)
	a["hp"] = hp
	var jy := 0.0
	var jair := 0.0
	var jdip := 0.0
	var jrise := 0.0
	if hp >= 0.0:
		var u := clampf((hp - 0.24) / 0.52, 0.0, 1.0)
		jdip = sin(PI * clampf(hp / 0.28, 0.0, 1.0)) + 0.7 * sin(PI * clampf((hp - 0.72) / 0.28, 0.0, 1.0))
		jair = sin(PI * u)
		jy = 0.17 * 4.0 * u * (1.0 - u)
		jrise = cos(PI * u) * jair * 1.6
	var lean := Kit.ease_to(a["lean"], (0.38 * Kit.ss(0.05, 0.5, sp) + 0.46 * Kit.ss(1.2, 4.0, sp) + 0.10 * Kit.ss(4.0, 8.0, sp)) * (1.0 - five), dt, 5.0)
	a["lean"] = lean
	var want := 1.0 if (alert or float(a["still"]) > 1.0) else 0.0
	var tall := Kit.ease_to(a["tall"], want, dt, 3.0)
	a["tall"] = tall
	var br := sin(t * (1.7 + 2.5 * mw) + sd)
	var up := tall * (1.0 + 0.6 * float(alert))
	var rock := (0.13 * sin(TAU * ph + 0.9) - 0.03) * hw * clampf(sp * 0.35, 0.3, 1.0)
	# on five legs its behind goes up and forward over the tail while the hind legs swing
	var hump := Kit.ss(0.0, 1.0, air) * w5
	var pit := -lean + rock + 0.07 * up - 1.35 * w5 - 0.25 * hump
	ps.turn(0, pit, 0.0, -bend * 0.25 * mw, Vector3(0, y * hw - 0.050 * hw - 0.03 * lean + 0.045 * up + 0.003 * br - 0.200 * w5 + 0.120 * hump + jy - 0.085 * jdip, 0.04 * lean + 0.10 * w5))
	ps.turn(r.id("Spine"), -0.05 * lean + 0.08 * push * hw - 0.06 * air * hw + 0.02 * up - 0.30 * w5 + 0.06 * push * w5 - 0.07 * jdip + 0.05 * jair, bend * 0.3 + float(a["ly"]) * 0.10 * tall, 0.0)
	ps.turn(r.id("Chest"), 0.10 * lean + 0.06 * push * hw + 0.012 * br - 0.02 * w5, bend * 0.3 + float(a["ly"]) * 0.18 * tall, 0.0)
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	ps.turn(r.id("Neck"), lean * 0.42 - rock * 0.5 - 0.05 * up + lp * 0.4 + 0.80 * w5 + 0.12 * hump, ly * 0.35 + bend * 0.3, 0.0)
	ps.turn(r.id("Head"), lean * 0.50 - rock * 0.5 - 0.04 * up + lp * 0.8 - 0.10 * push * hw + 0.62 * w5 + 0.10 * hump + 0.05 * jdip, ly * 0.55, 0.08 * sin(t * 0.33 + sd * 2.0) * (1.0 - mw))
	ps.turn(r.id("Jaw"), 0.03 - 0.04 * smoothstep(0.0, 0.3, sin(t * 0.39 + sd)) * (1.0 + sin(t * 9.0)) * (1.0 - mw), 0.05 * sin(t * 9.0 + 1.5) * (1.0 - mw))
	# scratches its chest now and then
	var itch := smoothstep(0.80, 0.90, sin(t * 0.31 + sd)) * tall * (1.0 - jair)
	# forepaws on five legs: down while the hind feet are in the air (a little longer at both ends), then forward together
	var ps0 := fposmod(ph - duty + 0.03, 1.0)
	var pd := minf(1.0 - duty + 0.06, 0.42 / stride)
	var pz := 0.0
	var py := 0.0
	if ps0 < pd:
		pz = lerpf(-0.5, 0.5, ps0 / pd) * pd * stride
	else:
		var s := (ps0 - pd) / (1.0 - pd)
		pz = lerpf(0.5, -0.5, s * s * (3.0 - 2.0 * s)) * pd * stride
		py = 0.085 * sin(PI * s)
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		ps.turn(r.id("Ear" + side), 0.55 * lean - 0.12 * up + 0.14 * rise * hw + 0.18 * jrise, sg * (sin(t * 0.9 + sd + sx * 2.6) * 0.45 * (1.0 - mw) - 0.2 * lean), sg * (-0.02 - 0.12 * lean + 0.30 * fl))
		ps.turn(r.id("Lid" + side), -1.05 * float(a["blink"]))
		var it := itch if sx == 1 else 0.0
		var sc := sin(t * 17.0) * it
		var ia := r.id("Arm" + side)
		var jf := r.id("Fore" + side)
		var ih := r.id("Hand" + side)
		# tucked in when it bounds
		ps.turn(ia, 0.42 * lean + 0.10 * push * hw - 0.08 * air * hw + 0.05 * sin(t * 1.1 + sx) * (1.0 - mw) - 0.05 * it + 0.12 * jair, 0.0, sg * (0.04 - 0.10 * it - 0.05 * lean))
		ps.turn(jf, 0.80 * lean + 0.12 * air * hw + 0.65 * it + 0.22 * sc + 0.25 * jair, sg * (0.55 * it + 0.25 * lean), 0.0)
		ps.turn(ih, -0.70 * lean - 0.5 * it + 0.35 * sc + 0.06 * sin(t * 1.7 + sx * 2.0), 0.0)
		if w5 > 0.001:
			var p := ps.p[ih].lerp(Vector3(sg * 0.085, 0.052 + py, -0.275 + pz), w5)
			var q := ps.q[ih].slerp(Quaternion(Vector3.RIGHT, 1.12 - 7.0 * py), w5)
			var pole := ((ps.p[jf] - (ps.p[ia] + ps.p[ih]) * 0.5).normalized()).lerp(Vector3(sg * 0.35, 0.1, 1.0), w5)
			ps.leg(ia, jf, ih, p, 0.0, pole)
			ps.world(ih, q)
	ps.turn(r.id("Pack"), -0.10 * push * hw + 0.06 * air * hw + 1.0 * w5, 0.0, 0.0, Vector3(0, 0.012 * air * hw - 0.008 * push * hw + 0.012 * jair, 0))
	# the tail, a third of its weight: down as the body goes up, up as it comes down. On five legs it's the fifth
	var sw := 0.115 * rise * hw * clampf(sp * 0.4, 0.5, 1.0) + 0.045 * jrise
	var fl2 := Kit.ss(0.3, 0.75, lean)
	var st5 := air * w5                     # it pushes: stretched out behind, pressed on the ground
	ps.turn(r.id("Tail1"), lean * 0.12 - rock + sw - 0.09 * up + 1.35 * w5 + 0.45 * hump - 0.05 * push * w5 + 0.06 * jdip - 0.10 * jair, -bend * 0.4)
	ps.turn(r.id("Tail2"), 0.10 * fl2 + sw * 0.8 + 0.03 * up + 0.10 * st5 - 0.05 * push * w5 - 0.02 * jdip, -bend * 0.4 + 0.02 * sin(t * 0.8))
	ps.turn(r.id("Tail3"), 0.10 * fl2 + sw * 0.8 + 0.02 * up + 0.02 * st5, -bend * 0.3)
	ps.turn(r.id("Tail4"), 0.02 * fl2 + sw * 0.8 + 0.02 * up - 0.05 * st5, 0.04 * sin(t * 1.3 + sd) * (1.0 - mw))
	ps.turn(r.id("Tail5"), -0.10 * fl2 + sw * 0.8 + 0.01 * up - 0.04 * st5, 0.10 * sin(t * 1.3 + sd - 0.6) * (1.0 - mw))
	var legs: Array = a["legs"]
	for k in 2:
		var p := Vector3(0, fy * mw + jy * 0.94 + 0.035 * jair, fz * mw)
		Kit.plant(ps, legs[k], p, fp * mw - 0.75 * jair, 0.0 if p.y < 0.005 else 0.8)
