extends "res://scripts/line/site_props.gd"
## What stands about in Gorilla Country (level 5): the fortress's three walls with their firing steps, the old fort's round
## towers, where every tree with a solid trunk grows, the river's jetty, pontoon and log bridge, fallen logs, the gorillas'
## nests, and the camps' things. (Gates and weak walls are nodes of their own: place_gorilla.gd.)
##   plan "walks": [{"ring", "at", "len", "to": 1 / -1 (which end the steps are, going round from the east by the north), "mg"}]
##   plan "wall_stairs": [[angle, 1 / -1], ...]      steps up to the walk on the old fort's wall
##   plan "turrets": [[angle, radius], ...]          round towers on its outside
##   plan "logs": [[x, y, turned, radius], ...]      fallen trees; "log_bridge": [[x, y], [x, y], radius, height of its middle]
##   plan "wood": {giants, tall, thin, palms}        how many of each are tried for

const Walls := preload("res://scripts/line/place_gorilla_walls.gd")
const Plants := preload("res://scripts/line/place_gorilla_plants.gd")
const Airfield := preload("res://scripts/line/place_airfield_house.gd")
const STEEL := Airfield.STEEL
const POLE := Airfield.POLE
const TOP3 := 5.0                          # the walk on the old fort's wall, above the yard
const BARK := Color(0.33, 0.27, 0.19, 2 / 255.0)

var plants := {}                           # kind -> Array[Transform3D]
var bunches: Array = []                    # [where the bunch hangs, where you stand under it]
var keep_soft: Array = []                  # [x, y, r]: no ferns here
var steps_mg: Array = []                   # [position, look]: machine guns on the walls
var loops := {}                            # ring -> PackedVector2Array
var open := {}                             # ring -> [[s, half], ...]
var fort_mid := Vector3.ZERO


func parts() -> Array:
	return [_lanes, _rings, _old_fort, _walks, _river_things, _logs, sandbag_walls, things, _trees, _bananas, _nests, _lianas, edges]


func thing(kind: String, x: float, y: float, yaw: float) -> void:
	match kind:
		"crates_big": _crates_big(x, y, yaw)
		"drumstack": _drumstack(x, y)
		"campfire": _campfire(x, y)
		"tyres": _tyres(x, y)
		"planks": _planks(x, y, yaw)
		"coils": _coils(x, y)
		"skiff": _skiff(x, y, yaw)
		"stump": _stump(x, y)
		"woodpile": _woodpile(x, y, yaw)
		"hay": _hay(x, y, yaw)
		"target": _target(x, y, yaw)
		"washing": _washing(x, y, yaw)
		"pole": _pole(x, y)
		_: super.thing(kind, x, y, yaw)


func _xf(x: float, y: float, yaw: float, h: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), W(x, y, g.ground(x, y) + h))


# ================================================================ kept clear
## The ground the gorillas charge over, the way through every weak place, the gates and the clearing.
func _lanes() -> void:
	fort_mid = W(plan["fort"]["at"][0], plan["fort"]["at"][1], 0)
	for ring in [1, 2, 3]:
		loops[ring] = Walls.loop(ring, plan["fort"])
		open[ring] = []
	for e: Dictionary in plan["weak"]:
		var ring := int(e["ring"])
		var s := Walls.near_s(loops[ring], Vector2(e["at"][0], e["at"][1]))
		(open[ring] as Array).append([s, 2.5])
		var p := Walls.at_s(loops[ring], s)
		var d := (Walls.at_s(loops[ring], s + 2.5) - Walls.at_s(loops[ring], s - 2.5)).normalized()
		var out := Vector2(d.y, -d.x)
		for q in range(-3, 9):
			for a: float in [-1.6, 0.0, 1.6]:
				var c := p + out * (q * 1.6 + 0.6) + d * a
				take(c.x, c.y, 0.75)
	for e: Array in plan["gates"]:
		var ring := int(e[1])
		(open[ring] as Array).append([Walls.near_s(loops[ring], Vector2(e[2], e[3])), float(e[4]) * 0.5])
		take(e[2], e[3], 3.4)
	for e: Array in plan.get("trails", []):
		for k in range(3, e.size()):
			var a := Vector2(e[k - 1][0], e[k - 1][1])
			var b := Vector2(e[k][0], e[k][1])
			for q in int(a.distance_to(b) / 1.4) + 1:
				var c := a.lerp(b, q * 1.4 / a.distance_to(b))
				take(c.x, c.y, 0.25)


## Metres from the fort's middle, its direction outwards.
func _out(p: Vector2) -> Vector3:
	var c := Vector2(plan["fort"]["at"][0], plan["fort"]["at"][1])
	var d := (p - c).normalized()
	return Vector3(d.x, 0, -d.y)


## A piece of a ring: [a, b (world, on the ground), outwards, metres, middle (plan)]
func _span(ring: int, s0: float, s1: float) -> Array:
	var a := Walls.at_s(loops[ring], s0)
	var b := Walls.at_s(loops[ring], s1)
	var d := (b - a).normalized()
	return [W(a.x, a.y, g.nature(a.x, a.y)), W(b.x, b.y, g.nature(b.x, b.y)), Vector3(d.y, 0, d.x), a.distance_to(b), (a + b) * 0.5]


func _wall_box(e: Array, h0: float, h1: float, thick: float, surf: String, shift: float = 0.0) -> void:
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	var m := (a + b) * 0.5 + (e[2] as Vector3) * shift
	sol.cbox(Vector3(m.x, (a.y + b.y) * 0.5 + (h0 + h1) * 0.5, m.z), Vector3(thick, h1 - h0, float(e[3]) + thick * 0.35), atan2(b.x - a.x, b.z - a.z), surf)


# ================================================================ the outer two walls
func _rings() -> void:
	for ring in [1, 2]:
		var k := 0
		for st: Array in Walls.stretches(loops[ring], open[ring]):
			var n := maxi(1, roundi((float(st[1]) - float(st[0])) / 2.9))
			for q in n:
				var e := _span(ring, lerpf(st[0], st[1], float(q) / n), lerpf(st[0], st[1], float(q + 1) / n))
				var m: Vector2 = e[4]
				var big_ := geo(m.x, m.y)
				var near := geo(m.x, m.y, true)
				if ring == 1:
					Walls.palisade(big_, near, e[0], e[1], e[2], rng)
					if k % 4 == 2:                                  # props against it, a few stones at its foot
						var p: Vector3 = ((e[0] as Vector3) + (e[1] as Vector3)) * 0.5
						big_.tube(p - (e[2] as Vector3) * 1.7 - Vector3(0, 0.2, 0), p - (e[2] as Vector3) * 0.2 + Vector3(0, 2.7, 0), 0.10, 0.09, 6, Walls.LOG2, true, true)
					if k % 5 == 3:
						Walls.sheet(big_, ((e[0] as Vector3) + (e[1] as Vector3)) * 0.5 + (e[2] as Vector3) * 0.24 + Vector3(0, rng.randf_range(1.2, 2.6), 0), ((e[1] as Vector3) - (e[0] as Vector3)).normalized(), e[2], rng.randf_range(1.2, 2.2), rng.randf_range(1.1, 1.8), rng.randf_range(-0.10, 0.10), Walls._shade(Walls.TIN, rng.randf_range(0.75, 1.2)))
					_wall_box(e, -0.8, 4.65, 0.42, "wood")
				else:
					Walls.mended(big_, near, e[0], e[1], e[2], rng, k)
					_wall_box(e, -0.8, 4.2, 0.85, "stone")
				k += 1
			for s: float in [st[0], st[1]]:                         # a post at every opening
				var p := Walls.at_s(loops[ring], s)
				var c := W(p.x, p.y, g.nature(p.x, p.y))
				if ring == 1:
					Walls.log_up(geo(p.x, p.y), c, 5.4, 0.27, Vector3.ZERO, Walls.LOG2, 0.0)
				else:
					var d := _out(p)
					geo(p.x, p.y).obox(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), c + Vector3(0, 2.1, 0)), Vector3(0.7, 5.0, 1.15), Walls.BLOCK, 1)


# ================================================================ the old fort
func _old_fort() -> void:
	var yard: float = plan["fort"]["h"][2]
	var weak := []
	for e: Dictionary in plan["weak"]:
		if int(e["ring"]) == 3:
			weak.append(Walls.near_s(loops[3], Vector2(e["at"][0], e["at"][1])))
	var gate := Walls.near_s(loops[3], Vector2(plan["gates"][2][2], plan["gates"][2][3]))
	var t: float = float(Walls.THICK[3]) * 0.5
	var ln := Walls.length(loops[3])
	var k := 0
	for st: Array in Walls.stretches(loops[3], open[3]):
		var n := maxi(1, roundi((float(st[1]) - float(st[0])) / 2.6))
		for q in n:
			var e := _span(3, lerpf(st[0], st[1], float(q) / n), lerpf(st[0], st[1], float(q + 1) / n))
			_fort_piece(e, yard, t, k)
			k += 1
		for s in 2:                                                  # its ends at the openings
			var p := Walls.at_s(loops[3], st[s])
			var d2 := (Walls.at_s(loops[3], float(st[s]) + 0.5) - Walls.at_s(loops[3], float(st[s]) - 0.5)).normalized() * (-1.0 if s == 0 else 1.0)
			var o := _out(p)
			var c := W(p.x, p.y, yard)
			geo(p.x, p.y).face(c + o * t + Vector3(0, TOP3, 0), c - o * t + Vector3(0, TOP3, 0), c - o * t - Vector3(0, 0.44, 0), c + o * (t + 0.35) - Vector3(0, 2.2, 0), Walls.BLOCK, Vector3(d2.x, 0, -d2.y))
			for w: float in weak:                                    # nobody walks off the wall where it's going to fall
				var gap := absf(fposmod(float(st[s]) - w + ln * 0.5, ln) - ln * 0.5)
				if gap < 3.2:
					var pi := p - d2 * 0.18
					geo(p.x, p.y).obox(Transform3D(Basis(Vector3.UP, atan2(o.x, o.z)), W(pi.x, pi.y, yard + TOP3 + 0.52)), Vector3(0.36, 1.05, t * 2.0), Walls.OLD, 1)
					sol.cbox(W(pi.x, pi.y, yard + TOP3 + 0.52), Vector3(0.36, 1.05, t * 2.0), atan2(o.x, o.z), "stone")
	# a bridge of beams over the gate, so the walk goes on
	var g0 := Walls.at_s(loops[3], gate - 3.0)
	var g1 := Walls.at_s(loops[3], gate + 3.0)
	var a := W(g0.x, g0.y, yard + TOP3)
	var b := W(g1.x, g1.y, yard + TOP3)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	var m := geo(g0.x, g0.y)
	var bs := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	m.obox(Transform3D(bs, (a + b) * 0.5 - Vector3(0, 0.06, 0)), Vector3(2.5, 0.12, a.distance_to(b)), Walls.PLANK, 0)
	for x: float in [-1.05, 0.0, 1.05]:
		m.obox(Transform3D(bs, (a + b) * 0.5 + side * x - Vector3(0, 0.27, 0)), Vector3(0.26, 0.30, a.distance_to(b)), Walls.LOG2, 0)
	sol.cbox((a + b) * 0.5 - Vector3(0, 0.15, 0), Vector3(2.6, 0.30, a.distance_to(b)), atan2(dir.x, dir.z), "wood")
	for s: float in [-1.0, 1.0]:
		for hh: float in [0.55, 1.05]:
			m.tube(a + side * s * 1.2 + Vector3(0, hh, 0), b + side * s * 1.2 + Vector3(0, hh, 0), 0.05, 0.05, 6, Walls.LOG, true, true)
		for q in 5:
			var p := a.lerp(b, q / 4.0) + side * s * 1.2
			m.tube(p, p + Vector3(0, 1.12, 0), 0.06, 0.055, 6, Walls.LOG2)
		sol.cbox((a + b) * 0.5 + side * s * 1.2 + Vector3(0, 0.55, 0), Vector3(0.12, 1.1, a.distance_to(b)), atan2(dir.x, dir.z), "wood")
	for e: Array in plan.get("wall_stairs", []):
		_wall_stairs(deg_to_rad(float(e[0])), float(e[1]), yard)
	for e: Array in plan.get("turrets", []):
		_turret(deg_to_rad(float(e[0])), float(e[1]), yard)
	for e: Array in plan.get("wall_guns", []):
		var p := _ring3(deg_to_rad(float(e[0])), 0.35)
		var to := W(e[1][0], e[1][1], 0) - W(p.x, p.y, 0)
		steps_mg.append([W(p.x, p.y, yard + TOP3), Vector3(to.x, 0, to.z).normalized(), "the courtyard"])


## A spot on the old fort's wall: its angle, and how far out from the middle of the wall.
func _ring3(a: float, out: float) -> Vector2:
	var c := Vector2(plan["fort"]["at"][0], plan["fort"]["at"][1])
	return c + Vector2.from_angle(a) * (float(plan["fort"]["rings"][1]) - float(Walls.THICK[3]) * 0.5 + out)


func _fort_piece(e: Array, yard: float, t: float, k: int) -> void:
	var m2: Vector2 = e[4]
	var a := W(g.px((e[0] as Vector3).x), g.py((e[0] as Vector3).z), yard)
	var b := W(g.px((e[1] as Vector3).x), g.py((e[1] as Vector3).z), yard)
	var out := _out(m2)
	var oa := _out(Vector2(g.px(a.x), g.py(a.z)))
	var ob := _out(Vector2(g.px(b.x), g.py(b.z)))
	var m := geo(m2.x, m2.y)
	var col := Walls._shade(Walls.BLOCK if k % 7 < 5 else Walls.OLD, rng.randf_range(0.90, 1.06))
	var up := Vector3(0, TOP3, 0)
	var lo := Vector3(0, -2.2, 0)
	m.face(a + oa * t + up, b + ob * t + up, b + ob * (t + 0.35) + lo, a + oa * (t + 0.35) + lo, col, out)
	m.face(a - oa * t + up, b - ob * t + up, b - ob * t + lo * 0.2, a - oa * t + lo * 0.2, col, -out)
	m.face(a + oa * t + up, b + ob * t + up, b - ob * t + up, a - oa * t + up, Color(0.44, 0.42, 0.35, 21 / 255.0), Vector3.UP)
	m.face(a + oa * (t + 0.12) + up * 0.93, b + ob * (t + 0.12) + up * 0.93, b + ob * (t + 0.12) + up * 0.88, a + oa * (t + 0.12) + up * 0.88, Walls._shade(col, 1.1), out)      # a course that sticks out
	m.face(a + oa * (t + 0.12) + up * 0.93, b + ob * (t + 0.12) + up * 0.93, b + ob * t + up * 0.93, a + oa * t + up * 0.93, Walls._shade(col, 1.15), Vector3.UP)
	# the parapet: teeth of stone, some gone and mended with logs or sandbags
	var dir := (b - a).normalized()
	var ln := a.distance_to(b)
	var pa := a + oa * (t - 0.22) + up
	var pb := b + ob * (t - 0.22) + up
	var yaw := atan2(dir.x, dir.z)
	if k % 9 == 4:
		for q in 7:
			Walls.log_up(m, pa.lerp(pb, (q + 0.5) / 7.0), 1.25 + rng.randf_range(-0.1, 0.25), 0.17, Vector3.ZERO, Walls._shade(Walls.LOG, rng.randf_range(0.8, 1.2)), 0.25)
	elif k % 9 == 7:
		Rooms.sandbags(m, Transform3D(Basis(Vector3.UP, yaw - PI * 0.5), (pa + pb) * 0.5), ln, vis)
	else:
		m.obox(Transform3D(Basis(Vector3.UP, yaw), (pa + pb) * 0.5 + Vector3(0, 0.34, 0)), Vector3(0.44, 0.70, ln + 0.06), col, 1)
		for q in 2:
			if (k * 3 + q * 5) % 11 != 0:
				m.obox(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.03, 0.03)), pa.lerp(pb, 0.27 + q * 0.48) + Vector3(0, 0.90, 0)), Vector3(0.44, 0.44, 0.62), Walls._shade(col, rng.randf_range(0.9, 1.15)), 1)
	if k % 3 == 0:                                                   # moss and little ferns in the joints
		var near := geo(m2.x, m2.y, true)
		for q in 16:
			var p := a.lerp(b, vis.randf()) + out * (t + 0.10) + Vector3(0, vis.randf_range(0.4, 4.7), 0)
			House.leaf(near, vis, p, vis.randf_range(0.12, 0.30), Color(0.16, 0.26, 0.08) * vis.randf_range(0.7, 1.4))
	var s := Vector3(t * 2.0, TOP3 + 2.2, ln + 0.35)
	sol.cbox((a + b) * 0.5 + Vector3(0, TOP3 * 0.5 - 1.1, 0), s, yaw, "stone")
	sol.cbox((pa + pb) * 0.5 + Vector3(0, 0.5, 0), Vector3(0.44, 1.0, ln + 0.1), yaw, "stone")
	if k % 2 == 0:
		posts.append({"pos": (a + b) * 0.5 + up + out * (t - 0.95), "look": out, "place": "the courtyard", "floor": 1, "kind": "roof"})
	# a low kerb on the inside, so nobody walks off by accident; you can hop over it
	if k % 2 == 1:
		for q in 3:
			m.obox(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.2, 0.2)), a.lerp(b, 0.2 + q * 0.3) - out * (t - 0.2) + up + Vector3(0, 0.07, 0)), Vector3(0.24, 0.16, rng.randf_range(0.3, 0.55)), Walls._shade(col, 1.1), 1)


## Stone steps along the inside of the old wall. a = the angle of their top, way = which way they go down.
func _wall_stairs(a: float, way: float, yard: float) -> void:
	var r := float(plan["fort"]["rings"][1]) - float(Walls.THICK[3])
	var c := Vector2(plan["fort"]["at"][0], plan["fort"]["at"][1])
	var top := c + Vector2.from_angle(a) * (r - 0.78)
	var out := Vector2.from_angle(a + way * 0.12)
	var along := Vector2(-out.y, out.x) * way
	var ln := TOP3 / 0.66
	var land := top + along * 1.5
	var foot := land + along * ln
	var m := geo(top.x, top.y)
	var side := Vector3(out.x, 0, -out.y)
	var w := 0.78
	var pt := func(p: Vector2, s: float, h: float) -> Vector3: return W(p.x, p.y, h) + side * s
	# the landing at the top, right against the wall
	var pts := PackedVector3Array()
	for e: Array in [[top - along * 0.4, 1.6], [land, 1.6]]:
		for s: float in [-w, float(e[1])]:
			pts.append(pt.call(e[0], s, yard + TOP3))
			pts.append(pt.call(e[0], s, yard - 0.4))
	sol.hull(pts, "stone")
	var t0 := top - along * 0.4
	m.face(pt.call(t0, -w, yard + TOP3), pt.call(land, -w, yard + TOP3), pt.call(land, 1.4, yard + TOP3 + 0.004), pt.call(t0, 1.4, yard + TOP3 + 0.004), Color(0.44, 0.42, 0.35, 21 / 255.0), Vector3.UP)
	m.face(pt.call(t0, -w, yard + TOP3), pt.call(land, -w, yard + TOP3), pt.call(land, -w, yard - 0.4), pt.call(t0, -w, yard - 0.4), Walls.OLD, -side)
	m.face(pt.call(t0, -w, yard + TOP3), pt.call(t0, 1.4, yard + TOP3), pt.call(t0, 1.4, yard - 0.4), pt.call(t0, -w, yard - 0.4), Walls.OLD, W(t0.x, t0.y, 0) - W(land.x, land.y, 0))
	# the flight
	Ground.draw_steps(m, pt.call(land, -w, yard + TOP3), pt.call(land, w + 0.5, yard + TOP3), pt.call(foot, w + 0.5, yard), pt.call(foot, -w, yard), Color(0.55, 0.50, 0.41, 5 / 255.0), 0.18, Color(0.62, 0.57, 0.47, 5 / 255.0), 0.2)
	m.face(pt.call(land, -w, yard + TOP3), pt.call(foot, -w, yard), pt.call(foot, -w, yard - 0.3), pt.call(land, -w, yard - 0.3), Walls.OLD, -side)
	pts = PackedVector3Array()
	for s: float in [-w, w + 0.5]:
		pts.append(pt.call(land, s, yard + TOP3))
		pts.append(pt.call(land, s, yard - 0.4))
		pts.append(pt.call(foot, s, yard))
		pts.append(pt.call(foot, s, yard - 0.4))
	sol.hull(pts, "stone")
	for e: Array in [[top, TOP3 - 0.4], [land + along * ln * 0.10, 3.4], [land + along * ln * 0.36, 2.2]]:      # (it's solid all through: nobody plans a walk inside it)
		var c2: Vector2 = e[0]
		sol.cbox(W(c2.x, c2.y, yard + float(e[1]) * 0.5) + side * 0.1, Vector3(1.4, e[1], 1.6), atan2(along.x, -along.y), "stone")
	for q in 7:
		var p := top.lerp(foot + along * 0.8, q / 6.0)
		take(p.x, p.y, 0.8)


## A round tower on the outside of the old wall, higher than it, with a pointed tin hat.
func _turret(a: float, r: float, yard: float) -> void:
	var p := _ring3(a, float(Walls.THICK[3]) * 0.5 + r * 0.45)
	var c := W(p.x, p.y, yard)
	var m := geo(p.x, p.y)
	var h := TOP3 + 2.7
	Walls.drum(m, c, -2.4, h * 0.86, r * 1.10, r, 16, Walls.BLOCK)
	m.tube(c + Vector3(0, h * 0.86, 0), c + Vector3(0, h * 0.90, 0), r * 1.09, r * 1.09, 20, Color(0.50, 0.48, 0.41, 5 / 255.0), true, true)
	Walls.drum(m, c, h * 0.90, h, r * 0.98, r * 0.98, 16, Walls.OLD, true)
	for q in 10:                                                    # posts under the hat, and dark between them
		var d := Vector3(cos(q * TAU / 10.0), 0, sin(q * TAU / 10.0))
		m.tube(c + d * r * 0.88 + Vector3(0, h, 0), c + d * r * 0.88 + Vector3(0, h + 1.35, 0), 0.10, 0.09, 6, Walls.LOG2)
	m.tube(c + Vector3(0, h, 0), c + Vector3(0, h + 1.3, 0), r * 0.55, r * 0.55, 12, Walls.DARK, false, false)
	var tin := Walls._shade(Walls.TIN, rng.randf_range(0.85, 1.15))
	var sides := 22
	for q in sides:
		var a0 := q * TAU / sides
		var a1 := (q + 1) * TAU / sides
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var top := c + Vector3(0, h + 1.3 + r * 0.95, 0)
		var lo0 := c + d0 * r * 1.30 + Vector3(0, h + 1.15 + (0.05 if q % 2 else 0.0), 0)
		var lo1 := c + d1 * r * 1.30 + Vector3(0, h + 1.15 + (0.0 if q % 2 else 0.05), 0)
		m.tri(lo0, lo1, top, (d0 + d1).normalized() + Vector3.UP, Walls._shade(tin, 0.9 + 0.2 * fposmod(sin(q * 12.9) * 43.7, 1.0)))
		m.tri(lo0, lo1, top - Vector3(0, 0.1, 0), Vector3.DOWN - (d0 + d1), Walls._shade(tin, 0.5))
	for q in 3:                                                     # arrow slits
		var d := (_out(p) as Vector3).rotated(Vector3.UP, (q - 1) * 0.9)
		m.obox(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), c + d * r * 1.03 + Vector3(0, 2.6, 0)), Vector3(0.16, 1.1, 0.14), Walls.DARK, 0)
	for q in 3:
		sol.cbox(c + Vector3(0, h * 0.5 - 1.0, 0), Vector3(r * 1.93, h + 2.0, r * 0.95), q * PI / 3.0, "stone")
	take(p.x, p.y, r)


# ================================================================ firing steps
## A wooden walk behind the wall, chest high to its top, with steps at one end.
func _walks() -> void:
	for e: Dictionary in plan["walks"]:
		var ring := int(e["ring"])
		var s := Walls.near_s(loops[ring], Vector2(e["at"][0], e["at"][1]))
		var ln := float(e["len"])
		var to := float(e["to"])
		var p0 := Walls.at_s(loops[ring], s - ln * 0.5 * to)         # the far end, and where the steps begin
		var p1 := Walls.at_s(loops[ring], s + ln * 0.5 * to)
		var along2 := (p1 - p0).normalized()
		var out := _span(ring, s - 0.5, s + 0.5)[2] as Vector3
		var h: float = g.nature((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5) + Walls.STEP_H
		var along := Vector3(along2.x, 0, -along2.y)
		out = Vector3(out.x, 0, out.z).normalized()
		if absf(out.dot(along)) > 0.02:
			out = (out - along * out.dot(along)).normalized()
		var t := float(Walls.THICK[ring]) * 0.5 + (0.0 if ring == 1 else 0.05)
		var mid := W((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, h) - out * (t + Walls.STEP_D * 0.5)
		var m := geo((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)
		var bs := Basis(out, Vector3.UP, out.cross(Vector3.UP))
		var yaw := atan2(along.x, along.z)
		m.obox(Transform3D(bs, mid - Vector3(0, 0.05, 0)), Vector3(Walls.STEP_D, 0.10, ln), Walls.PLANK, 0)
		sol.cbox(mid - Vector3(0, 0.12, 0), Vector3(Walls.STEP_D + 0.1, 0.24, ln), yaw, "wood")
		for q in 4:                                                 # legs and a rail on the inside
			var p := mid + along * lerpf(-ln * 0.48, ln * 0.48, q / 3.0) - out * Walls.STEP_D * 0.45
			var foot: float = g.nature(g.px(p.x), g.py(p.z))
			m.tube(Vector3(p.x, foot - 0.2, p.z), Vector3(p.x, h + 1.0, p.z), 0.09, 0.075, 6, Walls.LOG2, false, true)
			sol.box(p.x - 0.09, foot - 0.2, p.z - 0.09, p.x + 0.09, h - 0.2, p.z + 0.09, "wood")
		for hh: float in [0.5, 0.98]:
			m.tube(mid - along * ln * 0.5 - out * Walls.STEP_D * 0.45 + Vector3(0, hh, 0), mid + along * ln * 0.5 - out * Walls.STEP_D * 0.45 + Vector3(0, hh, 0), 0.045, 0.045, 6, Walls.LOG, true, true)
		walls.append([mid - out * Walls.STEP_D * 0.47 + Vector3(0, 0.55, 0), Vector3(0.1, 1.1, ln), yaw])
		# the steps, along the wall
		var run_ := Walls.STEP_H / 0.68
		var hi := mid + along * ln * 0.5
		var lo := hi + along * run_
		lo.y = g.nature(g.px(lo.x), g.py(lo.z))
		var hw := Walls.STEP_D * 0.5 - 0.05
		Ground.draw_steps(m, hi - out * hw, hi + out * hw, lo + out * hw, lo - out * hw, Walls._shade(Walls.PLANK, 1.1), 0.21, Walls.PLANK, 0.05)
		for sd: float in [-1.0, 1.0]:
			m.tube(hi + out * hw * sd - Vector3(0, 0.12, 0), lo + out * hw * sd - Vector3(0, 0.10, 0), 0.08, 0.08, 6, Walls.LOG2, true, true)
		m.tube(hi - out * hw + Vector3(0, 0.98, 0), lo - out * hw + Vector3(0, 0.95, 0), 0.04, 0.04, 6, Walls.LOG, true, true)
		for q in 4:
			var p := hi.lerp(lo, (q + 0.2) / 3.4) - out * hw
			m.tube(Vector3(p.x, p.y - 0.1, p.z), p + Vector3(0, 0.98, 0), 0.04, 0.04, 5, Walls.LOG2)
		var pts := PackedVector3Array()
		for sd: float in [-hw, hw]:
			pts.append(hi + out * sd)                              # (it runs on into the ground: no edge to catch a foot on a slope)
			pts.append(lo + out * sd + along * 0.45 - Vector3(0, 0.45 * (hi.y - lo.y) / run_, 0))
			pts.append(Vector3(hi.x, lo.y - 0.5, hi.z) + out * sd)
			pts.append(lo + out * sd + along * 0.45 - Vector3(0, 0.5, 0))
		sol.hull(pts, "wood")
		# earth heaped against both sides of its foot: people also come at it from the side, and a hand's height would stop them
		var climb := (hi.y - lo.y) / run_
		var toe := PackedVector3Array()
		for sd: float in [-1.0, 1.0]:
			toe.append(lo - along * 0.75 + out * hw * sd + Vector3(0, 0.75 * climb - 0.01, 0))
			toe.append(lo + along * 0.45 + out * hw * sd - Vector3(0, 0.45 * climb + 0.01, 0))
			for far: float in [-0.75, 0.45]:
				var q := lo + along * far + out * (hw + 0.62) * sd
				q.y = g.nature(g.px(q.x), g.py(q.z)) - 0.08
				toe.append(q)
				toe.append(q - Vector3(0, 0.4, 0))
			var k := toe.size() - 6
			m.face(toe[k], toe[k + 2], toe[k + 4], toe[k + 1], Kit.C(Kit.DIRT, 0.42, 0.34, 0.24), Vector3.UP + out * sd)
			m.tri(toe[k], toe[k + 2], toe[k + 2] + out * -0.62 * sd, -along, Kit.C(Kit.DIRT, 0.42, 0.34, 0.24))
		sol.hull(toe, "gravel")
		var where := "the outer ring" if ring == 1 else "the middle ring"
		var np := int(ln / 1.9)
		for q in np:
			posts.append({"pos": mid + along * ((q + 0.5) / np - 0.5) * (ln - 0.6) + out * (Walls.STEP_D * 0.5 - 0.50), "look": out, "place": where, "floor": 1, "kind": "roof"})
		if e.has("mg"):
			var at_ := mid - along * (ln * 0.5 - 1.0) + out * (Walls.STEP_D * 0.5 - 0.55)
			var look := W(e["mg"][0], e["mg"][1], 0) - at_
			steps_mg.append([at_, Vector3(look.x, 0, look.z).normalized(), where])
		for q in 8:
			var p := (mid - along * ln * 0.5).lerp(lo + along * 0.8, q / 7.0)
			take(g.px(p.x), g.py(p.z), 1.0)


# ================================================================ on the river
func _river_things() -> void:
	var deck := Kit.C(Kit.BOARDS, 0.42, 0.35, 0.26)
	# the jetty: old boards, half of them gone at its end
	var j: Array = plan["decks"][0]
	var x0 := float(j[0])
	var y0 := float(j[1])
	var x1 := x0 + float(j[2])
	var y1 := y0 + float(j[3])
	var h := float(j[4])
	place = "the landing"
	var x := x0
	while x < x1:
		var gone := x < x0 + 1.7 and rng.randf() < 0.30
		if not gone:
			bx(x, y0 + (rng.randf_range(0.0, 0.8) if x < x0 + 1.2 else rng.randf_range(-0.12, 0.05)), h - 0.07, x + 0.26, y1 + rng.randf_range(-0.05, 0.12), h + rng.randf_range(-0.012, 0.0), Walls._shade(deck, rng.randf_range(0.75, 1.2)))
		x += 0.285
	solid(x0, y0, h - 0.3, x1, y1, h, "wood")
	var m := geo(x0, y0)
	for k in 5:
		for s: float in [y0 + 0.12, y1 - 0.12]:
			var px_ := lerpf(x0 + 0.15, x1 - 0.4, k / 4.0)
			var tall := h + rng.randf_range(0.35, 0.95) if k < 3 else h - 0.05
			m.tube(W(px_, s, -2.6), W(px_ + rng.randf_range(-0.08, 0.08), s, tall), 0.13, 0.11, 8, Walls.LOG2, false, true)
	for s: float in [y0 + 0.2, y1 - 0.2]:
		m.tube(W(x0 + 0.1, s, h - 0.17), W(x1, s, h - 0.17), 0.09, 0.09, 6, Walls.LOG2, true, true)
	for q in 7:                                                     # what has fallen off it lies in the water
		m.obox(Transform3D(Basis(Vector3.UP, rng.randf() * 3.0) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.12, 0.12)), W(x0 - rng.randf_range(0.2, 1.9), rng.randf_range(y0 - 0.6, y1 + 0.8), 0.02)), Vector3(0.24, 0.06, rng.randf_range(1.0, 2.2)), deck, 0)
	m.tube(W(x0 - 1.4, y0 - 0.3, -2.4), W(x0 - 1.1, y0 - 0.2, 0.7), 0.13, 0.10, 8, Walls.LOG2, false, true)
	# the pontoon: boards on floating drums
	var p: Array = plan["decks"][1]
	x0 = float(p[0])
	y0 = float(p[1])
	x1 = x0 + float(p[2])
	y1 = y0 + float(p[3])
	h = float(p[4])
	place = "the river bank"
	var y := y0
	m = geo(x0, y0)
	while y < y1 - 0.05:
		bx(x0, y, h - 0.08, x1 + rng.randf_range(-0.12, 0.12), y + 0.31, h + rng.randf_range(-0.012, 0.0), Walls._shade(deck, rng.randf_range(0.78, 1.15)))
		y += 0.335
	solid(x0, y0, h - 0.4, x1, y1, h, "wood")
	for k in 7:
		var yy := lerpf(y0 + 0.9, y1 - 0.9, k / 6.0)
		for xx: float in [x1 - 0.55, x1 - 2.6]:
			var col := [Kit.C(Kit.METAL, 0.12, 0.22, 0.30), Kit.C(Kit.METAL, 0.40, 0.14, 0.08), Kit.C(Kit.METAL, 0.23, 0.27, 0.18)][(k + int(xx)) % 3] as Color
			m.tube(W(xx, yy - 0.44, 0.12), W(xx, yy + 0.44, 0.12), 0.30, 0.30, 12, col, true, true)
	for e: Vector2 in [Vector2(x1 - 0.1, y0 + 0.1), Vector2(x1 - 0.1, y1 - 0.1), Vector2(x1 - 0.1, (y0 + y1) * 0.5)]:
		m.tube(W(e.x, e.y, -2.5), W(e.x, e.y, h + 0.95), 0.10, 0.08, 7, Walls.LOG2, false, true)
	for s: Array in [[y0 + 0.1, (y0 + y1) * 0.5], [(y0 + y1) * 0.5, y1 - 0.1]]:
		m.tube(W(x1 - 0.1, s[0], h + 0.8), W(x1 - 0.1, s[1], h + 0.8), 0.03, 0.03, 5, Walls.ROPE, true, true)
	# the log bridge: a giant that fell across the river
	var e: Array = plan["log_bridge"]
	var a := W(e[0][0], e[0][1], float(e[3]) - 0.02)
	var b := W(e[1][0], e[1][1], float(e[3]) - 0.10)
	var r := float(e[2])
	var d := (b - a).normalized()
	var n := 9
	for k in n:
		var q0 := a.lerp(b, float(k) / n)
		var q1 := a.lerp(b, float(k + 1) / n)
		geo(g.px(q0.x), g.py(q0.z)).tube(q0, q1, r * lerpf(1.0, 0.86, float(k) / n), r * lerpf(1.0, 0.86, float(k + 1) / n), 13, BARK, k == 0, k == n - 1)
	var top := r * 0.93
	for k in 28:                                                    # flattened on top, with cleats to walk on
		var c := a.lerp(b, (k + 0.5) / 28.0) + Vector3(0, top - 0.02, 0)
		geo(g.px(c.x), g.py(c.z)).obox(Transform3D(Basis(d.cross(Vector3.UP), Vector3.UP, d.cross(Vector3.UP).cross(Vector3.UP)), c), Vector3(1.45, 0.06, a.distance_to(b) / 28.0 + 0.01), Walls._shade(deck, rng.randf_range(0.8, 1.1)), 1)
		if k % 2 == 0:
			geo(g.px(c.x), g.py(c.z), true).obox(Transform3D(Basis(d.cross(Vector3.UP), Vector3.UP, d.cross(Vector3.UP).cross(Vector3.UP)), c + Vector3(0, 0.035, 0)), Vector3(1.3, 0.035, 0.09), Walls.LOG2, 1)
	sol.cbox((a + b) * 0.5 + Vector3(0, top - 0.42, 0), Vector3(1.75, 0.86, a.distance_to(b)), atan2(d.x, d.z), "wood")
	for s: float in [-1.0, 1.0]:
		var sd := d.cross(Vector3.UP) * s * 1.0
		walls.append([(a + b) * 0.5 + sd + Vector3(0, 1.8, 0), Vector3(0.12, 3.4, a.distance_to(b) - 2.6), atan2(d.x, d.z)])
		var end := a if s < 0.0 else b                             # earth heaped against both ends
		var o := -d if s < 0.0 else d
		var gr: float = g.nature(g.px((end + o * 1.6).x), g.py((end + o * 1.6).z))
		var foot := func(v: Vector3) -> Vector3: return Vector3(v.x, g.nature(g.px(v.x), g.py(v.z)) - 0.07, v.z)
		var side := d.cross(Vector3.UP) * 1.1
		var hi := end.y + top + 0.01
		var pts := PackedVector3Array([Vector3(end.x, hi, end.z) + side - o * 0.3, Vector3(end.x, hi, end.z) - side - o * 0.3, foot.call(end + side + o * 2.8), foot.call(end - side + o * 2.8),
			Vector3(end.x, gr - 0.6, end.z) + side - o * 0.3, Vector3(end.x, gr - 0.6, end.z) - side - o * 0.3])
		sol.hull(pts, "gravel")
		geo(g.px(end.x), g.py(end.z)).face(pts[0], pts[1], pts[3], pts[2], Kit.C(Kit.DIRT, 0.36, 0.29, 0.20), Vector3.UP)
		for q in 2:
			geo(g.px(end.x), g.py(end.z)).tri(pts[q], pts[2 + q], pts[4 + q], side * (1.0 if q == 0 else -1.0), Kit.C(Kit.DIRT, 0.36, 0.29, 0.20))
	for k in 11:                                                    # its torn-up roots
		var an := k * TAU / 11.0
		var dr := (Vector3.UP * sin(an) + d.cross(Vector3.UP) * cos(an)) * rng.randf_range(1.1, 2.1) - d * rng.randf_range(0.1, 0.9)
		if dr.y > -0.6:
			geo(e[0][0], e[0][1]).tube(a + dr * 0.3, a + dr, 0.16, 0.04, 6, BARK, false, true)


# ================================================================ fallen trees
func _logs() -> void:
	for e: Array in plan.get("logs", []):
		var a := deg_to_rad(float(e[2]))
		var r := float(e[3])
		var ln := rng.randf_range(5.0, 8.4)
		var d2 := Vector2(sin(a), cos(a))
		var c := Vector2(e[0], e[1])
		var ok := true
		for q in 5:                                                 # it gives way to what's already there
			var p := c + d2 * (q - 2) * ln * 0.24
			ok = ok and clear_of(p.x, p.y, r - 0.5)
		if not ok:
			continue
		var p0 := c - d2 * ln * 0.5
		var p1 := c + d2 * ln * 0.5
		var w0 := W(p0.x, p0.y, g.nature(p0.x, p0.y) + r * 0.62)
		var w1 := W(p1.x, p1.y, g.nature(p1.x, p1.y) + r * 0.62)
		place = g.place_at(c.x, c.y)
		var m := geo(c.x, c.y)
		m.tube(w0, w1, r, r * 0.84, 11, BARK, true, true)
		var dir := (w1 - w0).normalized()
		for q in 3:                                                 # broken branches, moss, little plants on top
			var b := w0.lerp(w1, rng.randf_range(0.2, 0.9))
			var o := (dir.cross(Vector3.UP) * rng.randf_range(-1, 1) + Vector3.UP * rng.randf_range(0.2, 0.9)).normalized()
			m.tube(b, b + o * (r + rng.randf_range(0.3, 0.9)), 0.09, 0.04, 6, BARK, false, true)
		var near := geo(c.x, c.y, true)
		for q in 40:
			var o := (dir.cross(Vector3.UP) * vis.randf_range(-0.9, 0.9) + Vector3.UP).normalized()
			House.leaf(near, vis, w0.lerp(w1, vis.randf()) + o * r * 0.98, vis.randf_range(0.08, 0.24), Color(0.20, 0.30, 0.08) * vis.randf_range(0.6, 1.4))
		var yaw := atan2(dir.x, dir.z)
		sol.cbox((w0 + w1) * 0.5 - Vector3(0, 0.12, 0), Vector3(r * 1.62, r * 1.70, ln), yaw, "wood")
		cover_boxes.append([W(c.x, c.y, g.nature(c.x, c.y)), Vector3(r * 1.9, maxf(r * 1.42, 0.72), ln), yaw, place])
		for q in 5:
			var p := c + d2 * (q - 2) * ln * 0.24
			take(p.x, p.y, r)
			keep_soft.append([p.x, p.y, r + 0.2])


# ================================================================ trees
func _put(kind: String, x: float, y: float, s: float, turn: float, sink: float = 0.0) -> void:
	if not plants.has(kind):
		plants[kind] = []
	plants[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(s, s, s)), W(x, y, g.nature(x, y) - sink)))


func _trees() -> void:
	var want: Dictionary = plan["wood"]
	var spots := []                                                 # [x, y, r] of what's planted, for spacing
	# the giants a tree house leans on
	for b: Array in plan["buildings"]:
		if str(b[0]).begins_with("Tree House"):
			var x := float(b[1]) + float(b[3]) * 0.5
			var y := float(b[2]) + (float(b[4]) + 1.35 if str(b[7]["stairs"][1]) == "s" else -1.35)
			_giant(3, x, y, 1.0, rng.randf() * TAU)
			spots.append([x, y, 7.0])
	for e: Array in plan.get("yard_trees", []):                     # a little green inside the fortress
		if clear_of(e[1], e[2], 0.3):
			var r: float = Plants.TRUNK[e[0]]
			var h: float = g.nature(e[1], e[2])
			_put(e[0], e[1], e[2], rng.randf_range(0.75, 0.95), rng.randf() * TAU)
			solid(float(e[1]) - r, float(e[2]) - r, h - 0.4, float(e[1]) + r, float(e[2]) + r, h + 2.0, "wood")
			take(e[1], e[2], r)
	for e: Array in plan.get("great_trees", []):                    # and the ones beside the paths
		if not clear_of(e[0], e[1], 0.6):
			push_warning("no room for the great tree at %s" % str(e))
			continue
		_giant(int(e[2]), e[0], e[1], 1.0, deg_to_rad(float(e[3])))
		spots.append([float(e[0]), float(e[1]), 7.0])
	var n := 0
	for q in 5200:                                                  # the other giants, far enough from each other
		if n >= int(want["giants"]):
			break
		var x := rng.randf_range(9.0, float(plan["size"][0]) - 7.0)
		var y := rng.randf_range(9.0, float(plan["size"][1]) - 9.0)
		var v := rng.randi() % 3
		if not _wild(x, y, 0.80, 2.2) or not _far_from(spots, x, y, 7.6) or not clear_of(x, y, 1.6):
			continue
		_giant(v, x, y, rng.randf_range(0.88, 1.08), rng.randf() * TAU)
		spots.append([x, y, 7.6])
		n += 1
	for e: Array in [["tall", int(want["tall"]), 2.8, 0.60], ["thin", int(want["thin"]), 1.5, 0.45], ["raffia", int(want["palms"]), 1.8, 0.5], ["palm", int(want["palms"]) / 3, 2.4, 0.4]]:
		n = 0
		for q in int(e[1]) * 26:
			if n >= int(e[1]):
				break
			var x := rng.randf_range(6.0, float(plan["size"][0]) - 6.0)
			var y := rng.randf_range(6.0, float(plan["size"][1]) - 6.0)
			if not _wild(x, y, e[3], 1.0) or not _far_from(spots, x, y, e[2]) or not clear_of(x, y, 0.35):
				continue
			var kind := str(e[0])
			if kind in ["tall", "thin"] and rng.randf() < 0.45:
				kind += "2"
			var s := rng.randf_range(0.82, 1.18)
			_put(kind, x, y, s, rng.randf() * TAU)
			var r: float = float(Plants.TRUNK[kind]) * s
			var h: float = g.nature(x, y)
			solid(x - r, y - r, h - 0.4, x + r, y + r, h + (2.0 if kind == "raffia" else 7.0), "wood")
			take(x, y, r)
			spots.append([x, y, e[2]])
			n += 1
	# round the map, where nobody goes: nothing solid
	for q in 1000:
		var x := rng.randf_range(-62.0, float(plan["size"][0]) + 62.0)
		var y := rng.randf_range(-62.0, float(plan["size"][1]) + 62.0)
		var inside := x > 1.0 and y > 1.0 and x < float(plan["size"][0]) - 1.0 and y < float(plan["size"][1]) - 1.0
		if inside or g.nature(x, y) < 1.0 or not _far_from(spots, x, y, 3.8):
			continue
		var near := maxf(maxf(-x, x - float(plan["size"][0])), maxf(-y, y - float(plan["size"][1]))) < 22.0
		var kind: String = ["giant0", "tall", "tall2", "giant1", "tall", "tall2", "giant2"][rng.randi() % 7]
		_put(kind, x, y, rng.randf_range(0.85, 1.15), rng.randf() * TAU)
		spots.append([x, y, 7.4 if kind.begins_with("giant") else 3.6])
		if near and rng.randf() < 0.8:
			_put(["raffia", "thin", "thin2"][rng.randi() % 3], x + rng.randf_range(-4, 4), y + rng.randf_range(-4, 4), rng.randf_range(0.9, 1.3), rng.randf() * TAU)


## Does a tree grow here? thick = how deep in the green it must be, r = metres to the nearest path.
func _wild(x: float, y: float, thick: float, r: float) -> bool:
	if g.nature(x, y) < 0.75 or g.green(x, y) < thick or g.to_wall(x, y) < 13.5:
		return false
	for e: Vector2 in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if g.green(x + e.x, y + e.y) < thick * 0.7:
			return false
	for c: Array in plan["clear"]:
		if Vector2(x - float(c[1]), y - float(c[2])).length() < float(c[3]) + r:
			return false
	return true


func _far_from(list: Array, x: float, y: float, r: float) -> bool:
	for e: Array in list:
		var d := (r + float(e[2])) * 0.5 + 0.6
		if absf(x - float(e[0])) < d and absf(y - float(e[1])) < d and Vector2(x - float(e[0]), y - float(e[1])).length() < d:
			return false
	return true


## A giant with its roots: you can stand behind them, and jump up on their lower ends.
func _giant(v: int, x: float, y: float, s: float, turn: float) -> void:
	_put("giant%d" % v, x, y, s, turn)
	var d: Dictionary = Plants.GIANTS[v]
	var r := float(d["r"]) * s
	var o := W(x, y, g.nature(x, y))
	place = g.place_at(x, y)
	for q in 2:
		sol.cbox(o + Vector3(0, 6.0, 0), Vector3(r * 1.86, 13.0, r * 1.86 * 0.62), turn + q * PI * 0.5, "wood")
	sol.cbox(o + Vector3(0, 6.0, 0), Vector3(r * 1.5, 13.0, r * 1.5), turn + PI * 0.25, "wood")
	take(x, y, r + 0.5)
	keep_soft.append([x, y, r + 0.35])
	var bs := Basis(Vector3.UP, turn)
	for f: Array in d["fins"]:
		var far := float(f[1])
		for part: Array in [[0.10, 0.42], [0.42, 0.93]]:
			var pts := PackedVector3Array()
			for t: float in part:
				var p := bs * (Plants.fin_p(f[0], far, d["r"], t) * s)
				var q2 := bs * (Plants.fin_p(f[0], far, d["r"], t + 0.05) - Plants.fin_p(f[0], far, d["r"], t))
				var side := q2.cross(Vector3.UP).normalized() * 0.17 * s
				var gy: float = g.nature(g.px(o.x + p.x), g.py(o.z + p.z)) - o.y
				for k: float in [-1.0, 1.0]:
					pts.append(o + p + side * k + Vector3(0, Plants.fin_y(f[2], t) * s, 0))
					pts.append(o + p + side * k * 1.5 + Vector3(0, minf(gy, 0.0) - 0.4, 0))
			sol.hull(pts, "wood")
		var a := bs * (Plants.fin_p(f[0], far, d["r"], 0.30) * s)
		var b := bs * (Plants.fin_p(f[0], far, d["r"], 0.74) * s)
		var c := (a + b) * 0.5
		var gy2: float = g.nature(g.px(o.x + c.x), g.py(o.z + c.z))
		cover_boxes.append([Vector3(o.x + c.x, gy2, o.z + c.z), Vector3(0.50 * s, Plants.fin_y(f[2], 0.5) * s, a.distance_to(b)), atan2(b.x - a.x, b.z - a.z), place])
		for t: float in [0.35, 0.6, 0.85]:
			var p := bs * (Plants.fin_p(f[0], far, d["r"], t) * s)
			take(x + p.x, y - p.z, 0.15)
			keep_soft.append([x + p.x, y - p.z, 0.45])


# ================================================================ bananas, nests, lianas
const HANG := 1.95                          # a bunch hangs this high

## Wild bananas, two or three together; on one of them a ripe bunch you can reach.
func _bananas() -> void:
	for e: Array in plan["banana_plants"]:
		var x := float(e[0])
		var y := float(e[1])
		var s := rng.randf_range(0.95, 1.1)
		_put("banana", x, y, s, rng.randf() * TAU)
		keep_soft.append([x, y, 0.9])
		var want := rng.randf() * TAU
		for q in 1 + rng.randi() % 2:
			var a := want + PI + rng.randf_range(-0.9, 0.9)
			var p := Vector2(x, y) + Vector2.from_angle(a) * rng.randf_range(1.3, 2.0)
			_put("banana", p.x, p.y, rng.randf_range(0.6, 0.95), rng.randf() * TAU)
			_put("bigleaf", p.x + rng.randf_range(-0.8, 0.8), p.y + rng.randf_range(-0.8, 0.8), rng.randf_range(0.9, 1.4), rng.randf() * TAU)
		var d := Vector2.from_angle(want)
		var under := Vector2(x, y) + d * 0.95
		take(under.x, under.y, 0.3)
		var h: float = g.nature(under.x, under.y)
		bunches.append([W(x + d.x * 0.46, y + d.y * 0.46, g.nature(x, y) + HANG), W(under.x, under.y, h), Vector3(d.x, 0, -d.y)])
		# the stalk it hangs on
		var top := W(x, y, g.nature(x, y) + 2.55 * s)
		var out := Vector3(d.x, 0, -d.y)
		var m := geo(x, y)
		m.tube(top, top + out * 0.34 + Vector3(0, 0.12, 0), 0.05, 0.045, 6, Kit.C(Kit.LEAF, 0.30, 0.36, 0.14), false, true)
		m.tube(top + out * 0.34 + Vector3(0, 0.12, 0), W(x, y, g.nature(x, y) + HANG + 0.32) + out * 0.46, 0.045, 0.04, 6, Kit.C(Kit.LEAF, 0.30, 0.36, 0.14), false, true)


## The gorillas' nests: rings of bent branches and leaves, pressed flat in the middle. Half-eaten stalks lie about.
func _nests() -> void:
	for p: Array in plan["spots"]["nests"]:
		var h: float = g.nature(p[0], p[1])
		var c := W(p[0], p[1], h)
		var m := geo(p[0], p[1])
		keep_soft.append([p[0], p[1], 1.5])
		_put("nest", p[0], p[1], 1.0, vis.randf() * TAU, 0.02)
		for q in 70:
			var a := vis.randf() * TAU
			var r := sqrt(vis.randf()) * 0.85
			var k := Color(0.36, 0.34, 0.14) * vis.randf_range(0.7, 1.2)
			var bs := Basis(Vector3.UP, vis.randf() * TAU) * Basis(Vector3(1, 0, 0), vis.randf_range(-0.12, 0.12))
			m.obox(Transform3D(bs, c + Vector3(cos(a) * r, 0.03 + vis.randf() * 0.03, sin(a) * r)), Vector3(0.09, 0.012, vis.randf_range(0.3, 0.6)), Kit.CK(Kit.LEAF, k), 1)
		for q in 11:
			var a := q * TAU / 11.0
			var t := Vector3(-sin(a), 0, cos(a))
			var b := c + Vector3(cos(a), 0, sin(a)) * vis.randf_range(0.85, 1.1) + Vector3(0, 0.16, 0)
			m.tube(b - t * 0.42, b + t * 0.42 + Vector3(0, vis.randf_range(-0.05, 0.12), 0), 0.028, 0.02, 5, BARK, true, true)
		for q in 3:                                                 # what's left of breakfast
			var a := vis.randf() * TAU
			var b := c + Vector3(cos(a), 0, sin(a)) * vis.randf_range(1.5, 2.3)
			b.y = g.nature(g.px(b.x), g.py(b.z)) + 0.03
			m.tube(b, b + Vector3(vis.randf_range(-0.4, 0.4), 0.02, vis.randf_range(-0.4, 0.4)), 0.04, 0.03, 6, Kit.C(Kit.LEAF, 0.45, 0.52, 0.22), true, true)


## Lianas from giant to giant, hanging in long bows.
func _lianas() -> void:
	var all := []
	for k in 4:
		all.append_array(plants.get("giant%d" % k, []))
	var made := 0
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Vector3 = (all[i] as Transform3D).origin
			var b: Vector3 = (all[j] as Transform3D).origin
			var d := a.distance_to(b)
			if d > 21.0 or made > 60 or vis.randf() < 0.25 or absf(a.x) > 150.0 or absf(a.z) > 120.0:
				continue
			made += 1
			var ha := vis.randf_range(7.5, 15.0)
			var hb := vis.randf_range(7.5, 15.0)
			var low := vis.randf_range(3.0, 6.0)
			var last := a + Vector3(0, ha, 0)
			var th := vis.randf_range(0.03, 0.075)
			var m := geo(g.px((a.x + b.x) * 0.5), g.py((a.z + b.z) * 0.5))
			var n := 12
			for q in range(1, n + 1):
				var t := float(q) / n
				var p := a.lerp(b, t) + Vector3(0, lerpf(ha, hb, t) - low * 4.0 * t * (1.0 - t), 0)
				m.tube(last, p, th, th, 5, BARK, false, false)
				if q % 3 == 1 and q < n:
					for e in 3:
						House.leaf(m, vis, p + Vector3(vis.randf_range(-0.2, 0.2), -vis.randf_range(0.0, 0.5), vis.randf_range(-0.2, 0.2)), vis.randf_range(0.15, 0.32), Color(0.16, 0.28, 0.07) * vis.randf_range(0.7, 1.4))
				last = p


# ================================================================ the camps' things
func _crates_big(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.0):
		return
	take(x, y, 1.25)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var green := Kit.C(Kit.WOOD, 0.27, 0.30, 0.19)
	for e: Array in [[-0.62, 0.0, 1.15, green], [0.62, 0.04, 1.10, PINE], [-0.10, 1.13, 0.85, green]]:
		_crate(m, xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(e[0], float(e[1]) * 1.0 + float(e[2]) * 0.5 if float(e[1]) > 0.5 else float(e[2]) * 0.5, float(e[1]) if float(e[1]) < 0.5 else 0.0)), e[2], e[3])
	sol.cbox(xf * Vector3(0, 0.57, 0.02), Vector3(2.40, 1.14, 1.16), yaw, "wood")
	sol.cbox(xf * Vector3(-0.10, 1.55, 0), Vector3(0.88, 0.86, 0.88), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(2.40, 1.14, 1.16), yaw, place])


func _drumstack(x: float, y: float) -> void:
	if not clear_of(x, y, 0.8):
		return
	take(x, y, 1.0)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for q in 5:
		var p := c + Vector3(-0.62 + (q % 3) * 0.62, 0, -0.30 + (q / 3) * 0.62)
		var col := [Kit.C(Kit.METAL, 0.12, 0.22, 0.30), Kit.C(Kit.METAL, 0.23, 0.27, 0.18), Kit.C(Kit.METAL, 0.40, 0.14, 0.08)][q % 3] as Color
		m.tube(p, p + Vector3(0, 0.88, 0), 0.29, 0.29, 13, col, false, true)
		for e: float in [0.02, 0.30, 0.58, 0.84]:
			m.tube(p + Vector3(0, e, 0), p + Vector3(0, e + 0.035, 0), 0.305, 0.305, 13, col, false, false)
	sol.cbox(c + Vector3(0, 0.44, 0), Vector3(1.86, 0.88, 1.22), 0.0, "metal")
	cover_boxes.append([c, Vector3(1.86, 0.88, 1.22), 0.0, place])


func _campfire(x: float, y: float) -> void:
	take(x, y, 0.8)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for q in 10:
		var a := q * TAU / 10.0
		Walls.chunk(m, Transform3D(Basis(Vector3.UP, a), c + Vector3(cos(a) * 0.6, 0.08, sin(a) * 0.6)), Vector3(0.30, 0.24, 0.26), Walls.OLD)
	for q in 5:
		var a := q * TAU / 5.0
		m.tube(c + Vector3(cos(a) * 0.42, 0.06, sin(a) * 0.42), c + Vector3(0, 0.34, 0), 0.05, 0.04, 6, Kit.C(Kit.WOOD, 0.10, 0.08, 0.06), true, true)
	m.dome(c + Vector3(0, 0.02, 0), Vector3(0.34, 0.09, 0.34), 10, 3, Kit.C(Kit.GLOW, 0.9, 0.26, 0.06))
	for s: float in [-1.0, 1.0]:                                    # a pot on a stick
		m.tube(c + Vector3(s * 0.8, 0, 0), c + Vector3(s * 0.75, 1.15, 0), 0.03, 0.03, 5, POLE)
	m.tube(c + Vector3(-0.85, 1.1, 0), c + Vector3(0.85, 1.1, 0), 0.025, 0.025, 5, POLE, true, true)
	m.tube(c + Vector3(0, 0.52, 0), c + Vector3(0, 0.80, 0), 0.17, 0.20, 12, Kit.C(Kit.METAL, 0.10, 0.10, 0.10), true, false)
	for a: float in [0.6, 2.4, 4.2]:                                # logs to sit on
		var p := c + Vector3(cos(a), 0, sin(a)) * 1.75 + Vector3(0, 0.2, 0)
		var t := Vector3(-sin(a), 0, cos(a))
		if clear_of(g.px(p.x), g.py(p.z), -0.4):
			m.tube(p - t * 0.7, p + t * 0.7, 0.22, 0.20, 9, BARK, true, true)
			sol.cbox(p, Vector3(0.40, 0.40, 1.4), atan2(t.x, t.z), "wood")


func _tyres(x: float, y: float) -> void:
	if not clear_of(x, y, 0.6):
		return
	take(x, y, 0.8)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	for q in 7:
		var p := c + Vector3(-0.45 + (q % 2) * 0.92, 0.13 + (q / 2) * 0.25, rng.randf_range(-0.06, 0.06))
		m.tube(p - Vector3(0, 0.12, 0), p + Vector3(0, 0.12, 0), 0.44, 0.44, 16, Airfield.RUBBER, true, true)
		m.tube(p + Vector3(0, 0.10, 0), p + Vector3(0, 0.125, 0), 0.24, 0.24, 12, Walls.DARK, false, true)
	sol.cbox(c + Vector3(0, 0.45, 0), Vector3(1.75, 0.90, 0.86), 0.0, "wood")
	cover_boxes.append([c, Vector3(1.75, 0.90, 0.86), 0.0, place])


func _planks(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.4):
		return
	take(x, y, 0.9)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for q in 5:
		m.obox(xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)), Vector3(-0.48 + q * 0.24, 0.03, rng.randf_range(-0.15, 0.15))), Vector3(0.21, 0.07, rng.randf_range(2.6, 3.3)), Walls._shade(Walls.PLANK, rng.randf_range(0.8, 1.3)), 0)


## Rope and wire in coils: what the snares are made of.
func _coils(x: float, y: float) -> void:
	if not clear_of(x, y, 0.2):
		return
	take(x, y, 0.6)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y, true)
	for q in 4:
		var p := c + Vector3(-0.3 + (q % 2) * 0.62, 0.0, -0.26 + (q / 2) * 0.56)
		var col := Walls.ROPE if q != 2 else Kit.C(Kit.METAL, 0.34, 0.33, 0.30)
		for k in 4 - q / 2:
			m.tube(p + Vector3(0, 0.02 + k * 0.07, 0), p + Vector3(0, 0.08 + k * 0.07, 0), 0.27 - k * 0.012, 0.27 - k * 0.012, 14, Walls._shade(col, 0.85 + 0.1 * (k % 3)), false, true)
		m.tube(p + Vector3(0, 0.05, 0), p + Vector3(0, 0.36, 0), 0.10, 0.10, 8, Walls.DARK, false, true)
	sol.cbox(c + Vector3(0, 0.14, 0), Vector3(1.1, 0.28, 1.0), 0.0, "wood")


## A dugout canoe pulled up on the bank.
func _skiff(x: float, y: float, yaw: float) -> void:
	take(x, y, 1.4)
	var h: float = maxf(g.ground(x, y), -0.10)
	var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), 0.10), W(x, y, h + 0.02))
	Rooms.hull(geo(x, y), xf, 5.4, 0.95, 0.55, BARK, Kit.C(Kit.BOARDS, 0.32, 0.25, 0.17), Walls.LOG2)
	for z: float in [-1.0, 0.9]:
		geo(x, y).obox(xf * Transform3D(Basis(), Vector3(0, 0.42, z)), Vector3(0.80, 0.05, 0.22), Walls.PLANK, 0)
	sol.cbox(xf * Vector3(0, 0.26, 0), Vector3(0.85, 0.52, 4.4), yaw, "wood")


## A felled giant's stump, waist high.
func _stump(x: float, y: float) -> void:
	if not clear_of(x, y, 0.2):
		return
	var r := rng.randf_range(0.42, 0.78)
	var h := rng.randf_range(0.72, 1.02)
	take(x, y, r + 0.2)
	keep_soft.append([x, y, r + 0.2])
	var c := W(x, y, g.nature(x, y))
	var m := geo(x, y)
	m.tube(c - Vector3(0, 0.3, 0), c + Vector3(0, h, 0), r * 1.22, r, 13, BARK, false, false)
	m.tube(c + Vector3(0, h - 0.002, 0), c + Vector3(0, h, 0), r, r, 13, Kit.C(Kit.PLAIN, 0.60, 0.46, 0.28), false, true)
	m.tube(c + Vector3(0, h, 0), c + Vector3(0, h + 0.004, 0), r * 0.55, r * 0.55, 13, Kit.C(Kit.PLAIN, 0.52, 0.38, 0.22), false, true)
	for q in 5:
		var a := q * TAU / 5.0 + rng.randf()
		var d := Vector3(cos(a), 0, sin(a))
		m.tube(c + d * r * 0.8 + Vector3(0, 0.30, 0), c + d * (r + 0.75) - Vector3(0, 0.12, 0), 0.17, 0.05, 6, BARK, false, true)
	sol.cbox(c + Vector3(0, h * 0.5 - 0.1, 0), Vector3(r * 1.75, h + 0.2, r * 1.75), rng.randf(), "wood")
	cover_boxes.append([c, Vector3(r * 1.8, h, r * 1.8), 0.0, place])


## Felled trunks in a stack: cover you can lie behind.
func _woodpile(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.2):
		return
	take(x, y, 1.9)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for e: Array in [[-0.62, 0.30], [0.0, 0.32], [0.62, 0.29], [-0.31, 0.83], [0.33, 0.82], [0.0, 1.32]]:
		var o := rng.randf_range(-0.3, 0.3)
		m.tube(xf * Vector3(e[0], e[1], -2.5 + o), xf * Vector3(e[0], e[1], 2.5 + o), 0.31, 0.29, 10, Walls._shade(BARK, rng.randf_range(0.85, 1.2)), false, false)
		for s: float in [-1.0, 1.0]:
			m.tube(xf * Vector3(e[0], e[1], s * 2.5 + o - s * 0.01), xf * Vector3(e[0], e[1], s * 2.5 + o), 0.30, 0.30, 10, Kit.C(Kit.PLAIN, 0.58, 0.44, 0.27), true, true)
	sol.cbox(xf * Vector3(0, 0.55, 0), Vector3(1.8, 1.10, 5.0), yaw, "wood")
	sol.cbox(xf * Vector3(0, 1.30, 0), Vector3(0.7, 0.60, 5.0), yaw, "wood")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(1.8, 1.10, 5.0), yaw, place])


## Bales of hay, stacked.
func _hay(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.8):
		return
	take(x, y, 1.2)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for e: Array in [[-0.62, 0.26, 0.0], [0.62, 0.26, 0.05], [0.0, 0.78, 0.0]]:
		m.obox(xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(e[0], e[1], e[2])), Vector3(1.18, 0.50, 0.80), Rooms.STRAW, 1)
		for s: float in [-0.3, 0.3]:
			m.obox(xf * Transform3D(Basis(), Vector3(float(e[0]) + s, e[1], e[2])), Vector3(0.03, 0.52, 0.82), Walls.ROPE, 0)
	sol.cbox(xf * Vector3(0, 0.26, 0), Vector3(2.42, 0.52, 0.82), yaw, "sand")
	sol.cbox(xf * Vector3(0, 0.78, 0), Vector3(1.20, 0.52, 0.82), yaw, "sand")
	cover_boxes.append([W(x, y, g.ground(x, y)), Vector3(1.5, 1.04, 0.86), yaw, place])


## A target on a stand: rings on a board.
func _target(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.3):
		return
	take(x, y, 0.5)
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-0.42, 0.42]:
		m.tube(xf * Vector3(s, 0, 0.1), xf * Vector3(s * 0.8, 1.9, 0), 0.04, 0.035, 5, POLE)
	m.tube(xf * Vector3(0, 0, -0.75), xf * Vector3(0, 1.6, 0), 0.04, 0.035, 5, POLE)
	for e: Array in [[0.56, 0.0, Color(0.68, 0.62, 0.48)], [0.42, 0.012, Color(0.12, 0.12, 0.12)], [0.28, 0.024, Color(0.68, 0.62, 0.48)], [0.13, 0.036, Color(0.62, 0.12, 0.08)]]:
		m.tube(xf * Vector3(0, 1.25, 0.05), xf * Vector3(0, 1.25, 0.09 + float(e[1])), e[0], e[0], 20, Kit.CK(Kit.PLAIN, e[2]), true, true)
	sol.cbox(xf * Vector3(0, 0.95, 0.05), Vector3(1.0, 1.9, 0.14), yaw, "wood")


## Shirts on a line between two poles.
func _washing(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.3):
		return
	take(x, y, 1.6)
	var xf := _xf(x, y, yaw)
	Rooms.laundry(geo(x, y), xf * Vector3(-1.9, 0, 0), xf * Vector3(1.9, 0, 0), 1.95, vis)
	for s: float in [-1.9, 1.9]:
		sol.cbox(xf * Vector3(s, 1.0, 0), Vector3(0.12, 2.0, 0.12), yaw, "wood")


## A pole with a lamp and wires, put up in a hurry.
func _pole(x: float, y: float) -> void:
	if not clear_of(x, y, 0.1):
		return
	take(x, y, 0.2)
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
	m.tube(c - Vector3(0, 0.3, 0), c + Vector3(0, 5.6, 0) + lean * 5.6, 0.11, 0.08, 8, Walls.LOG2)
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), 0, sin(a))
	var t := c + Vector3(0, 5.0, 0) + lean * 5.0
	m.tube(t, t + d * 0.9 + Vector3(0, 0.15, 0), 0.035, 0.03, 5, POLE)
	m.tube(t + d * 0.9 + Vector3(0, -0.10, 0), t + d * 0.9 + Vector3(0, 0.14, 0), 0.24, 0.05, 11, Kit.C(Kit.METAL, 0.16, 0.18, 0.15), false, true)
	m.dome(t + d * 0.9 + Vector3(0, -0.10, 0), Vector3(0.09, 0.09, 0.09), 8, 4, Kit.C(Kit.PLAIN, 0.75, 0.72, 0.60), -PI * 0.5)
	m.box(c.x - 0.13, c.y + 1.3, c.z - 0.17, c.x + 0.13, c.y + 1.75, c.z - 0.09, Kit.C(Kit.METAL, 0.25, 0.28, 0.22))
	sol.cbox(c + Vector3(0, 2.6, 0), Vector3(0.22, 5.4, 0.22), 0.0, "wood")


# ================================================================ edges
func edges() -> void:
	super.edges()
	var hh: Array = plan.get("heights", [0.0, 34.0])
	var t: Dictionary = g.river                                     # people stop at the water; boats, jetty and pontoon don't
	var pts: PackedVector2Array = t["pts"]
	var off := float(t["w"]) * 0.5 + 2.68 / float(t["side"])
	for side: float in [-1.0, 1.0]:
		var line := []
		for k in range(1, pts.size() - 1):
			if pts[k].y < -30.0 or pts[k].y > 270.0:
				continue
			var a := (pts[k] - pts[k - 1]).normalized()
			var b := (pts[k + 1] - pts[k]).normalized()
			var n := (Vector2(-a.y, a.x) + Vector2(-b.y, b.x)).normalized()
			line.append(pts[k] + n * side * off / maxf(n.dot(Vector2(-b.y, b.x)), 0.5))
		for k in range(1, line.size()):
			var a: Vector2 = line[k - 1]
			var b: Vector2 = line[k]
			var n := maxi(1, int(a.distance_to(b) / 0.5))
			var from := -1
			for q in n + 1:
				var ok := q < n
				if ok:
					var c := a.lerp(b, (q + 0.5) / n)
					for r: Array in plan.get("bank_gaps", []):
						if c.x > float(r[0]) and c.y > float(r[1]) and c.x < float(r[2]) and c.y < float(r[3]):
							ok = false
					var log_: Array = plan["log_bridge"]              # (open only between the log bridge's own two edges)
					var on := Geometry2D.get_closest_point_to_segment(c, Vector2(log_[0][0], log_[0][1]), Vector2(log_[1][0], log_[1][1]))
					if on.distance_to(c) < 0.95:
						ok = false
				if ok and from < 0:
					from = q
				elif not ok and from >= 0:
					var p := a.lerp(b, float(from) / n)
					var p2 := a.lerp(b, float(q) / n)
					edge(p.x, p.y, p2.x, p2.y, float(hh[0]) - 3.0, float(hh[1]) + 12.0)
					from = -1
