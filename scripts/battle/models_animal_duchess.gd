extends RefCounted
## Duchess, the camel of Hold the Line: one hump, long lashes, half-shut eyes, and a face that has seen better hotels.
## 1.9 m at the shoulder, 2.25 m at the hump, 2.45 m at the top of her head, 3 m long. A split upper lip that never stops chewing,
## shaggy on the hump, the throat and the shoulders, a red and orange blanket with tassels, and two big desert packs.
##   Animals.build("duchess", 0)       st: speed, turn, graze, alert, nuzzle 0..1, chew, bags: see models_animal_hooves.gd
## She walks like every camel: both legs of one side together, rolling like a ship.
## Where things are, in her own space while she stands (m): the nodes Medal, Stroke, Stroke2 and Nose follow them when she moves.

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Hooves := preload("res://scripts/battle/models_animal_hooves.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")

const HEAD := Vector3(0, 2.25, -1.72)        ## the middle of her face, for a camera
const NOSE := Vector3(0, 2.13, -2.03)
const NECK := Vector3(0.115, 1.62, -1.42)    ## the side of her neck (right), where somebody standing can reach
const CHEST := Vector3(0, 1.11, -0.78)       ## for a medal

const SAND := Color(0.765, 0.595, 0.395)
const LIGHT := Color(0.885, 0.760, 0.575)
const SHAG := Color(0.500, 0.340, 0.205)
const DEEP := Color(0.330, 0.215, 0.135)
const SKIN := Color(0.330, 0.245, 0.205)
const RED := Color(0.690, 0.140, 0.095)
const ORANGE := Color(0.920, 0.480, 0.120)
const GOLD := Color(0.930, 0.720, 0.250)
const NIGHT := Color(0.170, 0.130, 0.240)
const LEATHER := Color(0.340, 0.210, 0.125)
const CANVAS := Color(0.615, 0.540, 0.390)

const GAIT := {"h": 1.42, "smax": 1.20, "lift": 0.17, "heel": 0.55, "fold": 0.80, "trot": 2.5, "gal": 5.4, "duty": [0.66, 0.50, 0.34],
	"order": [[0.17, 0.67, 0.0, 0.5], [0.05, 0.55, 0.0, 0.5], [0.0, 0.14, 0.52, 0.40]]}
const FF := Vector3(0.175, 0.052, -0.560)
const HF := Vector3(0.175, 0.052, 0.560)

# the head is carried level, the nose in the air: s metres from the top of it towards the nose, h out of the forehead
const TOP := Vector3(0, 2.315, -1.525)
const ALONG := Vector3(0, -0.225, -0.9744)
const OUT := Vector3(0, 0.9744, -0.225)
const SLANT := Vector3(-0.227, 0, 0)

static var _made := {}


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	return Hooves.spawn("duchess", _made)


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	Hooves.move(m, a, st, dt)


static func hd(x: float, s: float, h: float) -> Vector3:
	return TOP + ALONG * s + OUT * h + Vector3(x, 0, 0)


static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 1.52, 0.06), 0.30)
	r.bone("Hips", "Root", Vector3(0, 1.58, 0.54), 0.26)
	r.bone("Chest", "Root", Vector3(0, 1.52, -0.36), 0.26)
	r.bone("Hump", "Root", Vector3(0, 1.80, 0.08), 0.20)
	r.bone("Neck", "Chest", Vector3(0, 1.46, -0.74), 0.20)
	r.bone("Neck2", "Neck", Vector3(0, 1.32, -1.10), 0.17)
	r.bone("Neck3", "Neck2", Vector3(0, 1.62, -1.44), 0.15)
	r.bone("Head", "Neck3", Vector3(0, 2.18, -1.525), 0.10)
	r.bone("Jaw", "Head", hd(0, 0.120, -0.085), 0.03)
	r.bone("LipT", "Head", hd(0, 0.430, -0.025), 0.05)
	r.bone("LipB", "Jaw", hd(0, 0.410, -0.075), 0.04)
	r.pair("Ear%s", "Head", hd(0.080, 0.020, 0.040), 0.02)
	r.pair("EarB%s", "Ear%s", hd(0.108, -0.010, 0.085), 0.02)
	r.pair("Eye%s", "Head", hd(0.088, 0.130, 0.040))
	r.pair("Lid%s", "Head", hd(0.088, 0.130, 0.040))
	r.bone("Tail1", "Hips", Vector3(0, 1.70, 0.86), 0.06)
	r.bone("Tail2", "Tail1", Vector3(0, 1.48, 0.93), 0.05)
	r.bone("Tail3", "Tail2", Vector3(0, 1.24, 0.95), 0.05)
	r.pair("LegF%s", "Chest", Vector3(0.170, 1.40, -0.500), 0.15)
	r.pair("ShinF%s", "LegF%s", Vector3(0.180, 0.790, -0.540), 0.06)
	r.pair("FootF%s", "ShinF%s", Vector3(0.175, 0.205, -0.500), 0.04)
	r.pair("ToeF%s", "FootF%s", FF, 0.04)
	r.pair("LegH%s", "Hips", Vector3(0.160, 1.50, 0.530), 0.17)
	r.pair("ShinH%s", "LegH%s", Vector3(0.195, 1.080, 0.350), 0.10)
	r.pair("FootH%s", "ShinH%s", Vector3(0.180, 0.715, 0.655), 0.05)
	r.pair("ToeH%s", "FootH%s", HF, 0.04)
	r.pair("Bag%s", "Root", Vector3(0.330, 1.900, 0.080))
	r.neighbours()
	return r


static func _make() -> Dictionary:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# ---- a deep narrow chest, a tucked-up belly, high hips, and the hump
	s.egg("Chest", Vector3(0, 1.490, -0.420), Vector3(0.315, 0.405, 0.390), 0.08)
	s.egg("Root", Vector3(0, 1.500, 0.060), Vector3(0.360, 0.375, 0.500), 0.20)
	s.egg("Hips", Vector3(0, 1.560, 0.540), Vector3(0.285, 0.310, 0.340), 0.20)
	s.egg("Chest", Vector3(0, 1.755, -0.420), Vector3(0.115, 0.140, 0.290), 0.14)
	s.egg("Chest", Vector3(0, 1.370, -0.690), Vector3(0.200, 0.260, 0.190), 0.12)
	s.egg("Hump", Vector3(0, 1.900, 0.080), Vector3(0.185, 0.330, 0.330), 0.16)
	s.egg("Chest", Vector3(0, 1.085, -0.480), Vector3(0.095, 0.060, 0.110), 0.06)
	s.egg2("LegF%s", Vector3(0.185, 1.440, -0.490), Vector3(0.125, 0.290, 0.180), 0.09)
	s.egg2("LegH%s", Vector3(0.175, 1.350, 0.530), Vector3(0.135, 0.330, 0.215), 0.10, Vector3(0.22, 0, 0))
	# ---- the neck comes out low, dips, and goes up like a swan's
	s.tube(["Neck", "Neck2", "Neck2", "Neck3", "Neck3"], [Vector3(0, 1.460, -0.640), Vector3(0, 1.320, -1.000), Vector3(0, 1.420, -1.300), Vector3(0, 1.660, -1.445), Vector3(0, 1.960, -1.505), Vector3(0, 2.230, -1.520)],
		[0.245, 0.170, 0.142, 0.120, 0.106, 0.098], 0.15, Vector3(0.80, 1, 1))
	# ---- the head: long, flat, a shelf of bone over each eye, a soft drooping nose split down the middle
	s.egg("Head", hd(0, 0.050, -0.010), Vector3(0.096, 0.098, 0.120), 0.05, SLANT)
	s.tube("Head", [hd(0, 0.080, -0.010), hd(0, 0.260, -0.015), hd(0, 0.420, -0.030)], [0.092, 0.066, 0.056], 0.04, Vector3(0.90, 1, 1))
	s.egg2("Head", hd(0.068, 0.110, 0.052), Vector3(0.032, 0.022, 0.054), 0.025, SLANT + Vector3(0, 0.12, 0))
	s.egg2("Head", hd(0.052, 0.120, -0.062), Vector3(0.038, 0.066, 0.090), 0.04, SLANT)
	s.egg2("Head", hd(0.027, 0.425, -0.022), Vector3(0.033, 0.046, 0.058), 0.014, SLANT)
	s.egg2("LipT", hd(0.021, 0.475, -0.052), Vector3(0.0265, 0.040, 0.034), 0.010, SLANT)
	s.carve2("Head", hd(0.036, 0.458, 0.004), Vector3(0.008, 0.012, 0.026), 0.008, SLANT + Vector3(0, 0.45, 0))
	s.part = 1
	s.tube("Jaw", [hd(0, 0.130, -0.092), hd(0, 0.400, -0.075)], [0.050, 0.032], 0.02)
	s.egg("LipB", hd(0, 0.442, -0.090), Vector3(0.036, 0.026, 0.044), 0.022, SLANT)
	s.part = 0
	# ---- long legs, big callused knees
	s.tube2(["LegF%s", "ShinF%s", "FootF%s"], [Vector3(0.175, 1.340, -0.500), Vector3(0.180, 0.790, -0.535), Vector3(0.175, 0.210, -0.500), Vector3(0.175, 0.085, -0.530)], [0.125, 0.066, 0.047, 0.056], 0.07)
	s.egg2("ShinF%s", Vector3(0.180, 0.785, -0.550), Vector3(0.068, 0.090, 0.066), 0.03)
	s.tube2(["LegH%s", "ShinH%s", "FootH%s", "FootH%s"], [Vector3(0.165, 1.420, 0.520), Vector3(0.195, 1.090, 0.375), Vector3(0.180, 0.725, 0.640), Vector3(0.175, 0.210, 0.595), Vector3(0.175, 0.085, 0.575)], [0.170, 0.112, 0.062, 0.047, 0.056], 0.07)
	s.egg2("FootH%s", Vector3(0.180, 0.730, 0.665), Vector3(0.052, 0.080, 0.056), 0.03)
	s.egg2("ShinH%s", Vector3(0.200, 1.075, 0.315), Vector3(0.080, 0.090, 0.070), 0.04)
	for f: Array in [["ToeF%s", FF], ["ToeH%s", HF]]:      # two broad toes on one soft cushion
		var c: Vector3 = f[1]
		s.egg2(f[0], Vector3(c.x, 0.044, c.z + 0.010), Vector3(0.098, 0.046, 0.118), 0.03)
		for q: float in [-0.043, 0.043]:
			s.egg2(f[0], Vector3(c.x + q, 0.044, c.z - 0.078), Vector3(0.045, 0.043, 0.066), 0.012)
	s.egg("Hips", Vector3(0, 1.690, 0.840), Vector3(0.055, 0.070, 0.055), 0.06)
	# ---- colours
	var nz := FastNoiseLite.new()
	nz.seed = 33
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 3.0, p.y * 3.0, p.z * 3.0)
		var w2 := nz.get_noise_3d(p.x * 14.0, p.y * 14.0, p.z * 14.0)
		var c := SAND.lerp(SAND.darkened(0.16), Kit.ss(-0.1, 0.5, w)).lightened(maxf(0.0, 0.07 * w2)).darkened(maxf(0.0, -0.07 * w2))
		var ax := absf(p.x)
		var q := p - TOP
		var along := q.dot(ALONG)
		var h := q.dot(OUT)
		if s.making == 1 or (p.z < -1.44 and along > -0.10 and along < 0.62 and p.y > 1.95):
			c = c.lerp(LIGHT, Kit.ss(0.22, 0.36, along) * 0.75)
			c = c.lerp(LIGHT, Kit.ss(-0.03, -0.09, h) * 0.6)
			var e := Vector3(ax - 0.088, (along - 0.130) * 0.8, h - 0.040).length()
			c = c.lerp(LIGHT, (1.0 - Kit.ss(0.040, 0.070, e)) * 0.7)
			c = c.lerp(DEEP, (1.0 - Kit.ss(0.020, 0.038, e)) * 0.85)
			c = c.lerp(SHAG, (1.0 - Kit.ss(0.0, 0.07, along)) * Kit.ss(0.03, 0.07, h) * 0.8)
			# dark nostrils, a dark split in the lip, a dark line for the mouth
			c = c.lerp(SKIN, (1.0 - Kit.ss(0.010, 0.030, Vector3((ax - 0.036) * 1.2, (along - 0.458) * 0.7, h - 0.004).length())) * 0.75)
			c = c.lerp(SKIN, (1.0 - Kit.ss(0.002, 0.014, ax)) * Kit.ss(0.430, 0.470, along) * 0.75)
			if along > 0.27:
				c = c.lerp(SKIN.darkened(0.2), (Kit.ss(0.1, 0.7, n.dot(OUT)) if s.making == 1 else Kit.ss(-0.45, -0.9, n.dot(OUT))) * 0.85)
			if s.making == 1 and n.dot(OUT) > 0.80 and along < 0.38:
				return Color(0.40, 0.19, 0.18, 0.0)
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.5, Kit.ss(0.38, 0.47, along)))
		# the shaggy places are dark: top of the hump, throat, shoulders
		var dark := Kit.ss(1.95, 2.14, p.y + 0.06 * w) * (1.0 if absf(p.z - 0.08) < 0.45 else 0.0)
		if p.z < -0.80:
			dark = maxf(dark, Kit.ss(0.0, 0.55, -n.y * 0.8 - n.z * 0.7 + 0.25 * w) * (1.0 - Kit.ss(2.02, 2.14, p.y)) * 0.80)
		if p.z < -0.28 and p.z > -0.80 and p.y > 0.95:
			dark = maxf(dark, (1.0 - Kit.ss(0.13, 0.24, Vector2((p.z + 0.50) * 1.1, (p.y - 1.42) * 0.62).length() + 0.05 * w)) * Kit.ss(0.4, 0.8, absf(n.x)) * 0.72)
		c = c.lerp(SHAG, dark)
		c = c.lerp(LIGHT, Kit.ss(-0.25, -0.8, n.y) * Kit.ss(1.0, 1.1, p.y) * (1.0 if p.z > -0.78 else 0.0) * 0.7)
		# bare grey knees and the pad she kneels on
		for k: Vector3 in [Vector3(0.180, 0.770, -0.615), Vector3(0.200, 1.050, 0.250), Vector3(0.0, 1.030, -0.480)]:
			c = c.lerp(SKIN.lightened(0.18), (1.0 - Kit.ss(0.035, 0.070, Vector3(ax, p.y, p.z).distance_to(k))) * 0.8)
		if p.y < 0.115:
			c = c.lerp(SKIN.lightened(0.05), (1.0 - Kit.ss(0.030, 0.075, p.y)) * 0.75)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.z < -1.50 and p.y > 2.05:
			return -ALONG + Vector3(p.x * 2.0, 0, 0)
		if p.y < 1.05:
			return Vector3(0, -1.0, 0.1)
		if p.z < -0.80:
			return Vector3(p.x * 0.5, -1.0, 0.25)
		return Vector3(p.x * 0.8, -0.75, 0.6)
	s.ao = 0.10
	# ---- the skin
	var g := Kit.Geo.new(r)
	var headbox := Kit.box(Vector3(-0.150, 2.045, -2.080), Vector3(0.150, 2.460, -1.400))
	var cover: Array = [Kit.box(Vector3(-0.40, 1.580, -2.40), Vector3(0.40, 2.80, -1.20)),
		Kit.box(Vector3(-0.6, -0.3, -0.95), Vector3(0.6, 0.980, -0.20)), Kit.box(Vector3(-0.6, -0.3, 0.05), Vector3(0.6, 0.900, 0.95))]
	s.mesh(g, Kit.box(Vector3(-0.44, 0.0, -1.72), Vector3(0.44, 2.28, 1.00)), 0.106, cover)
	s.mesh(g, Kit.box(Vector3(-0.170, 1.480, -1.700), Vector3(0.170, 2.150, -1.180)), 0.050)      # the neck, in between
	s.mesh(g, headbox, 0.0275)
	s.mesh(g, Kit.box(Vector3(-0.070, 2.050, -2.060), Vector3(0.070, 2.290, -1.540)), 0.0290, [], 1)
	for sx: float in [-1.0, 1.0]:
		s.mesh(g, Kit.box(Vector3(sx * 0.180 - 0.125, -0.01, -0.735), Vector3(sx * 0.180 + 0.125, 1.080, -0.400)), 0.059)
		s.mesh(g, Kit.box(Vector3(sx * 0.180 - 0.125, -0.01, 0.300), Vector3(sx * 0.180 + 0.125, 1.000, 0.760)), 0.061)
	s.locks(g, 430, func(p: Vector3, n: Vector3) -> float:
		if p.y < 1.02 or (p.y > 2.05 and p.z < -1.40):
			return 0.0
		if p.y > 1.96 and absf(p.z - 0.08) < 0.5:
			return 0.150
		if p.z < -0.28 and p.z > -0.76 and p.y > 1.16 and absf(n.x) > 0.55:
			return 0.140
		if n.y < -0.4:
			return 0.090
		return 0.060, 21, 0.16)
	_extras(g, s, false)
	_blanket(g, s, false)
	# ---- the simple one for far away
	var f := Kit.Geo.new(r)
	s.ao = 0.16
	s.mesh(f, Kit.box(Vector3(-0.44, 0.0, -1.76), Vector3(0.44, 2.30, 1.00)), 0.150, [Kit.box(Vector3(-0.40, 2.120, -2.40), Vector3(0.40, 2.80, -1.20)), cover[1], cover[2]])
	s.mesh(f, headbox, 0.052)
	for sx: float in [-1.0, 1.0]:
		s.mesh(f, Kit.box(Vector3(sx * 0.180 - 0.15, -0.01, -0.76), Vector3(sx * 0.180 + 0.15, 1.160, -0.36)), 0.090)
		s.mesh(f, Kit.box(Vector3(sx * 0.180 - 0.15, -0.01, 0.24), Vector3(sx * 0.180 + 0.15, 1.080, 0.80)), 0.092)
	_extras(f, s, true)
	_blanket(f, s, true)
	var b := Kit.Geo.new(r)
	_bags(b, s, false)
	var bf := Kit.Geo.new(r)
	_bags(bf, s, true)
	var med := s.hit(Vector3(0, 1.00, -0.83), Vector3(0, 0.9, 0.35).normalized())
	var str := s.hit(Vector3(0.6, NECK.y, NECK.z), Vector3(-1, 0, 0))
	var figures := {"k": 1.7, "look": 0.80, "gait": GAIT, "pace": 1.0, "bow": 0.10, "dip": 0.05, "straddle": 0.26, "grind": 0.150, "chews": 5.2, "lid": 0.44,
		"eye": Vector3(0.90, 0.02, -0.55).normalized(),
		# bone, walking, running, grazing, nuzzling, alert, nod, how much of a look aside
		"neck": [["Neck", -0.04, 0.05, -0.62, -0.10, 0.10, 0.045, 0.12], ["Neck2", -0.06, -0.10, -0.72, -0.40, 0.08, 0.040, 0.25], ["Neck3", 0.02, -0.12, -0.50, -0.34, 0.05, 0.020, 0.35], ["Head", 0.06, 0.12, 0.98, 0.42, 0.10, -0.070, 0.50]],
		"ears": [0.10, 0.80, 0.60, -0.30, 0.30, -0.10, 0.20],
		"spots": [["Medal", "Chest", med, Hooves.facing(Vector3(0, -0.40, -1), Vector3.UP)], ["Stroke", "Neck3", str, Hooves.facing(Vector3(0, 0.95, -0.30), Vector3(1, 0, 0))],
			["Stroke2", "Neck3", str * Vector3(-1, 1, 1), Hooves.facing(Vector3(0, 0.95, -0.30), Vector3(-1, 0, 0))], ["Nose", "Head", hd(0, 0.505, -0.045), Hooves.facing(ALONG, OUT)]]}
	var d := {"rig": r, "mesh": g.commit(), "far": f.commit(), "bags": b.commit(), "bags_far": bf.commit(), "figures": figures,
		"mat": Kit.material({"strand": 115.0, "hair": 0.50, "clump": 1.1, "rim_light": 0.14})}
	s.free()
	return d


## Eyes with those lashes, nostrils, ears, throat fringe, topknot, tail, toenails, a woven halter.
static func _extras(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var r := g.rig
	var er := 0.0300
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dd := Vector3(sx * 0.90, 0.02, -0.55).normalized()
		var from := hd(sx * 0.40, 0.080, 0.050)
		var to := hd(sx * 0.010, 0.150, 0.026)
		var way := (to - from).normalized()
		var c := s.hit(from, way) + way * er * 0.55
		if few:
			g.on("Head", 0.8).egg(c - way * er * 0.5, Vector3.ONE * er, Color(0.05, 0.035, 0.03), 5, 4)
		else:
			r.at[r.id("Eye" + side)] = c
			r.at[r.id("Lid" + side)] = c
			Ape._eye(g, side, c, er, dd, Color(0.27, 0.150, 0.070), Color(0.62, 0.465, 0.31), 0.62)
			Hooves.lashes(g, side, er, dd, 9, 0.046, Color(0.13, 0.085, 0.060))
			g.on("Head", 0.05).egg(hd(sx * 0.0370, 0.4600, 0.0020), Vector3(0.0050, 0.0080, 0.0220), Color(0.060, 0.040, 0.034), 7, 4, SLANT + Vector3(0, sx * 0.45, 0))
		# small round furry ears, set far back
		Hooves.ear(g, ["Ear" + side, "EarB" + side], hd(sx * 0.082, 0.018, 0.036), OUT + Vector3(sx * 0.62, 0, 0.42), Vector3(sx * 0.75, 0.0, -0.75), 0.105, 0.034,
			[0.70, 1.0, 1.08, 1.0, 0.74, 0.12], Vector2(2.1, 1.25), SAND.darkened(0.06), LIGHT, SHAG, 3 if few else 6, 4 if few else 6)
	# toenails
	if not few:
		for f: Array in [["ToeF", FF], ["ToeH", HF]]:
			for sx: float in [-1.0, 1.0]:
				g.on(str(f[0]) + ("L" if sx < 0.0 else "R"), 0.30)
				var c: Vector3 = f[1]
				for q: float in [-0.043, 0.043]:
					g.egg(Vector3(sx * c.x + q, 0.034, c.z - 0.136), Vector3(0.026, 0.024, 0.018), SKIN.darkened(0.25), 7, 4)
	# a beard all the way down the throat, and a topknot
	var hair := [SHAG.darkened(0.20), SHAG.lightened(0.10)]
	var throat := [Vector3(0, 0.95, -0.72), Vector3(0, 0.85, -0.95), Vector3(0, 0.90, -1.30), Vector3(0, 1.20, -1.75), Vector3(0, 1.60, -1.95), Vector3(0, 1.95, -1.95)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var n := 34 if few else 135
	for k in n:
		var t := (k + rng.randf()) / n
		var q := t * (throat.size() - 1)
		var from := (throat[int(q)] as Vector3).lerp(throat[mini(int(q) + 1, throat.size() - 1)], q - int(q))
		var mid := Vector3(0, 1.30, -0.80).lerp(Vector3(0, 1.36, -1.10), Kit.ss(0.0, 0.3, t)).lerp(Vector3(0, 1.95, -1.505), Kit.ss(0.35, 1.0, t))
		var p := s.hit(from + Vector3(rng.randf_range(-0.055, 0.055), 0, 0), (mid - from).normalized())
		if p.distance_to(mid) > 0.45:
			continue
		var out := (from - mid).normalized()
		var d := (Vector3(rng.randf_range(-0.25, 0.25), -1.0, 0.0) + out * rng.randf_range(0.10, 0.55)).normalized()
		var bw := s.pull(p, s.all)
		var nn := Vector3(1.0 if rng.randf() < 0.5 else -1.0, 0.1, -0.35)
		nn = (nn - d * nn.dot(d)).normalized()
		var l := lerpf(0.17, 0.095, t) * rng.randf_range(0.75, 1.25)
		var c := (hair[0] as Color).lerp(hair[1], rng.randf())
		Hooves.blade(g, p - d * 0.01, d, nn, l, l * (0.24 if few else 0.13), Color(c.r, c.g, c.b, 0.9), Color(c.r, c.g, c.b, 0.9).lightened(0.10), bw[0], bw[1], 0.05)
	Hooves.fringe(g, s, [hd(-0.045, 0.050, 0.4), hd(0.045, 0.050, 0.4)], -OUT, 8 if few else 38, func(_t: float, rn: RandomNumberGenerator) -> Vector3:
		return OUT * rn.randf_range(0.5, 1.2) + ALONG * rn.randf_range(-0.5, 1.0) + Vector3(rn.randf_range(-0.7, 0.7), 0, 0), func(_t: float) -> float: return 0.075, hair, 0.030, 4, 0.17)
	# the tail: a thin rope with a brush
	var sand := Color(SAND.r, SAND.g, SAND.b, 0.95)
	var shag := Color(SHAG.r, SHAG.g, SHAG.b, 0.95)
	g.rope(["Hips", "Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"], [Vector3(0, 1.725, 0.840), Vector3(0, 1.680, 0.890), Vector3(0, 1.580, 0.915), Vector3(0, 1.480, 0.930), Vector3(0, 1.360, 0.942), Vector3(0, 1.240, 0.950), Vector3(0, 1.120, 0.955)],
		[0.050, 0.044, 0.036, 0.031, 0.027, 0.024, 0.016], [sand, sand, sand, sand, shag, shag], 4 if few else 7, 0.04)
	for i in (10 if few else 46):
		var t := rng.randf()
		var an := rng.randf() * TAU
		var o := Vector3(cos(an), 0, sin(an))
		var c := (hair[0] as Color).lerp(hair[1], rng.randf() * 0.7)
		Hooves.blade(g, Vector3(0, lerpf(1.32, 1.11, t), 0.950) + o * 0.016, (Vector3(0, -1, 0.02) + o * rng.randf_range(0.08, 0.28)).normalized(), o, rng.randf_range(0.17, 0.26), 0.030 if few else 0.014, Color(c.r, c.g, c.b, 0.9), Color(c.r, c.g, c.b, 0.9).lightened(0.06),
			PackedInt32Array([r.id("Tail3"), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.0)
	# ---- a woven halter with tassels: she insisted
	g.on("Head", 0.05)
	var ring := func(o: Vector3, axis: Vector3, num: int) -> Array:
		var pts := []
		var u := Vector3(1, 0, 0)
		var v := axis.cross(u).normalized()
		for i in num:
			var an := TAU * i / num
			var d := u * cos(an) + v * sin(an)
			pts.append(s.hit(o + d * 0.4, -d) + d * 0.006)
		return pts
	Hooves.rope(g, ring.call(hd(0, 0.300, -0.042), ALONG, 7 if few else 14), 0.0115, RED, true, 4 if few else 5, few)
	for sx: float in [-1.0, 1.0]:
		var pts := []
		for q: Vector3 in [hd(sx * 0.4, 0.300, -0.045), hd(sx * 0.4, 0.200, -0.050), hd(sx * 0.4, 0.090, -0.045), hd(sx * 0.4, 0.000, -0.030), hd(sx * 0.4, -0.055, -0.005)]:
			pts.append(s.hit(q, Vector3(-sx, 0, 0)) + Vector3(sx * 0.007, 0, 0))
		pts.append(s.hit(hd(sx * 0.030, -0.050, 0.5), -OUT) + OUT * 0.008)
		g.on("Head", 0.05)
		Hooves.rope(g, pts, 0.0105, RED, false, 4 if few else 5, few)
		if not few:
			_tassel(g, "Head", pts[0], Vector3(sx * 0.15, -1, 0), 0.105, GOLD, RED)
			_tassel(g, "Head", pts[2], Vector3(sx * 0.15, -1, 0), 0.090, ORANGE, GOLD)


## A knot with a skirt of threads.
static func _tassel(g: Kit.Geo, bone: String, p: Vector3, d: Vector3, long: float, knot: Color, a: Color) -> void:
	d = d.normalized()
	g.on(bone, 0.06)
	g.egg(p + d * long * 0.12, Vector3.ONE * long * 0.13, knot, 5, 4)
	var u := d.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var w := d.cross(u)
	g.tube([p + d * long * 0.18, p + d * long * 0.34, p + d * long], [long * 0.085, long * 0.125, long * 0.165], a, 5, Vector3.ZERO, 1.0, false)
	for i in 6:
		var an := TAU * i / 6.0
		var o := u * cos(an) + w * sin(an)
		var c := a.darkened(0.20 * (i % 2))
		Hooves.blade(g, p + d * long * 0.55 + o * long * 0.13, (d + o * 0.10).normalized(), o, long * 0.62, long * 0.075, Color(c.r, c.g, c.b, 0.4), Color(c.r, c.g, c.b, 0.4), PackedInt32Array([g.rig.id(bone), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.0)


## The blanket of a duchess: it goes round the hump, which stands out of the middle of it.
static func _blanket(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var nu := 8 if few else 16
	var nv := 12 if few else 26
	var a := Vector3(0, 1.52, -0.400)
	var b := Vector3(0, 1.52, 0.560)
	var col := func(i: int, j: int) -> Color:
		var row := absi(j * 2 - nv + 1) / 2                    # 0 on her back ... at the bottom edge
		var last := nv / 2 - 1
		var z := lerpf(-0.400, 0.560, (i + 0.5) / nu)
		if absf(z - 0.080) < 0.275 and row < int(0.30 * nv):
			return Color(0, 0, 0, 1)                            # the hump
		var c := RED
		if row == last or i == 0 or i == nu - 1:
			c = GOLD
		elif row == last - 1:
			c = NIGHT
		elif row >= last - 4 and not few:                       # a band of diamonds
			var k := absi((i % 4) - 2) + absi(row - (last - 3))
			c = GOLD if k <= 1 else ORANGE
			if (i % 4) == 2 and row == last - 3:
				c = RED
		elif row == last - 5:
			c = NIGHT
		elif i % 3 == 0:
			c = ORANGE
		return Color(c.r, c.g, c.b, 0.35).darkened(0.06 * ((i + j) % 2))
	var edge := Hooves.rug(g, s, a, b, Vector2(-1.62, 1.62), 0.022, nu, nv, col)
	if few:
		return
	for e in 2:
		var sx := -1.0 if e == 0 else 1.0
		for i in 7:
			var q := (i + 0.5) / 7.0 * nu
			var p := ((edge[e][int(q)] as Array)[0] as Vector3).lerp((edge[e][mini(int(q) + 1, nu)] as Array)[0], q - int(q))
			_tassel(g, "Chest" if p.z < -0.20 else ("Hips" if p.z > 0.40 else "Root"), p, Vector3(sx * 0.06, -1, 0), 0.115, GOLD if i % 2 == 0 else ORANGE, RED if i % 2 == 0 else NIGHT)
	# red wool balls round the hole for the hump
	for i in 12:
		var an := TAU * i / 12.0
		var p := s.hit(Vector3(cos(an) * 0.60, 2.35, 0.080 + sin(an) * 0.36), Vector3(-cos(an) * 0.75, -1.0, -sin(an) * 0.10).normalized())
		if p.y > 1.60 and p.y < 2.12:
			g.on("Root", 0.04).egg(p + Vector3(0, 0.014, 0), Vector3.ONE * 0.024, RED.lightened(0.05) if i % 2 == 0 else ORANGE, 5, 3)
	s.strap(g, Vector3(0, 1.50, -0.180), Vector3(0, 0, 1), 0.055, 0.010, LEATHER, 12, Vector2(1.58, TAU - 1.58))
	s.strap(g, Vector3(0, 1.50, 0.330), Vector3(0, 0, 1), 0.055, 0.010, LEATHER, 12, Vector2(1.58, TAU - 1.58))


## Two big desert packs, a rolled tent on each, water, a pan, and the ropes that hold it all.
static func _bags(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var bone := "Bag" + side
		var tone := CANVAS if sx > 0.0 else Color(0.475, 0.445, 0.315)
		var c := Vector3(sx * 0.545, 1.505, 0.080)
		var h := Vector3(0.150, 0.265, 0.345)
		g.on(bone, 0.05)
		var cloth := func(q: Vector3) -> Color: return tone.darkened(0.14 * absf(sin(q.y * 5.0 + q.z * 3.0)) + (0.18 if q.y < -0.75 else 0.0))
		Hooves.sack(g, c, h, 0.42, cloth, Vector3(0, 0, sx * -0.05), 9 if few else 16, 5 if few else 8, 0.12)
		# a flap over the top, two straps with buckles, a pocket
		Hooves.sack(g, c + Vector3(sx * 0.012, h.y * 0.62, 0), Vector3(h.x * 1.06, h.y * 0.44, h.z * 1.03), 0.42, func(_q: Vector3) -> Color: return tone.darkened(0.10), Vector3(0, 0, sx * -0.05), 9 if few else 14, 4 if few else 6)
		if not few:
			for z: float in [-0.165, 0.165]:
				var pts := []
				for i in 8:
					var t := i / 7.0
					pts.append(c + Vector3(sx * lerpf(0.0, h.x * 1.10, Kit.ss(0.0, 0.35, t)) + sx * 0.012, lerpf(h.y * 1.09, -h.y * 0.85, Kit.ss(0.12, 1.0, t)), z))
				g.on(bone, 0.10)
				g.tube(pts, [0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024], LEATHER, 5, Vector3(sx, 0.2, 0), 0.32)
				g.on(bone, 0.6).box(c + Vector3(sx * (h.x * 1.13 + 0.012), 0.055, z), Vector3(0.014, 0.052, 0.062), Color(0.80, 0.62, 0.26), Vector3.ZERO, 0.25)
			g.on(bone, 0.05)
			Hooves.sack(g, c + Vector3(sx * (h.x + 0.035), -0.085, 0.0), Vector3(0.050, 0.100, 0.115), 0.45, func(q: Vector3) -> Color: return tone.lightened(0.05) if q.y < 0.45 else tone.darkened(0.16), Vector3.ZERO, 12, 6)
		# the rolled tent
		var roll := RED.darkened(0.10) if sx > 0.0 else Color(0.36, 0.40, 0.30)
		var rc := c + Vector3(sx * -0.010, h.y + 0.120, 0.0)
		g.on(bone, 0.04)
		g.tube([rc + Vector3(0, 0, -0.42), rc + Vector3(0, 0, -0.40), rc + Vector3(0, 0.004, 0.0), rc + Vector3(0, 0, 0.40), rc + Vector3(0, 0, 0.42)], [0.066, 0.080, 0.084, 0.080, 0.066], roll, 7 if few else 12)
		if few:
			continue
		for z: float in [-0.24, 0.24]:
			g.tube([rc + Vector3(0, 0.002, z - 0.016), rc + Vector3(0, 0.002, z + 0.016)], [0.088, 0.088], LEATHER, 12, Vector3.ZERO, 1.0, false)
		for e: float in [-1.0, 1.0]:
			for i in 2:
				g.tube([rc + Vector3(0, 0, e * 0.421), rc + Vector3(0, 0, e * (0.424 + i * 0.002))], [0.050 - i * 0.024, 0.046 - i * 0.024], roll.darkened(0.25 if i == 0 else -0.08), 9)
		# ropes over her back, from pack to pack
		for z: float in [-0.270, 0.430]:
			var up := s.hit(Vector3(sx * 0.02, 3.0, z), Vector3(0, -1, 0)) + Vector3(0, 0.036, 0)
			var hip := s.hit(Vector3(sx * 0.9, 1.78, z), Vector3(-sx, -0.05, 0)) + Vector3(sx * 0.035, 0.02, 0)
			g.on("Root", 0.05)
			Hooves.rope(g, [up, up.lerp(hip, 0.5) + Vector3(sx * 0.02, 0.05, 0), hip, c + Vector3(sx * -0.05, h.y * 0.92, clampf(z - 0.08, -0.30, 0.30))], 0.0150, Color(0.78, 0.66, 0.45), false, 5)
		if sx > 0.0:                             # a round water bottle and a tin cup
			g.on(bone, 0.35).egg(c + Vector3(0.120, 0.085, -0.385), Vector3(0.062, 0.088, 0.045), Color(0.30, 0.38, 0.30), 10, 7)
			g.on(bone, 0.5).tube([c + Vector3(0.120, 0.165, -0.385), c + Vector3(0.120, 0.200, -0.385)], [0.018, 0.018], Color(0.16, 0.15, 0.14), 7)
		else:                                    # the frying pan
			var pc := c + Vector3(-0.165, 0.050, 0.385)
			g.on(bone, 0.45).tube([pc + Vector3(0, 0, -0.012), pc + Vector3(0, 0, 0.014)], [0.085, 0.098], Color(0.17, 0.17, 0.18), 12)
			g.tube([pc + Vector3(0, 0.090, 0.004), pc + Vector3(0, 0.235, 0.004)], [0.012, 0.014], Color(0.40, 0.26, 0.16), 6)
