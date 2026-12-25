extends RefCounted
## A quokka (Hold the Line, level 9): half a metre of fluff with round ears, a button nose and the most contented smile there is.
## They come hopping up with one grenade each, hold it up to you, and are very proud of it (the owner's idea).
##   Animals.build("quokka", n)        the next of the three in turn: a different size and fur each time
##   build(v)                          in this file: a certain one, v = 0 fern, 1 toffee, 2 pebble
## st: speed (0 to 5 m/s: quick, low, bouncy hops, both feet together, as far as the speed asks for), turn
##   hop true           one small hop where it stands (false and true again for the next). Now and then it does one by itself,
##                      unless `sit` is given
##   sit true / false   upright (it does that by itself when it stands still; false: down on all fours)
##   carry true         both front paws hold something at its chest, sitting or hopping
##   offer 0..1         up on its toes, holding it up to you with both paws, looking up at you
##   happy 0..1         a jump with a whole turn in the air, again and again; one that has begun is finished
##   look_at Vector3    a point in its own space that it looks at (leave it out: it looks about by itself)
##   scared true        flat on the ground, ears back, shaking
## Nodes right under the model, moved every frame, not scaled: Paws (the middle of what it holds, -Z forward: a ball of 7 cm
## lies between the paws of all three), Stroke (the top of its head, +Y up), Medal (its chest, -Z out of it).

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Hooves := preload("res://scripts/battle/models_animal_hooves.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")
const Flash := preload("res://scripts/battle/models_animal_flash.gd")

const WHO := ["fern", "toffee", "pebble"]
const SIZE := [1.0, 0.90, 1.10]
const TONE := [Color(1.0, 1.0, 1.0), Color(1.09, 0.98, 0.87), Color(0.90, 0.94, 1.0)]
const BALL := 0.035                          ## how thick what it carries is, half of it (m)

const HEAD := Vector3(0, 0.345, -0.10)       ## the middle of its face, for a camera
const PET := Vector3(0.03, 0.415, -0.03)     ## between the ears, for a hand
const CHEST := Vector3(0, 0.235, -0.080)     ## for a medal

const FUR := Color(0.505, 0.420, 0.330)
const BACK := Color(0.370, 0.300, 0.235)
const CREAM := Color(0.860, 0.780, 0.655)
const PAW := Color(0.300, 0.230, 0.185)
const FAR := 18.0

const SH := Vector3(0.066, 0.258, -0.022)
const EL := Vector3(0.066, 0.200, -0.022)
const WR := Vector3(0.066, 0.142, -0.022)
const BT := Vector3(0.076, 0.020, -0.045)

static var _made := {}
static var _turn := 0


static func build(v := -1) -> Node3D:
	if _made.is_empty():
		_made = _make()
	if v < 0:
		v = _turn
		_turn += 1
	v = posmod(v, 3)
	var rig: Kit.Rig = _made["rig"]
	var m := Kit.spawn("quokka", rig, _made["mesh"][v], _made["mat"], {"who": WHO[v], "k": SIZE[v],
		"legs": Kit.legs(rig, [["LegHL", "ShinHL", "FootHL", "ToeHL"], ["LegHR", "ShinHR", "FootHR", "ToeHR"]]),
		"lean": 0.0, "si": 1.0, "ca": 0.0, "of": 0.0, "sc": 0.0, "hj": -1.0, "hk": 1.0, "hy": 0.0, "hx": 0.0, "wash": 3.0 + randf() * 8.0, "ws": 0.0,
		"hp": -1.0, "asked": false, "want": false, "hop_in": 2.0 + randf() * 6.0})
	var a: Dictionary = m.get_meta("an")
	var sk := m.get_node("Skeleton") as Skeleton3D
	sk.scale = Vector3.ONE * float(SIZE[v])
	a["pose"] = Ape.Bones.new(rig, sk)
	var ids := {}
	for n in rig.names:
		ids[n] = rig.id(n)
	a["id"] = ids
	var near := sk.get_node("Mesh") as MeshInstance3D
	near.visibility_range_end = FAR
	near.visibility_range_end_margin = 1.5
	near.extra_cull_margin = 0.3
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = _made["far"][v]
	far.material_override = _made["mat"]
	sk.add_child(far)
	far.skeleton = NodePath("..")
	far.skin = near.skin
	far.extra_cull_margin = 0.3
	far.visibility_range_begin = FAR
	far.visibility_range_begin_margin = 1.5
	var spots := []
	for n: String in ["Paws", "Stroke", "Medal"]:
		var s := Node3D.new()
		s.name = n
		m.add_child(s)
		spots.append(s)
	a["spots"] = spots
	m.set_meta("who", WHO[v])
	m.set_meta("size", SIZE[v])
	animate(m, a, {}, 0.0)
	return m


# ================================================================= the body: sitting up, arms straight down
static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 0.120, 0.030), 0.060)
	r.bone("Spine", "Root", Vector3(0, 0.185, 0.015), 0.060)
	r.bone("Chest", "Spine", Vector3(0, 0.245, 0.000), 0.050)
	r.bone("Neck", "Chest", Vector3(0, 0.288, -0.010), 0.035)
	r.bone("Head", "Neck", Vector3(0, 0.312, -0.020), 0.030)
	r.bone("Nose", "Head", Vector3(0, 0.338, -0.105), 0.028)
	r.pair("Ear%s", "Head", Vector3(0.054, 0.396, -0.010), 0.01)
	r.pair("Lid%s", "Head", Vector3(0.040, 0.362, -0.080))
	r.pair("Arm%s", "Chest", SH, 0.02)
	r.pair("Fore%s", "Arm%s", EL, 0.02)
	r.pair("Hand%s", "Fore%s", WR, 0.01)
	r.bone("Tail1", "Root", Vector3(0, 0.062, 0.115), 0.03)
	r.bone("Tail2", "Tail1", Vector3(0, 0.030, 0.170), 0.02)
	r.bone("Tail3", "Tail2", Vector3(0, 0.017, 0.235), 0.02)
	r.pair("LegH%s", "Root", Vector3(0.060, 0.120, 0.030), 0.045)
	r.pair("ShinH%s", "LegH%s", Vector3(0.090, 0.098, -0.044), 0.030)
	r.pair("FootH%s", "ShinH%s", Vector3(0.076, 0.030, 0.050), 0.015)
	r.pair("ToeH%s", "FootH%s", BT, 0.015)
	r.neighbours()
	return r


static func _make() -> Dictionary:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# ---- a pear with a soft tummy
	s.egg("Root", Vector3(0, 0.118, 0.028), Vector3(0.108, 0.104, 0.100), 0.03)
	s.egg("Spine", Vector3(0, 0.168, -0.012), Vector3(0.096, 0.094, 0.086), 0.05)
	s.egg("Chest", Vector3(0, 0.240, -0.004), Vector3(0.080, 0.068, 0.069), 0.05)
	s.tube("Neck", [Vector3(0, 0.262, -0.006), Vector3(0, 0.318, -0.020)], [0.069, 0.066], 0.04)
	# ---- a round head, fat cheeks that push the smile up, a short soft nose
	s.egg("Head", Vector3(0, 0.352, -0.022), Vector3(0.080, 0.066, 0.073), 0.03)
	s.egg2("Head", Vector3(0.043, 0.330, -0.058), Vector3(0.040, 0.034, 0.037), 0.024)
	s.egg("Nose", Vector3(0, 0.337, -0.097), Vector3(0.036, 0.029, 0.036), 0.024)
	# ---- big hind legs folded up, long feet
	s.egg2("LegH%s", Vector3(0.076, 0.094, 0.000), Vector3(0.040, 0.062, 0.066), 0.03, Vector3(-0.35, 0, 0))
	s.tube2("ShinH%s", [Vector3(0.088, 0.088, -0.034), Vector3(0.077, 0.036, 0.046)], [0.026, 0.017], 0.025)
	s.tube2(["FootH%s", "ToeH%s"], [Vector3(0.076, 0.024, 0.048), BT, Vector3(0.078, 0.0185, -0.078)], [0.0220, 0.0230, 0.0205], 0.016, Vector3(1.10, 0.86, 1.0))
	# ---- short arms: a piece of their own, so they can go right up
	s.part = 2
	s.tube2(["Arm%s", "Fore%s"], [SH + Vector3(-0.004, 0.004, 0), EL, WR], [0.0235, 0.0180, 0.0130], 0.012)
	s.egg2("Hand%s", WR + Vector3(0, -0.010, 0), Vector3(0.0145, 0.0165, 0.0115), 0.010)
	s.part = 0
	# ---- colours
	var nz := FastNoiseLite.new()
	nz.seed = 9
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 16.0, p.y * 16.0, p.z * 16.0)
		var w2 := nz.get_noise_3d(p.x * 60.0, p.y * 60.0, p.z * 60.0)
		var ax := absf(p.x)
		var c := FUR.lerp(BACK, Kit.ss(-0.05, 0.75, n.z * 0.7 + n.y * 0.35 + 0.35 * w) * 0.85)
		c = c.lightened(maxf(0.0, 0.08 * w2)).darkened(maxf(0.0, -0.08 * w2))
		if s.making == 2:
			c = c.lerp(PAW, Kit.ss(0.168, 0.140, p.y))
			return Color(c.r, c.g, c.b, lerpf(1.0, 0.45, Kit.ss(0.150, 0.132, p.y)))
		if p.y > 0.285 and p.z < 0.02:
			# pale cheeks and chin, a pale ring round the eye, a darker line from the nose up between the ears
			c = c.lerp(CREAM, Kit.ss(0.350, 0.318, p.y + 0.006 * w) * Kit.ss(-0.02, -0.06, p.z) * 0.80)
			c = c.lerp(CREAM, (1.0 - Kit.ss(0.019, 0.032, Vector2(ax - 0.039, p.y - 0.361).length())) * Kit.ss(-0.03, -0.06, p.z) * 0.55)
			c = c.lerp(BACK, (1.0 - Kit.ss(0.010, 0.024, ax)) * Kit.ss(0.345, 0.365, p.y) * 0.55)
			c = c.lerp(Color(0.86, 0.56, 0.46), (1.0 - Kit.ss(0.006, 0.020, Vector2(ax - 0.054, p.y - 0.330).length())) * Kit.ss(-0.04, -0.07, p.z) * 0.35)
			return Color(c.r, c.g, c.b, 1.0)
		if p.y < 0.040 and ax > 0.045 and p.z < 0.075:
			return Color(PAW.r, PAW.g, PAW.b, 0.7).lerp(c, Kit.ss(0.026, 0.040, p.y))
		# the tummy
		c = c.lerp(CREAM, (1.0 - Kit.ss(0.70, 1.12, Vector2(p.x / 0.064, (p.y - 0.165) / 0.105).length() + 0.12 * w)) * Kit.ss(0.15, 0.60, -n.z) * 0.88)
		return Color(c.r, c.g, c.b, 1.0)
	s.flow = func(p: Vector3) -> Vector3:
		if p.y > 0.300 and p.z < 0.0:
			return Vector3(p.x * 1.6, (p.y - 0.338) * 1.4, 0.05)
		return Vector3(p.x * 2.0, -1.0, 0.30 * signf(p.z))
	s.ao = 0.022
	var g := Kit.Geo.new(r)
	var body := Kit.box(Vector3(-0.140, -0.030, -0.130), Vector3(0.140, 0.340, 0.150))
	var head := Kit.box(Vector3(-0.100, 0.268, -0.140), Vector3(0.100, 0.435, 0.065))
	s.mesh(g, body, 0.0265, [Kit.box(Vector3(-0.2, 0.292, -0.3), Vector3(0.2, 0.6, 0.2))])
	s.mesh(g, head, 0.0156)
	s.mesh(g, body, 0.0180, [], 2)
	_noodle(g, r)
	s.locks(g, 250, func(p: Vector3, n: Vector3) -> float:
		if p.y > 0.290:
			return 0.0 if (p.z < -0.052 and p.y < 0.392) else 0.021
		if p.y < 0.045 or (absf(p.x) > 0.040 and p.y < 0.165 and p.y > 0.120 and n.y < -0.4):
			return 0.0
		return 0.028, 12, 0.22)
	_extras(g, s, false)
	var f := Kit.Geo.new(r)
	s.ao = 0.035
	s.mesh(f, body, 0.0420, [Kit.box(Vector3(-0.2, 0.310, -0.3), Vector3(0.2, 0.6, 0.2))])
	s.mesh(f, head, 0.0270)
	s.mesh(f, body, 0.0260, [], 2)
	_noodle(f, r)
	_extras(f, s, true)
	var meshes := []
	var fars := []
	for v in 3:
		meshes.append(_toned(g, TONE[v]))
		fars.append(_toned(f, TONE[v]))
	var d := {"rig": r, "mesh": meshes, "far": fars, "mat": Kit.material({"strand": 300.0, "hair": 0.58, "clump": 1.1, "rim_light": 0.22}),
		"medal": s.hit(Vector3(0, CHEST.y, -0.4), Vector3(0, 0, 1)) - r.at[r.id("Chest")], "top": s.hit(Vector3(0, 0.8, -0.020), Vector3(0, -1, 0)) - r.at[r.id("Head")]}
	s.free()
	return d


## The same body in another fur.
static func _toned(g: Kit.Geo, tone: Color) -> ArrayMesh:
	var was := g.C.duplicate()
	for i in g.C.size():
		var c := g.C[i]
		if c.a > 0.4:
			g.C[i] = Color(c.r * tone.r, c.g * tone.g, c.b * tone.b, c.a)
	var m := g.commit()
	g.C = was
	return m


## The arms bend and stretch like rubber: their skin goes over from bone to bone little by little.
static func _noodle(g: Kit.Geo, r: Kit.Rig) -> void:
	var part: Array = g.skins[g.skins.size() - 1]
	for i in range(int(part[0]), int(part[1])):
		var p := g.P[i]
		var side := "L" if p.x < 0.0 else "R"
		var t0 := Kit.ss(0.236, 0.172, p.y)
		var t1 := Kit.ss(0.166, 0.144, p.y)
		var w := [1.0 - t0, t0 * (1.0 - t1), t0 * t1, 0.0]
		for k in 4:
			g.B[i * 4 + k] = r.id(["Arm", "Fore", "Hand"][k] + side) if k < 3 else 0
			g.W[i * 4 + k] = w[k]


static func _extras(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var r := g.rig
	var er := 0.0172
	var dark := Color(0.030, 0.020, 0.016)
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dir := Vector3(sx * 0.62, 0.06, -1.0).normalized()
		var c := s.hit(Vector3(sx * 0.0395, 0.3615, -0.060) + dir * 0.2, -dir) - dir * er * 0.34
		g.on("Head", 0.95).egg(c, Vector3.ONE * er, dark, 6 if few else 10, 4 if few else 6)
		if not few:
			r.at[r.id("Lid" + side)] = c
			for q: Array in [[Vector3(sx * -0.22, 0.44, 0), 0.24], [Vector3(sx * 0.30, -0.36, 0), 0.11]]:      # two spots of light
				var gl := (dir + (q[0] as Vector3)).normalized()
				g.egg(c + gl * er * 1.0, Vector3(q[1], q[1], 0.05) * er, Color(1, 1, 1), 6, 3, Basis.looking_at(gl, Vector3.UP).get_euler())
			_lid(g, side, c, er * 1.13, dir, FUR.lerp(CREAM, 0.25))
		# short round ears
		Hooves.ear(g, ["Ear" + side, "Ear" + side], Vector3(sx * 0.052, 0.390, -0.010), Vector3(sx * 0.62, 1.0, 0.05), Vector3(sx * 0.35, 0.0, -1.0), 0.037, 0.0205,
			[0.90, 1.04, 1.10, 1.06, 0.88, 0.42], Vector2(1.8, 1.05), BACK.lerp(FUR, 0.4), Color(0.545, 0.420, 0.345), BACK, 2 if few else 5, 3 if few else 4)
		# little dark fingers and toes
		if not few:
			for i in 3:
				var x := sx * (WR.x + (i - 1) * 0.0082)
				g.on("Hand" + side, 0.25).tube([Vector3(x, WR.y - 0.018, WR.z), Vector3(x, WR.y - 0.033, WR.z + 0.003)], [0.0048, 0.0022], PAW.darkened(0.15), 4, Vector3.ZERO, 1.0, false)
			for i in 2:
				g.on("ToeH" + side, 0.3).tube([Vector3(sx * (0.078 + (i - 0.5) * 0.017), 0.016, -0.084), Vector3(sx * (0.078 + (i - 0.5) * 0.018), 0.007, -0.108)], [0.0085, 0.0022], PAW.darkened(0.35), 4, Vector3.ZERO, 1.0, false)
	# a button of a nose
	var np := s.hit(Vector3(0, 0.3455, -0.4), Vector3(0, 0, 1))
	g.on("Nose", 0.75).egg(np + Vector3(0, 0, 0.0015), Vector3(0.0125, 0.0090, 0.0075), Color(0.045, 0.035, 0.035), 6 if few else 10, 3 if few else 5)
	# the smile: from cheek to cheek, up at both ends
	var line := []
	var rad := []
	var n := 5 if few else 13
	for i in n:
		var f := (i - (n - 1) * 0.5) / ((n - 1) * 0.5)
		line.append(s.hit(Vector3(f * 0.0470, 0.3205 + 0.0215 * f * f - 0.0120 * (1.0 - absf(f)) * absf(f), -0.4), Vector3(0, 0, 1)) + Vector3(0, 0, -0.0004))
		rad.append(lerpf(0.0018, 0.0011, absf(f)))
	g.on("Nose", 0.1)
	if few:
		g.tube(line, rad, Color(0.13, 0.075, 0.060), 3, Vector3.ZERO, 1.0, false)
	else:
		# in the middle it belongs to the nose, at the ends to the cheeks
		var base := g.P.size()
		g.tube(line, rad, Color(0.13, 0.075, 0.060), 3, Vector3.ZERO, 1.0, false)
		for i in range(base, g.P.size()):
			var bw := s.pull(g.P[i], s.all)
			for k in 4:
				g.B[i * 4 + k] = (bw[0] as PackedInt32Array)[k]
				g.W[i * 4 + k] = (bw[1] as PackedFloat32Array)[k]
		g.on("Nose", 0.1).tube([np + Vector3(0, -0.007, 0.001), s.hit(Vector3(0, 0.330, -0.4), Vector3(0, 0, 1)) + Vector3(0, 0, -0.0004), line[6]], [0.0013, 0.0013, 0.0016], Color(0.13, 0.075, 0.060), 3, Vector3.ZERO, 1.0, false)
		for sx: float in [-1.0, 1.0]:              # whiskers
			for i in 3:
				var p := s.hit(Vector3(sx * 0.024, 0.337 - i * 0.0045, -0.4), Vector3(0, 0, 1))
				var d := Vector3(sx, 0.16 - i * 0.20, -0.22).normalized()
				Hooves.blade(g, p, d, Vector3(0, 0.3, -1).normalized(), 0.052, 0.0007, Color(0.90, 0.86, 0.80, 0.3), Color(0.95, 0.92, 0.88, 0.3), PackedInt32Array([r.id("Nose"), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0]), 0.10)
	# the tail
	var fur := Color(BACK.r, BACK.g, BACK.b, 0.95)
	g.rope(["Root", "Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"], [Vector3(0, 0.078, 0.090), Vector3(0, 0.060, 0.120), Vector3(0, 0.043, 0.147), Vector3(0, 0.029, 0.175), Vector3(0, 0.021, 0.205), Vector3(0, 0.016, 0.238), Vector3(0, 0.013, 0.292)],
		[0.0230, 0.0165, 0.0138, 0.0118, 0.0102, 0.0088, 0.0030], [fur], 3 if few else 5, 0.04)


static func _lid(g: Kit.Geo, side: String, c: Vector3, r: float, dir: Vector3, col: Color) -> void:
	var sd := dir.cross(Vector3.UP).normalized()
	var up := sd.cross(dir)
	var pole := (up * cos(0.80) - dir * sin(0.80)).normalized()
	var fw := sd.cross(pole)
	g.on("Lid" + side, 0.05)
	var base := g.P.size()
	for i in 3:
		var a: float = [0.0, 0.85, 1.57][i]
		for j in 10:
			var u := TAU * j / 9.0
			var d := pole * cos(a) + (sd * cos(u) + fw * sin(u)) * sin(a)
			g.v(c + d * r, d, Color(col.r, col.g, col.b, 0.6))
	for i in 2:
		for j in 9:
			var k := base + i * 10 + j
			if i > 0:
				g.tri(k, k + 10, k + 1)
			g.tri(k + 1, k + 10, k + 11)


# ================================================================= moving
static func _to(a: Dictionary, key: String, to: float, dt: float, rate: float) -> float:
	var v := Kit.ease_to(a[key], to, dt, rate)
	if absf(v - to) < 0.0008:
		v = to
	a[key] = v
	return v * v * (3.0 - 2.0 * v)


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt * 1.2, 0.95)                    # small and quick: everything goes a little faster
	var ps: Ape.Bones = a["pose"]
	var B: Dictionary = a["id"]
	var at := ps.rig.at
	var k: float = a["k"]
	var sd: float = a["sd"]
	a["sp"] = Kit.ease_to(a.get("spd", 0.0), absf(float(st.get("speed", 0.0))), dt, 9.0)
	a["spd"] = a["sp"]
	var sp: float = float(a["sp"]) / k
	var mw: float = a["mw"]
	var bend: float = a["bend"]
	var of := _to(a, "of", clampf(float(st.get("offer", 0.0)), 0.0, 1.0) if mw < 0.35 else 0.0, dt, 5.5)
	var ca := maxf(_to(a, "ca", 1.0 if bool(st.get("carry", false)) else 0.0, dt, 9.0), of)
	var sc := _to(a, "sc", 1.0 if bool(st.get("scared", false)) else 0.0, dt, 9.0) * (1.0 - of)
	var si := _to(a, "si", 1.0 if bool(st.get("sit", true)) or ca > 0.3 else 0.0, dt, 5.0)
	# ---- one hop: down (both feet stay where they are), and through the air
	var f := lerpf(2.7, 3.7, Kit.ss(0.5, 4.0, sp))
	var stride := maxf(sp / f, 0.001)
	var duty := minf(lerpf(0.44, 0.28, Kit.ss(0.5, 4.0, sp)), 0.190 / stride)
	var ph := fposmod(float(a["ph"]) + f * dt * Kit.ss(0.02, 0.12, sp), 1.0)
	a["ph"] = ph
	a["c"] = ph * TAU
	var tf := (1.0 - duty) / f
	var high := 9.8 / 8.0 * tf * tf * minf(1.25, 0.45 + sp)
	var half := duty * stride * 0.5
	var fz := 0.0
	var fy := 0.0
	var fp := 0.0
	var y := 0.0
	var push := 0.0
	var air := 0.0
	var rise := 0.0                                                # going up 1 ... coming down -1
	var some := clampf(0.4 + sp * 0.5, 0.0, 1.0)
	if ph < duty:
		var s := ph / duty
		fz = lerpf(-half, half, s)
		fp = -0.95 * Kit.ss(0.30, 1.0, s) * some
		push = sin(PI * s)
		y = -0.020 * push * some
		rise = -cos(PI * s)
	else:
		var s := (ph - duty) / (1.0 - duty)
		air = sin(PI * s)
		y = high * 4.0 * s * (1.0 - s)
		fz = lerpf(half, -half, s * s * (3.0 - 2.0 * s))
		fy = y * 0.92 + 0.022 * air * some
		fp = (-0.95 * (1.0 - Kit.ss(0.0, 0.5, s)) - 0.40 * air + 0.25 * sin(PI * Kit.ss(0.6, 1.0, s))) * some
		rise = cos(PI * s)
	fz *= mw
	fy *= mw
	fp *= mw
	rise *= mw
	var lean := Kit.ease_to(a["lean"], 0.42 * Kit.ss(0.05, 0.5, sp) + 0.34 * Kit.ss(0.8, 3.5, sp), dt, 7.0)
	a["lean"] = lean
	var rock := (0.17 * sin(TAU * ph + 0.9) - 0.02) * mw * clampf(sp * 0.6, 0.4, 1.0)
	# ---- happy: up, once round, and down again
	var hj: float = a["hj"]
	var glad := clampf(float(st.get("happy", 0.0)), 0.0, 1.0)
	if hj < 0.0 and glad > 0.05 and mw < 0.2:
		hj = 0.0
		a["hk"] = glad
	elif hj >= 0.0:
		hj += dt / 0.95
		if hj >= 1.0:
			hj = 0.0 if glad > 0.05 and mw < 0.2 else -1.0
			a["hk"] = glad
	a["hj"] = hj
	if hj >= 0.0 and hj < 0.55:
		a["hk"] = maxf(a["hk"], glad)                               # happier and happier: higher
	var jy := 0.0
	var jdip := 0.0
	var jair := 0.0
	var spin := 0.0
	if hj >= 0.0:
		var hk: float = a["hk"]
		jdip = sin(PI * clampf(hj / 0.22, 0.0, 1.0)) + 0.8 * sin(PI * clampf((hj - 0.66) / 0.24, 0.0, 1.0))
		var u := clampf((hj - 0.18) / 0.50, 0.0, 1.0)
		jair = sin(PI * u)
		jy = (0.075 + 0.075 * hk) * 4.0 * u * (1.0 - u)
		spin = TAU * smoothstep(0.02, 0.98, u)
	# ---- one small hop where it stands: because you asked, or because it's a quokka
	var asked := bool(st.get("hop", false))
	if asked and not bool(a["asked"]):
		a["want"] = true
	a["asked"] = asked
	a["hop_in"] = float(a["hop_in"]) - dt
	var hp: float = a["hp"]
	if hp >= 0.0:
		hp += dt / 0.44
		if hp >= 1.0:
			hp = -1.0
	elif mw < 0.2 and hj < 0.0 and sc < 0.05 and of < 0.05 and (bool(a["want"]) or (float(a["hop_in"]) < 0.0 and not st.has("sit") and float(a["still"]) > 1.0)):
		hp = 0.0
		a["want"] = false
		a["hop_in"] = randf_range(5.0, 12.0)
	a["hp"] = hp
	if hp >= 0.0:
		var u := clampf((hp - 0.20) / 0.56, 0.0, 1.0)
		jdip = maxf(jdip, 0.75 * sin(PI * clampf(hp / 0.24, 0.0, 1.0)) + 0.6 * sin(PI * clampf((hp - 0.74) / 0.26, 0.0, 1.0)))
		jair = maxf(jair, 0.75 * sin(PI * u))
		jy = maxf(jy, 0.055 * 4.0 * u * (1.0 - u))
		rise += cos(PI * u) * sin(PI * u)
	var br := sin(t * (2.6 + 3.0 * mw + 4.0 * sc) + sd)
	var shake := sc * sin(t * 48.0) * (0.6 + 0.4 * sin(t * 2.7))
	# ---- the body
	var calm := 1.0 - mw
	var down := (1.0 - si) * calm * (1.0 - of)                       # on all fours, nose in the grass
	var pit := -lean + rock - 0.62 * down - 0.92 * sc + 0.05 * of
	var off := Vector3(0.0, (y - 0.004) * mw + 0.0012 * br * calm - 0.012 * down - 0.026 * sc + 0.052 * of - 0.026 * jdip + jy, 0.030 * lean + 0.025 * down + 0.020 * sc - 0.012 * of)
	# proud: it can hardly keep still
	var proud := of * sin(t * 3.4 + sd)
	var qr := Quaternion(Vector3.UP, spin) * Quaternion.from_euler(Vector3(pit, 0.0, -bend * 0.30 * mw + 0.035 * proud + 0.012 * shake))
	ps._put(B["Root"], qr, off + Vector3(0.004 * proud, 0, 0))
	var ly: float = float(a["ly"]) * (1.0 - 0.8 * mw)
	var lp: float = a["lp"]
	var look: Variant = st.get("look_at", null)
	var has := look is Vector3
	if has:
		var from := Vector3(0, 0.345 + 0.05 * of - 0.12 * sc, -0.03)
		var d: Vector3 = (look as Vector3) / k - from
		ly = clampf(atan2(-d.x, -d.z), -1.35, 1.35)
		lp = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.70, 0.95)
	else:
		lp = lerpf(lp, 0.42, of)                                   # up at you
		ly *= 1.0 - of
	var hy := Kit.ease_to(a["hy"], ly, dt, 7.0)
	var hx := Kit.ease_to(a["hx"], lp, dt, 7.0)
	a["hy"] = hy
	a["hx"] = hx
	ps.turn(B["Spine"], -0.06 * lean + 0.10 * push * mw - 0.08 * air * mw + 0.12 * down + 0.20 * sc + 0.03 * of - 0.10 * jdip + 0.08 * jair, hy * 0.12 + bend * 0.3, 0.0, Vector3(0, 0.010 * of + 0.008 * jair, 0))
	ps.turn(B["Chest"], 0.16 * lean + 0.06 * push * mw + 0.25 * down + 0.30 * sc + 0.05 * of + 0.012 * br, hy * 0.18 + bend * 0.3, 0.02 * proud, Vector3(0, 0.012 * of + 0.006 * jair, 0))
	# ---- the head, steady on top of all that
	var tilt := 0.16 * sin(t * 0.55 + sd * 2.0) * calm * (1.0 - of) * (1.0 - sc) + 0.12 * of * sin(t * 1.15 + sd) + 0.10 * mw * bend
	var sway := Quaternion(Vector3.UP, spin)
	ps.turn(B["Neck"], -0.35 * (pit + 0.1 * lean) + 0.25 * hx, hy * 0.25, 0.0)
	ps._put(B["Head"], sway * Quaternion.from_euler(Vector3(hx * 0.92 - 0.04 * mw + 0.05 * sin(TAU * ph + 0.4) * mw - 0.10 * down - 0.10 * sc + 0.10 * jair, hy + 0.02 * shake, tilt)), Vector3(0, -0.006 * jdip, 0))
	# sniff, sniff
	var sn := smoothstep(0.35, 0.75, sin(t * 0.83 + sd)) * (1.0 - 0.7 * mw) + 0.4 * sc
	ps.local(B["Nose"], Quaternion.from_euler(Vector3(0.05 * sn * sin(t * 21.0), 0.04 * sn * sin(t * 13.0), 0.0)), Vector3(0.0, 0.0012 * sn * sin(t * 21.0 + 0.7), 0.0))
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		# they lie back when it hurries, and flap a beat behind every hop: down as it goes up, up as it comes down
		var back := 0.55 * Kit.ss(0.1, 0.6, lean) + 0.95 * sc + 0.30 * rise - 0.14 * of
		ps.local(B["Ear" + side], Quaternion.from_euler(Vector3(back, -sg * 0.25 * sin(t * 0.9 + sd + i * 2.3) * calm * (1.0 - of), -sg * (0.22 * Kit.ss(0.1, 0.6, lean) + 0.35 * sc + 0.35 * fl + 0.16 * rise + 0.05 * sin(t * 1.3 + i)))))
		var lid := -1.42 * float(a["blink"]) * (1.0 - sc) - 0.42 * maxf(jair, 0.45 * of * (0.5 + 0.5 * proud)) + 0.12 * sc
		ps.local(B["Lid" + side], Quaternion(Vector3(sg * 0.62, 0.0, -1.0).cross(Vector3.UP).normalized(), clampf(lid, -1.45, 0.15)))
	# ---- hind legs
	var legs: Array = a["legs"]
	for i in 2:
		var sg := -1.0 if i == 0 else 1.0
		var p := Vector3(sg * 0.004 * of, fy, fz)
		var tip := fp - 0.80 * of                                    # on the very tips of its toes
		var toes := 0.0 if fy < 0.003 else 0.8
		if jy > 0.0:
			p.y += jy * 0.96 + 0.014 * jair
			tip -= 0.75 * jair
			toes = maxf(toes, jair * 0.8)
		if spin > 0.0 and spin < TAU:
			_foot(ps, legs[i], at, p, tip, toes, spin)
		else:
			Kit.plant(ps, legs[i], p, tip, toes)
	# ---- the tail: behind it to sit on; down as it goes up, up as it comes down
	var sw := 0.30 * rise * clampf(sp * 0.5, 0.45, 1.0)
	ps.turn(B["Tail1"], lean * 0.55 - rock + sw + 0.55 * down + 0.75 * sc - 0.05 * of + 0.20 * jair, -bend * 0.4 + 0.10 * proud, 0.0)
	ps.turn(B["Tail2"], 0.16 * lean + sw * 0.8 + 0.10 * down + 0.12 * sc + 0.06 * of + 0.12 * jair, 0.05 * sin(t * 0.9 + sd) * calm + 0.18 * proud, 0.0)
	ps.local(B["Tail3"], Quaternion.from_euler(Vector3(0.12 * lean + sw * 0.8 + 0.04 * of + 0.10 * jair, 0.10 * sin(t * 0.9 + sd - 0.6) * calm + 0.22 * proud, 0.0)))
	# ---- front paws. Now and then it washes its face
	a["wash"] = float(a["wash"]) - dt
	if float(a["wash"]) < -1.7:
		a["wash"] = randf_range(7.0, 15.0)
	var ws := _to(a, "ws", 1.0 if float(a["wash"]) < 0.0 and mw < 0.05 and not has and hj < 0.0 and si > 0.9 else 0.0, dt, 7.0) * (1.0 - ca) * (1.0 - sc)
	var cq := ps.q[B["Chest"]]
	var cp := ps.p[B["Chest"]]
	# where the ball is: at its chest; held out and up when it's for you
	var hold := cp + cq * Vector3(0, -0.012, -0.066 - BALL / k)
	var hq := cq
	if of > 0.0:
		hold = hold.lerp(ps.p[B["Root"]] + sway * Vector3(0.003 * proud, 0.246 + 0.004 * sin(t * 3.4 + sd), -0.205), of)
		hq = hq.slerp(sway * Quaternion.from_euler(Vector3(0.20, 0.0, 0.05 * proud)), of)
	var wide := BALL / k + 0.0085
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		# hanging at its tummy
		var p := cp + cq * Vector3(sg * (0.036 + 0.004 * sin(t * 1.3 + i * 2.0) * calm), -0.040 + 0.010 * push * mw, -0.112)
		var q := cq * Flash._hand(Vector3(sg * -0.35, -0.85, -0.50), Vector3(sg * -0.2, -0.3, 1.0))
		var pole := cq * Vector3(sg * 1.0, -0.35, 0.10)
		if ws > 0.0:
			var ru := sin(t * 13.0 + i * 0.4)
			var h := ps.p[B["Head"]] + ps.q[B["Head"]] * Vector3(sg * (0.034 + 0.003 * ru), 0.012 + 0.014 * ru, -0.094)
			p = p.lerp(h, ws)
			q = q.slerp(ps.q[B["Head"]] * Flash._hand(Vector3(sg * -0.25, 1.0, 0.25), Vector3(sg * -0.5, 0.0, 1.0)), ws)
		var paw := maxf(down, sc) * (1.0 - ca)
		if paw > 0.0:                                               # down on the ground
			p = p.lerp(Vector3(sg * 0.044, 0.022, -0.150 - 0.020 * sc), paw)
			q = q.slerp(Flash._hand(Vector3(0, -0.10, -1.0), Vector3(0, -1.0, 0.1)), paw)
			pole = pole.lerp(Vector3(sg * 0.5, 0.2, 1.0), paw)
		if ca > 0.0:                                                # one paw on each side of it, fingers round the front
			p = p.lerp(hold + hq * Vector3(sg * (wide + 0.002), -0.010, 0.019), ca)
			q = q.slerp(hq * Flash._hand(Vector3(sg * -0.22, 0.28, -1.0), Vector3(sg * -1.0, 0.10, 0.0)), ca)
			pole = pole.lerp(hq * Vector3(sg * 1.0, -0.75, 0.25), ca)
		Flash._limb(ps, B["Arm" + side], B["Fore" + side], B["Hand" + side], p, q, pole, Vector3(0, 0.012 * of, 0))
	# ---- the places
	var spots: Array = a["spots"]
	(spots[0] as Node3D).transform = Transform3D(Basis(hq), hold * k)
	var hh := ps.q[B["Head"]]
	(spots[1] as Node3D).transform = Transform3D(Basis(hh), (ps.p[B["Head"]] + hh * (_made["top"] as Vector3)) * k)
	(spots[2] as Node3D).transform = Transform3D(Basis(cq), (cp + cq * (_made["medal"] as Vector3)) * k)


## A hind foot while it spins round in the air: the workshop's plant(), turned with the body.
static func _foot(ps: Ape.Bones, l: PackedInt32Array, at: PackedVector3Array, off: Vector3, tip: float, toes: float, spin: float) -> void:
	var y := Quaternion(Vector3.UP, spin)
	var ball := y * at[l[3]] + off
	var rq := y * Quaternion(Vector3.RIGHT, tip)
	ps.leg(l[0], l[1], l[2], ball + rq * (at[l[2]] - at[l[3]]), 0.0, y * Vector3(signf(at[l[3]].x) * 0.25, 0.35, -1.0))
	ps.world(l[2], rq)
	ps.world(l[3], y * Quaternion(Vector3.RIGHT, tip * toes))
