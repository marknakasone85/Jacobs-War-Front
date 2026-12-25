extends Node3D
## What you see beyond the container port, and never reach: the great bridge (a made-up one: three white pylons like sails),
## a city of glass, headlands with houses and trees, ships, sailing boats, gulls. Looks only: not built without a screen.

const Kit := preload("res://scripts/line/town_kit.gd")
const Paint := preload("res://scripts/line/place_port_look.gd")
const Ground := preload("res://scripts/line/place_ground.gd")

var g: Ground
var rng := RandomNumberGenerator.new()


static func _c(r: float, gr: float, b: float, kind: int) -> Color:
	return Color(r, gr, b, kind / 255.0)


func setup(ground: Ground, _plan: Dictionary, q: int) -> void:
	g = ground
	rng.seed = 31
	_put("Bridge", _bridge())
	_put("City", _city())
	_put("Shores", _shores())
	_put("Boats", _boats())
	_gulls([26, 44, 64][q])


func _put(nm: String, m: Kit.Geo) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m.mesh(Paint.far())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Three pylons, each two leaning legs that meet at the top, a slender deck 52 m over the water, a fan of cables on both sides.
func _bridge() -> Kit.Geo:
	var m := Kit.Geo.new()
	var white := _c(0.93, 0.93, 0.90, 0)
	var grey := _c(0.70, 0.73, 0.75, 0)
	var a := Vector2(-620.0, 640.0)
	var b := Vector2(560.0, 800.0)
	var dir := (b - a).normalized()
	var side := dir.orthogonal()
	var at := func(s: float, off: float, h: float) -> Vector3:
		var p := a + dir * s + side * off
		return g.W(p.x, p.y, h)
	var ln := a.distance_to(b)
	var n := 24
	for k in n:
		var s0 := ln * k / n
		var s1 := ln * (k + 1) / n
		var h0 := 44.0 + 12.0 * sin(PI * k / n)
		var h1 := 44.0 + 12.0 * sin(PI * (k + 1) / n)
		for e: Array in [[-11.0, 11.0, 0.0, 0.0, Vector3.UP], [-11.0, 11.0, -4.0, -4.0, Vector3.DOWN]]:
			m.face(at.call(s0, e[0], h0 + e[2]), at.call(s1, e[0], h1 + e[2]), at.call(s1, e[1], h1 + e[2]), at.call(s0, e[1], h0 + e[2]), grey, e[4])
		for off: float in [-11.0, 11.0]:
			m.face(at.call(s0, off, h0 + 1.4), at.call(s1, off, h1 + 1.4), at.call(s1, off, h1 - 4.0), at.call(s0, off, h0 - 4.0), white, (at.call(0, off, 0) as Vector3) - (at.call(0, 0, 0) as Vector3))
	for p: Array in [[0.20, 178.0], [0.50, 214.0], [0.80, 178.0]]:
		var s: float = ln * float(p[0])
		var top := float(p[1])
		var dh := 44.0 + 12.0 * sin(PI * float(p[0]))
		for off: float in [-1.0, 1.0]:
			m.tube(at.call(s, off * 24.0, -4.0), at.call(s, off * 14.5, dh), 6.0, 5.0, 8, white, false, false)
			m.tube(at.call(s, off * 14.5, dh), at.call(s, off * 1.5, top), 5.0, 2.6, 8, white, false, true)
		m.tube(at.call(s, 0.0, top - 26.0), at.call(s, 0.0, top + 12.0), 3.4, 1.0, 8, white, false, true)
		for off: float in [-1.0, 1.0]:
			for w: float in [-1.0, 1.0]:
				for k in 11:
					var reach := (k + 1) * ln * 0.0128
					var hs := 44.0 + 12.0 * sin(PI * clampf((s + w * reach) / ln, 0.0, 1.0))
					m.tube(at.call(s, off * 2.0, top - 4.0 - (10 - k) * 5.0), at.call(s + w * reach, off * 10.5, hs + 1.0), 0.34, 0.34, 4, white, false, false)
	var s := ln * 0.02
	while s < ln:                                                        # legs where it runs on over the land
		if s < ln * 0.10 or s > ln * 0.90:
			m.tube(at.call(s, 0.0, -6.0), at.call(s, 0.0, 44.0), 3.4, 3.0, 8, grey, false, false)
		s += 26.0
	return m


func _box(m: Kit.Geo, x: float, y: float, w: float, d: float, h0: float, h1: float, col: Color) -> void:
	m.box(g.wx(x), h0, g.wz(y + d), g.wx(x + w), h1, g.wz(y), col, 1)


## Towers of glass on the west side, tall in the middle; none of them stands anywhere else.
func _city() -> Kit.Geo:
	var m := Kit.Geo.new()
	var cols := [Color(0.34, 0.52, 0.64), Color(0.50, 0.62, 0.70), Color(0.26, 0.42, 0.52), Color(0.72, 0.74, 0.74), Color(0.62, 0.56, 0.48), Color(0.40, 0.58, 0.60)]
	for k in 74:
		var t := rng.randf()
		var y := lerpf(20.0, 560.0, t)
		var x := -330.0 - rng.randf() * 190.0 - absf(t - 0.5) * 90.0
		var mid := 1.0 - absf(t - 0.52) * 1.7
		var h := (30.0 + rng.randf() * 60.0 + (rng.randf() * 120.0 if k % 3 == 0 else 0.0)) * clampf(mid, 0.28, 1.0)
		var w := rng.randf_range(16.0, 30.0)
		var d := rng.randf_range(16.0, 30.0)
		var c: Color = cols[k % 6]
		var col := _c(c.r, c.g, c.b, 1)
		_box(m, x, y, w, d, 2.0, h, col)
		_box(m, x + 0.5, y + 0.5, w - 1.0, d - 1.0, h, h + 1.0, _c(0.60, 0.60, 0.58, 0))
		if h > 90.0:
			_box(m, x + w * 0.25, y + d * 0.25, w * 0.5, d * 0.5, h, h + 14.0, col)
			m.tube(g.W(x + w * 0.5, y + d * 0.5, h + 14.0), g.W(x + w * 0.5, y + d * 0.5, h + 38.0), 0.9, 0.3, 5, _c(0.9, 0.9, 0.88, 0))
	# the tall one everybody looks for: a leaning blade with a ball on it
	var o := g.W(-392.0, 296.0, 2.0)
	for q in 9:
		var h0 := q * 24.0
		var w := 15.0 - q * 1.2
		m.obox(Transform3D(Basis(Vector3.UP, 0.4 + q * 0.09), o + Vector3(q * 0.9, h0 + 12.0, 0)), Vector3(w * 2.0, 24.0, w), _c(0.24, 0.58, 0.66, 1), 1)
	m.dome(o + Vector3(8.0, 226.0, 0), Vector3(9, 9, 9), 16, 10, _c(0.95, 0.74, 0.16, 0), -PI * 0.5)
	# the quay in front of it
	_box(m, -306.0, -20.0, 30.0, 620.0, -3.0, 3.0, _c(0.70, 0.67, 0.60, 0))
	return m


## Houses with red roofs and round dark trees all over the slopes; on this side of the water, behind the fence, suburbs.
func _shores() -> Kit.Geo:
	var m := Kit.Geo.new()
	var walls := [Color(0.90, 0.87, 0.80), Color(0.86, 0.76, 0.62), Color(0.80, 0.84, 0.86), Color(0.92, 0.82, 0.60), Color(0.82, 0.68, 0.60)]
	var spots := [[-560, 330, 300, 70], [-420, -190, 270, 90], [60, 1130, 380, 90], [620, 900, 460, 60], [-420, 980, 340, 80], [820, 120, 400, 60], [420, -520, 390, 90], [-120, -720, 270, 50], [520, 330, 220, 40], [560, -120, 220, 40], [430, 120, 90, 26]]
	for e: Array in spots:
		for k in int(e[3]) * 6:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * float(e[2])
			var x := float(e[0]) + cos(a) * r
			var y := float(e[1]) + sin(a) * r
			var h: float = g.nature(x, y)
			if h < 1.6 or x > -90.0 and x < 372.0 and y > -40.0 and y < 260.0:
				continue
			if k % 5 == 0:
				var w := rng.randf_range(9.0, 15.0)
				var d := rng.randf_range(8.0, 11.0)
				var c: Color = walls[rng.randi() % 5]
				var top := h + rng.randi_range(1, 3) * 3.1
				_box(m, x, y, w, d, h - 5.0, top, _c(c.r, c.g, c.b, 3))
				var rc := _c(0.66, 0.30, 0.18, 0) if rng.randf() < 0.7 else _c(0.46, 0.48, 0.50, 0)
				var p := [g.W(x - 0.6, y - 0.6, top), g.W(x + w + 0.6, y - 0.6, top), g.W(x + w + 0.6, y + d + 0.6, top), g.W(x - 0.6, y + d + 0.6, top)]
				var r0 := g.W(x + 1.5, y + d * 0.5, top + 3.0)
				var r1 := g.W(x + w - 1.5, y + d * 0.5, top + 3.0)
				m.face(p[0], p[1], r1, r0, rc, Vector3(0, 1, 1))
				m.face(p[2], p[3], r0, r1, rc, Vector3(0, 1, -1))
				m.tri(p[1], p[2], r1, Vector3(1, 0.6, 0).normalized(), rc)
				m.tri(p[3], p[0], r0, Vector3(-1, 0.6, 0).normalized(), rc)
			else:
				var s := rng.randf_range(4.0, 9.0)
				var gr := rng.randf_range(0.7, 1.15)
				m.dome(g.W(x, y, h + s * 0.35), Vector3(s, s * 0.85, s), 7, 3, _c(0.20 * gr, 0.32 * gr, 0.17 * gr, 2), -0.5)
	return m


func _boats() -> Kit.Geo:
	var m := Kit.Geo.new()
	var white := _c(0.96, 0.95, 0.92, 0)
	for k in 26:                                                        # sails, all leaning the same way: there's wind
		var x := rng.randf_range(-250.0, 20.0)
		var y := rng.randf_range(230.0, 620.0) if k % 3 else rng.randf_range(-330.0, -40.0)
		if k % 5 == 0:
			x = rng.randf_range(100.0, 270.0)
		var o := g.W(x, y, 0.0)
		var s := rng.randf_range(0.8, 1.5)
		var bs := Basis(Vector3.UP, rng.randf_range(0.6, 1.5)) * Basis(Vector3(0, 0, 1), 0.22)
		var xf := Transform3D(bs.scaled(Vector3(s, s, s)), o)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(2.2, 1.1, 7.6), white, 0)
		m.tube(xf * Vector3(0, 0.6, -0.6), xf * Vector3(0, 11.5, -0.6), 0.09, 0.06, 4, _c(0.5, 0.5, 0.5, 0))
		var sail: Color = [white, white, _c(0.93, 0.30, 0.12, 0), _c(0.12, 0.44, 0.72, 0), _c(0.97, 0.74, 0.12, 0)][k % 5]
		for f: float in [1.0, -1.0]:
			m.tri(xf * Vector3(0, 11.2, -0.5), xf * Vector3(0, 1.5, -0.5), xf * Vector3(0.5, 1.5, 3.8), xf.basis.x.normalized() * f, sail)
			m.tri(xf * Vector3(0, 10.0, -0.8), xf * Vector3(0, 1.3, -3.7), xf * Vector3(0.5, 1.4, -0.7), xf.basis.x.normalized() * f, white)
	# two ferries in green and cream, and a big ship on its way out
	for e: Array in [[-60.0, 330.0, 0.5], [-170.0, 120.0, 1.9]]:
		var xf := Transform3D(Basis(Vector3.UP, e[2]), g.W(e[0], e[1], 0.0))
		m.obox(xf * Transform3D(Basis(), Vector3(0, 1.4, 0)), Vector3(9.0, 3.0, 40.0), _c(0.08, 0.34, 0.22, 0), 1)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 4.4, 0)), Vector3(8.4, 3.2, 34.0), _c(0.93, 0.88, 0.70, 3), 1)
		m.obox(xf * Transform3D(Basis(), Vector3(0, 7.2, 0)), Vector3(7.0, 2.6, 24.0), _c(0.93, 0.88, 0.70, 3), 1)
		m.tube(xf * Vector3(0, 8.4, 0), xf * Vector3(0, 13.0, 0), 1.3, 1.2, 10, _c(0.92, 0.66, 0.10, 0))
	var sh := Transform3D(Basis(Vector3.UP, 1.2), g.W(120.0, 470.0, 0.0))
	m.obox(sh * Transform3D(Basis(), Vector3(0, 4.5, 0)), Vector3(26.0, 9.0, 170.0), _c(0.62, 0.10, 0.08, 0), 1)
	m.obox(sh * Transform3D(Basis(), Vector3(0, 19.0, 62.0)), Vector3(24.0, 22.0, 14.0), _c(0.93, 0.92, 0.88, 3), 1)
	var bc := [Color(0.80, 0.18, 0.10), Color(0.10, 0.36, 0.62), Color(0.92, 0.60, 0.10), Color(0.12, 0.46, 0.28), Color(0.88, 0.87, 0.82)]
	for k in 9:
		for q in 4:
			var c: Color = bc[rng.randi() % 5]
			m.obox(sh * Transform3D(Basis(), Vector3(-9.0 + q * 6.0, 9.0 + 5.0 + (k % 3) * 0.0, -66.0 + k * 13.2)), Vector3(5.8, 6.0 + rng.randi_range(0, 2) * 2.6, 12.2), _c(c.r, c.g, c.b, 0), 1)
	return m


## Each gull is a few triangles; the shader flies them (place_port_look.gd).
func _gulls(n: int) -> void:
	var m := Kit.Geo.new()
	var w := Color(0.97, 0.97, 0.95)
	var tip := Color(0.16, 0.17, 0.19)
	var grey := Color(0.68, 0.71, 0.74)
	m.dome(Vector3.ZERO, Vector3(0.10, 0.09, 0.30), 7, 5, w, -PI * 0.5)
	m.tri(Vector3(-0.06, 0.0, 0.22), Vector3(0.06, 0.0, 0.22), Vector3(0, 0.0, 0.46), Vector3.UP, w)
	m.tri(Vector3(-0.025, 0.0, -0.28), Vector3(0.025, 0.0, -0.28), Vector3(0, -0.01, -0.40), Vector3.UP, Color(0.95, 0.62, 0.10))
	for s: float in [-1.0, 1.0]:
		var last := [Vector3(s * 0.06, 0.03, -0.14), Vector3(s * 0.06, 0.03, 0.12)]
		for e: Array in [[0.38, -0.20, 0.06, grey], [0.68, -0.12, 0.08, grey], [0.92, 0.02, 0.10, tip]]:
			var now := [Vector3(s * float(e[0]), 0.03, e[1]), Vector3(s * float(e[0]), 0.03, e[2])]
			m.face(last[0], now[0], now[1], last[1], e[3], Vector3.UP)
			last = now
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m.mesh(Paint.gulls())
	mm.instance_count = n
	var homes := [[60, 110, 16, 26], [40, 170, 10, 20], [80, 192, 12, 22], [107, 160, 44, 58], [107, 76, 44, 58], [165, 200, 10, 24], [150, 40, 14, 30], [79, 118, 24, 40], [180, 120, 22, 40]]
	for k in n:
		var e: Array = homes[k % homes.size()]
		mm.set_instance_transform(k, Transform3D(Basis(), g.W(float(e[0]) + rng.randf_range(-14, 14), float(e[1]) + rng.randf_range(-14, 14), rng.randf_range(e[2], e[3]))))
		mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Gulls"
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-160, 0, -140), Vector3(320, 90, 280))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
