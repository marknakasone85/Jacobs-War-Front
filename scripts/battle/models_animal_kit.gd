extends RefCounted
## The workshop behind the animal helpers of Hold the Line (models_animal_<kind>.gd, one file each): a smooth body with
## bones in it, made in code. models_animal.gd is what the game calls; this is only for whoever makes an animal.
##   Rig      the bones: names, parents, where they are at rest (no rotation at rest, so a bone's rotation is simply
##            "how far it has turned from the way it was sculpted")
##   Sculpt   soft shapes (tubes and eggs) that melt into each other; mesh() wraps one skin round them, finer where you
##            ask for it, and works out which bones pull which bit of skin
##   Geo      everything hard that sits on it (eyes, claws, straps, barrels) plus the finished mesh
##   Pose     the bones of one living animal: turn them, or let leg() bend a leg so that the foot is where it must be
## Then the parts of moving that they share: life() (blinking, looking about, ears), gait() (four feet that stay put
## while they're on the ground), plant() (puts the legs there).
## Faces -Z, +Y up, metres, origin on the ground under the middle. Left is -X.

const FUR_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float strand = 120.0;      // how fine the hairs are: noise cells a metre, across the hair
uniform float hair = 0.45;         // how much light and dark there is in it
uniform float clump = 0.5;         // hair hanging together in locks
uniform float wrinkle = 0.0;       // skin like an elephant's
uniform float rim_light = 0.12;
varying vec3 rest;
varying vec3 flow;
varying float gloss;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = vec3(UV, UV2.x);
	gloss = UV2.y;
	flow = CUSTOM0.xyz;
}

void fragment() {
	float fur = COLOR.a;
	vec3 fl = normalize(flow + vec3(0.0, 0.0, 0.0001));
	float px = length(fwidth(rest));
	float near = 1.0 - smoothstep(0.3, 1.1, px * strand);
	float mid = 1.0 - smoothstep(0.3, 1.1, px * strand * 0.22);
	float h = 0.5;
	float c = 0.5;
	if (fur > 0.01) {
		vec3 q = rest * strand + fl * vn(rest * strand * 0.3) * 1.5;
		h = 0.0;
		for (int i = -2; i <= 2; i++) {
			h += vn(q + fl * float(i) * 1.15);
		}
		h = clamp((h / 5.0 - 0.5) * 1.9 + 0.5, 0.0, 1.0);
		vec3 r = rest * strand * 0.22;
		c = 0.0;
		for (int i = -1; i <= 1; i++) {
			c += vn(r + fl * float(i) * 1.0 + 7.3);
		}
		c = clamp((c / 3.0 - 0.5) * 1.7 + 0.5, 0.0, 1.0);
	}
	float tone = 1.0 + fur * ((h - 0.5) * hair * 1.5 * near + (c - 0.5) * clump * hair * 1.5 * mid);
	float height = fur * ((h - 0.5) * 0.35 * near / strand + (c - 0.5) * clump * 1.5 * mid / strand);
	if (wrinkle > 0.0 && fur > 0.01) {
		vec3 w = rest * vec3(16.0, 24.0, 16.0);
		w += 1.6 * vec3(vn(rest * 5.0), vn(rest * 5.0 + 9.0), vn(rest * 5.0 + 17.0));
		float a = abs(vn(w) - 0.5) * 2.0;
		float b = abs(vn(w * 2.3 + 4.0) - 0.5) * 2.0;
		float line = (1.0 - smoothstep(0.0, 0.22, a)) * 0.7 + (1.0 - smoothstep(0.0, 0.25, b)) * 0.45;
		float seen = 1.0 - smoothstep(0.3, 1.2, px * 40.0);
		tone *= 1.0 - line * 0.32 * wrinkle * fur * seen;
		height -= line * 0.004 * wrinkle * fur * seen;
	}
	ALBEDO = COLOR.rgb * max(tone, 0.05);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * n - g * 0.9);
	ROUGHNESS = mix(0.86, 0.12, gloss);
	SPECULAR = mix(0.22, 0.6, gloss);
	RIM = rim_light * fur * (1.0 - wrinkle);
	RIM_TINT = 0.75;
}
"""

static var _shader: Shader


## The skin. One material an animal: fur of its own fineness.
static func material(opts: Dictionary = {}) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = FUR_CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	for k: String in opts:
		m.set_shader_parameter(k, opts[k])
	return m


# ================================================================= bones
class Rig:
	var names := PackedStringArray()
	var parent := PackedInt32Array()
	var at := PackedVector3Array()
	var soft := PackedFloat32Array()     # how wide the skin bends round this joint (m)
	var near: Array = []                 # bone -> the bones that may pull the same skin

	func bone(nm: String, par: String, p: Vector3, sf := 0.05) -> int:
		names.append(nm)
		parent.append(names.find(par) if par != "" else -1)
		at.append(p)
		soft.append(sf)
		return names.size() - 1

	## The same on both sides: "Ear%s" -> EarL (-x) and EarR (+x). Give the right one.
	func pair(nm: String, par: String, p: Vector3, sf := 0.05) -> void:
		for s in ["L", "R"]:
			bone(nm % s, (par % s) if par.contains("%s") else par, Vector3(-p.x if s == "L" else p.x, p.y, p.z), sf)

	func id(nm: String) -> int:
		var i := names.find(nm)
		if i < 0:
			push_error("Animals: no bone '%s'" % nm)
		return i

	func neighbours() -> void:
		near.clear()
		for b in names.size():
			var l := PackedInt32Array([b])
			for o in names.size():
				if o == b:
					continue
				var twins := parent[b] >= 0 and parent[o] == parent[b] and names[o].left(-1) != names[b].left(-1)
				if parent[o] == b or parent[b] == o or twins:
					l.append(o)
			near.append(l)

	func skeleton() -> Skeleton3D:
		var sk := Skeleton3D.new()
		sk.name = "Skeleton"
		for i in names.size():
			sk.add_bone(names[i])
			if parent[i] >= 0:
				sk.set_bone_parent(i, parent[i])
			var off := at[i] - (at[parent[i]] if parent[i] >= 0 else Vector3.ZERO)
			sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, off))
			sk.set_bone_pose_position(i, off)
		return sk


# ================================================================= soft shapes
## An Object, not RefCounted, on purpose: counting references to it from many threads at once made it 5 times slower. free() it.
class Sculpt extends Object:
	var rig: Rig
	var _near: Array = []                # copies, so that the threads don't all pull at the rig
	var _soft := PackedFloat32Array()
	var gk := PackedFloat32Array()       # a group melts into what's there over this distance (m)
	var gop := PackedInt32Array()        # 0 add, 1 carve away
	var ga := PackedInt32Array()
	var gn := PackedInt32Array()
	var et := PackedInt32Array()         # 0 tube, 1 egg, 2 egg that's turned, 3 squashed tube
	var ea := PackedVector3Array()
	var ev := PackedVector3Array()
	var el := PackedFloat32Array()
	var er := PackedFloat32Array()
	var ed := PackedFloat32Array()
	var es := PackedVector3Array()
	var em := PackedFloat32Array()
	var eb := PackedInt32Array()
	var ebs: Array[Basis] = []
	var all := PackedInt32Array()
	var gp := PackedInt32Array()
	var making := 0                      # the piece mesh() is wrapping now: paint() can ask
	var part := 0                        # what's made while this is 1, 2... is a piece of its own (a jaw): mesh(..., part)
	var paint: Callable                  # (p, n) -> Color: sRGB, alpha = how much fur
	var flow: Callable                   # (p) -> which way the hair lies
	var ao := 0.05                       # looks this far out of the skin for shade (m)
	var ao_dark := 0.5

	func _init(r: Rig) -> void:
		rig = r
		_soft = r.soft.duplicate()
		for l: PackedInt32Array in r.near:
			_near.append(l.duplicate())

	func _group(k: float, op: int) -> void:
		all.append(gk.size())
		gp.append(part)
		gk.append(maxf(k, 0.0001))
		gop.append(op)
		ga.append(et.size())
		gn.append(0)

	func _elem(t: int, a: Vector3, v: Vector3, r1: float, r2: float, s: Vector3, b: int, bs: Basis) -> void:
		et.append(t)
		ea.append(a)
		ev.append(v)
		el.append(1.0 / maxf(v.length_squared(), 1e-9))
		er.append(r1)
		ed.append(r2 - r1)
		es.append(Vector3.ONE / s)
		em.append(minf(s.x, minf(s.y, s.z)))
		eb.append(b)
		ebs.append(bs)
		gn[gn.size() - 1] += 1

	## A tube along points with a radius at each. bone: one name, or one for each stretch. squash: x, y, z of its section.
	func tube(bone: Variant, pts: Array, radii: Array, k: float, squash := Vector3.ONE, op := 0) -> void:
		_group(k, op)
		for i in pts.size() - 1:
			var b: String = str(bone[mini(i, bone.size() - 1)]) if bone is Array else str(bone)
			var p: Vector3 = pts[i]
			var q: Vector3 = pts[i + 1]
			var flat := squash != Vector3.ONE
			_elem(3 if flat else 0, p / squash, (q - p) / squash, float(radii[i]), float(radii[i + 1]), squash, rig.id(b), Basis.IDENTITY)

	func egg(bone: String, c: Vector3, r: Vector3, k: float, rot := Vector3.ZERO, op := 0) -> void:
		_group(k, op)
		var turned := rot != Vector3.ZERO
		_elem(2 if turned else 1, c, r, 0.0, 0.0, Vector3.ONE, rig.id(bone), Basis.from_euler(rot).inverse())

	func carve(bone: String, c: Vector3, r: Vector3, k: float, rot := Vector3.ZERO) -> void:
		egg(bone, c, r, k, rot, 1)

	## Both sides at once: names with %s, the shape given for the right side (+x).
	func tube2(bone: Variant, pts: Array, radii: Array, k: float, squash := Vector3.ONE, op := 0) -> void:
		for s in ["L", "R"]:
			var l := []
			for p: Vector3 in pts:
				l.append(Vector3(-p.x if s == "L" else p.x, p.y, p.z))
			var b: Variant = null
			if bone is Array:
				b = (bone as Array).map(func(n: String) -> String: return n % s if n.contains("%s") else n)
			else:
				b = str(bone) % s if str(bone).contains("%s") else str(bone)
			tube(b, l, radii, k, squash, op)

	func egg2(bone: String, c: Vector3, r: Vector3, k: float, rot := Vector3.ZERO, op := 0) -> void:
		for s in ["L", "R"]:
			var l: bool = s == "L"
			egg(bone % s if bone.contains("%s") else bone, Vector3(-c.x if l else c.x, c.y, c.z), r, k,
				Vector3(rot.x, -rot.y if l else rot.y, -rot.z if l else rot.z), op)

	func carve2(bone: String, c: Vector3, r: Vector3, k: float, rot := Vector3.ZERO) -> void:
		egg2(bone, c, r, k, rot, 1)

	func _e(i: int, p: Vector3) -> float:
		var t := et[i]
		if t == 0 or t == 3:
			var q := (p if t == 0 else p * es[i]) - ea[i]
			var v := ev[i]
			var h := clampf(q.dot(v) * el[i], 0.0, 1.0)
			return ((q - v * h).length() - er[i] - ed[i] * h) * em[i]
		var w := p - ea[i]
		if t == 2:
			w = ebs[i] * w
		var r := ev[i]
		var a := w / r
		var k0 := a.length()
		var k1 := (a / r).length()
		if k1 < 0.0001:
			return -minf(r.x, minf(r.y, r.z))
		return k0 * (k0 - 1.0) / k1

	func _g(g: int, p: Vector3) -> float:
		var e := ga[g]
		var d := _e(e, p)
		for j in range(e + 1, e + gn[g]):
			d = minf(d, _e(j, p))
		return d

	## How far p is from the skin (negative inside), looking only at these groups. All in one piece: it's asked 100 000 times.
	func dist(p: Vector3, list: PackedInt32Array) -> float:
		var d := 1000.0
		for g in list:
			var x := 1000.0
			for i in range(ga[g], ga[g] + gn[g]):
				var t := et[i]
				var y: float
				if t == 0:
					var q := p - ea[i]
					var v := ev[i]
					var h := clampf(q.dot(v) * el[i], 0.0, 1.0)
					y = (q - v * h).length() - er[i] - ed[i] * h
				elif t == 3:
					var q := p * es[i] - ea[i]
					var v := ev[i]
					var h := clampf(q.dot(v) * el[i], 0.0, 1.0)
					y = ((q - v * h).length() - er[i] - ed[i] * h) * em[i]
				else:
					var a := (p - ea[i]) / ev[i] if t == 1 else (ebs[i] * (p - ea[i])) / ev[i]
					var k0 := a.length()
					y = k0 * (k0 - 1.0) / maxf((a / ev[i]).length(), 0.0001)
				if y < x:
					x = y
			var k := gk[g]
			if gop[g] == 0:
				if d - x > k:
					d = x
				elif x - d < k:
					var h := (k - absf(d - x)) / k
					d = minf(d, x) - h * h * k * 0.25
			elif x + d < k:
				var h := maxf(k - absf(d + x), 0.0) / k
				d = maxf(d, -x) + h * h * k * 0.25
		return d

	func at(p: Vector3) -> float:
		return dist(p, all)

	func normal(p: Vector3, e := 0.004) -> Vector3:
		return _grad(p, e, all).normalized()

	func _grad(p: Vector3, e: float, list: PackedInt32Array) -> Vector3:
		var a := dist(p + Vector3(e, -e, -e), list)
		var b := dist(p + Vector3(-e, -e, e), list)
		var c := dist(p + Vector3(-e, e, -e), list)
		var d := dist(p + Vector3(e, e, e), list)
		return Vector3(a - b - c + d, -a - b + c + d, -a + b - c + d) / (4.0 * e)

	## From outside along dir to the skin.
	func hit(from: Vector3, dir: Vector3, far := 3.0) -> Vector3:
		var t := 0.0
		for i in 60:
			var d := at(from + dir * t)
			if d < 0.0004 or t > far:
				break
			t += d * 0.8
		return from + dir * t

	## Which bones pull the skin at p: [4 bones, 4 weights].
	func pull(p: Vector3, list: PackedInt32Array) -> Array:
		var n := _soft.size()
		var bd := PackedFloat32Array()
		bd.resize(n)
		bd.fill(1000.0)
		for g in list:
			if gop[g] != 0:
				continue
			for i in range(ga[g], ga[g] + gn[g]):
				var d := _e(i, p)
				if d < bd[eb[i]]:
					bd[eb[i]] = d
		var b0 := 0
		for b in n:
			if bd[b] < bd[b0]:
				b0 = b
		var ids := PackedInt32Array([b0, 0, 0, 0])
		var ws := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
		var m := 1
		for b: int in _near[b0]:
			if b == b0:
				continue
			var s := maxf(_soft[b], _soft[b0])
			var w := 1.0 - (bd[b] - bd[b0]) / s
			if w <= 0.0:
				continue
			w *= w
			if m < 4:
				ids[m] = b
				ws[m] = w
				m += 1
			else:
				var lo := 1
				for j in range(2, 4):
					if ws[j] < ws[lo]:
						lo = j
				if w > ws[lo]:
					ids[lo] = b
					ws[lo] = w
		var sum := ws[0] + ws[1] + ws[2] + ws[3]
		for j in 4:
			ws[j] /= sum
		return [ids, ws]

	## Wraps a skin round the shapes inside box, in cells of h metres (surface nets, then every point is slid onto the
	## surface). skip: boxes that a finer piece covers; they should overlap by a cell or two. Each block of 4 x 4 x 4 cells
	## is worked out on its own, on whatever processor is free.
	func mesh(geo: Geo, box: AABB, h: float, skip: Array = [], piece := 0) -> void:
		making = piece
		var use := PackedInt32Array()
		for i in gp.size():
			if gp[i] == piece:
				use.append(i)
		var nb := Vector3i(ceili(box.size.x / h / 4.0), ceili(box.size.y / h / 4.0), ceili(box.size.z / h / 4.0))
		var nx := nb.x * 4
		var ny := nb.y * 4
		var n := nb.x * nb.y * nb.z
		var got: Array = []
		got.resize(n)
		var job := func(i: int) -> void:
			got[i] = _block(box.position, h, i % nb.x, (i / nb.x) % nb.y, i / (nb.x * nb.y), nx, ny, skip, use)
		var id := WorkerThreadPool.add_group_task(job, n, -1, true, "animal")
		WorkerThreadPool.wait_for_group_task_completion(id)
		var cell := PackedInt32Array()
		cell.resize(nx * ny * nb.z * 4)
		cell.fill(-1)
		var first := geo.P.size()
		for part: Variant in got:
			if part == null:
				continue
			var ids: PackedInt32Array = part[0]
			var base := geo.P.size()
			for i in ids.size():
				cell[ids[i]] = base + i
			geo.P.append_array(part[2])
			geo.N.append_array(part[3])
			geo.C.append_array(part[4])
			geo.F.append_array(part[5])
			geo.B.append_array(part[6])
			geo.W.append_array(part[7])
			for q: Vector3 in part[2]:
				geo.U.append(Vector2(q.x, q.y))
				geo.U2.append(Vector2(q.z, 0.06))
		var row := nx
		var lay := nx * ny
		for part: Variant in got:
			if part == null:
				continue
			var ids: PackedInt32Array = part[0]
			var cut: PackedByteArray = part[1]
			for i in ids.size():
				var c := ids[i]
				var f := cut[i]
				var a := cell[c]
				if f & 1:
					_quad(geo, a, cell[c - row], cell[c - row - lay], cell[c - lay], skip)
				if f & 2:
					_quad(geo, a, cell[c - 1], cell[c - 1 - lay], cell[c - lay], skip)
				if f & 4:
					_quad(geo, a, cell[c - 1], cell[c - 1 - row], cell[c - row], skip)
		geo.skins.append([first, geo.P.size()])

	## One block: null, or [cells, which of their edges are cut, points, normals, colours, hair, bones, weights].
	func _block(o: Vector3, h: float, bx: int, by: int, bz: int, nx: int, ny: int, skip: Array, use: PackedInt32Array) -> Variant:
		var c := o + Vector3(bx + 0.5, by + 0.5, bz + 0.5) * h * 4.0
		var here := AABB(c - Vector3.ONE * h * 2.0, Vector3.ONE * h * 4.0)
		for s: AABB in skip:
			if s.encloses(here):
				return null
		var rb := h * 2.0 * sqrt(3.0)
		var gd := PackedFloat32Array()
		gd.resize(gk.size())
		var d := 1000.0
		for g in use:
			var x := _g(g, c)
			gd[g] = x
			var k := gk[g]
			if gop[g] == 0:
				var hh := maxf(k - absf(d - x), 0.0) / k
				d = minf(d, x) - hh * hh * k * 0.25
			else:
				x = -x
				var hh := maxf(k - absf(d - x), 0.0) / k
				d = maxf(d, x) + hh * hh * k * 0.25
		if d > rb * 1.1 or d < -rb * 1.6:
			return null
		var list := PackedInt32Array()
		for g in use:
			if gop[g] == 0:
				if gd[g] < maxf(d, 0.0) + 2.0 * rb + gk[g]:
					list.append(g)
			elif gd[g] < 2.0 * rb + gk[g]:
				list.append(g)
		var val := PackedFloat32Array()
		val.resize(125)
		var at0 := o + Vector3(bx, by, bz) * h * 4.0
		var any := false
		var i0 := 0
		for k in 5:
			for j in 5:
				for i in 5:
					var x := dist(at0 + Vector3(i, j, k) * h, list)
					val[i0] = x
					if (x < 0.0) != (val[0] < 0.0):
						any = true
					i0 += 1
		if not any:
			return null
		var ids := PackedInt32Array()
		var cut := PackedByteArray()
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		var cols := PackedColorArray()
		var hair := PackedFloat32Array()
		var bones := PackedInt32Array()
		var wts := PackedFloat32Array()
		var eps := h * 0.35
		for k in 4:
			for j in 4:
				for i in 4:
					var ix := k * 25 + j * 5 + i
					var v0 := val[ix]
					var v1 := val[ix + 1]
					var v2 := val[ix + 5]
					var v3 := val[ix + 6]
					var v4 := val[ix + 25]
					var v5 := val[ix + 26]
					var v6 := val[ix + 30]
					var v7 := val[ix + 31]
					var m := int(v0 < 0.0) + int(v1 < 0.0) + int(v2 < 0.0) + int(v3 < 0.0) + int(v4 < 0.0) + int(v5 < 0.0) + int(v6 < 0.0) + int(v7 < 0.0)
					if m == 0 or m == 8:
						continue
					var sum := Vector3.ZERO
					var n := 0
					if (v0 < 0.0) != (v1 < 0.0):
						sum += Vector3(v0 / (v0 - v1), 0, 0)
						n += 1
					if (v2 < 0.0) != (v3 < 0.0):
						sum += Vector3(v2 / (v2 - v3), 1, 0)
						n += 1
					if (v4 < 0.0) != (v5 < 0.0):
						sum += Vector3(v4 / (v4 - v5), 0, 1)
						n += 1
					if (v6 < 0.0) != (v7 < 0.0):
						sum += Vector3(v6 / (v6 - v7), 1, 1)
						n += 1
					if (v0 < 0.0) != (v2 < 0.0):
						sum += Vector3(0, v0 / (v0 - v2), 0)
						n += 1
					if (v1 < 0.0) != (v3 < 0.0):
						sum += Vector3(1, v1 / (v1 - v3), 0)
						n += 1
					if (v4 < 0.0) != (v6 < 0.0):
						sum += Vector3(0, v4 / (v4 - v6), 1)
						n += 1
					if (v5 < 0.0) != (v7 < 0.0):
						sum += Vector3(1, v5 / (v5 - v7), 1)
						n += 1
					if (v0 < 0.0) != (v4 < 0.0):
						sum += Vector3(0, 0, v0 / (v0 - v4))
						n += 1
					if (v1 < 0.0) != (v5 < 0.0):
						sum += Vector3(1, 0, v1 / (v1 - v5))
						n += 1
					if (v2 < 0.0) != (v6 < 0.0):
						sum += Vector3(0, 1, v2 / (v2 - v6))
						n += 1
					if (v3 < 0.0) != (v7 < 0.0):
						sum += Vector3(1, 1, v3 / (v3 - v7))
						n += 1
					var p := at0 + (Vector3(i, j, k) + sum / n) * h
					# which way is out, and how far off the surface: four looks round p tell both
					var ea1 := dist(p + Vector3(eps, -eps, -eps), list)
					var ea2 := dist(p + Vector3(-eps, -eps, eps), list)
					var ea3 := dist(p + Vector3(-eps, eps, -eps), list)
					var ea4 := dist(p + Vector3(eps, eps, eps), list)
					var gr := Vector3(ea1 - ea2 - ea3 + ea4, -ea1 - ea2 + ea3 + ea4, -ea1 + ea2 - ea3 + ea4) / (4.0 * eps)
					var l2 := gr.length_squared()
					if l2 > 0.01:
						p -= (gr * ((ea1 + ea2 + ea3 + ea4) * 0.25 / l2)).limit_length(h * 0.7)
					var nn := gr.normalized()
					var gi := bx * 4 + i
					var gj := by * 4 + j
					var gk2 := bz * 4 + k
					var f := 0
					var s0 := v0 < 0.0
					if gj > 0 and gk2 > 0 and s0 != (v1 < 0.0):
						f |= 1
					if gi > 0 and gk2 > 0 and s0 != (v2 < 0.0):
						f |= 2
					if gi > 0 and gj > 0 and s0 != (v4 < 0.0):
						f |= 4
					ids.append((gk2 * ny + gj) * nx + gi)
					cut.append(f)
					pts.append(p)
					nrm.append(nn)
					var shade := clampf(dist(p + nn * ao, list) / ao, 0.0, 1.0)
					var col: Color = paint.call(p, nn)
					var dk := lerpf(ao_dark, 1.0, shade)
					cols.append(Color(col.r * dk, col.g * dk, col.b * dk, col.a))
					var fl: Vector3 = flow.call(p)
					fl = (fl - nn * nn.dot(fl)).normalized()
					hair.append(fl.x)
					hair.append(fl.y)
					hair.append(fl.z)
					var bw := pull(p, list)
					bones.append_array(bw[0])
					wts.append_array(bw[1])
		return [ids, cut, pts, nrm, cols, hair, bones, wts]

	func _quad(geo: Geo, a: int, b: int, c: int, d: int, skip: Array) -> void:
		if a < 0 or b < 0 or c < 0 or d < 0:
			return
		for s: AABB in skip:
			if s.has_point(geo.P[a]) and s.has_point(geo.P[b]) and s.has_point(geo.P[c]) and s.has_point(geo.P[d]):
				return
		if geo.P[a].distance_squared_to(geo.P[c]) <= geo.P[b].distance_squared_to(geo.P[d]):
			geo.tri(a, b, c)
			geo.tri(a, c, d)
		else:
			geo.tri(a, b, d)
			geo.tri(b, c, d)

	## Locks of hair standing out of the skin, so a shaggy animal has a shaggy outline. size: (p, n) -> length (m), 0 = none.
	func locks(geo: Geo, count: int, size: Callable, sd := 3, lift := 0.35) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var tris := geo.I.size() / 3
		var area := PackedFloat32Array()
		area.resize(tris)
		var sum := 0.0
		for t in tris:
			var a := geo.I[t * 3]
			var p := geo.P[a]
			var l: float = size.call(p, geo.N[a])
			if l > 0.0:
				sum += (geo.P[geo.I[t * 3 + 1]] - p).cross(geo.P[geo.I[t * 3 + 2]] - p).length()
			area[t] = sum
		if sum <= 0.0:
			return
		var step := sum / count
		var want := step * rng.randf()
		for t in tris:
			while want < area[t]:
				want += step
				var a := geo.I[t * 3]
				var b := geo.I[t * 3 + 1]
				var c := geo.I[t * 3 + 2]
				var u := rng.randf()
				var v := rng.randf()
				if u + v > 1.0:
					u = 1.0 - u
					v = 1.0 - v
				var p := geo.P[a] + (geo.P[b] - geo.P[a]) * u + (geo.P[c] - geo.P[a]) * v
				var n := (geo.N[a] + (geo.N[b] - geo.N[a]) * u + (geo.N[c] - geo.N[a]) * v).normalized()
				var len: float = size.call(p, n) * rng.randf_range(0.75, 1.3)
				if len <= 0.0:
					continue
				var f := Vector3(geo.F[a * 3], geo.F[a * 3 + 1], geo.F[a * 3 + 2])
				f = (f + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.2), rng.randf_range(-0.35, 0.35)))
				f = (f - n * n.dot(f)).normalized()
				var side := n.cross(f)
				var w := len * rng.randf_range(0.11, 0.19)
				var col := geo.C[a]
				var j := rng.randf_range(0.9, 1.1)
				col = Color(col.r * j, col.g * j, col.b * j, col.a)
				var ids := geo.B.slice(a * 4, a * 4 + 4)
				var ws := geo.W.slice(a * 4, a * 4 + 4)
				var nl := (n - f * 0.2).normalized()
				var i0 := geo.vert(p - side * w - n * 0.004, nl, col, 0.04, f, ids, ws)
				geo.vert(p + side * w - n * 0.004, nl, col, 0.04, f, ids, ws)
				geo.vert(p + f * len * 0.45 + n * len * lift * 0.6, nl, col, 0.04, f, ids, ws)
				geo.vert(p + f * len + n * len * lift - Vector3(0, len * 0.18, 0), nl, Color(col.r * 1.08, col.g * 1.08, col.b * 1.08, col.a), 0.04, f, ids, ws)
				geo.tri(i0, i0 + 2, i0 + 3)
				geo.tri(i0 + 2, i0 + 1, i0 + 3)

	## A strap or band right round the body: the plane through c with this axis. It lies on the skin and moves with it.
	func strap(geo: Geo, c: Vector3, axis: Vector3, width: float, thick: float, col: Color, segs := 24, arc := Vector2(0, TAU), up := Vector3.UP, rigid := "") -> PackedVector3Array:
		axis = axis.normalized()
		var u := (up - axis * axis.dot(up)).normalized()
		var v := axis.cross(u)
		var line := PackedVector3Array()
		var base := geo.P.size()
		for i in segs + 1:
			var an := lerpf(arc.x, arc.y, float(i) / segs)
			var d := u * cos(an) + v * sin(an)
			var row := [[-0.5, -0.004], [-0.42, thick], [0.42, thick], [0.5, -0.004]]
			var bw: Array = []
			for q: Array in row:
				var o := c + axis * width * float(q[0])
				var p := hit(o + d * 1.4, -d) + d * float(q[1])
				if bw.is_empty():
					bw = [PackedInt32Array([rig.id(rigid), 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])] if rigid != "" else pull(p, all)
				var n := (d + axis * float(q[0]) * (1.2 if absf(q[0]) > 0.45 else 0.3)).normalized()
				geo.vert(p, n, Color(col.r, col.g, col.b, minf(col.a, 0.15)), 0.12, axis, bw[0], bw[1])
			line.append(hit(c + d * 1.4, -d) + d * thick)
		for i in segs:
			for q in 3:
				var a := base + i * 4 + q
				geo.tri(a, a + 4, a + 1)
				geo.tri(a + 1, a + 4, a + 5)
		return line


	## A cloth lying over the body: along the line a - b (inside the body), from arc.x to arc.y round it (0 = straight up,
	## + = towards the right side). col: (u 0..1 along, v 0..1 round) -> Color.
	func cloth(geo: Geo, a: Vector3, b: Vector3, arc: Vector2, thick: float, nu: int, nv: int, col: Callable, gl := 0.05) -> void:
		var ax := (b - a).normalized()
		var up := (Vector3.UP - ax * ax.y).normalized()
		var side := up.cross(ax)
		if side.x < 0.0:
			side = -side
		var base := geo.P.size()
		var out := PackedVector3Array()
		var pts := PackedVector3Array()
		for i in nu + 1:
			for j in nv + 1:
				var an := lerpf(arc.x, arc.y, float(j) / nv)
				var d := up * cos(an) + side * sin(an)
				var c := a.lerp(b, float(i) / nu)
				pts.append(hit(c + d * 2.5, -d, 5.0) + d * thick)
				out.append(d)
		for i in nu + 1:
			for j in nv + 1:
				var k := i * (nv + 1) + j
				var du := pts[mini(i + 1, nu) * (nv + 1) + j] - pts[maxi(i - 1, 0) * (nv + 1) + j]
				var dv := pts[i * (nv + 1) + mini(j + 1, nv)] - pts[i * (nv + 1) + maxi(j - 1, 0)]
				var n := du.cross(dv).normalized()
				if n.dot(out[k]) < 0.0:
					n = -n
				var bw := pull(pts[k], all)
				var c: Color = col.call(float(i) / nu, float(j) / nv)
				geo.vert(pts[k], n, c, gl, ax, bw[0], bw[1])
		for i in nu:
			for j in nv:
				var k := base + i * (nv + 1) + j
				geo.tri(k, k + nv + 1, k + 1)
				geo.tri(k + 1, k + nv + 1, k + nv + 2)
		# the edge, so that it has a thickness
		var rim := PackedInt32Array()
		for j in nv:
			rim.append(j)
		for i in nu:
			rim.append(i * (nv + 1) + nv)
		for j in nv:
			rim.append(nu * (nv + 1) + nv - j)
		for i in nu:
			rim.append((nu - i) * (nv + 1))
		var mid := a.lerp(b, 0.5)
		var r0 := geo.P.size()
		for q in rim.size() + 1:
			var k := rim[q % rim.size()]
			var n := (pts[k] - mid - out[k] * out[k].dot(pts[k] - mid)).normalized()
			var c := geo.C[base + k]
			var bn := geo.B.slice((base + k) * 4, (base + k) * 4 + 4)
			var wt := geo.W.slice((base + k) * 4, (base + k) * 4 + 4)
			geo.vert(pts[k], n, c, gl, ax, bn, wt)
			geo.vert(pts[k] - out[k] * thick * 1.6, n, Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, c.a), gl, ax, bn, wt)
		for q in rim.size():
			geo.tri(r0 + q * 2, r0 + q * 2 + 1, r0 + q * 2 + 2)
			geo.tri(r0 + q * 2 + 1, r0 + q * 2 + 3, r0 + q * 2 + 2)

	## A paw on both sides: a pad with toes in front. c: its middle on the right side, r: pad, t: one toe.
	func paw(bone: String, c: Vector3, r: Vector3, toes: int, gap: float, t: Vector3, ahead: float, k: float) -> void:
		egg2(bone, c, r, k)
		for i in toes:
			var x := i - (toes - 1) * 0.5
			egg2(bone, Vector3(c.x + x * gap, t.y + 0.002, c.z - ahead + absf(x) * absf(x) * t.z * 0.16), t, k * 0.4)


# ================================================================= hard things, and the finished mesh
class Geo:
	var rig: Rig
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var F := PackedFloat32Array()
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var skins: Array = []
	var gloss := 0.1
	var _b := PackedInt32Array([0, 0, 0, 0])
	var _w := PackedFloat32Array([1, 0, 0, 0])

	func _init(r: Rig) -> void:
		rig = r

	## What comes next hangs on this bone.
	func on(bone: String, gl := 0.1) -> Geo:
		_b = PackedInt32Array([rig.id(bone), 0, 0, 0])
		gloss = gl
		return self

	func vert(p: Vector3, n: Vector3, c: Color, gl: float, fl: Vector3, b: PackedInt32Array, w: PackedFloat32Array) -> int:
		P.append(p)
		N.append(n)
		C.append(c)
		U.append(Vector2(p.x, p.y))
		U2.append(Vector2(p.z, gl))
		F.append(fl.x)
		F.append(fl.y)
		F.append(fl.z)
		B.append_array(b)
		W.append_array(w)
		return P.size() - 1

	func v(p: Vector3, n: Vector3, c: Color) -> int:
		return vert(p, n, Color(c.r, c.g, c.b, c.a if c.a < 1.0 else 0.0), gloss, Vector3(0, 0, 1), _b, _w)

	func tri(a: int, b: int, c: int) -> void:
		if (P[b] - P[a]).cross(P[c] - P[a]).dot(N[a] + N[b] + N[c]) > 0.0:
			var t := b
			b = c
			c = t
		I.append(a)
		I.append(b)
		I.append(c)

	func egg(c: Vector3, r: Vector3, col: Color, segs := 10, rings := 6, rot := Vector3.ZERO) -> void:
		var bs := Basis.from_euler(rot)
		var base := P.size()
		for i in rings + 1:
			var a := PI * i / rings
			for j in segs + 1:
				var u := TAU * j / segs
				var d := Vector3(sin(a) * cos(u), cos(a), sin(a) * sin(u))
				v(c + bs * (d * r), (bs * (d / r)).normalized(), col)
		for i in rings:
			for j in segs:
				var a := base + i * (segs + 1) + j
				if i > 0:
					tri(a, a + segs + 1, a + 1)
				if i < rings - 1:
					tri(a + 1, a + segs + 1, a + segs + 2)

	## A tube along points; radii 0 at the end = a point. squash flattens it across `flat`.
	func tube(pts: Array, radii: Array, col: Color, segs := 6, flat := Vector3.ZERO, thin := 1.0, cap := true) -> void:
		var n := pts.size()
		var base := P.size()
		var ref := flat if flat != Vector3.ZERO else Vector3(0.31, 0.2, 0.93)
		var u := Vector3.ZERO
		var tans: Array[Vector3] = []
		for i in n:
			tans.append(((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized())
		for i in n:
			var t := tans[i]
			if i == 0:
				if absf(ref.dot(t)) > 0.95:
					ref = Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
				u = (ref - t * ref.dot(t)).normalized()
			else:
				u = (u - t * u.dot(t)).normalized()
			var w := t.cross(u)
			for j in segs + 1:
				var a := TAU * j / segs
				var r: float = radii[i]
				v((pts[i] as Vector3) + u * cos(a) * r * thin + w * sin(a) * r, (u * cos(a) / maxf(thin, 0.05) + w * sin(a)).normalized(), col)
		for i in n - 1:
			for j in segs:
				var a := base + i * (segs + 1) + j
				tri(a, a + segs + 1, a + 1)
				tri(a + 1, a + segs + 1, a + segs + 2)
		if cap:
			for e in [0, n - 1]:
				if float(radii[e]) < 0.0005:
					continue
				var t := tans[e] * (-1.0 if e == 0 else 1.0)
				var ci := v(pts[e], t, col)
				for j in segs + 1:
					v(P[base + int(e) * (segs + 1) + j], t, col)
				for j in segs:
					tri(ci, ci + 1 + j, ci + 2 + j)

	## A tube that bends: each point hangs on its own bone. cols: a colour for each point.
	func rope(bones: Array, pts: Array, radii: Array, cols: Array, segs := 6, gl := 0.15) -> void:
		var n := pts.size()
		var base := P.size()
		gloss = gl
		for i in n:
			var t := ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var u := (Vector3.RIGHT - t * t.x).normalized()
			var w := t.cross(u)
			var b := rig.id(bones[mini(i, bones.size() - 1)])
			var up := rig.id(bones[maxi(mini(i, bones.size() - 1) - 1, 0)])
			_b = PackedInt32Array([b, up, 0, 0])
			_w = PackedFloat32Array([0.5, 0.5, 0, 0])
			for j in segs + 1:
				var a := TAU * j / segs
				var d := u * cos(a) + w * sin(a)
				v((pts[i] as Vector3) + d * float(radii[i]), d, cols[mini(i, cols.size() - 1)])
		_w = PackedFloat32Array([1, 0, 0, 0])
		for i in n - 1:
			for j in segs:
				var a := base + i * (segs + 1) + j
				tri(a, a + segs + 1, a + 1)
				tri(a + 1, a + segs + 1, a + segs + 2)

	## A box with its edges taken off.
	func box(c: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO, bev := 0.15) -> void:
		var bs := Basis.from_euler(rot)
		var hs := s * 0.5
		var bv := minf(hs.x, minf(hs.y, hs.z)) * bev * 2.0
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var a := (ax + 1) % 3
				var b := (ax + 2) % 3
				var ids := []
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := Vector3.ZERO
					p[ax] = sg * hs[ax]
					p[a] = q.x * (hs[a] - bv)
					p[b] = q.y * (hs[b] - bv)
					ids.append(v(c + bs * p, bs * n, col))
				tri(ids[0], ids[1], ids[2])
				tri(ids[0], ids[2], ids[3])
		for ax in 3:
			var a := (ax + 1) % 3
			var b := (ax + 2) % 3
			for sa: float in [-1.0, 1.0]:
				for sb: float in [-1.0, 1.0]:
					var n := Vector3.ZERO
					n[a] = sa
					n[b] = sb
					n = n.normalized()
					var ids := []
					for q in 4:
						var p := Vector3.ZERO
						p[ax] = (hs[ax] - bv) * (-1.0 if q == 0 or q == 3 else 1.0)
						p[a] = sa * (hs[a] - (0.0 if q < 2 else bv))
						p[b] = sb * (hs[b] - (bv if q < 2 else 0.0))
						ids.append(v(c + bs * p, bs * n, col))
					tri(ids[0], ids[1], ids[2])
					tri(ids[0], ids[2], ids[3])

	## A flat leaf (feathers, ears' insides): from a to b, wide in the middle; n is the way it faces.
	func leaf(a: Vector3, b: Vector3, wide: float, n: Vector3, col: Color, tip: Color, bulge := 0.55, blunt := 0.35) -> void:
		var d := (b - a).normalized()
		var s := d.cross(n).normalized()
		var m := a.lerp(b, bulge)
		var i := v(a, n, col)
		v(m - s * wide, n, col)
		v(m + s * wide, n, col)
		var e := a.lerp(b, 0.92)
		v(e - s * wide * blunt, n, tip)
		v(e + s * wide * blunt, n, tip)
		v(b, n, tip)
		tri(i, i + 1, i + 2)
		tri(i + 1, i + 3, i + 2)
		tri(i + 2, i + 3, i + 4)
		tri(i + 3, i + 5, i + 4)

	## An eye that looks along `dir`, with a pupil, a coloured ring, a spot of light, and lids. lid: the bone that blinks
	## (at the eye's middle), or "" for none.
	func eye(head: String, lid: String, c: Vector3, r: float, dir: Vector3, iris: Color, skin: Color, white := Color(0.12, 0.09, 0.08), pupil := 0.42, open := 0.5) -> void:
		dir = dir.normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir)
		on(head, 0.8)
		var rings := [0.0, pupil, pupil + 0.03, pupil + 0.42, pupil + 0.5, 1.45, 2.0]
		var cols := [Color(0.01, 0.01, 0.012), Color(0.01, 0.01, 0.012), iris.lightened(0.12), iris.darkened(0.25), white, white, white]
		var segs := 12
		var base := P.size()
		for i in rings.size():
			var a: float = rings[i]
			for j in segs + 1:
				var u := TAU * j / segs
				var d := dir * cos(a) + (side * cos(u) + up * sin(u)) * sin(a)
				var cc: Color = cols[i]
				v(c + d * r, d, cc)
		for i in rings.size() - 1:
			for j in segs:
				var a := base + i * (segs + 1) + j
				tri(a, a + segs + 1, a + 1)
				tri(a + 1, a + segs + 1, a + segs + 2)
		var gl := (dir + up * 0.42 + side * 0.3).normalized()
		egg(c + gl * r * 0.97, Vector3.ONE * r * 0.17, Color(1.0, 1.0, 1.0), 6, 4)
		if lid == "":
			return
		on(lid, 0.05)
		_cap(c, r * 1.16, (up * cos(open) - dir * sin(open)).normalized(), side, skin)
		on(head, 0.05)
		_cap(c, r * 1.13, (-up * cos(0.62) - dir * sin(0.62)).normalized(), side, skin)

	## Both eyes, set into the skin where a look from `from` (for the right one) towards `to` meets it. in_: how deep.
	func eyes(s: Sculpt, head: String, lid: String, from: Vector3, to: Vector3, r: float, dir: Vector3, iris: Color, skin: Color, white := Color(0.12, 0.09, 0.08), pupil := 0.42, open := 0.5, in_ := 0.4) -> void:
		for sx: float in [-1.0, 1.0]:
			var m := Vector3(sx, 1, 1)
			var way := ((to - from) * m).normalized()
			var c := s.hit(from * m, way) + way * r * in_
			var nm := lid % ("L" if sx < 0.0 else "R")
			rig.at[rig.id(nm)] = c
			eye(head, nm, c, r, dir * m, iris, skin, white, pupil, open)

	## Claws or nails on both feet, in front of the toes that paw() made.
	func claws(bone: String, c: Vector3, toes: int, gap: float, t: Vector3, ahead: float, long: float, thick: float, col: Color) -> void:
		for sx: float in [-1.0, 1.0]:
			on(bone % ("L" if sx < 0.0 else "R"), 0.4)
			for i in toes:
				var x := i - (toes - 1) * 0.5
				var p := Vector3(sx * (c.x + x * gap), t.y * 1.1, c.z - ahead + absf(x) * absf(x) * t.z * 0.16 - t.z * 0.75)
				tube([p, p + Vector3(0, -t.y * 0.25, -long * 0.6), p + Vector3(0, -t.y * 0.85, -long)], [thick, thick * 0.7, thick * 0.15], col, 5)

	func _cap(c: Vector3, r: float, pole: Vector3, side: Vector3, col: Color) -> void:
		var fw := side.cross(pole)
		var base := P.size()
		var segs := 12
		for i in 4:
			var a := [0.0, 0.75, 1.25, 1.57][i] as float
			for j in segs + 1:
				var u := TAU * j / segs
				var d := pole * cos(a) + (side * cos(u) + fw * sin(u)) * sin(a)
				v(c + d * r, d, Color(col.r, col.g, col.b, minf(col.a, 0.6)))
		for i in 3:
			for j in segs:
				var a := base + i * (segs + 1) + j
				tri(a, a + segs + 1, a + 1)
				tri(a + 1, a + segs + 1, a + segs + 2)

	func commit() -> ArrayMesh:
		var lin := PackedColorArray()
		lin.resize(C.size())
		for i in C.size():
			var c := C[i]
			var l := Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)).srgb_to_linear()
			lin[i] = Color(l.r, l.g, l.b, clampf(c.a, 0.0, 1.0))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = P
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_COLOR] = lin
		arr[Mesh.ARRAY_TEX_UV] = U
		arr[Mesh.ARRAY_TEX_UV2] = U2
		arr[Mesh.ARRAY_CUSTOM0] = F
		arr[Mesh.ARRAY_BONES] = B
		arr[Mesh.ARRAY_WEIGHTS] = W
		arr[Mesh.ARRAY_INDEX] = I
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return m


# ================================================================= one living animal's bones
class Pose:
	var rig: Rig
	var sk: Skeleton3D
	var q: Array[Quaternion] = []        # how far each bone has turned, in the animal's own space
	var p := PackedVector3Array()        # where it is

	func _init(r: Rig, s: Skeleton3D) -> void:
		rig = r
		sk = s
		q.resize(r.names.size())
		q.fill(Quaternion.IDENTITY)
		p = r.at.duplicate()

	func _put(i: int, g: Quaternion, off: Vector3) -> void:
		var par := rig.parent[i]
		var rest := rig.at[i] - (rig.at[par] if par >= 0 else Vector3.ZERO) + off
		var pq := q[par] if par >= 0 else Quaternion.IDENTITY
		q[i] = g
		p[i] = (p[par] if par >= 0 else Vector3.ZERO) + pq * rest
		sk.set_bone_pose_position(i, rest)
		sk.set_bone_pose_rotation(i, (pq.inverse() * g).normalized())

	## Turned from its parent by these angles (x nod, y look, z tilt), and moved by off.
	func turn(i: int, x: float, y := 0.0, z := 0.0, off := Vector3.ZERO) -> void:
		var par := rig.parent[i]
		_put(i, (q[par] if par >= 0 else Quaternion.IDENTITY) * Quaternion.from_euler(Vector3(x, y, z)), off)

	func spin(i: int, r: Quaternion, off := Vector3.ZERO) -> void:
		var par := rig.parent[i]
		_put(i, (q[par] if par >= 0 else Quaternion.IDENTITY) * r, off)

	## Turned like this seen from the animal as a whole, whatever its parent does.
	func world(i: int, r: Quaternion) -> void:
		_put(i, r, Vector3.ZERO)

	func scale(i: int, s: Vector3) -> void:
		sk.set_bone_pose_scale(i, s)

	static func _frame(d: Vector3, ax: Vector3) -> Basis:
		return Basis(d, ax, d.cross(ax))

	## Bends upper bone a and lower bone b so that c (the end of b) comes to t. It bends the way it was sculpted; `out`
	## swings the knee sideways (rad); or say with `pole` which way the knee or elbow should point.
	func leg(a: int, b: int, c: int, t: Vector3, out := 0.0, pole := Vector3.ZERO) -> void:
		var d1 := rig.at[b] - rig.at[a]
		var d2 := rig.at[c] - rig.at[b]
		var l1 := d1.length()
		var l2 := d2.length()
		d1 /= l1
		d2 /= l2
		var ax := d1.cross(d2)
		ax = ax.normalized() if ax.length_squared() > 1e-8 else Vector3.RIGHT
		if absf(ax.x) > 0.5:
			ax = Vector3(signf(ax.x), 0, 0)      # a knee that's a little further out isn't a knee that bends sideways
		var par := rig.parent[a]
		var hip := p[par] + q[par] * (rig.at[a] - rig.at[par])
		var way := t - hip
		var l := clampf(way.length(), absf(l1 - l2) * 1.02 + 0.0001, (l1 + l2) * 0.9995)
		way = way.normalized()
		var n := (ax - way * ax.dot(way)).normalized()
		if pole != Vector3.ZERO:
			n = (pole - way * pole.dot(way)).normalized().cross(way).normalized()
		elif out != 0.0:
			n = n.rotated(way, out)
		var al := acos(clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0))
		var u := way.rotated(n, -al)
		var knee := hip + u * l1
		var w := (hip + way * l - knee).normalized()
		world(a, (_frame(u, n) * _frame(d1, (ax - d1 * ax.dot(d1)).normalized()).inverse()).get_rotation_quaternion())
		world(b, (_frame(w, n) * _frame(d2, (ax - d2 * ax.dot(d2)).normalized()).inverse()).get_rotation_quaternion())


## The node the game gets: a Skeleton3D with one mesh on it. `a` is what the animal remembers from frame to frame.
static func spawn(kind: String, rig: Rig, mesh: ArrayMesh, mat: Material, a: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = kind
	var sk := rig.skeleton()
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.material_override = mat
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = sk.create_skin_from_rest_transforms()
	mi.extra_cull_margin = 0.6
	var b := {"kind": kind, "pose": Pose.new(rig, sk), "t": randf() * 20.0, "sd": randf() * TAU, "ph": randf(), "mw": 0.0, "still": 0.0,
		"bl": randf_range(0.5, 3.0), "blink": 0.0, "lk": 0.0, "ly": 0.0, "lp": 0.0, "gy": 0.0, "gp": 0.0, "fl": 0.0, "fs": 1.0,
		"sp": 0.0, "g": 0.0, "yaw": 0.0, "bend": 0.0}
	b.merge(a, true)
	root.set_meta("an", b)
	return root


static func ease_to(from: float, to: float, dt: float, rate: float) -> float:
	return lerpf(from, to, 1.0 - exp(-dt * rate))


static func ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## What every one of them does all the time: time passes, eyes blink, the head looks somewhere else now and then, an ear
## twitches. Puts blink 0..1, ly / lp (look, rad), ear (-1..1), mw 0..1 (moving), still (s), bend (turning) into a.
static func life(m: Node3D, a: Dictionary, st: Dictionary, dt: float, look := 0.7) -> float:
	var t: float = a["t"] + dt
	a["t"] = t
	var sp := absf(float(st.get("speed", 0.0)))
	a["sp"] = ease_to(a["sp"], sp, dt, 8.0)
	a["mw"] = ease_to(a["mw"], clampf(sp / 0.06, 0.0, 1.0), dt, 7.0)
	a["still"] = 0.0 if sp > 0.05 else float(a["still"]) + dt
	a["bl"] = float(a["bl"]) - dt
	if float(a["bl"]) < 0.0:
		a["bl"] = randf_range(1.6, 5.0) if randf() > 0.2 else 0.28
	a["blink"] = clampf(1.0 - absf(float(a["bl"]) - 0.09) / 0.09, 0.0, 1.0)
	a["lk"] = float(a["lk"]) - dt
	if float(a["lk"]) < 0.0:
		a["lk"] = randf_range(1.0, 3.8)
		a["gy"] = randf_range(-look, look) if randf() > 0.3 else 0.0
		a["gp"] = randf_range(-0.12, 0.16)
	var calm := 1.0 - 0.8 * float(a["mw"])
	a["ly"] = ease_to(a["ly"], float(a["gy"]) * calm, dt, 4.5)
	a["lp"] = ease_to(a["lp"], float(a["gp"]) * calm, dt, 4.5)
	a["fl"] = maxf(0.0, float(a["fl"]) - dt * 2.6)
	if float(a["fl"]) <= 0.0 and randf() < dt * 0.45:
		a["fl"] = 1.0
		a["fs"] = -1.0 if randf() < 0.5 else 1.0
	a["ear"] = sin(float(a["fl"]) * TAU * 1.5) * float(a["fl"])
	var yaw := m.rotation.y
	var tr := float(st.get("turn", wrapf(yaw - float(a["yaw"]), -PI, PI) / maxf(dt, 0.001)))
	a["yaw"] = yaw
	a["bend"] = ease_to(a["bend"], clampf(tr * 0.16, -0.4, 0.4), dt, 5.0)
	return t


const WALK := [0.25, 0.75, 0.0, 0.5]
const TROT := [0.0, 0.5, 0.5, 0.0]
const GALLOP := [0.0, 0.12, 0.5, 0.4]


## Four feet (front left, front right, hind left, hind right). While a foot is down it goes back exactly as fast as the
## animal goes forward, so it stays where it is on the ground. Puts fz, fy (m, from where they stand at rest) and fp (how
## far the heel is up, rad) and c (the step's angle) into a.
## g: h leg length, smax the longest a foot can stay behind and in front (m), lift, heel, fold, trot, gal (speeds), and
## optionally duty [walk, trot, gallop], stride (x the usual length).
static func gait(a: Dictionary, g: Dictionary, dt: float) -> void:
	var sp: float = a["sp"]
	var h: float = g["h"]
	var gt := ss(float(g["trot"]) * 0.75, float(g["trot"]) * 1.1, sp) + ss(float(g["gal"]) * 0.8, float(g["gal"]) * 1.1, sp)
	var gg := ease_to(a["g"], gt, dt, 3.5)
	a["g"] = gg
	var du: Array = g.get("duty", [0.66, 0.48, 0.32])
	var duty: float = lerpf(du[0], du[1], gg) if gg < 1.0 else lerpf(du[1], du[2], gg - 1.0)
	var stride: float = maxf(2.3 * h * pow(sp * sp / (9.8 * h), 0.3), 0.02) * float(g.get("stride", 1.0))
	duty = minf(duty, float(g["smax"]) / stride)
	var ph := fposmod(float(a["ph"]) + sp / stride * dt, 1.0)
	a["ph"] = ph
	a["c"] = ph * TAU
	a["stride"] = stride
	var half := duty * stride * 0.5
	var mw: float = a["mw"]
	var fz := PackedFloat32Array([0, 0, 0, 0])
	var fy := PackedFloat32Array([0, 0, 0, 0])
	var fp := PackedFloat32Array([0, 0, 0, 0])
	var lift: float = float(g["lift"]) * (0.65 + 0.35 * minf(gg, 1.5))
	for i in 4:
		var o: float = lerpf(WALK[i], TROT[i], gg) if gg < 1.0 else lerpf(TROT[i], GALLOP[i], gg - 1.0)
		var u := fposmod(ph + o, 1.0)
		if u < duty:
			var s := u / duty
			fz[i] = lerpf(-half, half, s) * mw
			fp[i] = -float(g["heel"]) * ss(0.6, 1.0, s) * mw
		else:
			var s := (u - duty) / (1.0 - duty)
			var e := s * s * (3.0 - 2.0 * s)
			fz[i] = lerpf(half, -half, e) * mw
			fy[i] = sin(PI * pow(s, 0.8)) * lift * mw
			fp[i] = (-float(g["heel"]) * (1.0 - ss(0.0, 0.5, s)) - float(g["fold"]) * sin(PI * minf(1.0, s * 1.25)) + 0.2 * sin(PI * ss(0.6, 1.0, s))) * mw
	a["fz"] = fz
	a["fy"] = fy
	a["fp"] = fp


## Two feet (left, right), a walk. Fills fz, fy, fp (two of each) and c into a. g: h, smax, lift, heel, fold, duty, stride.
static func gait2(a: Dictionary, g: Dictionary, dt: float) -> void:
	var sp: float = a["sp"]
	var h: float = g["h"]
	var stride: float = maxf(2.3 * h * pow(sp * sp / (9.8 * h), 0.3), 0.004) * float(g.get("stride", 1.0))
	var duty: float = minf(float(g.get("duty", 0.6)), float(g["smax"]) / stride)
	var ph := fposmod(float(a["ph"]) + sp / stride * dt, 1.0)
	a["ph"] = ph
	a["c"] = ph * TAU
	a["stride"] = stride
	a["duty"] = duty
	var half := duty * stride * 0.5
	var mw: float = a["mw"]
	var fz := PackedFloat32Array([0, 0])
	var fy := PackedFloat32Array([0, 0])
	var fp := PackedFloat32Array([0, 0])
	for i in 2:
		var u := fposmod(ph + 0.5 * i, 1.0)
		if u < duty:
			var s := u / duty
			fz[i] = lerpf(-half, half, s) * mw
			fp[i] = -float(g["heel"]) * ss(0.6, 1.0, s) * mw
		else:
			var s := (u - duty) / (1.0 - duty)
			fz[i] = lerpf(half, -half, s * s * (3.0 - 2.0 * s)) * mw
			fy[i] = sin(PI * pow(s, 0.8)) * float(g["lift"]) * mw
			fp[i] = (-float(g["heel"]) * (1.0 - ss(0.0, 0.5, s)) - float(g["fold"]) * sin(PI * minf(1.0, s * 1.25))) * mw
	a["fz"] = fz
	a["fy"] = fy
	a["fp"] = fp


## Puts a hand or foot anywhere, turned any way: the last bone (where the toes or claws begin) comes to p.
static func hold(ps: Pose, l: PackedInt32Array, p: Vector3, q: Quaternion, pole := Vector3.ZERO) -> void:
	var r := ps.rig
	ps.leg(l[0], l[1], l[2], p + q * (r.at[l[2]] - r.at[l[3]]), 0.0, pole)
	ps.world(l[2], q)
	ps.world(l[3], q)


## Puts leg i's foot down: bones [upper, lower, foot, toes]. `at` moves the ball of the foot from where it stands at rest,
## tip turns the foot round the ball (+ = heel down and back), toes: how far the toes turn with it (0 = flat on the ground).
static func plant(ps: Pose, l: PackedInt32Array, at: Vector3, tip: float, toes := 0.0, out := 0.0) -> void:
	var r := ps.rig
	var ball := r.at[l[3]]
	var rq := Quaternion(Vector3.RIGHT, tip)
	var ank := ball + at + rq * (r.at[l[2]] - ball)
	ps.leg(l[0], l[1], l[2], ank, out)
	ps.world(l[2], rq)
	ps.world(l[3], Quaternion(Vector3.RIGHT, tip * toes))


static func legs(r: Rig, sets: Array) -> Array:
	var o := []
	for s: Array in sets:
		var l := PackedInt32Array()
		for n: String in s:
			l.append(r.id(n))
		o.append(l)
	return o


static func quad_legs(r: Rig) -> Array:
	return legs(r, [["LegFL", "ShinFL", "FootFL", "ToeFL"], ["LegFR", "ShinFR", "FootFR", "ToeFR"],
		["LegHL", "ShinHL", "FootHL", "ToeHL"], ["LegHR", "ShinHR", "FootHR", "ToeHR"]])


static func box(a: Vector3, b: Vector3) -> AABB:
	return AABB(a.min(b), (b - a).abs())
