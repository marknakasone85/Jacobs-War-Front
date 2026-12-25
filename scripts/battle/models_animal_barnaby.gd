extends RefCounted
## Barnaby, the fisherman's donkey of Hold the Line, level 1: a small grey-brown Mediterranean donkey, old, patient and kind.
## 1.05 m at the shoulder, 1.55 m to the tips of his ears. White muzzle, white rings round the eyes, the dark cross on his back,
## a scruffy mane, a rope halter, a woven blanket and a wooden pack saddle with two baskets.
##   Animals.build("barnaby", 0)       st: speed, turn, graze, alert, nuzzle 0..1, chew, bags: see models_animal_hooves.gd
## Where things are, in his own space while he stands (m): the nodes Medal, Stroke, Stroke2 and Nose follow them when he moves.

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Hooves := preload("res://scripts/battle/models_animal_hooves.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")

const HEAD := Vector3(0, 1.17, -0.86)        ## the middle of his face, for a camera
const NOSE := Vector3(0, 0.985, -1.045)
const NECK := Vector3(0.085, 1.10, -0.565)   ## the side of his neck (right), for a hand
const CHEST := Vector3(0, 0.80, -0.535)      ## for a medal

const DUN := Color(0.495, 0.455, 0.415)
const WARM := Color(0.455, 0.390, 0.335)
const PALE := Color(0.86, 0.825, 0.76)
const DARK := Color(0.185, 0.150, 0.130)
const NOSEC := Color(0.36, 0.315, 0.305)
const HOOF := Color(0.20, 0.175, 0.155)
const ROPE := Color(0.76, 0.63, 0.42)
const WICKER := Color(0.66, 0.48, 0.27)
const WOOD := Color(0.50, 0.35, 0.21)

const GAIT := {"h": 0.80, "smax": 0.66, "lift": 0.085, "heel": 0.60, "fold": 0.95, "trot": 1.9, "gal": 4.2, "duty": [0.65, 0.47, 0.33],
	"order": [[0.25, 0.75, 0.0, 0.5], [0.0, 0.5, 0.5, 0.0], [0.0, 0.12, 0.5, 0.4]]}
const FF := Vector3(0.112, 0.040, -0.352)
const HF := Vector3(0.112, 0.040, 0.385)

# the head hangs down at a slant: s metres from the top of it towards the nose, h out of the forehead, x to the side
const TOP := Vector3(0, 1.262, -0.752)
const ALONG := Vector3(0, -0.700, -0.714)
const OUT := Vector3(0, 0.714, -0.700)
const SLANT := Vector3(-0.775, 0, 0)

static var _made := {}


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Hooves.spawn("barnaby", _made)


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	Hooves.move(m, a, st, dt)


static func hd(x: float, s: float, h: float) -> Vector3:
	return TOP + ALONG * s + OUT * h + Vector3(x, 0, 0)


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.82, 0.03), 0.18)
	r.bone("Hips", "Root", Vector3(0, 0.86, 0.31), 0.17)
	r.bone("Chest", "Root", Vector3(0, 0.82, -0.20), 0.17)
	r.bone("Neck", "Chest", Vector3(0, 0.90, -0.42), 0.13)
	r.bone("Neck2", "Neck", Vector3(0, 1.08, -0.59), 0.11)
	r.bone("Head", "Neck2", Vector3(0, 1.225, -0.725), 0.07)
	r.bone("Jaw", "Head", hd(0, 0.115, -0.070), 0.02)
	r.bone("LipT", "Head", hd(0, 0.350, -0.012), 0.045)
	r.bone("LipB", "Jaw", hd(0, 0.345, -0.055), 0.03)
	r.pair("Ear%s", "Head", Vector3(0.050, 1.290, -0.722), 0.02)
	r.pair("EarB%s", "Ear%s", Vector3(0.076, 1.420, -0.712), 0.02)
	r.pair("Eye%s", "Head", hd(0.066, 0.120, 0.020))
	r.pair("Lid%s", "Head", hd(0.066, 0.120, 0.020))
	r.bone("Tail1", "Hips", Vector3(0, 0.945, 0.515), 0.05)
	r.bone("Tail2", "Tail1", Vector3(0, 0.780, 0.575), 0.04)
	r.bone("Tail3", "Tail2", Vector3(0, 0.590, 0.590), 0.04)
	r.pair("LegF%s", "Chest", Vector3(0.105, 0.76, -0.325), 0.09)
	r.pair("ShinF%s", "LegF%s", Vector3(0.114, 0.405, -0.348), 0.035)
	r.pair("FootF%s", "ShinF%s", Vector3(0.112, 0.120, -0.328), 0.025)
	r.pair("ToeF%s", "FootF%s", FF, 0.02)
	r.pair("LegH%s", "Hips", Vector3(0.100, 0.83, 0.33), 0.11)
	r.pair("ShinH%s", "LegH%s", Vector3(0.122, 0.595, 0.235), 0.06)
	r.pair("FootH%s", "ShinH%s", Vector3(0.114, 0.385, 0.430), 0.03)
	r.pair("ToeH%s", "FootH%s", HF, 0.02)
	r.pair("Bag%s", "Root", Vector3(0.200, 1.020, 0.060))
	r.neighbours()
	return r


static func _make() -> Dictionary:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# ---- a barrel on short legs, the belly of somebody who likes his hay
	s.egg("Chest", Vector3(0, 0.805, -0.255), Vector3(0.180, 0.225, 0.240), 0.05)
	s.egg("Root", Vector3(0, 0.785, 0.045), Vector3(0.222, 0.225, 0.320), 0.12)
	s.egg("Hips", Vector3(0, 0.850, 0.305), Vector3(0.192, 0.200, 0.225), 0.12)
	s.egg("Chest", Vector3(0, 0.965, -0.270), Vector3(0.062, 0.082, 0.170), 0.08)
	s.egg("Chest", Vector3(0, 0.785, -0.435), Vector3(0.115, 0.150, 0.095), 0.07)
	s.egg2("LegF%s", Vector3(0.108, 0.790, -0.305), Vector3(0.072, 0.165, 0.110), 0.05)
	s.egg2("LegH%s", Vector3(0.112, 0.735, 0.320), Vector3(0.090, 0.195, 0.145), 0.06, Vector3(0.12, 0, 0))
	s.egg2("LegH%s", Vector3(0.095, 0.830, 0.400), Vector3(0.085, 0.110, 0.095), 0.05)
	# ---- the neck: deep and flat, a little hollow on top
	s.tube(["Neck", "Neck2"], [Vector3(0, 0.880, -0.350), Vector3(0, 1.045, -0.560), Vector3(0, 1.190, -0.715)], [0.205, 0.142, 0.106], 0.09, Vector3(0.66, 1, 1))
	# ---- the head: big, straight nose, round cheeks
	s.egg("Head", hd(0, 0.055, -0.005), Vector3(0.074, 0.080, 0.092), 0.04, SLANT)
	s.tube("Head", [hd(0, 0.060, 0.000), hd(0, 0.210, 0.006), hd(0, 0.340, -0.006)], [0.079, 0.058, 0.046], 0.035, Vector3(0.90, 1, 1))
	s.egg2("Head", hd(0.040, 0.110, -0.050), Vector3(0.036, 0.072, 0.078), 0.035, SLANT)
	s.egg2("Head", hd(0.060, 0.098, 0.038), Vector3(0.020, 0.018, 0.034), 0.022, SLANT)
	s.egg("Head", hd(0, 0.350, -0.008), Vector3(0.052, 0.046, 0.052), 0.03, SLANT)
	s.egg2("Head", hd(0.029, 0.368, 0.012), Vector3(0.019, 0.024, 0.028), 0.012, SLANT)
	s.carve2("Head", hd(0.043, 0.376, 0.018), Vector3(0.012, 0.012, 0.019), 0.008, SLANT)
	s.egg("LipT", hd(0, 0.392, -0.018), Vector3(0.042, 0.027, 0.026), 0.024, SLANT)
	s.part = 1
	s.tube("Jaw", [hd(0, 0.120, -0.078), hd(0, 0.325, -0.046)], [0.040, 0.026], 0.016)
	s.egg("LipB", hd(0, 0.366, -0.050), Vector3(0.034, 0.022, 0.032), 0.018, SLANT)
	s.part = 0
	# ---- thin legs, big knees
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.105, 0.72, -0.320), Vector3(0.114, 0.405, -0.345), Vector3(0.112, 0.125, -0.328), Vector3(0.112, 0.058, -0.348)], [0.078, 0.041, 0.030, 0.033], 0.04)
	s.egg2("ShinF%s", Vector3(0.114, 0.400, -0.352), Vector3(0.042, 0.056, 0.042), 0.02)
	s.egg2("FootF%s", Vector3(0.112, 0.118, -0.326), Vector3(0.036, 0.036, 0.040), 0.015)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s", "FootH%s"], [Vector3(0.100, 0.80, 0.32), Vector3(0.122, 0.600, 0.250), Vector3(0.114, 0.390, 0.420), Vector3(0.112, 0.125, 0.392), Vector3(0.112, 0.058, 0.386)], [0.120, 0.082, 0.043, 0.031, 0.033], 0.045)
	s.egg2("FootH%s", Vector3(0.114, 0.395, 0.437), Vector3(0.034, 0.052, 0.036), 0.02)
	s.egg2("FootH%s", Vector3(0.112, 0.118, 0.398), Vector3(0.036, 0.036, 0.040), 0.015)
	s.egg("Hips", Vector3(0, 0.930, 0.500), Vector3(0.045, 0.055, 0.050), 0.05)
	# ---- colours
	var nz := FastNoiseLite.new()
	nz.seed = 12
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 5.0, p.y * 5.0, p.z * 5.0)
		var w2 := nz.get_noise_3d(p.x * 22.0, p.y * 22.0, p.z * 22.0)
		var c := DUN.lerp(WARM, Kit.ss(-0.2, 0.5, w)).lightened(maxf(0.0, 0.05 * w2)).darkened(maxf(0.0, -0.05 * w2))
		var ax := absf(p.x)
		var q := p - TOP
		var along := q.dot(ALONG)
		var h := q.dot(OUT)
		if s.making == 1 or (p.z < -0.70 and along > -0.02 and along < 0.50 and p.y > 0.85):
			# a white muzzle, and white rings round the eyes
			var mu := Kit.ss(0.215, 0.275, along + 0.020 * w2 - 0.03 * Kit.ss(0.0, 0.05, h) * (1.0 - Kit.ss(0.0, 0.04, ax)))
			c = c.lerp(PALE, mu)
			var ring := Vector3(ax - 0.066, (along - 0.120) * 0.85, h - 0.020).length()
			c = c.lerp(PALE, 1.0 - Kit.ss(0.034, 0.056, ring + 0.008 * w2))
			c = c.lerp(DARK, (1.0 - Kit.ss(0.016, 0.030, ring)) * 0.85)
			# grey skin round the nostrils and on the lips
			c = c.lerp(NOSEC, (1.0 - Kit.ss(0.016, 0.040, Vector3((ax - 0.040) * 0.9, along - 0.376, h - 0.018).length())) * 0.80)
			c = c.lerp(NOSEC, Kit.ss(0.385, 0.415, along) * 0.60)
			c = c.lerp(PALE, Kit.ss(-0.050, -0.090, h) * (1.0 - mu) * 0.65)
			if along > 0.24:                         # the line of his mouth
				c = c.lerp(NOSEC.darkened(0.35), Kit.ss(0.0, 0.7, n.dot(OUT)) if s.making == 1 else Kit.ss(-0.35, -0.85, n.dot(OUT)) * (1.0 - Kit.ss(0.40, 0.43, along)))
			if s.making == 1 and n.dot(OUT) > 0.80 and along < 0.33:
				return Color(0.34, 0.17, 0.17, 0.0)
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.45, Kit.ss(0.30, 0.38, along)))
		# belly, chest and the insides of the legs are pale
		var low := Kit.ss(-0.20, -0.75, n.y) * Kit.ss(0.52, 0.60, p.y) * (1.0 - Kit.ss(0.84, 0.92, p.y))
		if p.y < 0.72:
			low = maxf(low, Kit.ss(0.25, 0.75, -n.x * signf(p.x)) * Kit.ss(0.30, 0.50, p.y))
		c = c.lerp(PALE, low * 0.85)
		# the cross: a stripe all along the back and down the tail, another across the shoulders
		if p.y > 0.62 and p.z > -0.72:
			var back := (1.0 - Kit.ss(0.016, 0.046, ax + 0.008 * w2)) * Kit.ss(0.1, 0.5, n.y + (0.8 if p.z > 0.46 else 0.0))
			var arm := (1.0 - Kit.ss(0.018, 0.056, absf(p.z + 0.262 - 0.10 * (1.03 - p.y)) + 0.006 * w2)) * Kit.ss(0.70, 0.80, p.y) * (1.0 if p.z > -0.40 and p.z < -0.15 else 0.0)
			c = c.lerp(DARK, maxf(back, arm) * 0.88)
		# faint rings round the legs, dark above the hoof
		if p.y < 0.55 and absf(p.z) > 0.15 and p.z < 0.50:
			c = c.lerp(DARK, (Kit.ss(0.35, 0.95, sin(p.y * 62.0 + 2.0 * w)) * 0.26 * Kit.ss(0.22, 0.30, p.y)) * Kit.ss(-0.6, 0.3, n.x * signf(p.x)))
			c = c.lerp(DARK, (1.0 - Kit.ss(0.070, 0.115, p.y)) * 0.55)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -0.72 and p.y > 0.85:
			return -ALONG * -1.0 + Vector3(p.x * 2.0, 0, 0)
		if p.y < 0.55:
			return Vector3(0, -1.0, 0.1)
		return Vector3(p.x * 0.8, -0.55, 0.9)
	s.ao = 0.06
	# ---- the skin
	var g := Kit.Geo.new(r)
	var headbox := Kit.box(Vector3(-0.115, 0.915, -1.105), Vector3(0.115, 1.360, -0.715))
	var cover: Array = [Kit.box(Vector3(-0.30, 0.80, -1.30), Vector3(0.30, 1.50, -0.775)),
		Kit.box(Vector3(-0.4, -0.3, -0.60), Vector3(0.4, 0.600, -0.17)), Kit.box(Vector3(-0.4, -0.3, 0.05), Vector3(0.4, 0.560, 0.56))]
	s.mesh(g, Kit.box(Vector3(-0.27, 0.02, -0.86), Vector3(0.27, 1.32, 0.66)), 0.058, cover)
	s.mesh(g, headbox, 0.0195, [Kit.box(Vector3(-0.3, 0.9, -0.70), Vector3(0.3, 1.1, -0.60))])
	s.mesh(g, Kit.box(Vector3(-0.055, 0.900, -1.090), Vector3(0.055, 1.190, -0.720)), 0.0200, [], 1)
	for sx: float in [-1.0, 1.0]:
		s.mesh(g, Kit.box(Vector3(sx * 0.113 - 0.075, 0.02, -0.44), Vector3(sx * 0.113 + 0.075, 0.655, -0.255)), 0.0335)
		s.mesh(g, Kit.box(Vector3(sx * 0.113 - 0.085, 0.02, 0.125), Vector3(sx * 0.113 + 0.085, 0.615, 0.500)), 0.0365)
	s.locks(g, 390, func(p: Vector3, n: Vector3) -> float:
		if p.y < 0.50 or (p.z < -0.76 and p.y > 0.85) or p.z > 0.50:
			return 0.0
		if n.y < -0.4:
			return 0.060
		return 0.040, 14, 0.12)
	# a woolly forehead, cheeks like an old teddy
	s.locks(g, 90, func(p: Vector3, n: Vector3) -> float:
		var q := p - TOP
		var al := q.dot(ALONG)
		if p.z > -0.735 or p.y < 0.95 or al > 0.20 or Vector3(absf(p.x) - 0.066, al - 0.120, q.dot(OUT) - 0.020).length() < 0.050:
			return 0.0
		return 0.030, 5, 0.14)
	_extras(g, s, false)
	_blanket(g, s, false)
	# ---- the simple one for far away
	var f := Kit.Geo.new(r)
	s.ao = 0.10
	s.mesh(f, Kit.box(Vector3(-0.27, 0.02, -0.92), Vector3(0.27, 1.34, 0.66)), 0.088, [cover[1], cover[2], Kit.box(Vector3(-0.30, 0.80, -1.30), Vector3(0.30, 1.50, -0.80))])
	s.mesh(f, headbox, 0.040)
	for sx: float in [-1.0, 1.0]:
		s.mesh(f, Kit.box(Vector3(sx * 0.113 - 0.09, 0.02, -0.46), Vector3(sx * 0.113 + 0.09, 0.700, -0.24)), 0.056)
		s.mesh(f, Kit.box(Vector3(sx * 0.113 - 0.10, 0.02, 0.10), Vector3(sx * 0.113 + 0.10, 0.660, 0.52)), 0.060)
	_extras(f, s, true)
	_blanket(f, s, true)
	var b := Kit.Geo.new(r)
	_bags(b, s, false)
	var bf := Kit.Geo.new(r)
	_bags(bf, s, true)
	var med := s.hit(Vector3(0, CHEST.y, -1.2), Vector3(0, 0, 1))
	var str := s.hit(Vector3(0.5, NECK.y, NECK.z), Vector3(-1, 0, 0))
	var figures := {"k": 1.0, "look": 0.85, "gait": GAIT, "pace": 0.0, "bow": 0.16, "dip": 0.040, "straddle": 0.17, "grind": 0.085, "chews": 7.0, "lid": 0.30,
		"eye": Vector3(0.90, 0.06, -0.52).normalized(),
		# bone, walking, running, grazing, nuzzling, alert, nod, how much of a look aside
		"neck": [["Neck", -0.10, -0.12, -1.20, -0.17, 0.20, 0.050, 0.30], ["Neck2", -0.05, -0.08, -0.66, -0.08, 0.14, 0.020, 0.35], ["Head", 0.04, 0.22, 0.66, 0.16, 0.02, -0.045, 0.50]],
		# ears: back when it rests, runs, nuzzles, listens; out when it nuzzles, listens, dozes
		"ears": [0.22, 0.62, 0.42, -0.24, 0.62, -0.06, 0.40],
		"spots": [["Medal", "Chest", med, Hooves.facing(Vector3(0, -0.15, -1), Vector3.UP)], ["Stroke", "Neck2", str, Hooves.facing(Vector3(0.05, 0.75, -0.66), Vector3(1, 0, 0))],
			["Stroke2", "Neck2", str * Vector3(-1, 1, 1), Hooves.facing(Vector3(-0.05, 0.75, -0.66), Vector3(-1, 0, 0))], ["Nose", "Head", hd(0, 0.418, -0.012), Hooves.facing(ALONG, OUT)]]}
	var d := {"rig": r, "mesh": g.commit(), "far": f.commit(), "bags": b.commit(), "bags_far": bf.commit(), "figures": figures,
		"mat": Kit.material({"strand": 170.0, "hair": 0.50, "clump": 1.0, "rim_light": 0.16})}
	s.free()
	return d


## Eyes, nostrils, ears, mane, tail, hooves, halter.
static func _extras(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var r := g.rig
	var dir := Vector3(0.90, 0.06, -0.52)
	var er := 0.0205
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dd := (dir * Vector3(sx, 1, 1)).normalized()
		var from := hd(sx * 0.30, 0.118, 0.060)
		var to := hd(sx * 0.010, 0.122, 0.008)
		var way := (to - from).normalized()
		var c := s.hit(from, way) + way * er * 0.66
		if few:
			g.on("Head", 0.8).egg(c - way * er * 0.5, Vector3.ONE * er, Color(0.05, 0.035, 0.03), 5, 4)
		else:
			r.at[r.id("Eye" + side)] = c
			r.at[r.id("Lid" + side)] = c
			Ape._eye(g, side, c, er, dd, Color(0.24, 0.135, 0.070), Color(0.60, 0.545, 0.48), 0.62)
			Hooves.lashes(g, side, er, dd, 5, 0.019, Color(0.10, 0.075, 0.065))
			g.on("Head", 0.05).egg(hd(sx * 0.0415, 0.3755, 0.0155), Vector3(0.0085, 0.0090, 0.0145), Color(0.045, 0.032, 0.030), 8, 5, SLANT + Vector3(0, sx * 0.25, 0))
		# those ears
		Hooves.ear(g, ["Ear" + side, "EarB" + side], Vector3(sx * 0.047, 1.272, -0.722), Vector3(sx * 0.21, 1.0, 0.07), Vector3(sx * 0.42, 0.0, -1.0), 0.300, 0.047,
			[0.62, 0.86, 1.0, 0.94, 0.66, 0.05], Vector2(2.25, 1.15), DUN.lightened(0.02), PALE.darkened(0.06), DARK, 4 if few else 8, 4 if few else 6)
	# hooves: small and steep
	for f: Array in [["ToeF", FF], ["ToeH", HF]]:
		for sx: float in [-1.0, 1.0]:
			var c: Vector3 = f[1]
			c.x *= sx
			g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.22)
			var a := c + Vector3(0, 0.034, 0.004)
			var b := Vector3(c.x, 0.001, c.z - 0.010)
			g.tube([a, a.lerp(b, 0.45), b], [0.0350, 0.0400, 0.0455], HOOF, 5 if few else 9, Vector3(1, 0, 0), 0.86)
			if not few:
				g.tube([a + Vector3(0, 0.006, 0), a - Vector3(0, 0.004, 0)], [0.0345, 0.0375], HOOF.lightened(0.22), 9, Vector3(1, 0, 0), 0.88, false)
	# the mane stands up, more or less, and falls into his eyes
	var line := [Vector3(0, 1.55, -0.790), Vector3(0, 1.50, -0.660), Vector3(0, 1.40, -0.545), Vector3(0, 1.30, -0.430), Vector3(0, 1.25, -0.340)]
	var mane := [Color(0.19, 0.155, 0.135), Color(0.31, 0.26, 0.225)]
	Hooves.fringe(g, s, line, Vector3(0, -0.80, 0.42).normalized(), 30 if few else 140, func(t: float, rng: RandomNumberGenerator) -> Vector3:
		return Vector3(rng.randf_range(-0.42, 0.42), 1.0, lerpf(-0.25, 0.75, t) + rng.randf_range(-0.35, 0.35)),
		func(t: float) -> float: return lerpf(0.085, 0.050, t), mane, 0.014, 7, 0.30 if few else 0.15)
	if not few:
		Hooves.fringe(g, s, [Vector3(-0.024, 1.55, -0.775), Vector3(0.024, 1.55, -0.800)], Vector3(0, -1, 0), 30, func(_t: float, rng: RandomNumberGenerator) -> Vector3:
			return ALONG + OUT * rng.randf_range(0.30, 0.95) + Vector3(rng.randf_range(-0.55, 0.55), 0, 0), func(_t: float) -> float: return 0.110, mane, 0.020, 9, 0.13, OUT)
	# the tail, thin, with a brush at the end
	g.rope(["Hips", "Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"], [Vector3(0, 0.950, 0.505), Vector3(0, 0.920, 0.545), Vector3(0, 0.850, 0.566), Vector3(0, 0.780, 0.577), Vector3(0, 0.690, 0.585), Vector3(0, 0.590, 0.590), Vector3(0, 0.500, 0.592)],
		[0.034, 0.030, 0.025, 0.021, 0.019, 0.017, 0.012], [Color(DUN.r, DUN.g, DUN.b, 0.95), Color(DUN.r, DUN.g, DUN.b, 0.95), Color(DUN.r, DUN.g, DUN.b, 0.95), Color(WARM.r, WARM.g, WARM.b, 0.95), Color(0.30, 0.25, 0.21, 0.95), Color(DARK.r, DARK.g, DARK.b, 0.95)], 4 if few else 6, 0.04)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in (12 if few else 54):
		var t := rng.randf()
		var an := rng.randf() * TAU
		var o := Vector3(cos(an), 0, sin(an))
		var p := Vector3(0, lerpf(0.655, 0.490, t), 0.590) + o * 0.012
		var col := (mane[0] as Color).lerp(mane[1], rng.randf() * 0.7)
		Hooves.blade(g, p, (Vector3(0, -1, 0.02) + o * rng.randf_range(0.05, 0.22)).normalized(), o, rng.randf_range(0.14, 0.23), 0.018 if few else 0.009, Color(col.r, col.g, col.b, 0.9), Color(col.r, col.g, col.b, 0.9).lightened(0.06),
			PackedInt32Array([r.id("Tail3"), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.0)
	# ---- a rope halter: round the nose, up the cheeks, behind the ears
	var across := func(o: Vector3, axis: Vector3, n: int) -> Array:
		var pts := []
		var u := Vector3(1, 0, 0)
		var v := axis.cross(u).normalized()
		for i in n:
			var an := TAU * i / n
			var d := u * cos(an) + v * sin(an)
			pts.append(s.hit(o + d * 0.4, -d) + d * 0.005)
		return pts
	g.on("Head", 0.05)
	var noseband: Array = across.call(hd(0, 0.238, -0.022), ALONG, 8 if few else 16)
	Hooves.rope(g, noseband, 0.0078, ROPE, true, 4 if few else 5, few)
	for sx: float in [-1.0, 1.0]:
		var pts := []
		for q: Vector3 in [hd(sx * 0.3, 0.238, -0.032), hd(sx * 0.3, 0.170, -0.046), hd(sx * 0.3, 0.095, -0.042), hd(sx * 0.3, 0.030, -0.030), hd(sx * 0.3, -0.022, -0.016)]:
			pts.append(s.hit(q, Vector3(-sx, 0, 0)) + Vector3(sx * 0.005, 0, 0))
		pts.append(s.hit(Vector3(sx * 0.030, 1.60, -0.690), Vector3(0, -1, 0)) + Vector3(0, 0.006, 0))
		g.on("Head", 0.05)
		Hooves.rope(g, pts, 0.0078, ROPE, false, 4 if few else 5, few)
		if not few:                              # a knot where they meet, and a frayed end
			g.egg(pts[0], Vector3(0.0145, 0.0155, 0.0155), ROPE.darkened(0.08), 8, 6)
			g.egg((pts[0] as Vector3) + ALONG * -0.010, Vector3(0.0125, 0.0110, 0.0125), ROPE.lightened(0.06), 8, 5)
	if not few:
		var under := s.hit(hd(0, 0.238, -0.4), OUT) - OUT * 0.008
		g.egg(under, Vector3(0.014, 0.016, 0.014), ROPE, 8, 5)
		Hooves.rope(g, [under, under + Vector3(0.004, -0.045, 0.012), under + Vector3(0.000, -0.085, 0.010)], 0.0070, ROPE, false, 6)
		for i in 6:
			var an := TAU * i / 6.0
			g.tube([under + Vector3(0, -0.085, 0.010), under + Vector3(cos(an) * 0.012, -0.118, 0.010 + sin(an) * 0.012)], [0.0034, 0.0008], ROPE.lightened(0.10), 4)


## The woven blanket: it stays on when the baskets are off.
static func _blanket(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var red := Color(0.62, 0.20, 0.155)
	var blue := Color(0.17, 0.29, 0.40)
	var cream := Color(0.86, 0.79, 0.64)
	var nu := 5 if few else 11
	var nv := 10 if few else 25
	var col := func(i: int, j: int) -> Color:
		var row := absi(j - nv / 2)
		var c := cream
		if i == 0 or i == nu - 1 or row % 6 == 1 or row % 6 == 5:
			c = red
		elif row % 6 == 3:
			c = blue if i % 2 == 0 else cream
		elif row % 6 == 0:
			c = blue
		return Color(c.r, c.g, c.b, 0.35).darkened(0.05 * ((i + j) % 2))
	var edge := Hooves.rug(g, s, Vector3(0, 0.80, -0.155), Vector3(0, 0.80, 0.265), Vector2(-1.42, 1.42), 0.014, nu, nv, col)
	if few:
		return
	# a fringe along the bottom edges, and the belt under the belly
	for e in 2:
		var sx := -1.0 if e == 0 else 1.0
		for i in 30:
			var q := (i + 0.5) / 30.0 * nu
			var lo: Array = edge[e][int(q)]
			var hi: Array = edge[e][mini(int(q) + 1, nu)]
			var p := (lo[0] as Vector3).lerp(hi[0], q - int(q)) + Vector3(0, 0.004, 0)
			var c := cream if i % 3 else red
			Hooves.blade(g, p, Vector3(sx * 0.08, -1.0, 0.04 * sin(i * 2.4)).normalized(), Vector3(sx, 0.1, 0), 0.052, 0.0055, Color(c.r, c.g, c.b, 0.3), Color(c.r, c.g, c.b, 0.3), lo[1][0], lo[1][1], 0.0)
	s.strap(g, Vector3(0, 0.80, 0.055), Vector3(0, 0, 1), 0.036, 0.007, Color(0.36, 0.23, 0.14), 14, Vector2(1.38, TAU - 1.38))


## The wooden pack saddle, two baskets on ropes, and what's in them.
static func _bags(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var top := s.hit(Vector3(0, 2.0, 0.05), Vector3(0, -1, 0)).y + 0.016
	g.on("Root", 0.10)
	for z: float in [-0.085, 0.195]:             # two crosses of wood, and boards along the sides
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(sx * 0.205, top - 0.115, z)
			var b := Vector3(sx * -0.055, top + 0.125, z)
			var d := (b - a)
			g.box((a + b) * 0.5 + Vector3(0, 0, sx * 0.012), Vector3(0.034, d.length(), 0.024), WOOD.lightened(0.05 * sx), Vector3(0, 0, atan2(-d.x, d.y)), 0.18)
	for sx: float in [-1.0, 1.0]:
		for i in 2:
			g.box(Vector3(sx * (0.135 + 0.058 * i), top - 0.048 - 0.060 * i, 0.055), Vector3(0.016, 0.046, 0.360), WOOD.darkened(0.06 * i), Vector3(0, 0, sx * (0.72 - 0.10 * i)), 0.2)
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var c := Vector3(sx * 0.352, 0.795, 0.060)
		var h := Vector3(0.112, 0.155, 0.205)
		g.on("Bag" + side, 0.12)
		_basket(g, c, h, few)
		# ropes from the horns of the saddle, down round the basket
		for z: float in ([] if few else [-0.085, 0.195]):
			var z2 := 0.060 + (z - 0.055) * 0.85
			Hooves.rope(g, [Vector3(sx * 0.050, top + 0.085, z), Vector3(sx * 0.170, top + 0.018, z), Vector3(sx * 0.262, 0.955, z2), Vector3(sx * 0.300, 0.948, z2)] if few else
				[Vector3(sx * 0.050, top + 0.085, z), Vector3(sx * 0.115, top + 0.062, z), Vector3(sx * 0.185, top + 0.012, z), Vector3(sx * 0.250, 0.962, z2), Vector3(sx * 0.300, 0.952, z2)], 0.0085, ROPE, false, 4 if few else 5, few)
		if sx > 0.0:                             # a rolled canvas and a folded blanket
			var olive := Color(0.39, 0.40, 0.27)
			g.on("Bag" + side, 0.05)
			g.tube([c + Vector3(-0.022, 0.175, -0.175), c + Vector3(-0.022, 0.183, 0.0), c + Vector3(-0.022, 0.175, 0.175)], [0.050, 0.054, 0.050], olive, 6 if few else 10)
			if not few:
				for z: float in [-0.10, 0.10]:
					g.tube([c + Vector3(-0.022, 0.180, z - 0.010), c + Vector3(-0.022, 0.180, z + 0.010)], [0.0565, 0.0565], Color(0.36, 0.23, 0.14), 12, Vector3.ZERO, 1.0, false)
				for e: float in [-1.0, 1.0]:      # the rolled ends
					for i in 2:
						g.tube([c + Vector3(-0.022, 0.175, e * 0.1755), c + Vector3(-0.022, 0.175, e * (0.1775 + i * 0.001))], [0.044 - i * 0.014, 0.040 - i * 0.014], olive.darkened(0.18 if i % 2 == 0 else -0.05), 8)
			Hooves.sack(g, c + Vector3(0.052, 0.150, 0.0), Vector3(0.040, 0.045, 0.150), 0.45, func(q: Vector3) -> Color: return Color(0.62, 0.27, 0.19).darkened(0.10 * absf(sin(q.y * 9.0))), Vector3.ZERO, 6 if few else 12, 3 if few else 6)
		else:                                    # carrots. He knows
			g.on("Bag" + side, 0.12)
			Hooves.sack(g, c + Vector3(0, 0.118, 0.0), Vector3(0.092, 0.040, 0.178), 0.8, func(q: Vector3) -> Color: return Color(0.74, 0.62, 0.36).darkened(0.12 * absf(sin(q.z * 19.0 + q.x * 7.0))), Vector3.ZERO, 6 if few else 12, 3 if few else 5)
			var rng := RandomNumberGenerator.new()
			rng.seed = 8
			for i in (3 if few else 7):
				var p := c + Vector3(rng.randf_range(-0.045, 0.045), 0.140 + rng.randf() * 0.022, lerpf(-0.125, 0.125, i / (2.0 if few else 6.0)))
				var d := Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(0.10, 0.45), rng.randf_range(-1.0, 1.0)).normalized()
				g.on("Bag" + side, 0.25)
				g.tube([p + d * 0.062, p + d * 0.040, p - d * 0.020, p - d * 0.085], [0.010, 0.0195, 0.0155, 0.0015], Color(0.93, 0.45, 0.12), 4 if few else 7)
				if not few:
					for j in 6:
						var o := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.8), rng.randf_range(-0.6, 0.6))
						var gr := Color(0.30, 0.50, 0.17, 0.4).lightened(rng.randf() * 0.12)
						var e := (d + o).normalized()
						Hooves.blade(g, p + d * 0.058, e, e.cross(Vector3(0.3, 0.2, 1.0)).normalized(), 0.080, 0.0075, gr, gr.lightened(0.10), PackedInt32Array([g.rig.id("Bag" + side), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.2)


## Wicker: rows of bumps that go over and under, each row the other way round; a plaited rim.
static func _basket(g: Kit.Geo, c: Vector3, h: Vector3, few: bool) -> void:
	var rows := 3 if few else 7
	var segs := 10 if few else 22
	var at := func(t: float, u: float, bump: float) -> Vector3:
		var grow := lerpf(0.80, 1.0, t)
		return c + Vector3(signf(cos(u)) * pow(absf(cos(u)), 0.72) * h.x * grow + cos(u) * bump, lerpf(-h.y, h.y, t), signf(sin(u)) * pow(absf(sin(u)), 0.72) * h.z * grow + sin(u) * bump)
	for i in rows:
		for j in segs:
			var over := (i + j) % 2 == 0
			var col := WICKER.lightened(0.10) if over else WICKER.darkened(0.24)
			var base := g.P.size()
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := TAU * (j + e.x) / segs
				var n := Vector3(cos(u) / h.x, -0.8, sin(u) / h.z).normalized()
				var along := Vector3(-sin(u), 0, cos(u)) * (e.x - 0.5) * (1.1 if over else 0.5)
				g.v(at.call((i + e.y) / float(rows), u, 0.004 if over else 0.0), (n + (along + Vector3(0, (e.y - 0.5) * (0.6 if over else 1.0), 0)) * (0.0 if few else 1.0)).normalized(), col)
			g.tri(base, base + 1, base + 2)
			g.tri(base, base + 2, base + 3)
	var ring := func(y: float, k: float) -> Array:
		var pts := []
		for j in (10 if few else 16):
			var u := TAU * j / (10.0 if few else 16.0)
			pts.append(c + Vector3(signf(cos(u)) * pow(absf(cos(u)), 0.72) * h.x * k, y, signf(sin(u)) * pow(absf(sin(u)), 0.72) * h.z * k))
		return pts
	Hooves.rope(g, ring.call(h.y, 1.0), 0.0125, WICKER.darkened(0.04), true, 4 if few else 5, few)
	if not few:
		Hooves.rope(g, ring.call(-h.y, 0.80), 0.0100, WICKER.darkened(0.22), true, 5, true)
	Hooves.sack(g, c + Vector3(0, -h.y, 0), Vector3(h.x * 0.80, 0.006, h.z * 0.80), 0.7, func(_q: Vector3) -> Color: return WICKER.darkened(0.35), Vector3.ZERO, 8, 4)
