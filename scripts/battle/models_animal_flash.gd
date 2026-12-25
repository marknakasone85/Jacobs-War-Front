extends RefCounted
## Flash, the slowest spy in the world (Hold the Line, level 7): a cartoon sloth, 0.95 m when he stands on his short legs. Big
## round head, huge half-shut eyes, a smile that never leaves, noodle arms with three blunt claws, a utility belt with a camera.
##   Animals.build("flash", 0)
## st: speed (0.2 to 1.2 m/s: a very careful tiptoe; above 1.0 a waddle), turn
##   hang true     under a branch or a wire: then the model's origin is ON THE WIRE, which runs along his own Z (like "sloth")
##   sneak true    hands up in front, looks left and right, a claw to his lips now and then       wave true    slowly
##   sit true, eat true (chews what's in his right hand, node "Hold"; eyes shut), reach 0..1 (an open hand: a leaf, please)
##   plant true    puts something down in front of him (node "Carry" between his hands until TIMES.plant.down) and pats it
##   shrug true
##   slap          a number that goes up by one: each time ONE giant slap (TIMES.slap): the right arm goes back and up while the
##                 hand grows to 3.5 times its size, then a sweep from his right to his left; it hits at SLAP_AT
## Nodes right under the model: Hold / Hold2 (in the right / left hand: +Y out of the fist at the thumb's side, +Z out of the
## palm), Carry, Slap (the middle of the slapping hand, for stars and dust), Hat, Medal (his chest, -Z out of it).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Hooves := preload("res://scripts/battle/models_animal_hooves.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")

const TIMES := {
	"slap": {"long": 2.6, "swing": 1.70, "hit": 1.82},
	"plant": {"down": 0.75, "pats": [1.00, 1.32, 1.64]},
}
const SLAP_AT := Vector3(0, 1.40, -1.30)
const GROWS := 3.5
const HEAD := Vector3(0, 0.76, -0.14)        ## the middle of his face, for a camera

const FUR := Color(0.640, 0.530, 0.405)
const DARK := Color(0.415, 0.325, 0.235)
const MOSS := Color(0.500, 0.530, 0.330)
const FACE := Color(0.950, 0.880, 0.745)
const MASK := Color(0.290, 0.190, 0.130)
const CLAW := Color(0.930, 0.870, 0.735)
const BELT := Color(0.315, 0.205, 0.130)
const WALK := {"h": 0.20, "smax": 0.34, "lift": 0.105, "heel": 0.75, "fold": 0.55, "duty": 0.62, "stride": 1.9}
const CRAWL := {"h": 0.25, "smax": 0.24, "lift": 0.055, "heel": 0.0, "fold": 0.0, "trot": 90.0, "gal": 99.0, "duty": [0.74, 0.6, 0.5], "stride": 1.35}
const FAR := 25.0

const SH := Vector3(0.172, 0.555, 0.0)
const EL := Vector3(0.172, 0.330, 0.0)
const WR := Vector3(0.172, 0.115, 0.0)
const HP := Vector3(0.085, 0.205, 0.0)
const KN := Vector3(0.085, 0.130, 0.0)
const AN := Vector3(0.085, 0.052, 0.0)
const FT := Vector3(0.085, 0.022, -0.050)

static var _made := {}
static var _q := {}


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	var rig: Kit.Rig = _made["rig"]
	var m := Kit.spawn("flash", rig, _made["mesh"], _made["mat"], {"hg": -1.0, "sn": 0.0, "si": 0.0, "ea": 0.0, "rc": 0.0, "pl": 0.0, "su": 0.0, "wv": 0.0, "wa": 0.0,
		"slap": [-1, -1.0], "pt": 0.0, "shh": 2.0, "sw": 0.0, "hs": 1.0})
	var a: Dictionary = m.get_meta("an")
	var sk := m.get_node("Skeleton") as Skeleton3D
	a["pose"] = Ape.Bones.new(rig, sk)
	var ids := {}
	for n in rig.names:
		ids[n] = rig.id(n)
	a["id"] = ids
	var near := sk.get_node("Mesh") as MeshInstance3D
	near.visibility_range_end = FAR
	near.visibility_range_end_margin = 2.0
	near.extra_cull_margin = 2.0                 # that arm goes a long way
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = _made["far"]
	far.material_override = _made["mat"]
	sk.add_child(far)
	far.skeleton = NodePath("..")
	far.skin = near.skin
	far.extra_cull_margin = 2.0
	far.visibility_range_begin = FAR
	far.visibility_range_begin_margin = 2.0
	var spots := []
	for n: String in ["Hold", "Hold2", "Carry", "Slap", "Hat", "Medal"]:
		var s := Node3D.new()
		s.name = n
		m.add_child(s)
		spots.append(s)
	a["spots"] = spots
	m.set_meta("times", TIMES)
	animate(m, a, {}, 0.0)
	return m


# ================================================================= the body
static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.300, 0.0), 0.10)
	r.bone("Chest", "Root", Vector3(0, 0.430, 0.0), 0.10)
	r.bone("Neck", "Chest", Vector3(0, 0.575, -0.005), 0.06)
	r.bone("Head", "Neck", Vector3(0, 0.625, -0.010), 0.06)
	r.bone("Mouth", "Head", Vector3(0, 0.690, -0.120), 0.07)
	r.pair("Brow%s", "Head", Vector3(0.070, 0.835, -0.130), 0.03)
	r.pair("Eye%s", "Head", Vector3(0.068, 0.768, -0.120))
	r.pair("Lid%s", "Head", Vector3(0.068, 0.768, -0.120))
	r.pair("Arm%s", "Chest", SH, 0.05)
	r.pair("Fore%s", "Arm%s", EL, 0.05)
	r.pair("Hand%s", "Fore%s", WR, 0.03)
	r.pair("Claw%s", "Hand%s", Vector3(0.172, 0.040, 0.0), 0.02)
	r.pair("ClawB%s", "Claw%s", Vector3(0.172, -0.005, 0.002), 0.02)
	r.pair("LegH%s", "Root", HP, 0.05)
	r.pair("ShinH%s", "LegH%s", KN, 0.04)
	r.pair("FootH%s", "ShinH%s", AN, 0.03)
	r.pair("ToeH%s", "FootH%s", FT, 0.02)
	r.neighbours()
	return r


static func _make() -> Dictionary:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# ---- a pear
	s.egg("Root", Vector3(0, 0.300, 0.010), Vector3(0.150, 0.130, 0.128), 0.04)
	s.egg("Root", Vector3(0, 0.315, -0.045), Vector3(0.122, 0.112, 0.098), 0.05)
	s.egg("Chest", Vector3(0, 0.460, 0.002), Vector3(0.116, 0.130, 0.100), 0.09)
	s.egg("Root", Vector3(0, 0.235, 0.115), Vector3(0.030, 0.030, 0.030), 0.04)
	s.tube("Neck", [Vector3(0, 0.540, -0.002), Vector3(0, 0.640, -0.010)], [0.085, 0.090], 0.06)
	# ---- a very big round head, a flat face, soft cheeks
	s.egg("Head", Vector3(0, 0.765, 0.005), Vector3(0.180, 0.158, 0.150), 0.05)
	s.egg("Head", Vector3(0, 0.748, -0.085), Vector3(0.138, 0.112, 0.080), 0.05)
	s.egg2("Head", Vector3(0.092, 0.700, -0.078), Vector3(0.060, 0.052, 0.062), 0.05)
	s.egg("Mouth", Vector3(0, 0.690, -0.138), Vector3(0.092, 0.056, 0.052), 0.05)
	# ---- arms like noodles
	s.part = 2
	s.egg2("Arm%s", Vector3(0.152, 0.548, 0.0), Vector3(0.062, 0.060, 0.058), 0.03)
	s.tube2(["Arm%s", "Fore%s"], [Vector3(0.166, 0.545, 0.0), EL, WR], [0.052, 0.046, 0.044], 0.04)
	s.egg2("Hand%s", Vector3(0.172, 0.074, -0.002), Vector3(0.052, 0.050, 0.036), 0.03)
	# ---- hardly any legs, big flat feet
	s.part = 3
	s.tube2(["LegH%s", "ShinH%s"], [Vector3(0.080, 0.220, 0.0), KN, Vector3(0.085, 0.056, 0.002)], [0.066, 0.055, 0.046], 0.04)
	s.egg2("FootH%s", Vector3(0.085, 0.034, -0.018), Vector3(0.048, 0.034, 0.056), 0.03)
	s.egg2("ToeH%s", Vector3(0.085, 0.030, -0.055), Vector3(0.047, 0.029, 0.038), 0.025)
	s.part = 0
	# ---- colours
	var nz := FastNoiseLite.new()
	nz.seed = 17
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 9.0, p.y * 9.0, p.z * 9.0)
		var w2 := nz.get_noise_3d(p.x * 30.0, p.y * 30.0, p.z * 30.0)
		var c := FUR.lerp(DARK, Kit.ss(0.0, 0.6, w) * 0.45).lightened(maxf(0.0, 0.07 * w2)).darkened(maxf(0.0, -0.07 * w2))
		c = c.lerp(MOSS, Kit.ss(0.05, 0.5, nz.get_noise_3d(p.x * 5.0 + 9.0, p.y * 5.0, p.z * 5.0) + 0.20 * n.z) * 0.24)
		if s.making == 2:
			c = c.lerp(DARK, Kit.ss(0.20, 0.06, p.y) * 0.55)                 # brown gloves
			if n.z > 0.35 and p.y < 0.120:
				c = c.lerp(Color(0.52, 0.375, 0.300), Kit.ss(0.35, 0.75, n.z) * 0.9)    # the palm of his hand
				return Color(c.r, c.g, c.b, 0.35)
			return Color(c.r, c.g, c.b, 1.0)
		if s.making == 3:
			c = c.lerp(DARK, Kit.ss(0.12, 0.03, p.y) * 0.55)
			return Color(c.r, c.g, c.b, 1.0)
		if p.z < -0.05 and p.y > 0.60:
			var e := Vector2(p.x / (0.150 + 0.010 * Kit.ss(0.80, 0.70, p.y)), (p.y - 0.735) / 0.120).length()
			var f := (1.0 - Kit.ss(0.86, 1.04, e + w2 * 0.05)) * Kit.ss(0.10, 0.45, -n.z)
			c = c.lerp(FACE, f)
			# the patches: round the eyes, out and down over the cheeks. That's what makes it a sloth
			var ax := absf(p.x)
			var q := Vector2(ax, p.y) - Vector2(0.066, 0.768)
			var dir := Vector2(0.84, -0.54)
			var along := clampf(q.dot(dir), 0.0, 0.085)
			var d := (q - dir * along).length() - 0.053 + along * 0.36
			c = c.lerp(MASK, (1.0 - Kit.ss(-0.010, 0.012, d)) * f)
			# rosy cheeks
			c = c.lerp(Color(0.95, 0.66, 0.55), (1.0 - Kit.ss(0.010, 0.034, Vector2(ax - 0.088, p.y - 0.688).length())) * f * 0.45)
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.65, f))
		# a pale tummy
		if p.y < 0.56 and p.z < 0.0:
			c = c.lerp(FACE.darkened(0.10), (1.0 - Kit.ss(0.75, 1.10, Vector2(p.x / 0.100, (p.y - 0.36) / 0.175).length() + 0.10 * w)) * Kit.ss(0.25, 0.65, -n.z) * 0.8)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.y > 0.62 and p.z < -0.03:
			return Vector3(p.x * 1.4, (p.y - 0.74) * 1.0 - 0.02, 0.06)
		if p.y > 0.62:
			return Vector3(p.x * 2.0, -0.6, 0.35)
		return Vector3(p.x * 1.4, -1.0, 0.12 * signf(p.z))
	s.ao = 0.045
	var g := Kit.Geo.new(r)
	var body := Kit.box(Vector3(-0.27, -0.02, -0.22), Vector3(0.27, 0.95, 0.19))
	var face := Kit.box(Vector3(-0.165, 0.605, -0.215), Vector3(0.165, 0.875, -0.055))
	s.mesh(g, body, 0.030, [face.grow(-0.018)])
	s.mesh(g, face, 0.0150)
	s.mesh(g, body, 0.0245, [], 2)
	s.mesh(g, body, 0.0245, [], 3)
	_noodle(g, r)
	s.locks(g, 900, func(p: Vector3, n: Vector3) -> float:
		if p.y > 0.60 and absf(p.x) < 0.19 and p.z < 0.2:
			var e := Vector2(p.x / 0.150, (p.y - 0.735) / 0.120).length()
			return 0.0 if (e < 1.05 and p.z < -0.04) else 0.042
		if p.y < 0.045 or (absf(p.x) > 0.12 and p.y < 0.075):
			return 0.0
		if p.z < -0.02 and p.y < 0.50 and absf(p.x) < 0.09:
			return 0.034
		return 0.052, 12, 0.16)
	_extras(g, s, false)
	# ---- far away
	var f := Kit.Geo.new(r)
	s.ao = 0.08
	s.mesh(f, body, 0.052, [Kit.box(Vector3(-0.3, 0.63, -0.3), Vector3(0.3, 1.2, 0.3))])
	s.mesh(f, Kit.box(Vector3(-0.21, 0.58, -0.22), Vector3(0.21, 0.95, 0.19)), 0.036)
	s.mesh(f, body, 0.044, [], 2)
	s.mesh(f, body, 0.046, [], 3)
	_noodle(f, r)
	_extras(f, s, true)
	var d := {"rig": r, "mesh": g.commit(), "far": f.commit(), "mat": Kit.material({"strand": 190.0, "hair": 0.62, "clump": 1.1, "rim_light": 0.20}),
		"medal": s.hit(Vector3(0, 0.475, -0.6), Vector3(0, 0, 1)) - r.at[r.id("Chest")]}
	s.free()
	return d


## The skin of arms and legs goes over from one bone to the next little by little, all the way down: they bend like rubber
## hoses and can be pulled long without tearing.
static func _noodle(g: Kit.Geo, r: Kit.Rig) -> void:
	for part: Array in g.skins.slice(g.skins.size() - 2):
		for i in range(int(part[0]), int(part[1])):
			var p := g.P[i]
			var side := "L" if p.x < 0.0 else "R"
			var arm := i < int(g.skins[g.skins.size() - 1][0])
			var chain: Array = ["Arm", "Fore", "Hand"] if arm else ["LegH", "ShinH", "FootH"]
			if not arm and p.z < -0.040 and p.y < 0.075:
				continue                             # the front of the foot stays with the toes
			var t0 := clampf((0.490 - p.y) / 0.300, 0.0, 1.0) if arm else clampf((0.180 - p.y) / 0.095, 0.0, 1.0)
			var t1 := clampf((0.200 - p.y) / 0.095, 0.0, 1.0) if arm else clampf((0.090 - p.y) / 0.042, 0.0, 1.0)
			t0 = t0 * t0 * (3.0 - 2.0 * t0)
			t1 = t1 * t1 * (3.0 - 2.0 * t1)
			var w := [1.0 - t0, t0 * (1.0 - t1), t0 * t1, 0.0]
			for k in 4:
				g.B[i * 4 + k] = r.id(chain[k] + side) if k < 3 else 0
				g.W[i * 4 + k] = w[k]


static func _extras(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var r := g.rig
	var er := 0.0480
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dd := Vector3(sx * 0.20, 0.0, -1.0).normalized()
		var c := s.hit(Vector3(sx * 0.0680, 0.768, -0.8), Vector3(0, 0, 1)) + Vector3(0, 0, er * 0.60)
		if few:
			g.on("Head", 0.7).egg(c + Vector3(0, 0, -er * 0.28), Vector3(er, er * 0.55, er * 0.8), Color(0.06, 0.04, 0.03), 7, 4)
		else:
			r.at[r.id("Eye" + side)] = c
			r.at[r.id("Lid" + side)] = c
			Ape._eye(g, side, c, er, dd, Color(0.440, 0.255, 0.110), MASK.lightened(0.10), 0.56, Vector2(0.30, -0.02), 20)
			# a brow like a caterpillar
			var bp := []
			for i in 5:
				var u := i / 4.0
				bp.append(s.hit(Vector3(sx * lerpf(0.030, 0.112, u), 0.836 + 0.014 * sin(PI * u) - 0.010 * u, -0.8), Vector3(0, 0, 1)) + Vector3(0, 0, -0.006))
			g.on("Brow" + side, 0.05)
			g.tube(bp, [0.0030, 0.0105, 0.0118, 0.0095, 0.0020], Color(MASK.r, MASK.g, MASK.b, 0.9), 6)
			for i in 9:
				var u := i / 8.0
				var q := (bp[int(u * 3.99)] as Vector3).lerp(bp[mini(int(u * 3.99) + 1, 4)], fmod(u * 3.99, 1.0))
				Hooves.blade(g, q + Vector3(0, 0, -0.006), Vector3(sx * 0.8, 0.45, -0.2).normalized(), Vector3(0, 0.2, -1).normalized(), 0.026, 0.0045, Color(MASK.r, MASK.g, MASK.b, 0.9), Color(0.42, 0.29, 0.20, 0.9), PackedInt32Array([r.id("Brow" + side), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.0)
		# three big blunt claws on every hand, three small ones on every foot
		for i in 3:
			var x := sx * WR.x + (i - 1) * 0.0325
			var l := 0.052 if i == 1 else 0.047
			var a := Vector3(x, 0.040, 0.000)
			var b := Vector3(x + (i - 1) * 0.0020, -0.005, 0.002)
			var e := b + Vector3((i - 1) * 0.0010, -l, 0.012)
			if few:
				g.on("Claw" + side, 0.4).tube([a, b], [0.0150, 0.0145], CLAW, 4)
				g.on("ClawB" + side, 0.4).tube([b, e], [0.0145, 0.0080], CLAW, 4)
			else:
				Ape._link(g, "Claw" + side, a + Vector3(0, 0.012, 0), b, 0.0158, 0.0152, CLAW.darkened(0.06), 7, true)
				Ape._link(g, "ClawB" + side, b, e, 0.0152, 0.0112, CLAW, 7)
			var fx := sx * FT.x + (i - 1) * 0.0290
			var fz := FT.z - 0.030 + absf(i - 1) * 0.008
			if few:
				g.on("ToeH" + side, 0.4).tube([Vector3(fx, 0.022, fz), Vector3(fx, 0.012, fz - 0.042)], [0.0135, 0.0060], CLAW, 4)
			else:
				Ape._link(g, "ToeH" + side, Vector3(fx, 0.024, fz), Vector3(fx + (i - 1) * 0.002, 0.0125, fz - 0.036), 0.0140, 0.0110, CLAW, 6, true)
	# nose and the smile
	var np := s.hit(Vector3(0, 0.727, -0.8), Vector3(0, 0, 1))
	g.on("Mouth", 0.65).egg(np + Vector3(0, 0, 0.002), Vector3(0.0300, 0.0190, 0.0150), Color(0.135, 0.095, 0.085), 6 if few else 14, 4 if few else 7)
	if not few:
		g.on("Mouth", 0.2)
		for sx: float in [-1.0, 1.0]:
			g.egg(np + Vector3(sx * 0.0115, -0.0055, -0.0110), Vector3(0.0050, 0.0036, 0.0034), Color(0.02, 0.015, 0.015), 6, 4)
	var line := []
	var rad := []
	var n := 7 if few else 17
	for i in n:
		var f := (i - (n - 1) * 0.5) / ((n - 1) * 0.5)
		line.append(s.hit(Vector3(f * 0.0980, 0.6700 + 0.0400 * f * f - 0.004 * pow(absf(f), 6.0), -0.8), Vector3(0, 0, 1)) + Vector3(0, 0, -0.0008))
		rad.append(lerpf(0.0042, 0.0030, absf(f)))
	g.on("Mouth", 0.15).tube(line, rad, Color(0.180, 0.095, 0.075), 3 if few else 5)
	if not few:
		for sx: float in [-1.0, 1.0]:              # where a smile ends there's a dimple
			var e: Vector3 = line[0 if sx < 0.0 else n - 1]
			g.egg(e, Vector3(0.0058, 0.0062, 0.0030), Color(0.180, 0.095, 0.075), 8, 5, Vector3(0, sx * -0.6, 0))
	# ---- the belt, round him and not round his arms
	var whole := s.all
	var trunk := PackedInt32Array()
	for i in s.gp.size():
		if s.gp[i] == 0:
			trunk.append(i)
	s.all = trunk
	var belt := 0.372
	s.strap(g, Vector3(0, belt, 0), Vector3(0, 1, 0), 0.040, 0.012, BELT, 10 if few else 26, Vector2(0, TAU), Vector3(0, 0, 1))
	var at := func(an: float, out: float, y := 0.0) -> Vector3:
		var d := Vector3(sin(an), 0, -cos(an))
		return s.hit(Vector3(0, belt + y, 0) + d * 0.6, -d) + d * out
	if few:
		g.on("Root", 0.3).box(at.call(0.75, 0.030), Vector3(0.070, 0.050, 0.040), Color(0.12, 0.12, 0.13), Vector3(0, -0.75, 0))
		s.all = whole
		return
	g.on("Root", 0.65)
	g.box(at.call(0.0, 0.014), Vector3(0.056, 0.048, 0.010), Color(0.86, 0.68, 0.27), Vector3.ZERO, 0.3)
	g.box(at.call(0.0, 0.020), Vector3(0.034, 0.028, 0.008), BELT.darkened(0.2), Vector3.ZERO, 0.2)
	# a tiny camera on a strap
	var ca := 0.78
	var cc: Vector3 = at.call(ca, 0.036, -0.004)
	var rot := Vector3(0, -ca, 0)
	var bs := Basis.from_euler(rot)
	g.on("Root", 0.35).box(cc, Vector3(0.074, 0.050, 0.034), Color(0.125, 0.125, 0.140), rot, 0.22)
	g.box(cc + bs * Vector3(-0.018, 0.030, 0.0), Vector3(0.022, 0.012, 0.022), Color(0.20, 0.20, 0.22), rot, 0.25)
	g.on("Root", 0.75).egg(cc + bs * Vector3(0.022, 0.028, 0.0), Vector3(0.007, 0.005, 0.007), Color(0.85, 0.14, 0.11), 7, 4)
	g.on("Root", 0.5).tube([cc + bs * Vector3(0.004, -0.002, -0.014), cc + bs * Vector3(0.004, -0.002, -0.030)], [0.0195, 0.0185], Color(0.55, 0.56, 0.58), 12)
	g.on("Root", 0.95).egg(cc + bs * Vector3(0.004, -0.002, -0.029), Vector3(0.0150, 0.0150, 0.0060), Color(0.09, 0.13, 0.24), 12, 6)
	g.egg(cc + bs * Vector3(0.009, 0.004, -0.0345), Vector3(0.0032, 0.0032, 0.0015), Color(0.95, 0.97, 1.0), 6, 4)
	g.egg(cc + bs * Vector3(-0.026, 0.014, -0.0175), Vector3(0.0062, 0.0050, 0.0020), Color(0.95, 0.94, 0.82), 6, 4)
	# pouches, and one leaf for later
	for q: Array in [[-0.85, Color(0.44, 0.44, 0.27)], [-1.75, Color(0.52, 0.40, 0.24)], [1.75, Color(0.44, 0.44, 0.27)], [2.75, Color(0.52, 0.40, 0.24)]]:
		var an: float = q[0]
		var c: Vector3 = at.call(an, 0.024, -0.006)
		var ro := Vector3(0, -an, 0)
		g.on("Root", 0.06).box(c, Vector3(0.052, 0.054, 0.032), q[1], ro, 0.30)
		g.box(c + Basis.from_euler(ro) * Vector3(0, 0.017, -0.004), Vector3(0.056, 0.024, 0.034), (q[1] as Color).darkened(0.16), ro, 0.30)
		g.on("Root", 0.7).egg(c + Basis.from_euler(ro) * Vector3(0, 0.008, -0.0215), Vector3(0.0045, 0.0045, 0.0025), Color(0.86, 0.68, 0.27), 6, 4)
	var lp: Vector3 = at.call(-0.85, 0.022, 0.018)
	g.on("Root", 0.25)
	g.leaf(lp, lp + Vector3(-0.022, 0.062, -0.018), 0.016, Vector3(-0.6, 0.1, -0.8), Color(0.34, 0.56, 0.19), Color(0.48, 0.70, 0.26))
	s.all = whole


# ================================================================= moving
static func _hand(f: Vector3, p: Vector3) -> Quaternion:
	f = f.normalized()
	p = (p - f * f.dot(p)).normalized()
	return Basis(-f.cross(p), -f, p).get_rotation_quaternion()


## A limb that was sculpted hanging straight down: from where it's fixed (bone a, moved by off) to `to`. It gets longer if it
## has to. pole: where the elbow or knee points.
static func _limb(ps: Ape.Bones, a: int, b: int, c: int, to: Vector3, q: Quaternion, pole: Vector3, off: Vector3) -> void:
	var par := ps.par[a]
	var from := ps.p[par] + ps.q[par] * (ps.ro[a] + off)
	var l1 := -ps.ro[b].y
	var l2 := -ps.ro[c].y
	var way := to - from
	var l := maxf(way.length(), 0.001)
	way /= l
	var s := maxf(1.0, l / ((l1 + l2) * 0.998))
	l1 *= s
	l2 *= s
	l = clampf(l, absf(l1 - l2) * 1.02 + 0.0001, (l1 + l2) * 0.9999)
	var n := (pole - way * pole.dot(way)).normalized().cross(way).normalized()
	var al := acos(clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0))
	var u := way.rotated(n, -al)
	var el := from + u * l1
	var w := (from + way * l - el).normalized()
	ps._put(a, Basis(n, -u, n.cross(-u)).get_rotation_quaternion(), off)
	ps._put(b, Basis(n, -w, n.cross(-w)).get_rotation_quaternion(), Vector3(0, ps.ro[b].y * (s - 1.0), 0))
	ps._put(c, q, Vector3(0, ps.ro[c].y * (s - 1.0), 0))


static func _to(a: Dictionary, key: String, to: float, dt: float, rate: float) -> float:
	var v := Kit.ease_to(a[key], to, dt, rate)
	if absf(v - to) < 0.0008:
		v = to
	a[key] = v
	return v * v * (3.0 - 2.0 * v)


static func _yes(st: Dictionary, key: String) -> float:
	return 1.0 if bool(st.get(key, false)) else 0.0


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt * 0.55, 0.85)                   # everything takes him twice as long as anybody else
	var sp := Kit.ease_to(a["wa"], absf(float(st.get("speed", 0.0))), dt, 3.5)
	a["wa"] = sp
	a["sp"] = sp
	var ps: Ape.Bones = a["pose"]
	var B: Dictionary = a["id"]
	var at := ps.rig.at
	var sd: float = a["sd"]
	# ---- what he's up to
	var hg: float = a["hg"]
	var hang := _yes(st, "hang")
	hg = hang if hg < 0.0 else move_toward(hg, hang, dt * 0.8)      # he starts where he belongs, he doesn't climb there
	a["hg"] = hg
	var h := hg * hg * (3.0 - 2.0 * hg)
	# the slap: how long ago
	var sl: Array = a["slap"]
	var num := int(st.get("slap", 0))
	if int(sl[0]) >= 0 and num > int(sl[0]):
		sl[1] = 0.0
	elif float(sl[1]) >= 0.0:
		sl[1] = float(sl[1]) + dt
		if float(sl[1]) >= float(TIMES["slap"]["long"]):
			sl[1] = -1.0
	sl[0] = num
	var ts: float = sl[1]
	var free := 1.0 - h
	if h < 0.5:
		Kit.gait2(a, WALK, dt)
	else:
		Kit.gait(a, CRAWL, dt)
	var mw: float = a["mw"]
	var sn := _to(a, "sn", _yes(st, "sneak"), dt, 3.0) * free
	var si := _to(a, "si", _yes(st, "sit") if mw < 0.2 and ts < 0.0 else 0.0, dt, 2.6) * free
	var ea := _to(a, "ea", _yes(st, "eat"), dt, 2.6) * free
	var rc := _to(a, "rc", clampf(float(st.get("reach", 0.0)), 0.0, 1.0), dt, 1.8) * free * (1.0 - ea)
	var pl := _to(a, "pl", _yes(st, "plant"), dt, 5.0) * free
	var su := _to(a, "su", _yes(st, "shrug"), dt, 4.0) * free
	var wv := _to(a, "wv", _yes(st, "wave"), dt, 2.0)
	a["pt"] = float(a["pt"]) + dt if bool(st.get("plant", false)) else 0.0
	var c: float = a["c"]
	var sinc := sin(c)
	var fast := Kit.ss(0.95, 1.15, sp) * mw * free                 # nearly a hurry: he waddles
	var tip := mw * (1.0 - fast) * free                            # otherwise on the tips of his toes
	var g := mw * free
	var br := sin(t * 2.4 + sd)
	var bend: float = a["bend"]
	# ---- the body
	var pel := Vector3(-0.030 * sinc * g, 0.0 + 0.0030 * br + (0.034 * tip - 0.012 * tip * cos(2.0 * c)) + 0.010 * fast * -cos(2.0 * c), -0.012 * tip)
	var pit := -0.10 * tip - 0.05 * fast
	var yaw := 0.10 * sinc * g
	var rol := (0.075 + 0.150 * fast) * sinc * g - bend * 0.2 * g
	var cp := -0.10 * tip + 0.012 * br
	var cy := -0.16 * sinc * g + bend * 0.3
	var cr := (-0.06 - 0.08 * fast) * sinc * g
	# standing about: weight from one foot to the other, very slowly
	var idle := (1.0 - mw) * free * (1.0 - si)
	pel.x += 0.012 * sin(t * 0.8 + sd) * idle
	rol += -0.035 * sin(t * 0.8 + sd) * idle
	cr += 0.05 * sin(t * 0.8 + sd) * idle
	# sits like a teddy bear
	pel = pel.lerp(Vector3(0, -0.150, 0.045), si)
	pit = lerpf(pit, 0.10, si)
	cp = lerpf(cp, -0.16 + 0.015 * br, si)
	# bends down to put something somewhere
	var pt: float = a["pt"]
	var pat := 0.0
	var beat: Array = TIMES["plant"]["pats"]
	if pl > 0.0:
		var pp := pt
		if pp > 1.80:
			pp = 0.84 + fposmod(pp - 0.84, 0.96)
		for b: float in beat:
			pat = maxf(pat, 1.0 - clampf(absf(pp - b) / 0.13, 0.0, 1.0))
		pel = pel.lerp(Vector3(0, -0.055, 0.060), pl)
		pit = lerpf(pit, -0.62, pl)
		cp = lerpf(cp, -0.40 + 0.03 * pat, pl)
	pel.y -= 0.010 * su
	cp += 0.06 * su
	cp += 0.03 * rc
	pit -= 0.10 * rc
	# ---- the slap, all 2.6 seconds of it
	var E := 0.0
	var wind := 0.0
	var pull := 0.0
	var S := 0.0
	var back := 0.0
	var smear := 0.0
	var hs := 1.0
	if ts >= 0.0:
		E = Kit.ss(0.0, 0.30, ts) * (1.0 - Kit.ss(2.28, 2.60, ts))
		wind = Kit.ss(0.05, 1.50, ts)
		pull = Kit.ss(1.50, 1.68, ts) * (1.0 - Kit.ss(1.70, 1.76, ts))
		S = clampf((ts - 1.70) / 0.24, 0.0, 1.0)
		back = Kit.ss(1.98, 2.24, ts)
		smear = sin(PI * S)
		var grow := Kit.ss(0.20, 1.52, ts)
		hs = 1.0 + (GROWS - 1.0) * grow * (1.0 + 0.05 * sin(ts * 21.0) * (1.0 - Kit.ss(1.4, 1.6, ts)))
		if ts > 1.98:                                  # and back again, with a wobble
			var u := ts - 1.98
			hs = 1.0 + (GROWS - 1.0) * (1.0 - Kit.ss(0.0, 0.17, u)) + 0.42 * sin(u * 27.0) * exp(-u * 7.5) * Kit.ss(0.0, 0.10, u)
		var turn := lerpf(-0.95 * wind - 0.16 * pull, 1.10, S * S * (3.0 - 2.0 * S)) * (1.0 - back)
		pel = pel.lerp(Vector3(lerpf(0.030 * wind, -0.035, S) * (1.0 - back), 0.022 * wind - 0.045 * pull + 0.075 * smear - 0.020 * sin(PI * back), lerpf(0.020 * wind, -0.050, S) * (1.0 - back)), E)
		yaw = lerpf(yaw, turn * 0.62, E)
		cy = lerpf(cy, turn * 0.55, E)
		pit = lerpf(pit, lerpf(0.09 * wind + 0.06 * pull, -0.16, S) * (1.0 - back), E)
		rol = lerpf(rol, lerpf(-0.13 * wind - 0.05 * pull, 0.20, S) * (1.0 - back), E)
		cp = lerpf(cp, lerpf(0.10 * wind, -0.06, S) * (1.0 - back), E)
		cr = lerpf(cr, lerpf(-0.08 * wind, 0.10, S) * (1.0 - back), E)
	a["hs"] = hs
	# ---- under the wire: the same sloth upside down
	var rq := Quaternion.from_euler(Vector3(pit, yaw, rol))
	if h > 0.0:
		var hq := (Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).get_rotation_quaternion() * Quaternion.from_euler(Vector3(-0.16, 0, 0.0)))
		hq = Quaternion(Vector3(0, 0, 1), (0.05 * sin(t * 1.3 + sd) + 0.06 * sinc * mw) * h) * hq
		rq = rq.slerp(hq, h)
		pel = pel.lerp(Vector3(0.012 * sinc * mw, -0.300 - at[B["Root"]].y + 0.003 * br, 0.095), h)
		cp = lerpf(cp, 0.10 + 0.010 * br, h)
		cy = lerpf(cy, 0.14 * sinc * mw, h)
		cr = lerpf(cr, 0.10 * sinc * mw, h)
	ps._put(B["Root"], rq, pel)
	ps.turn(B["Chest"], cp, cy, cr)
	# ---- the head. In no hurry either
	var ly: float = a["ly"]
	var lp: float = a["lp"]
	var peer := sn * sin(t * 1.5 + sd) * (0.6 + 0.4 * sin(t * 0.37))          # anybody there? and there?
	var hy := lerpf(ly + bend * 0.4, 0.75 * peer, sn)
	var hx := lp * 0.8 - 0.03
	var hz := 0.10 * sin(t * 0.62 + sd * 2.0) * (1.0 - 0.6 * mw) + 0.05 * sinc * g
	hy *= 1.0 - maxf(maxf(rc, ea), pl) * 0.8
	hx += -0.10 * ea - 0.42 * pl + 0.06 * su + 0.05 * rc
	hz += 0.16 * rc + 0.20 * su + 0.13 * ea * sin(t * 1.4) + 0.07 * wv * sin(t * 1.9)
	var see := 0.0
	if ts >= 0.0:                                      # at his hand... at you... and afterwards at his hand again
		see = Kit.ss(0.15, 0.42, ts) * (1.0 - Kit.ss(0.86, 1.12, ts))
		var after := Kit.ss(2.04, 2.22, ts)
		hy = lerpf(hy, lerpf(-1.10 * see, -0.16, after) + 0.16 * smear, E)
		hx = lerpf(hx, lerpf(0.12 * see - 0.02 * pull, -0.20, after), E)
		hz = lerpf(hz, lerpf(-0.10 * see + 0.13 * Kit.ss(1.0, 1.3, ts), -0.10, after) - 0.20 * smear, E)
	ps.turn(B["Neck"], -0.35 * (pit + cp) * free, (-0.4 * (yaw + cy) + 0.35 * hy) * free, 0.0)
	ps._put(B["Head"], Quaternion.from_euler(Vector3(hx + 0.10 * h, hy, hz)), Vector3(0, 0.0, 0.0))
	# ---- the face
	var ch := ea * (0.5 + 0.5 * sin(t * 0.5)) + ea * 0.5
	var cq := t * 6.5
	var grin := maxf(maxf(0.35 * wv, 0.5 * ea), E * (0.35 * wind + 0.65 * Kit.ss(2.0, 2.2, ts)))
	ps.local(B["Mouth"], Quaternion.from_euler(Vector3(0.04 * ch * sin(cq), 0.0, 0.07 * ch * cos(cq) + 0.10 * su)), Vector3(0.010 * ch * cos(cq), 0.006 * ch * sin(cq) - 0.004 * su + 0.003 * grin, 0.0))
	ps.scale(B["Mouth"], Vector3(1.0 + 0.10 * grin - 0.10 * su - 0.08 * ch * sin(cq), 1.0 + 0.06 * ch * cos(cq), 1.0 + 0.05 * smear))
	var lift := Kit.ss(0.98, 1.16, ts) * (1.0 - Kit.ss(1.66, 1.72, ts)) if ts >= 0.0 else 0.0        # one eyebrow, slowly
	var glee := Kit.ss(2.05, 2.25, ts) * E if ts >= 0.0 else 0.0
	var joy := maxf(ea * (0.75 + 0.25 * sin(t * 0.9)), glee * 0.55)
	var ex := clampf((float(a["gy"]) - ly) * 0.45, -0.30, 0.30)
	ex = lerpf(ex, 0.30 * sin(t * 1.5 + sd + 0.6), sn)
	ex = lerpf(ex, lerpf(-0.30 * see, -0.05, glee), E)
	var ey := lerpf(0.0, -0.22, maxf(maxf(pl, glee), rc * 0.4 * (0.5 + 0.5 * sin(t * 1.7))))
	var eq := Quaternion.from_euler(Vector3(ey, ex, 0))
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var one := lift if i == 1 else 0.0
		var up := 0.022 * one + 0.010 * maxf(maxf(rc, su), 0.6 * wv) - 0.006 * (lift - one) + 0.003 * sin(t * 0.9 + i) - 0.004 * joy
		ps.local(B["Brow" + side], Quaternion(Vector3(0, 0, 1), sg * (-0.16 * maxf(rc, su) + 0.14 * one)), Vector3(0, up, 0))
		ps.local(B["Eye" + side], eq)
		# heavy lids: half shut, always. Up a bit when he wants something, right down when it tastes good
		var lid := -0.40 - 0.05 * sin(t * 0.7 + sd) + 0.20 * maxf(rc, su) + 0.24 * one - 0.10 * (lift - one) - 0.72 * joy + 0.10 * sn
		lid = lerpf(lid, -1.14, float(a["blink"]) * (1.0 - 0.8 * smear))
		ps.local(B["Lid" + side], Quaternion(Vector3(sg * 0.20, 0, -1.0).cross(Vector3.UP).normalized(), clampf(lid, -1.16, 0.0)))
	# ---- legs: short, but they stretch
	var f2: bool = a["fz"].size() == 2
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var fy: float = a["fy"][i] if f2 else a["fy"][2 + i]
		var fz: float = a["fz"][i] if f2 else a["fz"][2 + i]
		var fp: float = a["fp"][i] if f2 else 0.0
		var p := at[B["ToeH" + side]] + Vector3(0, fy, fz)
		var tp := fp - 0.62 * tip * (1.0 - 0.5 * clampf(fy / 0.05, 0.0, 1.0))
		var q := Quaternion(Vector3.RIGHT, tp)
		var pole := Vector3(sg * 0.35, 0, -1.0)
		if si > 0.0:
			p = p.lerp(Vector3(sg * 0.125, 0.060, -0.235), si)
			q = q.slerp(Quaternion.from_euler(Vector3(1.05 + 0.10 * sin(t * 1.2 + i), sg * -0.25, 0)), si)
			pole = pole.lerp(Vector3(sg * 0.5, 1.0, -0.2), si)
		if E > 0.0:
			p = p.lerp(at[B["ToeH" + side]] + Vector3(sg * 0.030, 0.012 * smear * float(i), (0.075 * wind if i == 1 else -0.030 * wind) * (1.0 - back)), E)
			q = q.slerp(Quaternion.from_euler(Vector3((-0.50 * maxf(wind * 0.6, smear) if i == 1 else 0.0) * (1.0 - back), (-0.45 * wind if i == 1 else 0.10) * (1.0 - back), 0)), E)
		if h > 0.0:
			var wire := Vector3(-sg * (0.028 + fy * 0.4), -0.040 - fy * 0.55, 0.135 + fz)
			p = p.lerp(wire, h)
			q = q.slerp(Basis(Vector3(0, 0, sg), Vector3(-sg, 0, 0), Vector3(0, -1, 0)).get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -fy * 5.0), h)
			pole = pole.lerp(Vector3(-sg, 0.0, 0.6), h)
		_limb(ps, B["LegH" + side], B["ShinH" + side], B["FootH" + side], p - q * ps.ro[B["ToeH" + side]], q, pole, Vector3.ZERO)
		ps.turn(B["ToeH" + side], lerpf(-tp * (0.9 if fy < 0.012 else 0.1), -0.7, h) * (1.0 - si))
	# ---- arms
	a["shh"] = float(a["shh"]) - dt
	if float(a["shh"]) < -1.7:
		a["shh"] = randf_range(1.8, 3.4)
	var shh := sn * Kit.ss(0.0, -0.35, float(a["shh"])) * (1.0 - Kit.ss(-1.30, -1.65, float(a["shh"]))) * (1.0 - E)
	var hq2: Quaternion = ps.q[B["Head"]]
	var lips := ps.p[B["Head"]] + hq2 * Vector3(0, 0.050, -0.190)
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var shr := Vector3(0, 0.045 * su + 0.030 * (wv if i == 1 else 0.0) * free + (0.045 * E * wind * (1.0 - back) if i == 1 else 0.0), 0) + Vector3(sg * 0.012 * su, 0, 0)
		var sh := ps.p[B["Chest"]] + ps.q[B["Chest"]] * (ps.ro[B["Arm" + side]] + shr)
		# hanging, a little away from that tummy
		var p := sh + Vector3(sg * 0.085, -0.395, -0.030) + Vector3(0, 0, -0.03 * sin(t * 0.8 + sd + i))
		var q := _hand(Vector3(sg * -0.10, -1, 0.05), Vector3(sg * -0.6, 0, 1))
		var pole := Vector3(sg * 0.8, 0, 1.0)
		var bent := -0.30
		# walking: arms up in front like somebody who mustn't be heard; in a hurry they swing
		if g > 0.0:
			var ph := sinc * (1.0 if i == 0 else -1.0)
			var tq := Vector3(sg * 0.135, 0.470 + 0.028 * ph, -0.215 - 0.030 * ph)
			tq = tq.lerp(sh + Vector3(sg * 0.20, -0.28, 0.17 * ph), fast)
			p = p.lerp(tq, g)
			q = q.slerp(_hand(Vector3(sg * -0.12, -0.92, -0.38), Vector3(0, -0.35, 1)).slerp(_hand(Vector3(sg * 0.7, -0.7, 0), Vector3(0, 0, 1)), fast), g)
			pole = pole.lerp(Vector3(sg * 0.9, -0.7, 0.4), g)
			bent = lerpf(bent, -0.55, g)
		if sn > 0.0 and mw < 0.5:
			var k := sn * (1.0 - mw)
			p = p.lerp(Vector3(sg * 0.125, 0.490, -0.215), k)
			q = q.slerp(_hand(Vector3(sg * -0.12, -0.92, -0.38), Vector3(0, -0.35, 1)), k)
			pole = pole.lerp(Vector3(sg * 0.9, -0.7, 0.4), k)
			bent = lerpf(bent, -0.55, k)
		if si > 0.0:                                    # hands on his tummy
			p = p.lerp(ps.p[B["Root"]] + ps.q[B["Root"]] * Vector3(sg * 0.135, 0.045 + 0.004 * br, -0.165), si)
			q = q.slerp(_hand(Vector3(sg * -0.95, -0.15, -0.35), Vector3(sg * -0.35, 0.05, 1.0)), si)
			pole = pole.lerp(Vector3(sg, -0.4, 0.3), si)
			bent = lerpf(bent, -0.45, si)
		if rc > 0.0 and i == 1:                         # a leaf? For me?
			p = p.lerp(sh + Vector3(0.010, -0.055 + 0.008 * sin(t * 1.9), -0.400), rc)
			q = q.slerp(_hand(Vector3(-0.10, 0.10, -1.0), Vector3(-0.35, 1.0, 0.1)), rc)
			pole = pole.lerp(Vector3(0.5, -1.0, 0.1), rc)
			bent = lerpf(bent, -0.16 - 0.22 * maxf(0.0, sin(t * 2.6)), rc)
		if ea > 0.0 and i == 1:
			p = p.lerp(lips + Vector3(0.090, -0.075 + 0.010 * sin(cq * 0.5), -0.070), ea)
			q = q.slerp(_hand(Vector3(-0.90, 0.30, -0.25), Vector3(-0.25, 0.10, 1.0)), ea)
			pole = pole.lerp(Vector3(1.0, -0.7, 0.1), ea)
			bent = lerpf(bent, -1.05, ea)
		if pl > 0.0:
			var down := Kit.ss(0.10, float(TIMES["plant"]["down"]), pt)
			var place := Vector3(sg * 0.105, lerpf(0.330, 0.110, down), lerpf(-0.330, -0.560, down))
			var fq := _hand(Vector3(sg * -0.30, -0.55, -0.80), Vector3(sg * -1.0, -0.15, 0.2))
			if down >= 1.0:
				var u := Kit.ss(float(TIMES["plant"]["down"]), float(TIMES["plant"]["down"]) + 0.18, pt)
				place = place.lerp(Vector3(0.050, 0.300 - 0.110 * pat, -0.500) if i == 1 else Vector3(-0.170, 0.300, -0.330), u)
				fq = fq.slerp(_hand(Vector3(-0.15, -0.10, -1.0), Vector3(0, -1.0, 0.1)) if i == 1 else _hand(Vector3(0.1, -0.85, -0.5), Vector3(0, -0.4, 1)), u)
			p = p.lerp(place, pl)
			q = q.slerp(fq, pl)
			pole = pole.lerp(Vector3(sg, 0.2, 0.4), pl)
			bent = lerpf(bent, -0.22, pl)
		if su > 0.0:                                    # who, me?
			p = p.lerp(sh + Vector3(sg * 0.225, -0.155 + 0.010 * sin(t * 2.2), -0.170), su)
			q = q.slerp(_hand(Vector3(sg * 0.85, 0.20, -0.55), Vector3(sg * -0.15, 1.0, 0.0)), su)
			pole = pole.lerp(Vector3(sg * 0.3, -1.0, 0.4), su)
			bent = lerpf(bent, -0.10, su)
		if wv > 0.0 and i == 1 and free > 0.0:
			var wq := sin(t * 3.0)
			p = p.lerp(sh + Vector3(0.175 + 0.045 * wq, 0.330, -0.090), wv * free)
			q = q.slerp(_hand(Vector3(0.25 + 0.55 * wq, 1.0, 0.0), Vector3(0, 0.1, -1.0)), wv * free)
			pole = pole.lerp(Vector3(1.0, -0.4, 0.2), wv * free)
			bent = lerpf(bent, -0.05, wv * free)
		if shh > 0.0 and i == 1:                        # shhh
			p = p.lerp(lips + hq2 * Vector3(0.034, -0.142, -0.050), shh)
			q = q.slerp(hq2 * _hand(Vector3(-0.20, 1.0, 0.16), Vector3(-0.90, -0.05, 0.55)), shh)
			pole = pole.lerp(Vector3(1.0, -0.9, 0.0), shh)
			bent = lerpf(bent, -0.10, shh)
		# ---- the arm that everybody is waiting for
		var size := Vector3.ONE
		if E > 0.0 and i == 0:
			p = p.lerp(sh + Vector3(-0.21, lerpf(-0.13, -0.22, S), lerpf(-0.20 * wind, 0.16, S) * (1.0 - back) - 0.05), E)
			q = q.slerp(_hand(Vector3(-0.9, -0.15, -0.4), Vector3(0, -1.0, 0.2)), E)
			pole = pole.lerp(Vector3(-0.6, -0.8, 0.4), E)
			bent = lerpf(bent, -0.12, E)
		elif E > 0.0:
			var p0 := sh + Vector3(0.10, -0.36, 0.02)
			var p1 := Vector3(0.80, 0.42, 0.10)
			var p2 := Vector3(0.62, 1.10, 0.40)
			var palm := p0.lerp(p1, wind).lerp(p1.lerp(p2, wind), wind) + Vector3(0.03, -0.04, 0.10) * pull + Vector3(0, 0.012 * sin(ts * 5.0) * wind * (1.0 - S), 0)
			var hf := _hand(Vector3(0.25, -1, 0.1), Vector3(-0.3, 0, 1)).slerp(_hand(Vector3(0.55, 0.85, 0.25), Vector3(-0.45, 0.10, -1.0)), wind)
			hf = hf.slerp(_hand(Vector3(0.45, 0.50, 0.75), Vector3(-0.35, 0.35, -1.0)), pull)
			if S > 0.0:
				var an := lerpf(2.143, -2.143, S)      # round him, from behind his right shoulder to behind his left
				var ra := lerpf(lerpf(0.74, 0.50, S), 1.30, smear)
				palm = Vector3(sin(an) * ra, lerpf(1.10, 0.72, S) + 0.49 * smear, -cos(an) * ra)
				hf = _hand(Vector3(sin(an), 0.25, -cos(an)), Vector3(-cos(an), 0.0, -sin(an)))
			if back > 0.0:                              # look at that. A good hand
				var after := lips + Vector3(0.095, -0.020, -0.215)
				palm = palm.lerp(after, back)
				hf = hf.slerp(_hand(Vector3(0.15, 1.0, -0.05 + 0.35 * sin((ts - 2.2) * 7.0)), Vector3(-0.30, 0.05, 1.0)), back)
			size = Vector3.ONE * hs * Vector3(1.0 - 0.12 * smear, 1.0 + 0.16 * smear, 1.0 + 1.25 * smear)
			var wrist := palm - hf * (Vector3(0, -0.060, 0.0) * size)
			p = p.lerp(wrist, E)
			q = q.slerp(hf, E)
			pole = pole.lerp(Vector3(0.7, -0.5, 0.6), E)
			bent = lerpf(bent, lerpf(-0.12, -0.02, S) - 0.20 * back, E)
		if h > 0.0:                                     # one claw after the other
			var fy: float = a["fy"][i] if not f2 else 0.0
			var fz: float = a["fz"][i] if not f2 else 0.0
			var wire := Vector3(-sg * (0.034 + fy * 0.5), -0.072 - fy * 0.55, -0.300 + fz)
			var hk := _hand(Vector3(sg * 0.22, 1.0, 0.0), Vector3(sg, 0.0, 0.0)) * Quaternion(Vector3.RIGHT, fy * 5.0)
			var hb := -1.25
			if wv > 0.0 and i == 1:                     # and hello from up here
				var wq := sin(t * 3.0)
				wire = wire.lerp(Vector3(-0.330 - 0.06 * wq, -0.330, -0.330), wv)
				hk = hk.slerp(_hand(Vector3(-0.55 - 0.55 * wq, 0.85, 0.0), Vector3(0, 0.1, -1.0)), wv)
				hb = lerpf(hb, -0.05, wv)
			p = p.lerp(wire, h)
			q = q.slerp(hk, h)
			pole = pole.lerp(Vector3(-sg, -0.3, -0.3), h)
			bent = lerpf(bent, hb, h)
		_limb(ps, B["Arm" + side], B["Fore" + side], B["Hand" + side], p, q, pole, shr)
		if i == 1:
			ps.scale(B["HandR"], size)
			a["size"] = size
		ps.bend(B["Claw" + side], bent)
		ps.bend(B["ClawB" + side], bent * 0.8)
	_spots(a, ps, B)


static func _spots(a: Dictionary, ps: Ape.Bones, B: Dictionary) -> void:
	var spots: Array = a["spots"]
	var mid := Vector3.ZERO
	for i in 2:
		var hb: int = B["HandR" if i == 0 else "HandL"]
		var q := ps.q[hb]
		var s: Vector3 = a["size"] if i == 0 else Vector3.ONE
		var y := q * Vector3(-1.0 if i == 0 else 1.0, 0, 0)
		var z := q * Vector3(0, 0, 1)
		var c := ps.p[hb] + q * (Vector3(0, -0.075, 0.034) * s)
		(spots[i] as Node3D).transform = Transform3D(Basis(y.cross(z), y, z), c)
		mid += c
		if i == 0:
			(spots[3] as Node3D).transform = Transform3D(Basis(q), ps.p[hb] + q * (Vector3(0, -0.060, 0.0) * s))
	(spots[2] as Node3D).transform = Transform3D(Basis(ps.q[B["Root"]]), mid * 0.5)
	var hq := ps.q[B["Head"]]
	(spots[4] as Node3D).transform = Transform3D(Basis(hq), ps.p[B["Head"]] + hq * Vector3(0, 0.300, 0.005))
	var cq := ps.q[B["Chest"]]
	(spots[5] as Node3D).transform = Transform3D(Basis(cq), ps.p[B["Chest"]] + cq * (_made["medal"] as Vector3))
