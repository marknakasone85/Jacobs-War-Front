extends RefCounted
## A wall that has had a bang but still stands: plaster gone from the bricks, dark cracks running away from it, bits of it on the
## floor. A child sees "one more!". place_base.gd draws it when a bomb has hurt a wall bay and takes it away when the bay goes.
##   draw(house, panel, p, stage, rng) -> Kit.Geo        both sides of the wall; p = where the bang was; stage 1 or 2

const Kit := preload("res://scripts/line/town_kit.gd")
const House := preload("res://scripts/line/town_house.gd")
const DARK := Color(0.055, 0.048, 0.042, 16 / 255.0)


static func draw(h: House, pd: Dictionary, p: Vector3, stage: int, rng: RandomNumberGenerator) -> Kit.Geo:
	var geo := Kit.Geo.new()
	var f: Dictionary = pd["f"]
	var a0: float = float(pd["a0"]) + 0.05
	var a1: float = float(pd["a1"]) - 0.05
	var h0: float = float(pd["h0"]) + 0.03
	var h1: float = float(pd["ceil"]) - 0.05
	var rel := p - (f["o"] as Vector3)
	var pa := clampf(rel.dot(f["A"]), a0 + 0.2, a1 - 0.2)
	var ph := clampf(rel.y, h0 + 0.35, minf(h1 - 0.3, h0 + 2.0))
	var hole := Rect2()                                          # its window or door
	var op: Dictionary = pd["op"]
	if not op.is_empty():
		var o: Array = House.OPEN[op["kind"]]
		var w := float(op["w"])
		hole = Rect2(float(op["at"]) - w * 0.5 - 0.14, float(pd["h0"]) + float(o[1]) - 0.14, w + 0.28, float(o[2]) - float(o[1]) + 0.28)
	var feel := str(h.cfg.get("feel", h._wall_surface()))
	var thin := feel in ["wood", "metal"]
	var bump := 0.055 if h.cfg.get("corr", false) and pd["side"] != "" else 0.018          # corrugated iron stands out from the wall
	var under := Kit.C(Kit.MASONRY, 0.47, 0.36, 0.28)
	if feel == "stone":
		under = Kit.C(Kit.RUBBLE, 0.30, 0.27, 0.23)
	elif feel == "wood":
		under = Kit.C(Kit.WOOD, 0.13, 0.095, 0.065)
	elif feel == "metal":
		under = Kit.C(Kit.METAL, 0.13, 0.12, 0.11)
	var th: float = pd["th"]
	for side in 2:
		var t := -bump if side == 0 else th + 0.012
		var out: Vector3 = (f["N"] as Vector3) * (1.0 if side == 0 else -1.0)
		geo.lit = pd["la"] if side == 0 else pd["lb"]
		var r := (rng.randf_range(0.34, 0.44) if stage == 1 else rng.randf_range(0.62, 0.78)) * (0.7 if thin else 1.0)
		var c := _room(pa, ph, r, a0, a1, h0, h1, hole)
		if c != Vector2.INF:
			# where the plaster has come off: its broken edge, and what's under it
			var edge := PackedVector2Array()
			var n := 15
			for q in n:
				var a := TAU * q / n
				var k := r * rng.randf_range(0.66, 1.12) * (1.0 + 0.25 * absf(cos(a)))
				var s := c + Vector2(cos(a) * k, sin(a) * k * 0.92)
				edge.append(Vector2(clampf(s.x, a0, a1), clampf(s.y, h0, h1)))
			for q in n:
				var e0 := edge[q]
				var e1 := edge[(q + 1) % n]
				var o0 := c + (e0 - c) * 1.07
				var o1 := c + (e1 - c) * 1.07
				var s := -1.0 if side == 0 else 1.0
				geo.face(_at(f, c + (o0 - c) * 0.9, t), _at(f, o0, t), _at(f, o1, t), _at(f, c + (o1 - c) * 0.9, t), DARK, out)
				geo.tri(_at(f, c, t + s * 0.004), _at(f, e0, t + s * 0.004), _at(f, e1, t + s * 0.004), out, under)
		else:
			c = Vector2(pa, ph)
		var many := (5 if stage == 1 else 9)
		for q in many:
			var a := TAU * (q + rng.randf() * 0.7) / many
			_crack(geo, f, c + Vector2(cos(a), sin(a)) * r * 0.8, a, rng.randf_range(0.5, 0.9) * (1.0 if stage == 1 else 1.75), 0.022 if stage == 1 else 0.036, t, out, [a0, a1, h0, h1, hole], rng, 1)
		if hole.has_area():                                        # and from the corners of the window
			for e: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0)]:
				if hole.position.y < h0 and e.y < 0.5 or stage == 1 and e.y < 0.5:
					continue
				var s := hole.position + hole.size * e
				_crack(geo, f, s, atan2(0.9 if e.y > 0.5 else -0.9, 1.0 if e.x > 0.5 else -1.0), rng.randf_range(0.3, 0.7) * stage, 0.020 * stage, t, out, [a0, a1, h0, h1, Rect2()], rng, 1)
		# what has come down lies at the foot of it
		geo.lit = null
		for q in 7 * stage:
			var s := rng.randf_range(0.04, 0.12)
			var off := (-rng.randf_range(0.08, 0.55) if side == 0 else th + rng.randf_range(0.08, 0.55))
			var at := House.fp(f, clampf(c.x + rng.randf_range(-0.7, 0.7), a0, a1), float(pd["h0"]) + s * 0.25, off)
			if side == 0 and pd["side"] != "":
				var gr: float = h.g.ground(h.g.px(at.x), h.g.py(at.z))
				if absf(gr - at.y) > 0.8:
					continue
				at.y = gr + s * 0.25
			geo.obox(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf() + 0.1).normalized(), rng.randf() * TAU), at), Vector3(s, s * 0.45, s * 0.8), pd["col_a"] if side == 0 else pd["col_b"], 1)
	geo.lit = null
	return geo


static func _at(f: Dictionary, p: Vector2, t: float) -> Vector3:
	return House.fp(f, p.x, p.y, t)


## Room for a round patch beside the window: there, or as near to it as it goes. INF = there's none.
static func _room(a: float, hh: float, r: float, a0: float, a1: float, h0: float, h1: float, hole: Rect2) -> Vector2:
	var best := Vector2.INF
	for k in 9:
		for m in 3:
			var c := Vector2(lerpf(a0 + r * 0.8, a1 - r * 0.8, k / 8.0), clampf(hh + (m - 1) * 0.55, h0 + r * 0.7, h1 - r * 0.7))
			if hole.has_area():
				var d := (c - hole.get_center()).abs() - hole.size * 0.5
				if maxf(d.x, d.y) < r * 0.95:
					continue
			if best == Vector2.INF or c.distance_to(Vector2(a, hh)) < best.distance_to(Vector2(a, hh)):
				best = c
	var here := Vector2(clampf(a, a0 + r * 0.8, a1 - r * 0.8) if a1 - a0 > r * 1.7 else (a0 + a1) * 0.5, clampf(hh, h0 + r * 0.7, h1 - r * 0.7))
	if not hole.has_area():
		return here
	var dd := (here - hole.get_center()).abs() - hole.size * 0.5
	return here if maxf(dd.x, dd.y) > r * 0.95 else best


## A dark zigzag that gets thinner. It stops at the edges of the wall and at the window.
static func _crack(geo: Kit.Geo, f: Dictionary, from: Vector2, way: float, ln: float, wide: float, t: float, out: Vector3, box: Array, rng: RandomNumberGenerator, twigs: int) -> void:
	var p := from
	var a := way
	var left := ln
	var w := wide
	var hole: Rect2 = box[4]
	while left > 0.0 and w > 0.003:
		var s := rng.randf_range(0.09, 0.22)
		var b := a + rng.randf_range(-0.65, 0.65)
		var q := p + Vector2(cos(b), sin(b)) * s
		if q.x < float(box[0]) or q.x > float(box[1]) or q.y < float(box[2]) or q.y > float(box[3]) or (hole.has_area() and hole.has_point(q)):
			return
		var w2 := w * lerpf(0.55, 0.9, clampf(left / ln, 0.0, 1.0))
		var side := (q - p).orthogonal().normalized()
		geo.face(_at(f, p + side * w * 0.5, t), _at(f, q + side * w2 * 0.5, t), _at(f, q - side * w2 * 0.5, t), _at(f, p - side * w * 0.5, t), DARK, out)
		if twigs > 0 and rng.randf() < 0.3:
			_crack(geo, f, q, b + (0.9 if rng.randf() < 0.5 else -0.9), left * 0.5, w2 * 0.7, t, out, box, rng, twigs - 1)
		p = q
		w = w2
		left -= s
