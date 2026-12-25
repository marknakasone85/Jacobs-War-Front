extends RefCounted
## What you see of the Big Dig but can't walk to: the pit goes on down for another 350 m in rings of 9 m, with a turquoise lake at the
## bottom, and right round to its far side more than a kilometre away; the desert behind the rim, volcanoes on the horizon, and sheets of
## dust in the last sun. Built from place_bigdig_ground.gd's edges, so near and far fit together. make() is safe on a worker thread.

const Kit := preload("res://scripts/line/town_kit.gd")
const Stone := preload("res://scripts/line/place_bigdig_look.gd")
const Light := preload("res://scripts/line/light_bigdig.gd")

const C := Vector2(-345.0, 235.0)       # the pit's middle, and how wide and long it is at the rim
const A := 585.0
const B := 520.0
const IN := Vector2(-325.0, 190.0)      # every ring draws together towards here
const STEP := 9.0
const BACK := 7.0                       # each ring lies this much further in than the one above
const RINGS := 44
const OUTER := 116                      # corners of a ring outside the map

var g
var pit := Kit.Geo.new()
var desert := Kit.Geo.new()
var lake := Kit.Geo.new()
var noise := FastNoiseLite.new()
var _sun2 := Vector2.ZERO
var _rise := 0.0


func make(ground) -> void:
	g = ground
	noise.seed = 5
	noise.frequency = 1.0
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 3
	var s := Light.to_sun()
	_sun2 = Vector2(s.x, -s.z).normalized()
	_rise = s.y / Vector2(s.x, s.z).length()
	var top := []
	for k in 6:
		top.append(_outer(k))
	_upper(top)
	_lower(top[5])
	_desert(top[0])
	_volcanoes()


func h_of(k: int) -> float:
	return float(g.levels[k]) if k < 7 else float(g.levels[6]) - STEP * (k - 6)


## The rim's or a terrace's edge outside the map: from its north end round the far side to its south end.
func _outer(k: int) -> PackedVector2Array:
	var a := A - BACK * k
	var b := B - BACK * k
	var t0 := asin((g.NORTH - C.y) / b)
	var t1 := TAU + asin((g.SOUTH - C.y) / b)
	var e0 := C + Vector2(cos(t0) * a, sin(t0) * b)
	var e1 := C + Vector2(cos(t1) * a, sin(t1) * b)
	var dn := Vector2(g.edge(k, g.NORTH), g.NORTH) - e0
	var ds := Vector2(g.edge(k, g.SOUTH), g.SOUTH) - e1
	var out := PackedVector2Array()
	for i in OUTER + 1:
		var t := lerpf(t0, t1, float(i) / OUTER)
		var free := minf(smoothstep(0.0, 0.12, t - t0), smoothstep(0.0, 0.12, t1 - t))
		var r := 1.0 + free * (0.022 * noise.get_noise_2d(t * 3.1, 3.0) + 0.006 * noise.get_noise_2d(t * 13.0, 20.0 + k * 0.4))
		out.append(C + Vector2(cos(t) * a, sin(t) * b) * r + dn * (1.0 - smoothstep(0.0, 0.95, t - t0)) + ds * (1.0 - smoothstep(0.0, 0.95, t1 - t)))
	return out


static func _to(p: Vector2, d: float) -> Vector2:                    # d metres further in
	return p + (IN - p).normalized() * d


## Does the sun still get here? (The far rim's shadow climbs up this side.)
func _sunny(p: Vector2, h: float) -> float:
	var q := (p - C) / Vector2(A, B)
	var d := _sun2 / Vector2(A, B)
	var qa := d.length_squared()
	var qb := q.dot(d)
	var qc := q.length_squared() - 1.0
	var root := qb * qb - qa * qc
	if root <= 0.0:
		return 1.0
	var far := (-qb + sqrt(root)) / qa
	if far <= 0.0:
		return 1.0
	return smoothstep(-7.0, 7.0, h + far * _rise - 49.0 - 14.0 * noise.get_noise_2d(p.x / 130.0, p.y / 130.0) - 10.0)


func _strip(top: PackedVector2Array, h0: float, low: PackedVector2Array, h1: float, wall: bool, closed: bool) -> void:
	var n := top.size()
	var sky := clampf(1.0 - (49.0 - h1) / 620.0, 0.4, 1.0)
	var m := pit
	for i in n if closed else n - 1:
		var j := (i + 1) % n
		var a: Vector3 = g.W(top[i].x, top[i].y, h0)
		var b: Vector3 = g.W(top[j].x, top[j].y, h0)
		var c: Vector3 = g.W(low[j].x, low[j].y, h1)
		var d: Vector3 = g.W(low[i].x, low[i].y, h1)
		if a.distance_squared_to(b) < 0.01 or a.distance_squared_to(d) < 0.01:
			continue
		var n0 := (c - a).cross(b - a).normalized()
		if n0.y < 0.0:
			n0 = -n0
		var base := m.v.size()
		var lit := [_sunny(top[i], h0), _sunny(top[j], h0), _sunny(low[j], h1), _sunny(low[i], h1)]
		var pts := [a, b, c, d]
		for q in 4:
			m.v.append(pts[q])
			m.n.append(n0)
			m.c.append(Color(lit[q], 0.5, 0.0, Stone.FAR_KIND / 255.0))
			m.t.append(Vector2(sky * (1.0 if not wall or q < 2 else 0.86), 0.05 * float(lit[q])))
		if (c - a).cross(b - a).dot(n0) > 0.0:
			m.i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
		else:
			m.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))


func _upper(top: Array) -> void:                                    # the terraces you know, going on round the pit
	for k in 6:
		var foot := PackedVector2Array()
		for p: Vector2 in top[k]:
			foot.append(_to(p, 3.0))
		_strip(top[k], h_of(k), foot, h_of(k + 1), true, false)
		if k < 5:
			_strip(foot, h_of(k + 1), top[k + 1], h_of(k + 1), false, false)


func _lower(edge5: PackedVector2Array) -> void:
	var ring := PackedVector2Array()
	var y: float = g.SOUTH
	while y < g.NORTH - 0.01:
		ring.append(Vector2(g.edge(5, y), y))
		y += 10.0
	var inside := ring.size()
	for i in edge5.size() - 1:
		ring.append(edge5[i])
	var n := ring.size()
	var foot := PackedVector2Array()
	for i in n:
		foot.append(ring[i] - Vector2(2.3, 0) if i <= inside else _to(ring[i], 3.0))
	var ways := PackedFloat32Array()                                # how far in each corner has come
	ways.resize(n)
	for k in range(6, RINGS + 1):
		var now := PackedVector2Array()
		for i in n:
			var wide := BACK * (1.0 + 0.30 * noise.get_noise_2d(i * 0.13, k * 0.9) + 0.35 * noise.get_noise_2d(k * 1.7, 50.0))
			if (k - 6) % 11 == 6:                                       # now and then a broad one
				wide += 7.0
			ways[i] += maxf(wide, 4.6)
			now.append(_to(ring[i], ways[i]))
		_strip(foot, h_of(k), now, h_of(k), false, true)
		foot = PackedVector2Array()
		for i in n:
			foot.append(_to(ring[i], ways[i] + 3.0))
		_strip(now, h_of(k), foot, h_of(k + 1), true, true)
	var mid := Vector2.ZERO
	for p in foot:
		mid += p / n
	var hh := h_of(RINGS + 1)
	for i in n:                                                     # the lake, and a shore
		var j := (i + 1) % n
		var a := foot[i].lerp(mid, 0.10)
		var b := foot[j].lerp(mid, 0.10)
		var base := lake.v.size()
		for p: Vector2 in [mid, a, b]:
			lake.v.append(g.W(p.x, p.y, hh + 1.0))
			lake.n.append(Vector3.UP)
			lake.c.append(Color.WHITE)
			lake.t.append(Vector2.ONE)
		lake.i.append_array(PackedInt32Array([base, base + 2, base + 1] if (b - mid).cross(a - mid) < 0.0 else [base, base + 1, base + 2]))
	var shore := PackedVector2Array()
	for p in foot:
		shore.append(p.lerp(mid, 0.12))
	_strip(foot, hh + 0.4, shore, hh + 0.2, false, true)


# ================================================================ round about
func _desert(rim: PackedVector2Array) -> void:
	var line := PackedVector2Array()
	var y: float = g.SOUTH
	while y <= g.NORTH + 0.01:
		line.append(Vector2(g.EAST - 1.0, y))
		y += 20.0
	for p in rim:
		line.append(p)
	var from := Vector2(-260.0, 190.0)
	var out := [0.0, 9.0, 26.0, 60.0, 130.0, 260.0, 480.0, 850.0, 1400.0, 2100.0]
	var n := line.size()
	var base := desert.v.size()
	for r in out.size():
		for i in n:
			var d := (line[i] - from).normalized()
			var p := line[i] + d * float(out[r])
			var far := float(out[r])
			var h := 49.0 + 5.0 * noise.get_noise_2d(p.x / 90.0, p.y / 90.0) * smoothstep(5.0, 90.0, far) + 26.0 * noise.get_noise_2d(p.x / 620.0, p.y / 620.0) * smoothstep(80.0, 900.0, far)
			if r == 0:
				h = 49.0 - 0.03
			desert.v.append(g.W(p.x, p.y, h))
			desert.n.append(Vector3.UP)
			desert.c.append(Color(0.0, 0.5, 0.10, Stone.DUST_KIND / 255.0))
			desert.t.append(Vector2.ONE * 1.0 * Vector2(1, 0))
	for r in out.size() - 1:
		for i in n:
			var j := (i + 1) % n
			_tri2(desert, base + r * n + i, base + r * n + j, base + (r + 1) * n + j)
			_tri2(desert, base + r * n + i, base + (r + 1) * n + j, base + (r + 1) * n + i)
	_smooth(desert, base)


static func _tri2(m: Kit.Geo, a: int, b: int, c: int) -> void:       # lying about level: whichever way round looks up
	var up := (m.v[c] - m.v[a]).cross(m.v[b] - m.v[a]).y
	if absf(up) < 1.0e-4:
		return
	m.i.append_array(PackedInt32Array([a, b, c] if up > 0.0 else [a, c, b]))


static func _smooth(m: Kit.Geo, base: int) -> void:
	var sum := PackedVector3Array()
	sum.resize(m.v.size() - base)
	for q in range(0, m.i.size(), 3):
		if m.i[q] < base:
			continue
		var nn := (m.v[m.i[q + 2]] - m.v[m.i[q]]).cross(m.v[m.i[q + 1]] - m.v[m.i[q]])
		for e in 3:
			sum[m.i[q + e] - base] += nn
	for q in sum.size():
		if sum[q].length_squared() > 0.0:
			m.n[base + q] = sum[q].normalized()


const PEAKS := [[1960.0, 640.0, 700.0, 900.0], [2150.0, -460.0, 560.0, 760.0], [1450.0, 1850.0, 500.0, 850.0], [900.0, -2000.0, 430.0, 800.0], [2250.0, 80.0, 400.0, 620.0], [250.0, 2450.0, 560.0, 980.0], [-1500.0, 2250.0, 300.0, 900.0], [-900.0, -2200.0, 260.0, 800.0]]

func _volcanoes() -> void:                                          # [x, y, height, how wide]
	var na := 280
	var nr := 24
	var base := desert.v.size()
	var from := Vector2(-260.0, 190.0)
	for r in nr:
		var rad := lerpf(1500.0, 3000.0, float(r) / (nr - 1))
		for i in na:
			var t := TAU * i / na
			var p := from + Vector2(cos(t), sin(t)) * rad
			var h := 40.0
			for e: Array in PEAKS:
				var d := p.distance_to(Vector2(e[0], e[1])) / float(e[3])
				if d < 1.0:
					h += float(e[2]) * pow(1.0 - d, 1.7) * (1.0 + 0.30 * noise.get_noise_2d(p.x / 210.0, p.y / 210.0) + 0.10 * noise.get_noise_2d(p.x / 60.0, p.y / 60.0))
					if d < 0.10:
						h -= float(e[2]) * 0.05 * (1.0 - d / 0.10)
			var west := clampf((-p.x - 700.0) / 1200.0, 0.0, 1.0)        # low where the sun goes down
			h += (190.0 * absf(noise.get_noise_2d(p.x / 520.0, p.y / 520.0)) + 60.0 * noise.get_noise_2d(p.x / 160.0, p.y / 160.0)) * smoothstep(1550.0, 2100.0, rad) * (1.0 - 0.75 * west)
			desert.v.append(g.W(p.x, p.y, h - 60.0 * (1.0 - smoothstep(1500.0, 1700.0, rad))))
			desert.n.append(Vector3.UP)
			desert.c.append(Color(0.5, 0.5, 0.5, Stone.PEAK_KIND / 255.0))
			desert.t.append(Vector2(1, 0))
	for r in nr - 1:
		for i in na:
			var j := (i + 1) % na
			_tri2(desert, base + r * na + i, base + r * na + j, base + (r + 1) * na + j)
			_tri2(desert, base + r * na + i, base + (r + 1) * na + j, base + (r + 1) * na + i)
	_smooth(desert, base)


# ================================================================ dust in the air
const SHEETS := [                       # [x, y, height, wide, high, how thick]
	[-120, 120, -70, 420, 160, 0.13], [-240, 260, -120, 520, 220, 0.14], [-200, -40, -40, 460, 170, 0.12], [-380, 180, -170, 600, 260, 0.13],
	[-60, 250, -20, 260, 80, 0.10], [-30, 60, -30, 220, 80, 0.10], [-560, 380, -40, 640, 240, 0.10],
	[44, 184, 9, 60, 20, 0.30], [30, 170, 12, 80, 26, 0.20], [142, 131, 30, 44, 22, 0.18], [180, 118, 36, 70, 20, 0.10], [120, 60, 26, 110, 24, 0.08], [70, 60, 9, 110, 22, 0.09], [160, 220, 30, 100, 24, 0.09]]

static func sheets(g_, quality: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Dust"
	var mat := Stone.dust()
	mat.set_shader_parameter("to_sun", Light.to_sun())
	for k in SHEETS.size():
		if quality == 0 and k % 2 == 1:
			continue
		var e: Array = SHEETS[k]
		root.add_child(sheet(g_.W(e[0], e[1], e[2]), Vector2(e[3], e[4]), float(e[5]), mat))
	return root


static func sheet(at: Vector3, size: Vector2, thick: float, mat: ShaderMaterial) -> MeshInstance3D:
	var m := Kit.Geo.new()
	m.quad(Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -0.5, 0), Vector3(-0.5, -0.5, 0), Vector3(0, 0, 1), Color(0.62, 0.36, 0.25, thick))
	m.t = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var mi := MeshInstance3D.new()
	mi.mesh = m.mesh(mat)
	mi.position = at
	mi.scale = Vector3(size.x, size.y, 1.0)
	mi.custom_aabb = AABB(Vector3(-0.6, -0.6, -size.x * 0.6), Vector3(1.2, 1.2, size.x * 1.2))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
