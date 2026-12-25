extends RefCounted
## A grey-blue city pigeon with a tiny camera on its chest. 0.33 m from beak to tail. st: speed, turn; fly (true: wings out,
## feet tucked in; it flaps, and glides now and then; origin = 0.15 m under its body), flap (true / false: only that one),
## graze (true: pecks; without it, it pecks by itself now and then), alert (true: neck long, stands still).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const GREY := Color(0.56, 0.61, 0.70)
const PALE := Color(0.72, 0.76, 0.82)
const SLATE := Color(0.27, 0.31, 0.40)
const BLACK := Color(0.11, 0.12, 0.15)
const GAIT := {"h": 0.11, "smax": 0.085, "lift": 0.022, "heel": 0.8, "fold": 1.1, "duty": 0.60, "stride": 0.9}
const TOE := Vector3(0.026, 0.006, -0.004)

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("pigeon", _made[0], _made[1], _made[2], {"air": 0.0, "gl": 0.0, "glt": 3.0, "pk": 0.0, "pkt": 2.0,
		"legs": Kit.legs(_made[0], [["LegHL", "ShinHL", "FootHL", "ToeHL"], ["LegHR", "ShinHR", "FootHR", "ToeHR"]])})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.150, 0.015), 0.03)
	r.bone("Neck", "Root", Vector3(0, 0.182, -0.055), 0.025)
	r.bone("Neck2", "Neck", Vector3(0, 0.212, -0.074), 0.018)
	r.bone("Head", "Neck2", Vector3(0, 0.240, -0.084), 0.012)
	r.bone("Jaw", "Head", Vector3(0, 0.244, -0.106), 0.005)
	r.pair("Lid%s", "Head", Vector3(0.018, 0.25, -0.097))
	r.bone("Tail1", "Root", Vector3(0, 0.150, 0.095), 0.02)
	r.pair("Fold%s", "Root", Vector3(0.040, 0.172, -0.040), 0.02)
	r.pair("WingA%s", "Root", Vector3(0.034, 0.176, -0.032), 0.02)
	r.pair("WingB%s", "WingA%s", Vector3(0.130, 0.180, -0.062), 0.02)
	r.pair("WingC%s", "WingB%s", Vector3(0.205, 0.180, -0.052), 0.02)
	r.bone("Cam", "Root", Vector3(0, 0.15, -0.10))
	r.pair("LegH%s", "Root", Vector3(0.024, 0.122, 0.002), 0.02)
	r.pair("ShinH%s", "LegH%s", Vector3(0.028, 0.090, -0.020), 0.015)
	r.pair("FootH%s", "ShinH%s", Vector3(0.026, 0.055, 0.020), 0.01)
	r.pair("ToeH%s", "FootH%s", TOE, 0.01)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	s.egg("Root", Vector3(0, 0.146, 0.010), Vector3(0.056, 0.055, 0.098), 0.02, Vector3(0.20, 0, 0))
	s.egg("Root", Vector3(0, 0.152, -0.044), Vector3(0.052, 0.056, 0.050), 0.03)
	s.tube("Tail1", [Vector3(0, 0.150, 0.070), Vector3(0, 0.146, 0.118)], [0.040, 0.016], 0.03, Vector3(1, 0.75, 1))
	s.tube(["Neck", "Neck2"], [Vector3(0, 0.174, -0.048), Vector3(0, 0.212, -0.072), Vector3(0, 0.240, -0.084)], [0.043, 0.029, 0.0215], 0.03)
	s.egg("Head", Vector3(0, 0.2475, -0.090), Vector3(0.0195, 0.0195, 0.0235), 0.010)
	s.egg2("LegH%s", Vector3(0.026, 0.108, 0.002), Vector3(0.018, 0.027, 0.023), 0.012, Vector3(-0.4, 0, 0))
	# the harness, on the bare body: the folded wings lie over it
	var g := Kit.Geo.new(r)
	var web := Color(0.93, 0.42, 0.10)
	s.strap(g, Vector3(0, 0.150, 0.010), Vector3(0, 0.12, 1.0), 0.0085, 0.0028, web, 24, Vector2(0, TAU), Vector3.UP, "Root")
	s.strap(g, Vector3(0, 0.168, -0.050), Vector3(0, 0.75, -0.60), 0.0085, 0.0028, web, 24)
	for i in 4:
		var z0 := -0.018 + i * 0.008
		g.on("Root", 0.12).box(s.hit(Vector3(0, 0.4, z0), Vector3.DOWN) + Vector3(0, 0.001, 0), Vector3(0.0085, 0.003, 0.0095), web, Vector3(0.45 - i * 0.12, 0, 0), 0.2)
	var ch := s.hit(Vector3(0, 0.146, -0.4), Vector3(0, 0, 1))
	# the folded wings are pieces of their own: in the air they shrink away and the spread ones take over
	s.part = 1
	s.tube2("Fold%s", [Vector3(0.042, 0.172, -0.048), Vector3(0.0530, 0.162, 0.000), Vector3(0.0470, 0.157, 0.055), Vector3(0.0260, 0.155, 0.112), Vector3(0.0080, 0.154, 0.152)], [0.022, 0.034, 0.029, 0.016, 0.004], 0.006, Vector3(0.36, 1, 1))
	s.part = 0
	var nz := FastNoiseLite.new()
	nz.seed = 2
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 40.0, p.y * 40.0, p.z * 40.0)
		var c := GREY
		if p.z < -0.02 and p.y > 0.135 and absf(p.x) < 0.052:
			# the neck shines green, and purple lower down
			var up := p.y + (p.z + 0.06) * -0.35
			c = GREY.lerp(Color(0.44, 0.33, 0.52), Kit.ss(0.140, 0.165, up + w * 0.006))
			c = c.lerp(Color(0.16, 0.46, 0.40), Kit.ss(0.178, 0.198, up + w * 0.008))
			c = c.lerp(SLATE, Kit.ss(0.218, 0.230, p.y))
		elif p.z > 0.055:
			c = GREY.lerp(PALE, Kit.ss(0.055, 0.075, p.z))
		if p.y < 0.115:
			c = c.lerp(PALE, 0.35)
		return Color(c.r + w * 0.02, c.g + w * 0.02, c.b + w * 0.02, 0.8)
	s.flow = func(p: Vector3) -> Vector3:
		return Vector3(0, -1.0, 0.6) if p.z < -0.05 else Vector3(0, -0.15, 1.0)
	s.ao = 0.018
	s.ao_dark = 0.6
	var head := Kit.box(Vector3(-0.032, 0.206, -0.125), Vector3(0.032, 0.275, -0.052))
	s.mesh(g, Kit.box(Vector3(-0.075, 0.07, -0.112), Vector3(0.075, 0.235, 0.145)), 0.0105, [Kit.box(Vector3(-0.1, 0.216, -0.2), Vector3(0.1, 0.4, 0.0))])
	s.mesh(g, head, 0.0062)
	var back := s.paint
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var c := PALE.lerp(GREY, 0.45)
		# two black bars across the wing, dark tips
		for q: float in [0.030, 0.064]:
			var d := absf(p.z - q + (p.y - 0.160) * 0.55)
			c = c.lerp(BLACK, (1.0 - Kit.ss(0.0055, 0.0085, d)) * (1.0 - Kit.ss(0.176, 0.184, p.y)))
		c = c.lerp(SLATE, Kit.ss(0.084, 0.100, p.z))
		return Color(c.r, c.g, c.b, 0.8)
	s.mesh(g, Kit.box(Vector3(-0.085, 0.10, -0.085), Vector3(0.085, 0.215, 0.170)), 0.0092, [], 1)
	s.paint = back
	# beak with its white bump, orange eyes
	g.on("Head", 0.35).tube([Vector3(0, 0.2475, -0.104), Vector3(0, 0.2460, -0.119), Vector3(0, 0.2405, -0.1315)], [0.0066, 0.0050, 0.0006], Color(0.20, 0.19, 0.21), 8, Vector3.RIGHT, 0.8)
	g.on("Jaw", 0.35).tube([Vector3(0, 0.2430, -0.103), Vector3(0, 0.2410, -0.118), Vector3(0, 0.2390, -0.1275)], [0.0050, 0.0034, 0.0004], Color(0.24, 0.22, 0.24), 7, Vector3.RIGHT, 0.9)
	g.on("Head", 0.2)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.0028, 0.2515, -0.1115), Vector3(0.0036, 0.0032, 0.0056), Color(0.92, 0.90, 0.88), 8, 5, Vector3(-0.35, 0, 0))
	g.eyes(s, "Head", "Lid%s", Vector3(0.10, 0.2525, -0.128), Vector3(0.0, 0.2505, -0.0905), 0.0056, Vector3(1.0, 0.05, -0.42), Color(0.98, 0.45, 0.10), Color(0.52, 0.55, 0.60), Color(0.95, 0.42, 0.10), 0.52, 0.85, 0.32)
	# legs and toes
	var pink := Color(0.85, 0.36, 0.34)
	for sx: float in [-1.0, 1.0]:
		var sd := "L" if sx < 0.0 else "R"
		g.rope(["LegH" + sd, "ShinH" + sd, "ShinH" + sd, "FootH" + sd], [Vector3(sx * 0.0255, 0.112, -0.004), Vector3(sx * 0.0275, 0.090, -0.012), Vector3(sx * 0.0265, 0.072, 0.004), Vector3(sx * 0.026, 0.055, 0.019)],
			[0.0185, 0.0145, 0.0095, 0.0055], [Color(PALE.r * 0.9, PALE.g * 0.9, PALE.b * 0.9, 0.8)], 8, 0.06)
		g.on("FootH" + sd, 0.2).tube([Vector3(sx * 0.026, 0.060, 0.021), Vector3(sx * 0.026, 0.045, 0.014), Vector3(sx * 0.026, 0.008, -0.003)], [0.0052, 0.0036, 0.0038], pink, 6)
		g.on("ToeH" + sd, 0.2)
		for q: float in [-0.55, 0.0, 0.55]:
			var d := Vector3(sin(q), 0, -cos(q))
			g.tube([TOE * Vector3(sx, 1, 1), TOE * Vector3(sx, 1, 1) + d * 0.014 + Vector3(0, 0.001, 0), TOE * Vector3(sx, 1, 1) + d * 0.028 - Vector3(0, 0.002, 0)], [0.0038, 0.0032, 0.0022], pink, 5)
			g.tube([TOE * Vector3(sx, 1, 1) + d * 0.027 - Vector3(0, 0.002, 0), TOE * Vector3(sx, 1, 1) + d * 0.034 - Vector3(0, 0.005, 0)], [0.0018, 0.0004], BLACK, 4)
		g.tube([TOE * Vector3(sx, 1, 1), Vector3(sx * 0.026, 0.004, 0.016)], [0.0034, 0.0018], pink, 5)
	# the tail: a fan with a black band
	g.on("Tail1", 0.1)
	for i in 9:
		var q := (i - 4) * 0.075
		var a0 := Vector3(q * 0.06, 0.148 - absf(q) * 0.006 + 0.0006 * i, 0.088)
		var a1 := a0 + Vector3(sin(q), -0.05, cos(q)).normalized() * 0.092
		var mid := a0.lerp(a1, 0.72)
		g.leaf(a0, mid, 0.0095, Vector3(q * 0.3, 1, 0), Color(PALE.r, PALE.g, PALE.b, 0.6), Color(GREY.r, GREY.g, GREY.b, 0.6), 0.8, 1.0)
		g.leaf(mid - (a1 - a0) * 0.06, a1, 0.0092, Vector3(q * 0.3, 1, 0.02), Color(BLACK.r, BLACK.g, BLACK.b, 0.6), Color(BLACK.r, BLACK.g, BLACK.b, 0.6), 0.45, 0.8)
	# the spread wings: an arm, long feathers fanned out from the hand, short ones on top
	for sx: float in [-1.0, 1.0]:
		var sd := "L" if sx < 0.0 else "R"
		var m := Vector3(sx, 1, 1)
		g.rope(["WingA" + sd, "WingB" + sd, "WingC" + sd, "WingC" + sd], [Vector3(0.026, 0.174, -0.028) * m, Vector3(0.130, 0.180, -0.064) * m, Vector3(0.205, 0.180, -0.054) * m, Vector3(0.262, 0.180, -0.030) * m],
			[0.0150, 0.0100, 0.0070, 0.0025], [Color(PALE.r, PALE.g, PALE.b, 0.7)], 8, 0.08)
		var light := Color(PALE.r, PALE.g, PALE.b, 0.7)
		var grey := Color(GREY.r, GREY.g, GREY.b, 0.7)
		var dark := Color(SLATE.r, SLATE.g, SLATE.b, 0.7)
		for i in 10:             # from the body to the wrist
			var f := i / 9.0
			var a0 := Vector3(0.036, 0.1745, -0.022).lerp(Vector3(0.200, 0.1795, -0.050), f)
			var a1 := a0 + Vector3(0.10 * f, -0.02, 1.0).normalized() * lerpf(0.094, 0.104, f)
			g.on(("WingA" if i < 6 else "WingB") + sd, 0.1)
			g.leaf(a0 * m, a1 * m, 0.0135, Vector3(0, 1, 0.05), grey, dark, 0.55, 0.75)
			var b0 := a0 + Vector3(0, 0.0035, -0.004)
			var b1 := b0 + (a1 - a0) * 0.62
			g.leaf((b0 - (a1 - a0) * 0.10) * m, b1 * m, 0.0145, Vector3(0, 1, 0.12), light, light, 0.12, 0.95)
			var bar := b0 + (a1 - a0) * 0.66 + Vector3(0, -0.0015, 0)
			g.leaf((bar - (a1 - a0) * 0.05) * m, (bar + (a1 - a0) * 0.10) * m, 0.0138, Vector3(0, 1, 0.1), Color(BLACK.r, BLACK.g, BLACK.b, 0.6), Color(BLACK.r, BLACK.g, BLACK.b, 0.6), 0.5, 1.0)
		for i in 10:             # the hand: these make the point of the wing
			var f := i / 9.0
			var a0 := Vector3(0.200, 0.1795, -0.050).lerp(Vector3(0.258, 0.1795, -0.032), f)
			var an := lerpf(0.10, 1.22, pow(f, 0.9))
			var a1 := a0 + Vector3(sin(an), -0.01, cos(an)).normalized() * lerpf(0.104, 0.128, sin(f * PI * 0.62))
			g.on("WingC" + sd, 0.1)
			g.leaf(a0 * m, a1 * m, lerpf(0.0130, 0.0095, f), Vector3(0, 1, 0.05), grey, Color(BLACK.r, BLACK.g, BLACK.b, 0.7), 0.5, 0.65)
			g.leaf((a0 + Vector3(0, 0.003, -0.003)) * m, a0.lerp(a1, 0.45) * m + Vector3(0, 0.003, 0), 0.0115, Vector3(0, 1, 0.1), light, grey, 0.2, 0.9)
	# the little camera
	var q0 := ch + Vector3(0, 0, -0.008)
	r.at[r.id("Cam")] = ch
	var body := Color(0.10, 0.11, 0.12)
	g.on("Cam", 0.35).box(q0, Vector3(0.030, 0.023, 0.018), body, Vector3(0.12, 0, 0), 0.22)
	g.box(q0 + Vector3(0, 0.0125, 0.001), Vector3(0.013, 0.005, 0.010), web, Vector3(0.12, 0, 0), 0.25)
	var fw := Vector3(0, 0.12, -1.0).normalized()
	g.tube([q0 + fw * 0.007, q0 + fw * 0.0155], [0.0090, 0.0084], Color(0.62, 0.64, 0.67), 14)
	g.on("Cam", 1.0).egg(q0 + fw * 0.0150, Vector3(0.0066, 0.0066, 0.0030), Color(0.07, 0.13, 0.26), 12, 6)
	g.egg(q0 + fw * 0.0172 + Vector3(-0.0022, 0.0026, 0), Vector3(0.0014, 0.0014, 0.0010), Color(1, 1, 1), 5, 4)
	g.on("Cam", 0.6).egg(q0 + Vector3(0.0112, 0.0070, -0.0090), Vector3(0.0016, 0.0016, 0.0012), Color(1.0, 0.12, 0.08), 6, 4)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 520.0, "hair": 0.16, "clump": 1.2, "rim_light": 0.2})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var fly := bool(st.get("fly", false))
	var t := Kit.life(m, a, st, dt, 0.9)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	var air := Kit.ease_to(a["air"], 1.0 if fly else 0.0, dt, 9.0)
	a["air"] = air
	var ground := 1.0 - air
	if fly:
		a["ph"] = fposmod(float(a["ph"]) + 6.2 * dt * lerpf(1.0, 0.15, float(a["gl"])), 1.0)
		a["fz"] = PackedFloat32Array([0, 0])
		a["fy"] = PackedFloat32Array([0, 0])
		a["fp"] = PackedFloat32Array([0, 0])
		a["c"] = float(a["ph"]) * TAU
		a["stride"] = 0.01
	else:
		Kit.gait2(a, GAIT, dt)
	var mw: float = float(a["mw"]) * ground
	var c: float = a["c"]
	# flap a while, glide a while
	a["glt"] = float(a["glt"]) - dt
	if float(a["glt"]) < -1.3:
		a["glt"] = randf_range(2.0, 4.5)
	var gliding := float(a["glt"]) < 0.0 if not st.has("flap") else not bool(st["flap"])
	var gl := Kit.ease_to(a["gl"], 1.0 if gliding else 0.0, dt, 7.0)
	a["gl"] = gl
	# pecks: down, two or three taps, up
	a["pkt"] = float(a["pkt"]) - dt
	if float(a["pkt"]) < -1.5:
		a["pkt"] = randf_range(0.3, 1.0) if bool(st.get("graze", false)) else randf_range(2.5, 7.0)
	var alert := bool(st.get("alert", false))
	var pecking := float(a["pkt"]) < 0.0 and mw < 0.2 and not fly and not alert
	var pk := Kit.ease_to(a["pk"], 1.0 if pecking else 0.0, dt, 9.0)
	a["pk"] = pk
	var tap := pk * maxf(0.0, sin(float(a["pkt"]) * TAU * 1.6))
	var w := sin(c)
	var flap := air * (1.0 - gl)
	var br := sin(t * 2.6 + sd)
	# the body: rocks with the steps, bobs with the wing beats
	ps.turn(0, -0.62 * pk - 0.14 * tap - 0.20 * air + 0.05 * w * flap + 0.03 * sin(2.0 * c) * mw + 0.10 * float(alert) * ground,
		0.0, 0.05 * sin(c) * mw - float(a["bend"]) * 1.1 * air + 0.05 * sin(t * 1.3 + sd) * air * gl,
		Vector3(0, -0.026 * pk + 0.004 * cos(2.0 * c) * mw - 0.014 * sin(c - 0.5) * flap + 0.0006 * br, 0.010 * pk))
	# the head stays where it is while the body walks on under it, then darts forward: twice a stride
	var half: float = float(a.get("stride", 0.0)) * 0.5
	var u := fposmod(2.0 * c / TAU + 0.15, 1.0)
	var hold := 0.62
	var z := (lerpf(-0.5, 0.5, u / hold) if u < hold else lerpf(0.5, -0.5, Kit.ss(0.0, 1.0, (u - hold) / (1.0 - hold)))) * minf(half * hold, 0.034) * mw
	var ly: float = float(a["ly"]) * (1.0 - pk) * (1.0 - 0.7 * air)
	# a bird's look: sharp little turns
	var lp: float = a["lp"]
	var al := 0.010 * float(alert)
	ps.turn(r.id("Neck"), -0.85 * pk - 0.12 * tap - 0.45 * air, ly * 0.2, 0.0, Vector3(0, 0.3 * al, z * 0.34 - 0.010 * pk))
	ps.turn(r.id("Neck2"), -0.55 * pk - 0.10 * tap - 0.35 * air, ly * 0.4, 0.0, Vector3(0, 0.006 * pk + al * 0.35, z * 0.33 - 0.004 * pk - 0.004 * air))
	ps.turn(r.id("Head"), 0.55 * pk + 0.06 * tap + 0.88 * air + lp * 0.8 - 0.05 * u * mw, ly * 0.7, 0.18 * sin(t * 0.5 + sd * 3.0) * (1.0 - mw) * ground, Vector3(0, 0.006 * pk + al * 0.35, z * 0.33))
	ps.turn(r.id("Jaw"), -0.25 * tap)
	for sx in 2:
		var side: String = ["L", "R"][sx]
		ps.turn(r.id("Lid" + side), -1.35 * float(a["blink"]))
	ps.turn(r.id("Tail1"), 0.08 * air * sin(c + 1.0) * (1.0 - gl) + 0.10 * pk + 0.05 * sin(2.0 * c) * mw - 0.05 * air, float(a["bend"]) * 0.4 * air, 0.0)
	ps.scale(r.id("Tail1"), Vector3(lerpf(0.80, 1.65, air), 1.0, 1.0))
	ps.turn(r.id("Cam"), 0.02 * sin(2.0 * c) * mw)
	# wings
	var down := cos(c)                    # > 0 while they go up
	for sx in 2:
		var side: String = ["L", "R"][sx]
		var sg := -1.0 if sx == 0 else 1.0
		var a1 := lerpf(0.10 + 0.86 * w, 0.17 + 0.03 * sin(t * 5.0 + sx), gl)
		var a2 := lerpf(0.38 * sin(c - 0.9) - 0.10, 0.02, gl)
		var a3 := lerpf(0.42 * sin(c - 1.5), -0.06 + 0.03 * sin(t * 6.0 + sx), gl)
		var fold := maxf(0.0, down) * (1.0 - gl)
		ps.turn(r.id("Fold" + side), 0.0, 0.0, sg * 0.03 * br * ground)
		ps.scale(r.id("Fold" + side), Vector3.ONE * clampf(1.0 - air * 1.8, 0.001, 1.0))
		ps.turn(r.id("WingA" + side), 0.10 * down * (1.0 - gl), sg * (0.18 * fold - 0.05), sg * a1)
		ps.turn(r.id("WingB" + side), 0.0, sg * (-0.34 * fold - 0.05 * gl), sg * a2)
		ps.turn(r.id("WingC" + side), 0.0, sg * (-0.42 * fold - 0.05 * gl), sg * a3)
		ps.scale(r.id("WingA" + side), Vector3.ONE * clampf(air * 1.6 - 0.4, 0.001, 1.0))
	var legs: Array = a["legs"]
	for k in 2:
		var at := Vector3(0, a["fy"][k], a["fz"][k]) * ground + Vector3(0, 0.082, 0.062) * air
		var tip: float = float(a["fp"][k]) * ground - 1.75 * air
		Kit.plant(ps, legs[k], at, tip, 1.15 * air + (0.9 if at.y > 0.002 and not fly else 0.0) * ground)
