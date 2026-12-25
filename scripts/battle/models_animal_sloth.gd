extends RefCounted
## A brown-throated sloth: shaggy, a pale face with dark eye patches, and it always smiles. Body 0.6 m, arms nearly as long.
## st: speed (m/s: a real one does 0.1 - 0.25), turn, hang (true: it hangs under a branch or a wire and pulls itself along
## hand over hand: then the model's origin is ON THE WIRE, which runs along the model's own -Z / +Z; without hang the
## origin is on the ground), wave (true: lifts one arm and waves, slowly).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")

const FUR := Color(0.56, 0.48, 0.375)
const DARK := Color(0.34, 0.27, 0.20)
const MOSS := Color(0.47, 0.49, 0.32)
const FACE := Color(0.91, 0.83, 0.69)
const MASK := Color(0.22, 0.145, 0.10)
const CLAW := Color(0.86, 0.79, 0.62)
const GAIT := {"h": 0.25, "smax": 0.22, "lift": 0.050, "heel": 0.12, "fold": 0.25, "trot": 90.0, "gal": 99.0, "duty": [0.74, 0.6, 0.5], "stride": 1.35}
const FF := Vector3(0.155, 0.028, -0.365)
const HF := Vector3(0.155, 0.028, 0.130)
const WIRE := 0.335                   # how far its middle hangs under the wire

static var _made: Array = []


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Kit.spawn("sloth", _made[0], _made[1], _made[2], {"legs": Kit.quad_legs(_made[0]), "hg": 0.0, "wv": 0.0})


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.170, 0.050), 0.10)
	r.bone("Hips", "Root", Vector3(0, 0.165, 0.160), 0.09)
	r.bone("Chest", "Root", Vector3(0, 0.180, -0.080), 0.09)
	r.bone("Neck", "Chest", Vector3(0, 0.200, -0.175), 0.07)
	r.bone("Head", "Neck", Vector3(0, 0.232, -0.250), 0.06)
	r.pair("Lid%s", "Head", Vector3(0.03, 0.25, -0.36))
	r.pair("LegF%s", "Chest", Vector3(0.080, 0.190, -0.130), 0.06)
	r.pair("ShinF%s", "LegF%s", Vector3(0.215, 0.130, -0.150), 0.05)
	r.pair("FootF%s", "ShinF%s", Vector3(0.158, 0.045, -0.295), 0.03)
	r.pair("ToeF%s", "FootF%s", FF, 0.02)
	r.pair("LegH%s", "Hips", Vector3(0.070, 0.155, 0.170), 0.06)
	r.pair("ShinH%s", "LegH%s", Vector3(0.190, 0.125, 0.065), 0.05)
	r.pair("FootH%s", "ShinH%s", Vector3(0.155, 0.045, 0.200), 0.03)
	r.pair("ToeH%s", "FootH%s", HF, 0.02)
	r.neighbours()
	return r


static func _make() -> Array:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	s.egg("Chest", Vector3(0, 0.185, -0.075), Vector3(0.105, 0.095, 0.130), 0.04)
	s.egg("Root", Vector3(0, 0.172, 0.050), Vector3(0.115, 0.102, 0.150), 0.06)
	s.egg("Hips", Vector3(0, 0.162, 0.165), Vector3(0.105, 0.092, 0.105), 0.06)
	s.tube("Neck", [Vector3(0, 0.190, -0.150), Vector3(0, 0.228, -0.245)], [0.080, 0.070], 0.05)
	# a small round head with a flat face
	s.egg("Head", Vector3(0, 0.245, -0.285), Vector3(0.082, 0.076, 0.078), 0.03)
	s.egg("Head", Vector3(0, 0.238, -0.330), Vector3(0.060, 0.055, 0.042), 0.025)
	s.egg("Head", Vector3(0, 0.226, -0.366), Vector3(0.030, 0.023, 0.022), 0.018)
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.080, 0.190, -0.125), Vector3(0.215, 0.130, -0.150), Vector3(0.158, 0.050, -0.290), Vector3(0.155, 0.034, -0.350)], [0.056, 0.049, 0.038, 0.030], 0.03)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s"], [Vector3(0.070, 0.155, 0.170), Vector3(0.190, 0.125, 0.068), Vector3(0.155, 0.050, 0.195), Vector3(0.155, 0.034, 0.145)], [0.062, 0.050, 0.038, 0.031], 0.03)
	s.egg("Hips", Vector3(0, 0.150, 0.270), Vector3(0.022, 0.022, 0.028), 0.02)
	var nz := FastNoiseLite.new()
	nz.seed = 17
	nz.frequency = 1.0
	var eye := Vector2(0.0285, 0.249)
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 14.0, p.y * 14.0, p.z * 14.0)
		var c := FUR.lerp(DARK, Kit.ss(-0.1, 0.45, w) * 0.6)
		c = c.lerp(MOSS, Kit.ss(0.0, 0.5, nz.get_noise_3d(p.x * 6.0 + 9.0, p.y * 6.0, p.z * 6.0) + 0.25 * n.y) * 0.24)
		if n.y < -0.3:
			c = c.lerp(Color(0.66, 0.57, 0.45), 0.5)
		if p.z < -0.30 and p.y > 0.165:
			# the pale face, a brown fringe over it
			var e := Vector2(p.x / 0.064, (p.y - 0.238) / 0.056).length()
			var f := 1.0 - Kit.ss(0.86, 1.02, e + w * 0.06)
			c = c.lerp(FACE, f * Kit.ss(0.20, 0.55, -n.z))
			# a dark patch from each eye out and down to the cheek: that's what makes it a sloth
			var ax := absf(p.x)
			var q := Vector2(ax, p.y) - eye
			var dir := Vector2(0.86, -0.50)
			var along := clampf(q.dot(dir), -0.004, 0.034)
			var d := (q - dir * along).length() - 0.0125 + along * 0.13
			c = c.lerp(MASK, (1.0 - Kit.ss(-0.002, 0.005, d)) * f)
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.7, f))
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -0.24 and p.y > 0.15 and absf(p.x) < 0.10:
			return Vector3(p.x, p.y - 0.225, 0.045)
		if absf(p.x) > 0.115:
			return Vector3(0.25 * signf(p.x), -0.9, 0.5)
		return Vector3(p.x * 6.0, -0.7, 0.7)
	s.ao = 0.035
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-0.100, 0.150, -0.400), Vector3(0.100, 0.335, -0.235))
	s.mesh(g, Kit.box(Vector3(-0.28, -0.01, -0.42), Vector3(0.28, 0.33, 0.32)), 0.0250, [Kit.box(Vector3(-0.098, 0.165, -0.5), Vector3(0.098, 0.5, -0.252))])
	s.mesh(g, head, 0.0112)
	s.locks(g, 950, func(p: Vector3, n: Vector3) -> float:
		if p.z < -0.24 and p.y > 0.165 and absf(p.x) < 0.10:
			var e := Vector2(p.x / 0.064, (p.y - 0.238) / 0.056).length()
			return 0.0 if (e < 1.08 and p.z < -0.30) else 0.028
		if p.y < 0.03:
			return 0.0
		return 0.032 if absf(p.x) > 0.13 else 0.058, 12, 0.14)
	# nose, sleepy eyes, and the smile
	g.on("Head", 0.6).egg(Vector3(0, 0.2345, -0.3860), Vector3(0.0150, 0.0105, 0.0085), Color(0.09, 0.065, 0.06), 12, 6)
	g.on("Head", 0.2)
	for sx: float in [-1.0, 1.0]:
		g.egg(Vector3(sx * 0.0060, 0.2315, -0.3930), Vector3(0.0030, 0.0022, 0.0020), Color(0.01, 0.01, 0.01), 6, 4)
	g.eyes(s, "Head", "Lid%s", Vector3(0.0420, 0.2490, -0.70), Vector3(0.0265, 0.2490, -0.33), 0.0118, Vector3(0.30, 0.0, -1.0), Color(0.36, 0.20, 0.10), Color(0.28, 0.19, 0.135), Color(0.07, 0.04, 0.03), 0.60, 0.42, 0.30)
	var line := []
	var rad := []
	for i in 13:
		var f := (i - 6) / 6.0
		var x := f * 0.0400
		var y := 0.2130 + 0.0185 * f * f
		line.append(s.hit(Vector3(x * 1.15, y, -0.6), Vector3(0, 0, 1)) + Vector3(0, 0, -0.0004))
		rad.append(lerpf(0.0021, 0.0011, absf(f)))
	g.on("Head", 0.15).tube(line, rad, Color(0.13, 0.07, 0.055), 5)
	# three long hooks on every hand and foot
	for f: Array in [["ToeF", FF], ["ToeH", HF]]:
		for sx: float in [-1.0, 1.0]:
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.45)
			var c: Vector3 = f[1]
			for i in 3:
				var x := sx * c.x + (i - 1) * 0.0165
				var o := Vector3(x, c.y + 0.004, c.z + 0.012)
				g.tube([o, o + Vector3(0, 0.004, -0.030), o + Vector3(0, -0.002, -0.054), o + Vector3(0, -0.016, -0.071), o + Vector3(0, -0.032, -0.077)], [0.0078, 0.0072, 0.0060, 0.0042, 0.0008], CLAW, 6)
	s.free()
	return [r, g.commit(), Kit.material({"strand": 210.0, "hair": 0.70, "clump": 1.1})]


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt * 0.45, 0.9)      # everything takes it twice as long as anybody else
	a["sp"] = Kit.ease_to(a["sp"], absf(float(st.get("speed", 0.0))), dt, 3.0)
	var ps: Kit.Pose = a["pose"]
	var r := ps.rig
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var hg := move_toward(float(a["hg"]), 1.0 if bool(st.get("hang", false)) else 0.0, dt * 0.8)
	if not a.has("began"):
		a["began"] = true                # it starts where it belongs, it doesn't climb there
		hg = 1.0 if bool(st.get("hang", false)) else 0.0
	a["hg"] = hg
	var h := hg * hg * (3.0 - 2.0 * hg)
	var wv := Kit.ease_to(a["wv"], 1.0 if bool(st.get("wave", false)) else 0.0, dt, 1.8)
	a["wv"] = wv
	var c: float = a["c"]
	var br := sin(t * 2.2 + sd)
	var bend: float = a["bend"]
	var sway := 0.05 * sin(t * 1.1 + sd)
	# on the ground: belly low, pulling itself along. Under a wire: the same animal upside down
	var y := lerpf(0.0, -WIRE - 0.170, h) + 0.0025 * br
	ps.turn(0, 0.03 * sin(2.0 * c) * mw + 0.10 * h, 0.05 * sin(c) * mw, PI * h + (0.09 * sin(c) * mw) * (1.0 - h) + (sway + 0.05 * sin(c) * mw) * h,
		Vector3(0.012 * sin(c) * mw, y + 0.006 * cos(2.0 * c) * mw - 0.010 * mw * h, 0.0))
	ps.turn(r.id("Hips"), 0.06 * h, -0.14 * sin(c) * mw - bend * 0.3, 0.06 * sin(c) * mw)
	ps.turn(r.id("Chest"), 0.010 * br - 0.04 * h, 0.14 * sin(c) * mw + bend * 0.3, -0.08 * sin(c) * mw)
	# upside down it turns its head right round, so that it still looks at you the right way up
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	ps.turn(r.id("Neck"), 0.10 * (1.0 - h) - 0.18 * h + lp * 0.3, ly * 0.35 * (1.0 - 2.0 * h) + bend * 0.3, -PI * 0.42 * h)
	ps.turn(r.id("Head"), 0.10 * (1.0 - h) + 0.10 * h + lp * 0.7, ly * 0.6 + bend * 0.2, -PI * 0.58 * h + 0.10 * sin(t * 0.7 + sd * 2.0))
	for sx in 2:
		var side: String = ["L", "R"][sx]
		ps.turn(r.id("Lid" + side), -0.92 * float(a["blink"]) - 0.12 * (0.5 + 0.5 * sin(t * 0.5 + sd)))
	var legs: Array = a["legs"]
	for k in 4:
		var l: PackedInt32Array = legs[k]
		var sg := -1.0 if k % 2 == 0 else 1.0
		var fy: float = a["fy"][k]
		var tip := Quaternion(Vector3.RIGHT, float(a["fp"][k]))
		var ground := r.at[l[3]] + Vector3(0, fy, a["fz"][k])
		# on the wire: the palm under it, the hooks up one side and over the top. Rolled over, right is left
		var along := (-0.215 if k < 2 else 0.165) + float(a["fz"][k])
		var wire := Vector3(-sg * (0.024 + fy * 0.5), -0.034 - fy * 0.55, along)
		var hook := Basis(Vector3(0, 0, sg), Vector3(-sg, 0, 0), Vector3(0, -1, 0)).get_rotation_quaternion()
		var to := ground.lerp(wire, h)
		var q := tip.slerp(hook * Quaternion(Vector3.RIGHT, -fy * 6.0), h)
		if k == 1 and wv > 0.001:
			var up := Vector3(0.25, 0.42, -0.22) if h < 0.5 else Vector3(-0.30, -0.36, -0.36)
			var side := sin(t * 3.4) * 0.5
			to = to.lerp(up + Vector3(side * 0.12, 0, 0), wv)
			q = q.slerp(Quaternion.from_euler(Vector3(1.25, 0, side * 0.6)), wv)
		Kit.hold(ps, l, to, q)
