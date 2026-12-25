extends RefCounted
## Wobble, the thing from Scorn's lab (Hold the Line, level 12): as big as a bus (3.6 m high, 7 m long), soft, wet, dark teal,
## with spots that glow. Only frightening until you can see it: it's a baby, it's shy, and it wants to go to the sea.
##   Animals.build("wobble", 0)
## st: speed (0 to 3 m/s: a heavy waddle), turn
##   shy true     ducks, trembles, a flipper over its right eye; the other one peeps       wave true    lifts its right flipper
##   sniff true   head up, the little trunk goes to and fro
## Nodes right under the model: Nose (the end of the trunk), Stroke / Stroke2 (its right / left cheek: +Y out of the skin),
## Medal (its chest, -Z out of it), Glow (the middle of it, for a lamp).
## The skin has its own shader (wet, and the spots shine in the dark): set_glow(model, 0..2) turns the light up and down.

const Kit := preload("res://scripts/battle/models_animal_kit.gd")
const Ape := preload("res://scripts/battle/models_animal_gorilla.gd")

const HEAD := Vector3(0, 2.67, -2.75)        ## the middle of its face, for a camera

const TEAL := Color(0.105, 0.330, 0.375)
const DEEP := Color(0.050, 0.185, 0.235)
const MINT := Color(0.520, 0.720, 0.690)
const PINK := Color(0.690, 0.500, 0.525)
const GAIT := {"h": 1.0, "smax": 1.25, "lift": 0.30, "heel": 0.30, "fold": 0.35, "trot": 90.0, "gal": 99.0, "duty": [0.70, 0.6, 0.5]}
const FF := Vector3(1.480, 0.100, -1.620)
const HF := Vector3(1.340, 0.100, 0.900)
const FAR := 60.0

const SKIN_CODE := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float glow = 1.0;
uniform vec3 light : source_color = vec3(0.35, 0.95, 0.90);
varying vec3 rest;
varying float gloss;

vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h33(i).x, h33(i + vec3(1, 0, 0)).x, f.x), mix(h33(i + vec3(0, 1, 0)).x, h33(i + vec3(1, 1, 0)).x, f.x), f.y),
		mix(mix(h33(i + vec3(0, 0, 1)).x, h33(i + vec3(1, 0, 1)).x, f.x), mix(h33(i + vec3(0, 1, 1)).x, h33(i + vec3(1, 1, 1)).x, f.x), f.y), f.z);
}

// spots, each with a breath of its own: x how much, y the light round them
vec2 spots(vec3 q, float seed, float few, float r0, float r1) {
	vec2 o = vec2(0.0);
	vec3 b = floor(q - 0.5);
	for (int i = 0; i < 8; i++) {
		vec3 c = b + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
		vec3 h = h33(c + seed);
		if (h.y < few) {
			continue;
		}
		float r = mix(r0, r1, h.x * h.x);
		float d = length(q - c - 0.5 - (h.zxy - 0.5) * 0.35);
		float beat = 0.72 + 0.28 * sin(TIME * (0.9 + h.z * 0.7) + h.x * 40.0);
		o.x = max(o.x, (1.0 - smoothstep(r * 0.62, r, d)) * beat);
		o.y += exp(-d * d * 16.0) * smoothstep(0.62, 0.35, d) * 0.40 * beat;
	}
	return o;
}

void vertex() {
	rest = vec3(UV, UV2.x);
	gloss = UV2.y;
}

void fragment() {
	float px = length(fwidth(rest));
	float skin = 1.0 - smoothstep(0.55, 0.75, gloss);          // eyes are only eyes
	float m = vn(rest * 2.1) * 0.6 + vn(rest * 5.3) * 0.4;
	vec3 col = COLOR.rgb * mix(1.0, 0.72 + 0.56 * m, skin);
	float mask = COLOR.a * skin;
	float s = 0.0;
	float halo = 0.0;
	if (mask > 0.02) {
		vec2 big = spots(rest * 1.75, 7.0, 0.40, 0.13, 0.32);
		vec2 small = spots(rest * 3.3 + 11.3, 23.0, 0.50, 0.10, 0.27);
		s = max(big.x, small.x * 0.9);
		halo = big.y + small.y * 0.5;
	}
	s *= mask;
	halo *= mask;
	float fine = vn(rest * 26.0) * (1.0 - smoothstep(0.010, 0.045, px));
	ALBEDO = mix(col, light * 0.75, s * 0.55);
	vec3 n = NORMAL;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	float height = skin * (fine * 0.006 + m * 0.030 + s * 0.010);
	NORMAL = normalize(abs(det) * n - sign(det) * (dFdx(height) * r1 + dFdy(height) * r2) * 0.8);
	ROUGHNESS = mix(mix(0.50, 0.24, m), 0.04, 1.0 - skin);
	SPECULAR = 0.55;
	RIM = 0.35 * skin;
	RIM_TINT = 0.6;
	EMISSION = light * (s * 1.9 + halo * 0.45) * glow + COLOR.rgb * 0.075 * glow * skin;
}
"""

static var _made := {}
static var _shader: Shader


static func build() -> Node3D:
	if _made.is_empty():
		_made = _make()
	var rig: Kit.Rig = _made["rig"]
	var m := Kit.spawn("wobble", rig, _made["mesh"], _made["mat"], {"legs": Kit.quad_legs(rig), "sh": 0.0, "wv": 0.0, "sf": 0.0, "lag": Vector3.ZERO, "peep": 0.0})
	var a: Dictionary = m.get_meta("an")
	var sk := m.get_node("Skeleton") as Skeleton3D
	a["pose"] = Ape.Bones.new(rig, sk)
	var ids := {}
	for n in rig.names:
		ids[n] = rig.id(n)
	a["id"] = ids
	var near := sk.get_node("Mesh") as MeshInstance3D
	near.visibility_range_end = FAR
	near.visibility_range_end_margin = 3.0
	near.extra_cull_margin = 2.0
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = _made["far"]
	far.material_override = _made["mat"]
	sk.add_child(far)
	far.skeleton = NodePath("..")
	far.skin = near.skin
	far.extra_cull_margin = 2.0
	far.visibility_range_begin = FAR
	far.visibility_range_begin_margin = 3.0
	var spots := []
	for q: Array in _made["spots"]:
		var n := Node3D.new()
		n.name = q[0]
		m.add_child(n)
		spots.append([n, rig.id(q[1]), (q[2] as Vector3) - rig.at[rig.id(q[1])], q[3]])
	a["spots"] = spots
	animate(m, a, {}, 0.0)
	return m


## How bright its spots are: 1 as made, 0 off, 2 when it's happy. For this one only.
static func set_glow(m: Node3D, k: float) -> void:
	for n: String in ["Mesh", "Far"]:
		var mi := m.get_node("Skeleton/" + n) as MeshInstance3D
		if mi.material_override == _made["mat"]:
			mi.material_override = (_made["mat"] as ShaderMaterial).duplicate()
		(mi.material_override as ShaderMaterial).set_shader_parameter("glow", k)


# ================================================================= the body
static func _bones() -> Kit.Rig:
	var r := Kit.Rig.new()
	r.bone("Root", "", Vector3(0, 1.45, 0.10), 0.80)
	r.bone("Hips", "Root", Vector3(0, 1.30, 1.10), 0.75)
	r.bone("Chest", "Root", Vector3(0, 1.55, -0.85), 0.75)
	r.bone("Belly", "Root", Vector3(0, 0.95, -0.05), 0.75)
	r.bone("Head", "Chest", Vector3(0, 2.15, -1.45), 0.60)
	r.bone("Snout1", "Head", Vector3(0, 2.24, -2.98), 0.26)
	r.bone("Snout2", "Snout1", Vector3(0, 2.00, -3.36), 0.20)
	r.pair("Ear%s", "Head", Vector3(0.80, 3.24, -1.72), 0.10)
	r.pair("Eye%s", "Head", Vector3(0.62, 3.07, -2.60))
	r.pair("Lid%s", "Head", Vector3(0.62, 3.07, -2.60))
	r.bone("Tail1", "Hips", Vector3(0, 1.10, 2.00), 0.50)
	r.bone("Tail2", "Tail1", Vector3(0, 0.82, 2.65), 0.35)
	r.bone("Tail3", "Tail2", Vector3(0, 0.62, 3.15), 0.22)
	r.pair("LegF%s", "Chest", Vector3(0.90, 1.05, -1.10), 0.38)
	r.pair("ShinF%s", "LegF%s", Vector3(1.42, 0.78, -1.10), 0.26)
	r.pair("FootF%s", "ShinF%s", Vector3(1.46, 0.24, -1.26), 0.20)
	r.pair("ToeF%s", "FootF%s", FF, 0.18)
	r.pair("LegH%s", "Hips", Vector3(0.80, 0.92, 1.22), 0.36)
	r.pair("ShinH%s", "LegH%s", Vector3(1.28, 0.60, 1.22), 0.25)
	r.pair("FootH%s", "ShinH%s", Vector3(1.32, 0.24, 1.18), 0.20)
	r.pair("ToeH%s", "FootH%s", HF, 0.18)
	r.neighbours()
	return r


static func _make() -> Dictionary:
	var r := _bones()
	var s := Kit.Sculpt.new(r)
	# ---- one big soft drop, head up, tail thin
	s.egg("Chest", Vector3(0, 1.62, -0.85), Vector3(1.18, 1.18, 1.12), 0.5)
	s.egg("Root", Vector3(0, 1.48, 0.10), Vector3(1.34, 1.22, 1.45), 0.7)
	s.egg("Belly", Vector3(0, 1.02, -0.05), Vector3(1.24, 0.88, 1.35), 0.6)
	s.egg("Hips", Vector3(0, 1.28, 1.15), Vector3(1.08, 0.98, 1.10), 0.7)
	s.tube(["Tail1", "Tail2", "Tail3"], [Vector3(0, 1.15, 1.80), Vector3(0, 0.84, 2.62), Vector3(0, 0.62, 3.15), Vector3(0, 0.60, 3.42)], [0.72, 0.42, 0.21, 0.13], 0.45)
	s.egg2("Tail3", Vector3(0.24, 0.60, 3.42), Vector3(0.32, 0.060, 0.21), 0.10, Vector3(0, -0.55, 0))
	# ---- the head: a big round loaf with fat cheeks, two bumps for the eyes, and a trunk that didn't get very far
	s.egg("Chest", Vector3(0, 1.95, -1.25), Vector3(1.02, 0.95, 0.80), 0.5)
	s.egg("Head", Vector3(0, 2.58, -1.95), Vector3(1.10, 0.98, 1.02), 0.45)
	s.egg2("Head", Vector3(0.52, 2.20, -2.36), Vector3(0.50, 0.42, 0.50), 0.35)
	s.egg2("Head", Vector3(0.56, 3.08, -2.36), Vector3(0.44, 0.44, 0.42), 0.26)
	s.tube(["Head", "Snout1", "Snout2"], [Vector3(0, 2.32, -2.60), Vector3(0, 2.25, -2.98), Vector3(0, 2.02, -3.34), Vector3(0, 1.74, -3.44)], [0.52, 0.36, 0.250, 0.205], 0.26)
	s.egg("Snout2", Vector3(0, 1.69, -3.46), Vector3(0.235, 0.115, 0.215), 0.08, Vector3(0.25, 0, 0))
	# ---- stubby flippers. The front ones are pieces of their own that stretch, or it couldn't reach its eyes
	s.egg2("Chest", Vector3(0.86, 1.02, -1.10), Vector3(0.52, 0.50, 0.50), 0.36)
	s.part = 2
	s.tube2(["LegF%s", "ShinF%s"], [Vector3(0.82, 1.08, -1.08), Vector3(1.38, 0.79, -1.10), Vector3(1.45, 0.26, -1.26)], [0.44, 0.32, 0.25], 0.26)
	s.part = 0
	s.tube2(["LegH%s", "ShinH%s"], [Vector3(0.72, 0.95, 1.22), Vector3(1.24, 0.62, 1.22), Vector3(1.31, 0.26, 1.18)], [0.50, 0.34, 0.24], 0.28)
	for f: Array in [["FootF%s", "ToeF%s", Vector3(1.46, 0.15, -1.40), FF, 1.0], ["FootH%s", "ToeH%s", Vector3(1.32, 0.15, 1.05), HF, 0.88]]:
		var k: float = f[4]
		s.part = 2 if k == 1.0 else 0
		s.egg2(f[0], f[2], Vector3(0.40 * k, 0.155, 0.38 * k), 0.14)
		for i in 4:                                # soft toes with a web between them
			var x := i - 1.5
			s.egg2(f[1], (f[3] as Vector3) + Vector3(x * 0.215 * k, 0.0, 0.06 * absf(x)), Vector3(0.125 * k, 0.102, 0.31 * k), 0.11, Vector3(0, -x * 0.26, 0))
	s.part = 0
	# ---- colours: alpha is how much it glows there
	var nz := FastNoiseLite.new()
	nz.seed = 41
	nz.frequency = 1.0
	s.paint = func(p: Vector3, n: Vector3) -> Color:
		var w := nz.get_noise_3d(p.x * 0.9, p.y * 0.9, p.z * 0.9)
		var c := TEAL.lerp(DEEP, Kit.ss(-0.15, 0.75, n.y + 0.5 * w))
		c = c.lerp(MINT, Kit.ss(-0.10, -0.75, n.y + 0.25 * w) * 0.85)
		var glow := Kit.ss(-0.35, 0.25, n.y + 0.2 * w) * 0.95
		if p.z < -1.6 and p.y > 1.2:
			# a paler face
			var e := Vector2(p.x / 0.80, (p.y - 2.27) / 0.62).length()
			var f := (1.0 - Kit.ss(0.55, 1.15, e + 0.15 * w)) * Kit.ss(-2.35, -2.75, p.z)
			c = c.lerp(TEAL.lerp(MINT, 0.55), f * 0.75)
			glow *= Kit.ss(-2.80, -2.30, p.z)          # none on its nose: those are its freckles over the eyes
			c = c.lerp(TEAL.lerp(MINT, 0.35), (1.0 - Kit.ss(0.34, 0.60, Vector3(absf(p.x) - 0.62, p.y - 3.07, p.z + 2.62).length())) * 0.6)
			# rosy cheeks, a pink end to the trunk
			c = c.lerp(PINK, (1.0 - Kit.ss(0.08, 0.34, Vector3(absf(p.x) - 0.74, p.y - 2.34, p.z + 2.78).length())) * 0.50)
			c = c.lerp(PINK, Kit.ss(1.88, 1.64, p.y) * (1.0 if p.z < -3.1 else 0.0) * 0.8)
		if p.y < 0.30:
			c = c.lerp(TEAL.lerp(MINT, 0.45), Kit.ss(0.30, 0.10, p.y) * 0.6)
			glow = 0.0
		return Color(c.r, c.g, c.b, glow)
	s.flow = func(_p: Vector3) -> Vector3: return Vector3(0, -0.5, 1)
	s.ao = 0.30
	s.ao_dark = 0.55
	# ---- the skin
	var g := Kit.Geo.new(r)
	var head := Kit.box(Vector3(-1.25, 1.40, -3.75), Vector3(1.25, 3.70, -1.55))
	var trunk := Kit.box(Vector3(-0.45, 1.50, -3.78), Vector3(0.45, 2.60, -2.98))
	var cover: Array = [Kit.box(Vector3(-2, 1.60, -4.5), Vector3(2, 4.0, -1.80))]
	var feet: Array = []
	for f: Array in [[1.46, -2.05, -0.95, 0.34], [1.32, 0.52, 1.50, 0.34]]:
		for sx: float in [-1.0, 1.0]:
			feet.append(Kit.box(Vector3(sx * float(f[0]) - 0.58, -0.15, f[1]), Vector3(sx * float(f[0]) + 0.58, 0.50, f[2])))
			cover.append(Kit.box(Vector3(sx * (float(f[0]) - 0.46), -0.5, float(f[1]) - 0.4), Vector3(sx * (float(f[0]) + 0.80), f[3], float(f[2]) + 0.3)))
	var all := Kit.box(Vector3(-2.0, -0.20, -3.8), Vector3(2.0, 3.75, 3.80))
	s.mesh(g, all, 0.216, [cover[0], cover[3], cover[4]])
	s.mesh(g, head, 0.115, [trunk.grow(-0.13)])
	s.mesh(g, trunk, 0.067)
	s.mesh(g, all, 0.170, cover.slice(1, 3), 2)
	for i in 4:
		s.mesh(g, feet[i], 0.084, [], 2 if i < 2 else 0)
	_noodle(g, r)
	_extras(g, s, false)
	var f := Kit.Geo.new(r)
	s.ao = 0.45
	s.mesh(f, all, 0.300, [cover[0]])
	s.mesh(f, all, 0.200, [], 2)
	_noodle(f, r)
	s.mesh(f, head, 0.200)
	_extras(f, s, true)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SKIN_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var cheek := s.hit(Vector3(1.8, 2.27, -2.45), Vector3(-1, 0, 0))
	var chest := s.hit(Vector3(0, 0.95, -3.0), Vector3(0, 0, 1))
	var d := {"rig": r, "mesh": g.commit(), "far": f.commit(), "mat": mat, "spots": [
		["Nose", "Snout2", Vector3(0, 1.62, -3.62), Basis.looking_at(Vector3(0, -0.45, -1), Vector3.UP)],
		["Stroke", "Head", cheek, Basis.looking_at(Vector3(0, -0.2, 1), Vector3(1, 0, 0))], ["Stroke2", "Head", cheek * Vector3(-1, 1, 1), Basis.looking_at(Vector3(0, -0.2, 1), Vector3(-1, 0, 0))],
		["Medal", "Chest", chest, Basis.looking_at(Vector3(0, -0.1, -1), Vector3.UP)], ["Glow", "Root", Vector3(0, 2.0, -0.6), Basis.IDENTITY]]}
	s.free()
	return d


## The skin of the front flippers goes over from bone to bone little by little.
static func _noodle(g: Kit.Geo, r: Kit.Rig) -> void:
	for part: Array in g.skins:
		for i in range(int(part[0]), int(part[1])):
			var p := g.P[i]
			var b := r.names[g.B[i * 4]]
			if not (b.begins_with("LegF") or b.begins_with("ShinF") or b.begins_with("FootF") or b.begins_with("ToeF")):
				continue
			var side := b.right(1)
			var a0 := r.at[r.id("LegF" + side)]
			var a1 := r.at[r.id("ShinF" + side)]
			var a2 := r.at[r.id("FootF" + side)]
			if b.begins_with("FootF") or b.begins_with("ToeF"):      # the paddle itself keeps its shape
				var tw := Kit.ss(-1.50, -1.75, p.z)
				g.B[i * 4] = r.id("FootF" + side)
				g.B[i * 4 + 1] = r.id("ToeF" + side)
				g.W[i * 4] = 1.0 - tw
				g.W[i * 4 + 1] = tw
				g.W[i * 4 + 2] = 0.0
				g.W[i * 4 + 3] = 0.0
				continue
			var l1 := (a1 - a0).length()
			var l2 := (a2 - a1).length()
			var t0 := clampf((p - a0).dot(a1 - a0) / (l1 * l1), 0.0, 1.0)
			var t1 := clampf((p - a1).dot(a2 - a1) / (l2 * l2), 0.0, 1.0)
			var w1 := Kit.ss(0.25, 1.0, t0) * 0.5 + 0.5 * Kit.ss(0.0, 0.5, t1)
			var w2 := Kit.ss(0.40, 1.0, t1)
			var w := [1.0 - w1, w1 * (1.0 - w2), w1 * w2, 0.0]
			for k in 4:
				g.B[i * 4 + k] = r.id(["LegF", "ShinF", "FootF"][k] + side) if k < 3 else 0
				g.W[i * 4 + k] = w[k]


static func _extras(g: Kit.Geo, s: Kit.Sculpt, few: bool) -> void:
	var r := g.rig
	var er := 0.370
	for sx: float in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var dir := Vector3(sx * 0.46, 0.06, -1.0).normalized()
		var from := Vector3(sx * 0.62, 3.08, -2.40) + dir * 1.6
		var c := s.hit(from, -dir) - dir * er * 0.46
		if few:
			g.on("Head", 0.9).egg(c + dir * er * 0.12, Vector3.ONE * er, Color(0.012, 0.014, 0.018), 9, 6)
			g.on("Head", 0.9).egg(c + (dir + Vector3(sx * -0.20, 0.42, 0)).normalized() * er * 1.05, Vector3.ONE * er * 0.17, Color(1, 1, 1), 5, 3)
		else:
			r.at[r.id("Eye" + side)] = c
			r.at[r.id("Lid" + side)] = c
			Ape._eye(g, side, c, er, dir, Color(0.030, 0.115, 0.130), TEAL.darkened(0.10), 0.86, Vector2(0.26, 0.36), 22)
			g.on("Head", 0.9).egg(c + (dir + Vector3(sx * 0.26, -0.34, 0)).normalized() * er * 0.985, Vector3.ONE * er * 0.075, Color(0.75, 0.95, 0.98), 6, 4)
		# ears no bigger than a plate
		var e := s.hit(Vector3(sx * 1.7, 3.57, -1.70), Vector3(-sx, -0.42, 0).normalized())
		g.on("Ear" + side, 0.30)
		g.egg(e + Vector3(sx * 0.09, 0.09, 0), Vector3(0.060, 0.185, 0.135), TEAL.lightened(0.04), 6 if few else 12, 4 if few else 8, Vector3(0, sx * 0.35, sx * -0.55))
		if not few:
			g.egg(e + Vector3(sx * 0.115, 0.095, -0.030), Vector3(0.042, 0.125, 0.085), PINK.darkened(0.10), 10, 6, Vector3(0, sx * 0.35, sx * -0.55))
	if few:
		return
	# nostrils at the end of the trunk
	for sx: float in [-1.0, 1.0]:
		g.on("Snout2", 0.20).egg(Vector3(sx * 0.090, 1.645, -3.655), Vector3(0.046, 0.036, 0.034), Color(0.10, 0.055, 0.065), 9, 5, Vector3(0.4, 0, sx * 0.35))
	# a small worried mouth under it that would love to smile
	var line := []
	var rad := []
	for i in 13:
		var f := (i - 6) / 6.0
		line.append(s.hit(Vector3(f * 0.46, 1.880 + 0.130 * f * f, -4.2), Vector3(0, 0, 1)) + Vector3(0, 0, -0.004))
		rad.append(lerpf(0.020, 0.012, absf(f)))
	if (line[6] as Vector3).z < -3.0:                 # behind the trunk, where nobody sees it anyway
		for i in range(4, 9):
			line[i] = (line[3] as Vector3).lerp(line[9], (i - 3) / 6.0) + Vector3(0, -0.03, -0.03)
	g.on("Head", 0.25).tube(line, rad, Color(0.030, 0.095, 0.115), 5)
	# whiskers
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			var u := i / 5.0
			var p := s.hit(Vector3(sx * lerpf(0.9, 0.7, u), lerpf(2.32, 1.98, u), -4.0), Vector3(sx * -0.62, 0.0, 1.0).normalized())
			var out := Vector3(sx * lerpf(0.9, 0.6, u), lerpf(0.18, -0.35, u), lerpf(-0.55, -0.85, u)).normalized()
			var l := rng.randf_range(0.55, 0.85)
			g.on("Snout1", 0.35)
			g.egg(p, Vector3.ONE * 0.026, TEAL.lerp(MINT, 0.3), 6, 4)
			g.tube([p, p + out * l * 0.45 + Vector3(0, 0.02, 0), p + out * l * 0.8 + Vector3(0, -0.04, 0), p + out * l + Vector3(sx * 0.03, -0.15, 0.03)], [0.0125, 0.0095, 0.0060, 0.0015], Color(0.80, 0.93, 0.92), 4)
	# a row of soft bumps down its back
	for i in 9:
		var z := lerpf(-1.05, 2.75, i / 8.0)
		var p := s.hit(Vector3(0, 4.2, z), Vector3(0, -1, 0))
		var k := 1.0 - 0.45 * absf(i - 2.5) / 6.5
		var bw := s.pull(p, s.all)
		g.on("Root", 0.35)
		g._b = bw[0]
		g._w = bw[1]
		g.egg(p + Vector3(0, 0.02, 0), Vector3(0.085, 0.120, 0.150) * k, Color(TEAL.r, TEAL.g, TEAL.b, 0.0).lerp(MINT, 0.35), 9, 6)


# ================================================================= moving
static func _to(a: Dictionary, key: String, to: float, dt: float, rate: float) -> float:
	var v := Kit.ease_to(a[key], to, dt, rate)
	if absf(v - to) < 0.0008:
		v = to
	a[key] = v
	return v * v * (3.0 - 2.0 * v)


static func animate(m: Node3D, a: Dictionary, st: Dictionary, dt: float) -> void:
	var t := Kit.life(m, a, st, dt * 0.8, 0.55)
	var ps: Ape.Bones = a["pose"]
	var B: Dictionary = a["id"]
	var at := ps.rig.at
	var sd: float = a["sd"]
	Kit.gait(a, GAIT, dt)
	var mw: float = a["mw"]
	var sh := _to(a, "sh", 1.0 if bool(st.get("shy", false)) and mw < 0.4 else 0.0, dt, 2.6)
	var wv := _to(a, "wv", 1.0 if bool(st.get("wave", false)) else 0.0, dt, 2.2) * (1.0 - sh)
	var sf := _to(a, "sf", 1.0 if bool(st.get("sniff", false)) else 0.0, dt, 2.6) * (1.0 - sh)
	var c: float = a["c"]
	var sinc := sin(c)
	var bend: float = a["bend"]
	var br := sin(t * (1.3 + 0.9 * mw + 1.6 * sh) + sd)
	# trembling: in fits and starts, like a wet dog that's been told off
	var tr := sh * (0.55 + 0.45 * sin(t * 1.9 + sd)) * sin(t * 52.0)
	var idle := (1.0 - mw) * (1.0 - sh)
	# ---- the body: a waterbed on legs
	var off := Vector3(-0.110 * sinc * mw + 0.05 * sin(t * 0.7 + sd) * idle - 0.16 * wv, -0.05 * mw - 0.055 * mw * cos(2.0 * c) - 0.28 * sh + 0.020 * br + 0.010 * tr, 0.10 * sh)
	ps.turn(B["Root"], 0.018 * mw * sin(2.0 * c + 0.6) - 0.05 * sh + 0.035 * sf, 0.075 * sinc * mw - bend * 0.2, 0.085 * sinc * mw - 0.02 * sin(t * 0.7 + sd) * idle + 0.075 * wv + 0.008 * tr, off)
	ps.turn(B["Hips"], 0.03 * sh, 0.10 * sin(c - 0.5) * mw - bend * 0.4, -0.05 * sinc * mw)
	ps.turn(B["Chest"], -0.16 * sh + 0.045 * wv + 0.05 * sf + 0.012 * br, -0.11 * sin(c - 0.3) * mw + bend * 0.45, -0.045 * sinc * mw + 0.05 * wv)
	var lag: Vector3 = a["lag"]
	if lag == Vector3.ZERO:
		lag = off + Vector3(0, 0.0001, 0)
	lag = lag.lerp(off, 1.0 - exp(-dt * 7.0))
	a["lag"] = lag
	ps.local(B["Belly"], Quaternion(Vector3(0, 0, 1), 0.07 * sin(c - 1.0) * mw), ((lag - off) * 1.1).limit_length(0.16) + Vector3(0, -0.02 - 0.015 * br, 0))
	ps.scale(B["Belly"], Vector3(1.0 + 0.015 * br + 0.05 * sh, 1.0 - 0.010 * br, 1.0))
	# ---- the head
	var ly: float = float(a["ly"]) * (1.0 - 0.8 * sh)
	var lp: float = float(a["lp"]) * (1.0 - sh)
	var peek := sh * smoothstep(0.35, 0.75, sin(t * 0.8 + sd))              # is it gone?
	var hz := 0.12 * sin(t * 0.55 + sd * 2.0) * idle + 0.05 * sin(c - 0.6) * mw + 0.10 * wv * sin(t * 1.8)
	ps.turn(B["Head"], -0.36 * sh + 0.10 * peek + 0.18 * sf + 0.07 * wv + lp * 0.8 + 0.035 * sin(2.0 * c - 0.8) * mw + 0.02 * br, ly + bend * 0.5 - 0.26 * sh + 0.10 * peek + 0.22 * sf * sin(t * 1.3) - 0.05 * sinc * mw + 0.012 * tr, hz + 0.10 * sh,
		Vector3(0.0, -0.24 * sh, 0.10 * sh))
	# the trunk has ideas of its own
	var sn := sf * sin(t * 8.5)
	ps.turn(B["Snout1"], 0.05 * sin(t * 1.1 + sd) + 0.40 * sh + 0.42 * sf + 0.06 * sn + 0.10 * wv - 0.06 * sin(2.0 * c - 1.4) * mw, 0.10 * sin(t * 0.8 + sd) * idle + 0.30 * sf * sin(t * 2.3) + 0.16 * sin(c - 1.0) * mw, 0.0)
	ps.turn(B["Snout2"], 0.08 * sin(t * 1.1 + sd - 0.8) + 0.62 * sh + 0.50 * sf + 0.10 * sn + 0.30 * wv, 0.14 * sin(t * 0.8 + sd - 0.7) * idle + 0.36 * sf * sin(t * 2.3 - 0.7) + 0.20 * sin(c - 1.6) * mw, 0.0)
	var nose := 1.0 + 0.07 * sf * sin(t * 17.0) + 0.02 * br
	ps.scale(B["Snout2"], Vector3(nose, 1.0, nose))
	# ---- eyes and ears
	var ex := clampf((float(a["gy"]) - float(a["ly"])) * 0.4, -0.2, 0.2)
	var eq := Quaternion.from_euler(Vector3(0.10 * sh, lerpf(ex, 0.16 * sin(t * 2.1 + sd), sh), 0))
	for i in 2:
		var side: String = "L" if i == 0 else "R"
		var sg := -1.0 if i == 0 else 1.0
		var lid := -1.12 * float(a["blink"]) * (1.0 - sh)
		lid += sh * ((-1.0 + 0.85 * peek) if i == 1 else (-0.34 + 0.22 * peek))
		lid += 0.40 * (1.0 - sh) - 0.30 * wv
		ps.local(B["Eye" + side], eq)
		ps.local(B["Lid" + side], Quaternion(Vector3(sg * 0.46, 0.06, -1.0).cross(Vector3.UP).normalized(), clampf(lid, -1.15, 0.45)) * Quaternion(Vector3(sg * 0.42, 0.05, -0.90).normalized(), sg * -0.30))
		var fl: float = float(a["ear"]) if float(a["fs"]) == sg else 0.0
		ps.local(B["Ear" + side], Quaternion.from_euler(Vector3(0.75 * sh - 0.35 * sf + 0.10 * sinc * mw, 0.0, -sg * (0.45 * sh + 0.40 * fl + 0.10 * sin(t * 1.0 + i)))))
	# ---- the tail: gives everything away
	var wag := 0.10 * sin(t * 0.9 + sd) * idle + 0.30 * wv * sin(t * 4.2)
	ps.turn(B["Tail1"], 0.03 * br - 0.05 * sh, -0.16 * sin(c - 0.7) * mw + wag + 0.22 * sh - bend * 0.5, 0.0)
	ps.turn(B["Tail2"], 0.05 * sin(2.0 * c) * mw, -0.20 * sin(c - 1.3) * mw + wag * 1.2 + 0.34 * sh - bend * 0.4, 0.0)
	ps.turn(B["Tail3"], 0.10 * sin(t * 1.4 + sd) * idle + 0.10 * sin(2.0 * c - 0.8) * mw, -0.20 * sin(c - 1.9) * mw + wag * 1.4 + 0.30 * sh, 0.0)
	# ---- four flippers
	var legs: Array = a["legs"]
	var fz: PackedFloat32Array = a["fz"]
	var fy: PackedFloat32Array = a["fy"]
	var fp: PackedFloat32Array = a["fp"]
	for i in 4:
		var l: PackedInt32Array = legs[i]
		var sg := -1.0 if i % 2 == 0 else 1.0
		var p := at[l[3]] + Vector3(sg * 0.10 * clampf(fy[i] / 0.3, 0.0, 1.0), fy[i], fz[i])
		var q := Quaternion.from_euler(Vector3(fp[i], 0.0, 0.0))
		var toes := 0.0 if fy[i] < 0.01 else 0.8
		var pole := Vector3(sg, 0.55, 0.0)
		if i < 2 and sh > 0.0:
			p += Vector3(sg * -0.10, 0, -0.06) * sh
		if i == 1 and sh > 0.0:                    # if I can't see them, they can't see me
			var e := ps.p[B["Head"]] + ps.q[B["Head"]] * (at[B["EyeR"]] - at[B["Head"]])
			var out := ps.q[B["Head"]] * Vector3(0.46, 0.06, -1.0).normalized()
			var cover := e + out * (0.50 + 0.20 * peek) + Vector3(-0.12 + 0.24 * peek, 0.24 - 0.62 * peek, 0.0)
			p = p.lerp(cover, sh)
			q = q.slerp(_flat(Vector3(-0.42, 0.90, -0.05), -out), sh)
			toes = lerpf(toes, 0.0, sh)
			pole = pole.lerp(Vector3(1.0, -0.5, -0.4), sh)
		if i == 1 and wv > 0.0:
			var w := sin(t * 4.2)
			var up := ps.p[l[0]] + Vector3(1.10 + 0.10 * w, 0.86, -0.42)
			p = p.lerp(up, wv)
			q = q.slerp(_flat(Vector3(0.42 + 0.42 * w, 1.0, -0.12), Vector3(0.05, 0.05, -1.0)), wv)
			toes = lerpf(toes, 0.0, wv)
			pole = pole.lerp(Vector3(0.7, -0.8, 0.0), wv)
		var far := _reach(ps, l, p + q * (at[l[2]] - at[l[3]]), pole)
		ps._put(l[2], q, ps.ro[l[2]] * (far - 1.0))
		ps.world(l[3], q if toes <= 0.0 and (i != 1 or maxf(sh, wv) > 0.0) else Quaternion(Vector3.RIGHT, fp[i] * toes))
	for q: Array in a["spots"]:
		var rq: Quaternion = ps.q[q[1]]
		(q[0] as Node3D).transform = Transform3D(Basis(rq) * (q[3] as Basis), ps.p[q[1]] + rq * (q[2] as Vector3))


## The workshop's leg(), but what's too far away is reached all the same: the limb gets longer. Gives back how many times.
static func _reach(ps: Ape.Bones, l: PackedInt32Array, to: Vector3, pole: Vector3) -> float:
	var par := ps.par[l[0]]
	var from := ps.p[par] + ps.q[par] * ps.ro[l[0]]
	var far := from.distance_to(to) / ((ps.ro[l[1]].length() + ps.ro[l[2]].length()) * 0.995)
	if far <= 1.0:
		ps.leg(l[0], l[1], l[2], to, 0.0, pole)
		return 1.0
	ps.leg(l[0], l[1], l[2], from + (to - from) / far, 0.0, pole)
	ps._put(l[1], ps.q[l[1]], ps.ro[l[1]] * (far - 1.0))
	return far


## A flipper that points along f (its toes) with its sole facing s.
static func _flat(f: Vector3, s: Vector3) -> Quaternion:
	f = f.normalized()
	s = (s - f * f.dot(s)).normalized()
	return Basis((-s).cross(-f), -s, -f).get_rotation_quaternion()
