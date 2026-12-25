extends RefCounted
## The Admiral's ship at the container port: 112 m of blue steel. Its deckhouse and the store under the forecastle are houses
## (place_port_house.gd "ship", "bosun"); everything else is here: hull, decks, railings, the boxes it carries, stairs outside
## the deckhouse, funnel, gangway. Built into the props (`p` = place_port_props.gd); the shape comes from place_port_ground.gd.

const Kit := preload("res://scripts/line/town_kit.gd")
const Paint := preload("res://scripts/line/place_port_look.gd")
const Boxes := preload("res://scripts/line/place_port_boxes.gd")

const HULL := Color(0.05, 0.17, 0.40, 16 / 255.0)
const LOW := Color(0.62, 0.10, 0.06, 16 / 255.0)
const WHITE := Color(0.91, 0.90, 0.86, 16 / 255.0)
const DECK := Color(0.22, 0.42, 0.36, 7 / 255.0)
const ORANGE := Color(0.95, 0.40, 0.05, 16 / 255.0)
const STEEL := Color(0.36, 0.38, 0.38, 7 / 255.0)
const DARK := Color(0.09, 0.10, 0.11, 16 / 255.0)
const FH := 3.0                            # a floor of the deckhouse


static func build(p) -> void:
	var g = p.g
	var s: Dictionary = p.plan["ship"]
	var y0 := float(s["y"][0])
	var y1 := float(s["y"][1])
	var cx: float = g.middle()
	var dk := float(s["deck"])
	var fo := float(s["fore"])
	p.place = "the ship"
	# ---- the hull, in rings from stern to bow
	var ys := [y0, y0 + 0.6, y0 + 1.6, y0 + 4.0, y0 + 20.0, y0 + 40.0, y0 + 60.0, y1 - 26.0, y1 - 21.0, y1 - 17.2, y1 - 13.4, y1 - 10.0, y1 - 7.0, y1 - 4.6, y1 - 2.6, y1 - 1.2, y1 - 0.4, y1 - 0.02]
	for q in 2:
		var side := -1.0 if q == 0 else 1.0
		for k in ys.size() - 1:
			var ya: float = ys[k]
			var yb: float = ys[k + 1]
			var ba: float = g.beam(ya)
			var bb: float = g.beam(yb)
			var up := fo if ya > y1 - 17.3 else dk
			var out := Vector3(side, 0, 0) if absf(ba - bb) < 0.01 else Vector3(side * (yb - ya), 0, (ba - bb) * -1.0 if yb > y1 - 30.0 else (bb - ba) * 1.0).normalized()
			var m: Kit.Geo = p.geo(cx + side * 10.0, (ya + yb) * 0.5)
			for e: Array in [[-1.6, 0.55, LOW], [0.55, 0.85, WHITE], [0.85, up - 0.75, HULL], [up - 0.75, up - 0.45, WHITE], [up - 0.45, up + 0.10, HULL]]:
				var pt := func(y: float, b: float, h: float) -> Vector3:
					var lean := 1.0 - 0.34 * clampf((fo - h) / 8.0, 0.0, 1.0) * clampf((y - (y1 - 30.0)) / 24.0, 0.0, 1.0)      # the bow is narrower low down
					return p.W(cx + side * b * lean, y - (1.0 - lean) * 9.0 * clampf((y - (y1 - 12.0)) / 12.0, 0.0, 1.0), h)
				m.face(pt.call(ya, ba, e[1]), pt.call(yb, bb, e[1]), pt.call(yb, bb, e[0]), pt.call(ya, ba, e[0]), e[2], out)
				if k == ys.size() - 2 and q == 0:                                # the stem: where both sides meet
					var l0: Vector3 = pt.call(yb, bb, e[1])
					var l1: Vector3 = pt.call(yb, bb, e[0])
					var mir := func(v: Vector3) -> Vector3: return Vector3(2.0 * p.W(cx, 0, 0).x - v.x, v.y, v.z)
					m.face(l0, mir.call(l0), mir.call(l1), l1, e[2], Vector3(0, 0, -1))
	var st: Kit.Geo = p.geo(cx, y0)
	var bs: float = g.beam(y0)
	for e: Array in [[-1.6, 0.55, LOW], [0.55, 0.85, WHITE], [0.85, dk - 0.75, HULL], [dk - 0.75, dk - 0.45, WHITE], [dk - 0.45, dk + 0.1, HULL]]:
		st.face(p.W(cx - bs, y0, e[1]), p.W(cx + bs, y0, e[1]), p.W(cx + bs, y0, e[0]), p.W(cx - bs, y0, e[0]), e[2], Vector3(0, 0, 1))
	# ---- what you stand on, and what stops you swimming through it
	_deck(p, ys, y0, y1 - 17.2, dk, cx)
	_deck(p, ys, y1 - 17.2, y1, fo, cx)
	# ---- names
	var nm := str(s["name"])
	for side: float in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		Paint.text(p.geo(cx + side * 10.0, y1 - 44.0), Paint.on_wall(p.W(cx + side * 10.03, y1 - 44.0, 3.9), n), nm, 1.9, WHITE, 1.25)
		Paint.text(p.geo(cx + side * 10.0, y0 + 14.0), Paint.on_wall(p.W(cx + side * 10.03, y0 + 16.0, 3.9), n), "PLEASE KNOCK", 0.9, WHITE, 1.15)
	Paint.text(st, Paint.on_wall(p.W(cx, y0 - 0.03, 4.6), Vector3(0, 0, 1)), nm, 1.15, WHITE, 1.15)
	Paint.text(st, Paint.on_wall(p.W(cx, y0 - 0.03, 3.1), Vector3(0, 0, 1)), "NOWHERE", 0.75, WHITE, 1.15)
	_rails(p, ys, y0, y1, dk, fo, cx, s)
	_cargo(p, s, dk, cx)
	_house(p, dk, cx)
	_fore(p, y1, dk, fo, cx)
	# ---- the gangway
	var gy := float(s["gangway"][0])
	var gw := float(s["gangway"][1])
	p.flight(p.W(cx + 10.0, gy, dk), p.W(cx + 17.6, gy, 3.0), gw, Kit.C(Kit.PLAIN, 0.98, 0.72, 0.08))
	p.take(cx + 17.6, gy, 1.6)
	var c: Vector3 = p.W(cx + 13.0, gy, 5.6)
	for z: float in [-0.95, 0.95]:                                      # canvas along it
		p.geo(cx + 13.0, gy).face(c + Vector3(-2.8, 1.2, z), c + Vector3(3.6, -2.2, z), c + Vector3(3.6, -2.75, z), c + Vector3(-2.8, 0.55, z), Kit.C(Kit.CLOTH, 0.90, 0.88, 0.80), Vector3(0, 0, z))
	_bunting(p, p.W(cx + 1.6, 78.6, dk + FH * 5.0 + 7.3), p.W(cx, y1 - 5.4, fo + 9.3), 34, 6.0)
	for y: float in [y0 + 5.0, y0 + 30.0, y1 - 34.0, y1 - 8.0]:             # ropes to the quay
		var b: float = g.beam(y)
		var a: Vector3 = p.W(cx + b, y, (fo if y > y1 - 17.0 else dk) - 0.2)
		var e: Vector3 = p.W(92.95, y + (7.0 if y < 110.0 else -7.0), 3.45)
		var last := a
		for k in 7:
			var t := (k + 1) / 7.0
			var now := a.lerp(e, t) - Vector3(0, sin(t * PI) * 0.7, 0)
			p.geo(92.0, y).tube(last, now, 0.055, 0.055, 5, Kit.C(Kit.BURLAP, 0.72, 0.64, 0.46), false, false)
			last = now


## A line of little flags that swing in the wind; it sags by `dip` metres.
static func _bunting(p, a: Vector3, b: Vector3, n: int, dip: float) -> void:
	var cols := [Color(0.86, 0.14, 0.10), Color(0.96, 0.94, 0.88), Color(0.08, 0.36, 0.66), Color(0.97, 0.76, 0.10), Color(0.12, 0.50, 0.30)]
	var at_ := func(t: float) -> Vector3: return a.lerp(b, t) - Vector3(0, 4.0 * dip * t * (1.0 - t), 0)
	var small := a.distance_to(b) / n * 0.42
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var m: Kit.Geo = p.geo(p.g.px(a.lerp(b, t0).x), p.g.py(a.lerp(b, t0).z))
		var u: Vector3 = at_.call(t0)
		var v: Vector3 = at_.call(t1)
		m.tube(u, v, 0.012, 0.012, 3, DARK, false, false)
		m.hanging(u.lerp(v, 0.30), u.lerp(v, 0.70), Vector3(0, -small * 1.1, 0), cols[k % 5], 1)


static func _deck(p, ys: Array, a: float, b: float, h: float, cx: float) -> void:
	var g = p.g
	var pts := PackedVector3Array()
	for k in ys.size():
		var y: float = ys[k]
		if y < a - 0.01 or y > b + 0.01:
			continue
		var w: float = g.beam(y)
		for s: float in [-1.0, 1.0]:
			pts.append(p.W(cx + s * w, y, h))
			pts.append(p.W(cx + s * w, y, -1.2))                       # (upright: whoever falls in beside it can't slide under it)
		if k + 1 < ys.size() and float(ys[k + 1]) <= b + 0.01:
			var y2: float = ys[k + 1]
			var w2: float = g.beam(y2)
			(p.geo(cx, (y + y2) * 0.5) as Kit.Geo).face(p.W(cx - w, y, h), p.W(cx - w2, y2, h), p.W(cx + w2, y2, h), p.W(cx + w, y, h), DECK, Vector3.UP)
	p.sol.hull(pts, "metal")


## Round the whole deck, with a gap for the gangway. On the forecastle it's higher: it's a long way down.
static func _rails(p, ys: Array, y0: float, y1: float, dk: float, fo: float, cx: float, s: Dictionary) -> void:
	var g = p.g
	var gy := float(s["gangway"][0])
	var line := []
	for y: float in ys:
		line.append(y)
	line.append_array([gy - 0.95, gy + 0.95, y1 - 17.2])
	line.sort()
	for side: float in [-1.0, 1.0]:
		for k in line.size() - 1:
			var a: float = line[k]
			var b: float = line[k + 1]
			if b - a < 0.05 or side > 0.0 and a > gy - 1.0 and b < gy + 1.0:
				continue
			var h := fo if a >= y1 - 17.25 else dk
			var wa: float = maxf(g.beam(a) - 0.12, 0.05)
			var wb: float = maxf(g.beam(b) - 0.12, 0.05)
			p.railing(p.W(cx + side * wa, a, h), p.W(cx + side * wb, b, h), WHITE, 1.2 if h < 8.0 else 1.6)
	p.railing(p.W(cx - g.beam(y0) + 0.1, y0 + 0.12, dk), p.W(cx + g.beam(y0) - 0.1, y0 + 0.12, dk), WHITE, 1.2)


## Boxes on the deck: six side by side, two or three high, with lanes across between them.
static func _cargo(p, s: Dictionary, dk: float, cx: float) -> void:
	p.who_rng.seed = 5
	for e: Array in s["bays"]:
		var y := float(e[0])
		var most := int(e[1])
		if e.size() > 2:
			_climb(p, y, dk, cx)
			continue
		var high := []
		for k in 6:
			high.append(clampi(most - (p.who_rng.randi() % 2) - (1 if k in [0, 5] and p.who_rng.randf() < 0.5 else 0), 1, most))
		for k in 6:
			var x := cx - 6.25 + k * 2.5
			for q in int(high[k]):
				var hide := Boxes.UNDER | (0 if q == int(high[k]) - 1 else Boxes.TOP)
				if k > 0 and int(high[k - 1]) > q:                        # (turned: its +z is to the east)
					hide |= Boxes.NZ
				if k < 5 and int(high[k + 1]) > q:
					hide |= Boxes.PZ
				var w: Array = p._pick(3)
				Boxes.box(p.can(x, y), p.can(x, y, true), Transform3D(Basis(Vector3.UP, PI * 0.5), p.W(x, y + 6.1, dk + q * Boxes.H)), 12.2, w[0], w[1], hide)
			p.solid(x - 1.22, y, dk, x + 1.22, y + 12.2, dk + int(high[k]) * Boxes.H, "metal")
		for c: Vector2 in [Vector2(-7.47, y), Vector2(7.47, y), Vector2(-7.47, y + 12.2), Vector2(7.47, y + 12.2)]:
			p.corners.append([cx + c.x, c.y, signf(c.x), -1.0 if absf(c.y - y) < 0.1 else 1.0, dk])


## The bay you can climb, west to east: a short box with steps in front of it, a long one with half a box on it and more steps,
## then three stacks of two: a platform 5.2 m over the deck, with a view of everything.
static func _climb(p, y: float, dk: float, cx: float) -> void:
	var bh := Boxes.H
	for e: Array in [[0, 6.1, 6.1, 0], [1, 0.0, 12.2, 0], [1, 0.0, 6.1, 1], [2, 0.0, 12.2, 0], [2, 0.0, 12.2, 1], [3, 0.0, 12.2, 0], [3, 0.0, 12.2, 1], [4, 0.0, 12.2, 0], [4, 0.0, 12.2, 1], [5, 0.0, 12.2, 0]]:
		var x := cx - 6.25 + int(e[0]) * 2.5
		var ln := float(e[2])
		var h := dk + int(e[3]) * bh
		var w: Array = p._pick(3)
		Boxes.box(p.can(x, y), p.can(x, y, true), Transform3D(Basis(Vector3.UP, PI * 0.5), p.W(x, y + float(e[1]) + ln * 0.5, h)), ln, w[0], w[1], Boxes.UNDER)
		p.solid(x - 1.22, y + float(e[1]), h, x + 1.22, y + float(e[1]) + ln, h + bh, "metal")
	var run := bh / 0.72
	var x0 := cx - 6.25
	p.flight(p.W(x0, y + 6.1, dk + bh), p.W(x0, y + 6.1 - run, dk), 1.5, WHITE)
	p.flight(p.W(x0 + 2.5, y + 6.1, dk + bh * 2.0), p.W(x0 + 2.5, y + 6.1 + run, dk + bh), 1.5, WHITE)
	for c: Vector2 in [Vector2(-7.47, y + 6.1), Vector2(7.47, y), Vector2(-7.47, y + 12.2), Vector2(7.47, y + 12.2)]:
		p.corners.append([cx + c.x, c.y, signf(c.x), 1.0 if c.y > y + 9.0 else -1.0, dk])


## Outside the deckhouse: a balcony with stairs on every floor behind it, wings beside the bridge, lifeboat, funnel, signs.
static func _house(p, dk: float, cx: float) -> void:
	var x0 := cx - 8.0
	var x1 := cx + 8.0
	var ys := 70.0                                                      # its back wall
	var yn := 84.0
	var m: Kit.Geo = p.geo(cx, ys)
	var inner := 1.35
	var outer := 2.75
	var run := 4.15
	var fx0 := x0 + 6.3                                                 # where every flight starts (its foot), going east
	var fx1 := fx0 + run
	for k in range(1, 5):
		var h := dk + k * FH
		for r: Array in [[x0, ys - inner, x1 - 2.0, ys], [fx1, ys - outer, fx1 + 1.5, ys - inner]] + ([[fx0 - 1.4, ys - outer, fx0, ys - inner]] if k < 4 else []):
			p.bx(r[0], r[1], h - 0.10, r[2], r[3], h, STEEL, "metal")
		var foot: Vector3 = p.W(fx0, ys - (inner + outer) * 0.5, h - FH)
		var top: Vector3 = p.W(fx1, ys - (inner + outer) * 0.5, h)
		p.flight(top, foot, outer - inner, WHITE)
		var tall := 2.3
		var edge := [[x0, ys - inner, x0, ys], [x1 - 2.0, ys - inner, x1 - 2.0, ys], [fx1 + 1.5, ys - outer, fx1 + 1.5, ys - inner], [fx1, ys - outer, fx1 + 1.5, ys - outer], [fx1 + 1.5, ys - inner, x1 - 2.0, ys - inner]]
		if k < 4:
			edge.append_array([[x0, ys - inner, fx0 - 1.4, ys - inner], [fx0 - 1.4, ys - outer, fx0 - 1.4, ys - inner], [fx0 - 1.4, ys - outer, fx0, ys - outer], [fx0, ys - inner, fx1, ys - inner]])
		else:
			edge.append_array([[x0, ys - inner, fx1, ys - inner]])
		for e: Array in edge:
			if Vector2(float(e[0]) - float(e[2]), float(e[1]) - float(e[3])).length() > 0.1:
				p.railing(p.W(e[0], e[1], h), p.W(e[2], e[3], h), WHITE, tall)
		for x: float in [x0 + 0.2, fx1 + 1.4, x1 - 2.1]:                      # posts that carry it
			m.tube(p.W(x, ys - inner + 0.06, h - FH), p.W(x, ys - inner + 0.06, h - 0.1), 0.05, 0.05, 6, WHITE)
	p.take(fx0 - 0.8, ys - 2.0, 1.0)
	# the bridge's wings, out over the water on one side and the quay on the other
	var h := dk + 4 * FH
	for s: float in [-1.0, 1.0]:
		var a := cx + s * 8.0
		var b := cx + s * 11.6
		p.bx(minf(a, b), yn - 4.6, h - 0.14, maxf(a, b), yn, h, STEEL, "metal")
		p.bx(minf(a, b) - 0.04, yn - 4.6, h - 0.5, maxf(a, b) + 0.04, yn - 4.5, h - 0.1, WHITE)
		for e: Array in [[a, yn - 4.6, b, yn - 4.6], [b, yn - 4.6, b, yn], [a, yn, b, yn]]:
			p.railing(p.W(e[0], e[1], h), p.W(e[2], e[3], h), WHITE, 2.3)
			p.bx(minf(e[0], e[2]) - 0.03, minf(e[1], e[3]) - 0.03, h, maxf(e[0], e[2]) + 0.03, maxf(e[1], e[3]) + 0.03, h + 0.90, WHITE, "metal")
			var c := Vector2((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
			var out := Vector3(s, 0, 0) if e[0] == e[2] else Vector3(0, 0, 1.0 if float(e[1]) < yn - 1.0 else -1.0)
			p.posts.append({"pos": p.W(c.x - out.x * 0.55, c.y + out.z * 0.55, h), "look": out, "place": "Deckhouse", "floor": 4, "kind": "roof"})
		var gg: Kit.Geo = p.geo(cx, yn)
		for y: float in [yn - 4.0, yn - 0.6]:
			gg.tube(p.W(a, y, h - 2.4), p.W(b - s * 0.4, y, h - 0.2), 0.09, 0.09, 6, WHITE)
	# blue bands between the floors, the ship's badge
	for k in range(1, 5):
		for r: Array in [[x0 - 0.05, yn, x1 + 0.05, yn + 0.06], [x0 - 0.06, ys, x0, yn], [x1, ys, x1 + 0.06, yn]]:
			p.bx(r[0], r[1], dk + k * FH - 0.12, r[2], r[3], dk + k * FH + 0.08, Kit.CK(Kit.PLAIN, HULL))
	var gn: Kit.Geo = p.geo(cx, yn)
	Paint.text(gn, Paint.on_wall(p.W(cx, yn + 0.075, dk + 3 * FH + 2.65), Vector3(0, 0, -1)), str(p.plan["ship"]["name"]), 0.52, HULL, 1.25)
	# the funnel, with an anchor on it
	var o: Vector3 = p.W(cx + 4.6, ys - 5.0, dk)
	m.box(o.x - 2.4, o.y, o.z - 1.7, o.x + 2.4, o.y + 3.4, o.z + 1.7, WHITE, 1)
	m.box(o.x - 1.9, o.y + 3.4, o.z - 1.35, o.x + 1.9, o.y + 17.6, o.z + 1.35, HULL, 1)
	m.box(o.x - 1.94, o.y + 14.6, o.z - 1.39, o.x + 1.94, o.y + 16.4, o.z + 1.39, ORANGE, 0)
	for e: Vector2 in [Vector2(-1.0, 0.5), Vector2(0.2, -0.5), Vector2(1.1, 0.4)]:
		m.tube(o + Vector3(e.x, 17.6, e.y), o + Vector3(e.x, 19.0, e.y), 0.26, 0.24, 10, DARK)
	for s: float in [-1.0, 1.0]:
		var xf := Paint.on_wall(o + Vector3(s * 1.93, 11.0, 0), Vector3(s, 0, 0))
		Paint.picture(m, xf, "disc", 2.4, 2.4, WHITE)
		Paint.picture(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.01)), "anchor", 1.8, 1.8, HULL)
		xf = Paint.on_wall(o + Vector3(0, 11.0, s * 1.38), Vector3(0, 0, s))
		Paint.picture(m, xf, "disc", 2.4, 2.4, WHITE)
		Paint.picture(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.01)), "anchor", 1.8, 1.8, HULL)
	p.sol.cbox(o + Vector3(0, 1.7, 0), Vector3(4.8, 3.4, 3.4), 0.0, "metal")
	p.sol.cbox(o + Vector3(0, 10.5, 0), Vector3(3.8, 14.2, 2.7), 0.0, "metal")
	p.cover_boxes.append([o, Vector3(4.8, 3.4, 3.4), 0.0, "the ship"])
	# a lifeboat, bright orange, nose down over the stern
	var lb := Transform3D(Basis(Vector3.RIGHT, 0.36), p.W(cx - 5.2, 65.4, dk + 3.2))
	m.dome(lb.origin, Vector3(1.15, 1.05, 3.1), 14, 9, ORANGE, -PI * 0.5)
	m.obox(lb * Transform3D(Basis(), Vector3(0, 0.85, -1.2)), Vector3(1.0, 0.9, 1.3), ORANGE, 1)
	m.obox(lb * Transform3D(Basis(), Vector3(0, 1.0, -1.2)), Vector3(1.03, 0.3, 1.0), DARK, 3)
	for z: float in [-1.6, 1.7]:
		for x: float in [-0.9, 0.9]:
			var a := lb * Vector3(x * 0.8, -0.7, z)
			m.tube(Vector3(a.x + x * 0.3, p.W(0, 0, dk).y, a.z), a, 0.08, 0.08, 6, WHITE)
			p.sol.cbox(Vector3(a.x + x * 0.3, dk + 0.9, a.z), Vector3(0.18, 1.8, 0.18), 0.0, "metal")
	p.sol.cbox(lb.origin, Vector3(2.0, 1.8, 5.4), 0.0, "metal")
	for x: float in [-7.8, 7.4]:                                         # winches on the stern
		_winch(p, cx + x * 0.78, 64.2, dk)


static func _winch(p, x: float, y: float, h: float) -> void:
	var o: Vector3 = p.W(x, y, h)
	var m: Kit.Geo = p.geo(x, y)
	m.box(o.x - 0.9, o.y, o.z - 0.55, o.x + 0.9, o.y + 0.22, o.z + 0.55, STEEL, 1)
	m.tube(o + Vector3(-0.7, 0.62, 0), o + Vector3(0.45, 0.62, 0), 0.36, 0.36, 12, Kit.C(Kit.BURLAP, 0.70, 0.62, 0.44), true, true)
	for e: float in [-0.72, 0.42, 0.80]:
		m.tube(o + Vector3(e - 0.04, 0.62, 0), o + Vector3(e + 0.04, 0.62, 0), 0.52, 0.52, 14, Kit.C(Kit.PLAIN, 0.92, 0.66, 0.10), true, true)
	p.sol.cbox(o + Vector3(0, 0.55, 0), Vector3(1.8, 1.1, 1.05), 0.0, "metal")
	p.cover_boxes.append([o, Vector3(1.8, 1.1, 1.05), 0.0, "the ship"])


## The forecastle: stairs up on both sides of the bosun's store, anchor winches, a mast.
static func _fore(p, y1: float, dk: float, fo: float, cx: float) -> void:
	for s: float in [-1.0, 1.0]:
		var x := cx + s * 7.75
		p.flight(p.W(x, y1 - 17.2, fo), p.W(x, y1 - 21.1, dk), 1.5, WHITE)
		for e: Array in [[y1 - 17.2, 8.55, 9.4], [y1 - 17.2, 6.62, 6.98]]:
			p.railing(p.W(cx + s * float(e[1]), e[0], fo), p.W(cx + s * float(e[2]), e[0], fo), WHITE, 1.3)
		p.geo(x, y1 - 17.2).face(p.W(cx + s * 6.6, y1 - 17.2, fo), p.W(cx + s * 9.6, y1 - 17.2, fo), p.W(cx + s * 9.6, y1 - 17.2, dk), p.W(cx + s * 6.6, y1 - 17.2, dk), WHITE, Vector3(0, 0, 1))
		_winch(p, cx + s * 3.0, y1 - 9.6, fo)
	var o: Vector3 = p.W(cx, y1 - 5.4, fo)
	var m: Kit.Geo = p.geo(cx, y1 - 5.4)
	m.tube(o, o + Vector3(0, 9.5, 0), 0.24, 0.12, 10, WHITE)
	m.box(o.x - 0.9, o.y + 7.2, o.z - 0.06, o.x + 0.9, o.y + 7.32, o.z + 0.06, WHITE)
	m.dome(o + Vector3(0, 9.55, 0), Vector3(0.16, 0.2, 0.16), 8, 4, Kit.C(Kit.GLOW, 0.9, 0.9, 0.7))
	p.sol.cbox(o + Vector3(0, 3, 0), Vector3(0.44, 6.0, 0.44), 0.0, "metal")
	for s: float in [-1.0, 1.0]:                                        # the anchors, in their pockets on the bow
		var a: Vector3 = p.W(cx + s * 7.0, y1 - 11.0, 5.2)
		var n := Vector3(s, 0, -0.55).normalized()
		var xf := Paint.on_wall(a + n * 0.3, n)
		var am: Kit.Geo = p.geo(cx + s * 7.0, y1 - 11.0)
		am.obox(xf, Vector3(0.26, 1.7, 0.26), DARK, 0)
		am.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.75), Vector3(-0.42, -0.62, 0)), Vector3(1.15, 0.28, 0.24), DARK, 0)
		am.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), -0.75), Vector3(0.42, -0.62, 0)), Vector3(1.15, 0.28, 0.24), DARK, 0)
