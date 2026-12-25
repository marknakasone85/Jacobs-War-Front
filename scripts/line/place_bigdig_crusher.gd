extends "res://scripts/line/place_bigdig_house.gd"
## The crusher: five tall floors of tin over two terraces, its west side on the third terrace, its east side (floor 2) on the second.
## Its middle is open from top to bottom (the plan's "well"): the hopper where the belt comes in at the top, the cone that crushes, the
## chute, and the belt that leaves. The three motors that drive it are nodes (place_bigdig.gd): their places are the plan's spots
## "crusher", and nothing else stands there.

const RAILS := Color(0.70, 0.45, 0.06, 7 / 255.0)
const LAMPS := [Vector2(3.6, 11.0), Vector2(14.6, 5.0), Vector2(14.6, 14.6), Vector2(4.4, 19.4), Vector2(9.0, 18.2), Vector2(9.0, 4.0)]


## All its lamps are on, and they light the hall (the general builder only counts one a room).
func _plan_rooms(k: int) -> Array:
	var walls_ := super._plan_rooms(k)
	for r: Dictionary in rooms[k]:
		var l: Light = r["light"]
		for e: Vector2 in LAMPS:
			l.lamps.append(P(e.x, e.y, (k + 1) * fh - 1.6))
			l.warm.append(1.7)
	return walls_


func make() -> void:
	var w_: Array = cfg["well"]
	for k in range(0, floors):
		keep[k].append(Rect2(float(w_[0]) - 1.35, float(w_[1]) - 1.35, float(w_[2]) + 2.7, float(w_[3]) + 2.7))
	super.make()
	for k in range(1, floors):
		_round_the_well(k)
	for k in floors:                                                # lamps under every ceiling
		inn.lit = rooms[k][0]["light"]
		for e: Vector2 in LAMPS:
			_hang(e, k, 0.7 if k < floors - 1 else 0.4, true, -1.0 if k < floors - 1 else floors * fh)
		inn.lit = null
	_machine()
	_outside_things()


func _round_the_well(k: int) -> void:
	var r := _well(k)
	var h := k * fh
	inn.lit = rooms[k][0]["light"]
	var c := [Vector2(r.position.x - 0.06, r.position.y - 0.06), Vector2(r.end.x + 0.06, r.position.y - 0.06), Vector2(r.end.x + 0.06, r.end.y + 0.06), Vector2(r.position.x - 0.06, r.end.y + 0.06)]
	for q in 4:
		var a: Vector2 = c[q]
		var b: Vector2 = c[(q + 1) % 4]
		var pa := P(a.x, a.y, h)
		var pb := P(b.x, b.y, h)
		for hh: float in [0.35, 0.68, 1.04]:
			inn.tube(pa + Vector3(0, hh, 0), pb + Vector3(0, hh, 0), 0.026, 0.026, 5, RAILS, true, true)
		inn.box(minf(pa.x, pb.x) - 0.03, pa.y, minf(pa.z, pb.z) - 0.03, maxf(pa.x, pb.x) + 0.03, pa.y + 0.14, maxf(pa.z, pb.z) + 0.03, STEEL)
		var n := roundi(pa.distance_to(pb) / 1.2)
		for e in n:
			var p := pa.lerp(pb, float(e) / n)
			inn.tube(p, p + Vector3(0, 1.04, 0), 0.03, 0.03, 5, RAILS, false, true)
		var mid := (pa + pb) * 0.5
		edges_out.append([mid + Vector3(0, 0.62, 0), (pb - pa).abs() + Vector3(0.1, 1.24, 0.1), 0.0])
		sol.box(minf(pa.x, pb.x) - 0.04, pa.y, minf(pa.z, pb.z) - 0.04, maxf(pa.x, pb.x) + 0.04, pa.y + 0.14, maxf(pa.z, pb.z) + 0.04, "metal")
	inn.lit = null


func _machine() -> void:
	var r := _well(1)
	var c := r.get_center()
	var at := func(h: float) -> Vector3: return P(c.x, c.y, h)
	inn.day = Vector2(0.42, 0.55)
	var iron := Kit.C(Kit.METAL, 0.34, 0.24, 0.16)
	# the base on the ground floor, four legs, the chute
	_ibox(c.x - 2.4, c.y - 2.4, 0.0, c.x + 2.4, c.y + 2.4, 0.7, Kit.C(Kit.CONCRETE, 0.50, 0.44, 0.37), 1)
	for e: Vector2 in [Vector2(-1.9, -1.9), Vector2(1.9, -1.9), Vector2(1.9, 1.9), Vector2(-1.9, 1.9)]:
		_ibox(c.x + e.x - 0.3, c.y + e.y - 0.3, 0.7, c.x + e.x + 0.3, c.y + e.y + 0.3, fh + 0.6, GOLD, 3)
	inn.tube(at.call(1.5), at.call(3.4), 0.7, 1.7, 20, iron, true, false)
	inn.tube(at.call(3.4), at.call(4.3), 1.7, 2.1, 24, STEEL, false, false)
	sol.box(o.x + c.x - 2.4, z0, o.z - c.y - 2.4, o.x + c.x + 2.4, z0 + 0.7, o.z - c.y + 2.4, "concrete")
	sol.cbox(at.call(3.0), Vector3(3.6, 4.6, 3.6), 0.0, "metal")
	# the crusher itself: a bowl like a bell, ribs, its great ring gear
	inn.tube(at.call(fh + 0.3), at.call(fh + 1.6), 2.3, 2.55, 30, GOLD, true, false)
	inn.tube(at.call(fh + 1.6), at.call(fh + 2.1), 2.7, 2.7, 30, DARK, true, true)
	inn.tube(at.call(fh + 2.1), at.call(fh * 2.0 + 0.4), 2.35, 1.75, 30, GOLD, false, true)
	for q in 12:
		var a := TAU * q / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		inn.tube((at.call(fh + 0.35) as Vector3) + d * 2.35, (at.call(fh * 2.0 + 0.35) as Vector3) + d * 1.78, 0.10, 0.10, 5, iron, true, true)
		inn.obox(Transform3D(Basis(Vector3.UP, -a), (at.call(fh + 1.85) as Vector3) + d * 2.72), Vector3(0.2, 0.5, 0.5), STEEL, 0)
	sol.cbox(at.call(fh * 1.5 + 0.2), Vector3(4.3, fh + 0.4, 4.3), PI * 0.25, "metal")
	# the throat, and the hopper under the belt
	inn.tube(at.call(fh * 2.0 + 0.4), at.call(fh * 3.0 - 0.6), 1.1, 1.1, 20, STEEL, false, false)
	for q in 3:
		inn.tube(at.call(fh * 2.0 + 0.9 + q * 1.1), at.call(fh * 2.0 + 1.1 + q * 1.1), 1.22, 1.22, 20, GOLD, true, true)
	inn.tube(at.call(fh * 3.0 - 0.6), at.call(fh * 4.0 + 0.2), 1.1, 2.7, 24, iron, false, false)
	inn.tube(at.call(fh * 4.0 + 0.2), at.call(fh * 4.0 + 0.45), 2.8, 2.8, 24, GOLD, true, false)
	inn.tube(at.call(fh * 3.0 + 1.4), at.call(fh * 3.0 + 1.6), 2.35, 2.45, 24, GOLD, true, true)
	inn.dome(at.call(fh * 4.0 - 0.2), Vector3(2.3, 0.8, 2.3), 14, 4, Stone.RUBBLE, 0.0)
	sol.cbox(at.call(fh * 3.0), Vector3(2.4, fh * 2.0, 2.4), 0.0, "metal")
	sol.cbox(at.call(fh * 3.7), Vector3(4.2, fh * 0.7, 4.2), 0.0, "metal")
	# pipes up the corner, shafts from the motors into the machine
	for q in 3:
		inn.tube(P(w - 0.75 - q * 0.3, d - 0.6, 0.0), P(w - 0.75 - q * 0.3, d - 0.6, floors * fh - 0.2), 0.11, 0.11, 8, [COPPER, STEEL, GOLD][q], false, false)
	keep[0].append(Rect2(w - 1.8, d - 1.3, 1.6, 1.1))
	sol.box(o.x + w - 1.55, z0, o.z - d + 0.4, o.x + w - 0.55, z0 + floors * fh, o.z - d + 0.8, "metal")
	inn.day = Vector2(1.0, 0.0)


## Ducts, a round dust catcher on the roof's edge, steel on the corners.
func _outside_things() -> void:
	var top := floors * fh
	for e: Vector2 in [Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)]:
		var p := P(e.x, e.y, 0)
		shell.box(p.x - 0.2, z0 - 0.2, p.z - 0.2, p.x + 0.2, z0 + top + 0.1, p.z + 0.2, STEEL)
	for k in range(1, floors + 1):
		for side: String in ["S", "N", "W", "E"]:
			var f := _frame(side)
			fbox(shell, f, -0.1, (w if side in ["S", "N"] else d) + 0.1, k * fh - 0.34, k * fh - 0.10, -0.14, 0.0, STEEL)
	var f := _frame("W")
	for a: float in [1.2, 20.6]:                                    # ducts down the west side
		var p := fp(f, a, 5.2, -0.65)
		var q := fp(f, a, top - 1.4, -0.65)
		shell.tube(p, q, 0.42, 0.42, 14, Kit.C(Kit.METAL, 0.44, 0.36, 0.28), true, true)
		shell.tube(q, fp(f, a, top - 0.9, 0.2), 0.42, 0.42, 14, Kit.C(Kit.METAL, 0.44, 0.36, 0.28), true, true)
		for h: float in [6.0, 10.0, 14.0, 18.0]:
			shell.tube(fp(f, a, h, -0.65), fp(f, a, h + 0.18, -0.65), 0.48, 0.48, 14, DARK, true, true)
		shell.tube(p - Vector3(0, 1.6, 0), p, 0.16, 0.42, 14, Kit.C(Kit.METAL, 0.44, 0.36, 0.28), true, false)
		shell.tube(p - Vector3(0, 5.2, 0), p - Vector3(0, 1.6, 0), 0.06, 0.06, 6, DARK, false, false)
		sol.cbox(fp(f, a, (5.2 + top) * 0.5, -0.65), Vector3(0.8, top - 5.2, 0.8), 0.0, "metal")
