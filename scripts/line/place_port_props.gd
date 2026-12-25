extends "res://scripts/line/site_props.gd"
## What stands about in the container port. The plan's own lists (design/port.json says what's in them): stacks, open_boxes,
## planks, steel_stairs, paint, parked, tugs, fence, nests (the quokkas' homes: crate box tub pallet); and more things for "things": gum palm picnic buoy_red buoy_green
## buoy_yellow anchor chain propeller pallets cones barrier bags cargo_net flagpoles light_mast bin bikes hydrant.
## place_port_crane.gd and place_port_ship.gd build theirs into this.
##   cans     the containers' meshes, per 64 m square (material: place_port_look.gd boxes())
##   fence    slanting railings: people stop at them, bullets don't (straight ones go into `walls`)
##   corners  [x, y] of every stack's corners: places to look round (place_port.gd _find_posts)

const Paint := preload("res://scripts/line/place_port_look.gd")
const Boxes := preload("res://scripts/line/place_port_boxes.gd")
const Crane := preload("res://scripts/line/place_port_crane.gd")
const Ship := preload("res://scripts/line/place_port_ship.gd")

const Q := 3.0                             # how high the quay lies
const RAIL := Color(0.90, 0.68, 0.10, 16 / 255.0)
const STEEL := Color(0.36, 0.38, 0.38, 7 / 255.0)
const DARK := Color(0.08, 0.085, 0.09, 16 / 255.0)
const RUBBER := Color(0.045, 0.045, 0.045, 16 / 255.0)
const PALE := Color(0.88, 0.87, 0.82, 16 / 255.0)
const GLASS := Color(0.07, 0.11, 0.14, 16 / 255.0)
const JOINT := Color(0.34, 0.33, 0.31, 16 / 255.0)
const LINE_W := Color(0.84, 0.83, 0.78, 5 / 255.0)          # (worn, like the concrete it lies on: smooth paint shines like a lamp up here)
const LINE_Y := Color(0.84, 0.58, 0.07, 5 / 255.0)

var cans := {}
var names := {}                            # and what's painted on them
var wire := Kit.Geo.new()
var glass := Kit.Geo.new()                 # windows you can't break (the cranes' cabins)
var fence := Kit.Sol.new()
var corners: Array = []
var who_rng := RandomNumberGenerator.new()
var _lately: Array = []


func parts() -> Array:
	return [sandbag_walls, stacks, open_boxes, over_the_top, quay, markings, parked, func() -> void: Crane.build(self), func() -> void: Ship.build(self), tugs, chain_link, nests, things, edges]


func can(x: float, y: float, painted: bool = false) -> Kit.Geo:
	var key := Vector2i(floori(x / CHUNK), floori(y / CHUNK))
	var d: Dictionary = names if painted else cans
	if not d.has(key):
		d[key] = Kit.Geo.new()
	return d[key]


## A railing's invisible wall, `h` high, from one spot to another on the same level.
func stop(a: Vector3, b: Vector3, h: float = 1.15) -> void:
	var d := b - a
	walls.append([(a + b) * 0.5 + Vector3(0, h * 0.5, 0), Vector3(0.10, h, Vector2(d.x, d.z).length()), atan2(d.x, d.z)])


# ================================================================ containers
func _pick(high: int) -> Array:                               # [firm, age]
	var k := who_rng.randi() % Boxes.FRAGILE
	if high > 2 and who_rng.randf() < 0.4:
		k = who_rng.randi() % 13
	while k in _lately:                                              # never the same company twice in a row
		k = (k + 1) % Boxes.FRAGILE
	_lately.append(k)
	if _lately.size() > 5:
		_lately.pop_front()
	return [k, who_rng.randf()]


func stacks() -> void:
	who_rng.seed = 4242
	var at_ := {}                                                  # what's where: middle of a box -> how high its stack is
	var list: Array = plan["stacks"]
	for e: Array in list:
		at_[_mid(e)] = int(e[4])
	var marks := _letters(list)
	for i in list.size():
		var e: Array = list[i]
		var along: bool = e[2] == "x"
		var ln := float(e[3])
		var c := _mid(e)
		var n := int(e[4])
		var xf := Transform3D(Basis() if along else Basis(Vector3.UP, PI * 0.5), W(c.x, c.y, Q))
		# which sides are against another stack
		var side := [Vector2(0, -2.5), Vector2(0, 2.5)] if along else [Vector2(2.5, 0), Vector2(-2.5, 0)]      # +z, -z of the box
		var by := [0, 0, 0, 0]
		for q in 2:
			by[q] = _high_at(at_, list, c + side[q])
		var ends := [Vector2(ln * 0.5 + 0.35, 0), Vector2(-ln * 0.5 - 0.35, 0)] if along else [Vector2(0, ln * 0.5 + 0.35), Vector2(0, -ln * 0.5 - 0.35)]
		for q in 2:
			by[q + 2] = _high_at(at_, list, c + ends[q])
		var flip := who_rng.randf() < 0.5                          # its doors at the other end
		for k in n:
			var hide := 0 if k == n - 1 else Boxes.TOP
			hide |= Boxes.UNDER
			for q in 4:
				if int(by[q]) > k:
					hide |= [Boxes.PZ, Boxes.NZ, Boxes.PX, Boxes.NX][q]
			var w := _pick(k)
			var x2 := xf * Transform3D(Basis(), Vector3(0, k * Boxes.H, 0))
			if flip:
				x2 = x2 * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
				hide = hide & (Boxes.TOP | Boxes.UNDER) | (Boxes.PZ if hide & Boxes.NZ else 0) | (Boxes.NZ if hide & Boxes.PZ else 0) | (Boxes.PX if hide & Boxes.NX else 0) | (Boxes.NX if hide & Boxes.PX else 0)
			Boxes.box(can(c.x, c.y), can(c.x, c.y, true), x2, ln, w[0], w[1], hide, not (marks.has(i) and k < 2))
		if marks.has(i):
			for l: Array in marks[i]:
				_letter(can(c.x, c.y, true), c, ln, n, along, l[0], l[1])
		var hw := (ln if along else Boxes.W) * 0.5
		var hd := (Boxes.W if along else ln) * 0.5
		solid(c.x - hw, c.y - hd, Q, c.x + hw, c.y + hd, Q + n * Boxes.H, "metal")
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append([c.x + q.x * hw, c.y + q.y * hd, q.x, q.y])
		if n == 1:
			place = g.place_at(c.x, c.y)
	for e: Array in plan.get("far_stacks", []):                    # beyond the fence: nobody gets there
		for r in int(e[4]):
			for k in int(e[5]):
				var n := 2 + who_rng.randi() % 4
				for q in n:
					var w := _pick(q)
					Boxes.box(can(e[0], e[1]), can(e[0], e[1], true), Transform3D(Basis() if e[2] == "x" else Basis(Vector3.UP, PI * 0.5), W(float(e[0]) + (k * 12.6 if e[2] == "x" else r * 2.6), float(e[1]) + (r * 2.6 if e[2] == "x" else k * 12.6), Q + q * Boxes.H)), 12.2, w[0], w[1], (0 if q == n - 1 else Boxes.TOP) | Boxes.UNDER, false, true)


static func _mid(e: Array) -> Vector2:
	var ln := float(e[3])
	return Vector2(float(e[0]) + (ln if e[2] == "x" else 2.44) * 0.5, float(e[1]) + (2.44 if e[2] == "x" else ln) * 0.5)


func _high_at(at_: Dictionary, list: Array, p: Vector2) -> int:
	if at_.has(p):
		return at_[p]
	for e: Array in list:
		var w := float(e[3]) if e[2] == "x" else 2.44
		var d := 2.44 if e[2] == "x" else float(e[3])
		if p.x > float(e[0]) and p.x < float(e[0]) + w and p.y > float(e[1]) and p.y < float(e[1]) + d:
			var mine := _mid(e)                                        # only when it covers the whole face
			return int(e[4]) if absf(mine.x - p.x) < 0.1 or absf(mine.y - p.y) < 0.1 else 0
	return 0


## The block's letter on its corner stacks: index -> [[letter, side], ...].
func _letters(list: Array) -> Dictionary:
	var out := {}
	for b: Array in plan["blocks_at"]:
		for south in [true, false]:
			var best := [-1, -1]
			var bx := [1.0e9, -1.0e9]
			for i in list.size():
				var e: Array = list[i]
				var c := _mid(e)
				if e[2] != "x" or c.x < float(b[1]) or c.x > float(b[1]) + float(b[3]) or c.y < float(b[2]) or c.y > float(b[2]) + float(b[4]):
					continue
				if absf(c.y - (float(b[2]) + 1.22 if south else float(b[2]) + float(b[4]) - 1.3)) > 0.4 or int(e[4]) < 2:
					continue
				if c.x < bx[0]:
					bx[0] = c.x
					best[0] = i
				if c.x > bx[1]:
					bx[1] = c.x
					best[1] = i
			for q in 2:
				if best[q] >= 0:
					var l: Array = out.get(best[q], [])
					l.append([b[0], ("S" if south else "N") + ("W" if q == 0 else "E")])
					out[best[q]] = l
	return out


func _letter(m: Kit.Geo, c: Vector2, ln: float, n: int, along: bool, letter: String, side: String) -> void:
	if not along:
		return
	var disc := Color(0.93, 0.92, 0.87, Paint.PRINT / 255.0)
	var ink := Color(0.05, 0.09, 0.20, Paint.PRINT / 255.0)
	var s := -1.0 if side[0] == "S" else 1.0
	var e := -1.0 if side[1] == "W" else 1.0
	var h := Q + minf(n * Boxes.H, 5.2) * 0.5
	var out := Vector3(0, 0, -s)
	var xf := Paint.on_wall(W(c.x + e * (ln * 0.5 - 2.7), c.y + s * 1.22, h) + out * 0.012, out)
	Paint.picture(m, xf, "disc", 4.5, 4.5, disc)
	Paint.text(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.006)), letter, 3.0, ink, 1.1)
	out = Vector3(e, 0, 0)
	xf = Paint.on_wall(W(c.x + e * ln * 0.5, c.y, Q + Boxes.H * 1.5) + out * 0.055, out)
	Paint.picture(m, xf, "disc", 2.2, 2.2, Color(disc.r, disc.g, disc.b, Paint.FLAT / 255.0))
	Paint.text(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.006)), letter, 1.5, Color(ink.r, ink.g, ink.b, Paint.FLAT / 255.0), 1.1)


func open_boxes() -> void:
	who_rng.seed = 77
	for e: Array in plan["open_boxes"]:
		var along: bool = e[2] == "x"
		var ln := float(e[3])
		var c := _mid(e)
		var h0 := Q + float(e[4])
		var xf := Transform3D(Basis() if along else Basis(Vector3.UP, PI * 0.5), W(c.x, c.y, h0))      # (its x: east, or north)
		var ends: int = {"both": 3, "near": 2, "far": 1}[e[6]]
		var w := [who_rng.randi() % 13, who_rng.randf() * 0.7]
		var m := can(c.x, c.y)
		var mn := can(c.x, c.y, true)
		Boxes.tube(m, mn, sol, xf, ln, w[0], w[1], ends, 0 if int(e[5]) == 0 else Boxes.TOP)
		for k in int(e[5]):
			var u := _pick(3)
			Boxes.box(m, mn, xf * Transform3D(Basis(), Vector3(0, (k + 1) * Boxes.H, 0)), ln, u[0], u[1], 0 if k == int(e[5]) - 1 else Boxes.TOP)
		var hw := (ln if along else Boxes.W) * 0.5
		var hd := (Boxes.W if along else ln) * 0.5
		if int(e[5]) > 0:
			solid(c.x - hw, c.y - hd, h0 + Boxes.H, c.x + hw, c.y + hd, h0 + Boxes.H * (1 + int(e[5])), "metal")
		if float(e[4]) < 0.1:
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				corners.append([c.x + q.x * hw, c.y + q.y * hd, q.x, q.y])
		elif float(e[4]) > 1.0:                                      # a bridge: feet on the stacks it lies on
			pass
		_cargo(str(e[7]), xf, ln, ends)


## What somebody has left in the dark end of a box.
func _cargo(what: String, xf: Transform3D, ln: float, ends: int) -> void:
	if what == "":
		return
	var end := (-1.0 if ends & 1 else 1.0) * (ln * 0.5 - 0.7)
	var step := -signf(end)
	var o := xf.origin
	var m := geo(g.px(o.x), g.py(o.z), true)
	var d := m.day
	for q in 3:
		m.day = Vector2(0.30 + q * 0.14, 0.0)
		for s: float in [-0.62, 0.0, 0.62]:
			var at_ := Vector3(end + step * q * 0.78, 0.06, s)
			match what:
				"toys":                                                    # teddy bears, sitting
					if q == 2 and s == 0.0:
						continue
					var fur := Color(0.62, 0.40, 0.20, 12 / 255.0) if (q + int(s * 2.0)) % 2 == 0 else Color(0.78, 0.66, 0.50, 12 / 255.0)
					m.dome(xf * (at_ + Vector3(0, 0.26, 0)), Vector3(0.23, 0.26, 0.21), 9, 6, fur, -1.3)
					m.dome(xf * (at_ + Vector3(0, 0.60, 0)), Vector3(0.18, 0.17, 0.17), 9, 6, fur, -1.3)
					for e: float in [-0.12, 0.12]:
						m.dome(xf * (at_ + Vector3(0, 0.75, e)), Vector3(0.07, 0.07, 0.07), 7, 4, fur, -1.0)
						m.dome(xf * (at_ + Vector3(step * 0.20, 0.10, e * 1.3)), Vector3(0.12, 0.09, 0.09), 7, 4, fur, -1.2)
						m.dome(xf * (at_ + Vector3(step * 0.155, 0.64, e * 0.6)), Vector3(0.025, 0.025, 0.025), 5, 3, DARK, -1.5)
				"bananas":
					if q == 2 and s != 0.62:
						continue
					m.obox(xf * Transform3D(Basis(), at_ + Vector3(0, 0.35, 0)), Vector3(0.70, 0.70, 0.58), PINE, 1)
					for e in 5:
						m.obox(xf * Transform3D(Basis(Vector3(1, 0, 0), -0.4 + e * 0.2), at_ + Vector3(0.0, 0.76, -0.18 + e * 0.09)), Vector3(0.40, 0.08, 0.07), Color(0.95, 0.76, 0.10, 16 / 255.0), 1)
				"pianos":
					if q > 1 or s != 0.0:
						continue
					m.obox(xf * Transform3D(Basis(), at_ + Vector3(0, 0.62, 0)), Vector3(0.45, 1.24, 1.5), OAK, 1)
					m.obox(xf * Transform3D(Basis(), at_ + Vector3(step * 0.32, 0.68, 0)), Vector3(0.24, 0.10, 1.4), DARK, 0)
					m.obox(xf * Transform3D(Basis(), at_ + Vector3(step * 0.33, 0.735, 0)), Vector3(0.18, 0.02, 1.34), PALE, 1)
	m.day = d
	var back := Vector3(1.4 if what != "pianos" else 1.2, 1.0, 1.9)
	var c := xf * Vector3(end + step * (back.x * 0.5 - 0.35), 0.5, 0.0)
	var lx := absf(xf.basis.x.x) > 0.5
	sol.cbox(c, back if lx else Vector3(back.z, back.y, back.x), 0.0, "wood")


# ================================================================ over the top
func over_the_top() -> void:
	for e: Array in plan["planks"]:
		_plank(W(e[0], e[1], Q + float(e[2])), W(e[3], e[4], Q + float(e[5])), e[6], false)
	for e: Array in plan["steel_stairs"]:
		var a := deg_to_rad(float(e[2]))
		var down := Vector3(sin(a), 0, -cos(a))
		var top := W(e[0], e[1], Q + float(e[3]))
		flight(top, top + down * ((float(e[3]) - float(e[4])) / 0.72) - Vector3(0, float(e[3]) - float(e[4]), 0), float(e[5]), RAIL)


## Steel steps from a top edge down to the foot, with a handrail on both sides. You walk on a smooth slope.
func flight(top: Vector3, foot: Vector3, w: float, rail: Color, rails: bool = true, near: bool = false) -> void:
	var m := geo(g.px(top.x), g.py(top.z), near)
	var flat := Vector3(foot.x - top.x, 0, foot.z - top.z)
	var dir := flat.normalized()
	var side := dir.cross(Vector3.UP)
	var dh := top.y - foot.y
	var n := maxi(2, roundi(dh / 0.20))
	var bs := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	for k in n:
		var t := (k + 0.5) / n
		var p := top.lerp(foot, t)
		m.obox(Transform3D(bs, p + Vector3(0, -0.02 - dh / n * 0.0, 0)), Vector3(w - 0.08, 0.035, flat.length() / n + 0.03), STEEL, 0)
	for s: float in [-0.5, 0.5]:
		var e := side * w * s
		m.face(top + e, foot + e, foot + e - Vector3(0, 0.05, 0), top + e - Vector3(0, 0.30, 0), rail, side * signf(s))
		m.face(top + e, foot + e, foot + e - Vector3(0, 0.05, 0), top + e - Vector3(0, 0.30, 0), rail, side * -signf(s))
		if rails:
			for hh: float in [0.55, 1.02]:
				m.tube(top + e + Vector3(0, hh, 0), foot + e + Vector3(0, hh, 0), 0.024, 0.024, 6, rail, true, true)
			var np := maxi(2, roundi(top.distance_to(foot) / 1.3))
			for k in np + 1:
				var p := (top + e).lerp(foot + e, float(k) / np)
				m.tube(p, p + Vector3(0, 1.02, 0), 0.022, 0.022, 5, rail, false, true)
			var pts := PackedVector3Array()
			for p: Vector3 in [top, foot]:
				for z: float in [-0.03, 0.03]:
					pts.append(p + e + side * z)
					pts.append(p + e + side * z + Vector3(0, 1.15, 0))
			fence.hull(pts, "none")
	var ramp := PackedVector3Array()
	for p: Vector3 in [top, foot]:
		for s: float in [-0.5, 0.5]:
			ramp.append(p + side * w * s)
			ramp.append(p + side * w * s - Vector3(0, 0.12, 0))
	for s: float in [-0.5, 0.5]:                                       # it reaches a little way over the edge, so nobody's toes catch
		ramp.append(top + side * w * s - dir * 0.22)
	sol.hull(ramp, "metal")


## A straight railing you can shoot through.
func railing(a: Vector3, b: Vector3, col: Color, tall: float = 1.15, near: bool = false) -> void:
	var m := geo(g.px(a.x), g.py(a.z), near)
	for hh: float in [0.55, 1.04]:
		m.tube(a + Vector3(0, hh, 0), b + Vector3(0, hh, 0), 0.024, 0.024, 6, col, true, true)
	var n := maxi(1, roundi(a.distance_to(b) / 1.6))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		m.tube(p, p + Vector3(0, 1.04, 0), 0.026, 0.026, 5, col, false, true)
	stop(a, b, tall)


# ================================================================ the quays
func quay() -> void:
	for e: Array in plan.get("bunting", []):                             # [x0, y0, h0, x1, y1, h1, flags, how much it sags]
		Ship._bunting(self, W(e[0], e[1], Q + float(e[2])), W(e[3], e[4], Q + float(e[5])), int(e[6]), float(e[7]))
	var m: Kit.Geo
	var iron := Kit.C(Kit.METAL, 0.13, 0.14, 0.15)
	var x0 := 92.0
	# along the west quay: bollards, rubber fenders, a yellow edge, the cranes' rails
	var y := 16.0
	while y < 203.0:
		m = geo(x0, y)
		m.box(g.wx(x0), Q, g.wz(y + 6.0), g.wx(x0 + 0.42), Q + 0.02, g.wz(y), LINE_Y, 1)
		if absf(y - 188.0) > 5.0:
			var b := W(x0 + 0.95, y + 2.0, Q)
			m.tube(b, b + Vector3(0, 0.40, 0), 0.20, 0.17, 10, iron, false, false)
			m.tube(b + Vector3(0, 0.40, 0), b + Vector3(0, 0.58, 0), 0.30, 0.26, 10, iron, true, true)
			solid(x0 + 0.72, y + 1.77, Q, x0 + 1.18, y + 2.23, Q + 0.55, "metal")
			for h: float in [0.5, 1.7]:
				m.tube(W(x0 - 0.32, y + 4.2, h), W(x0 - 0.32, y + 5.8, h), 0.34, 0.34, 10, RUBBER, true, true)
		y += 6.0
	for x: float in [98.0, 116.0]:
		y = 14.0
		while y < 178.0:
			m = geo(x, y)
			m.box(g.wx(x - 0.22), Q, g.wz(y + 16.4), g.wx(x + 0.22), Q + 0.012, g.wz(y), DARK, 1)
			for s: float in [-0.05, 0.05]:
				m.box(g.wx(x + s - 0.02), Q, g.wz(y + 16.4), g.wx(x + s + 0.02), Q + 0.024, g.wz(y), Kit.C(Kit.PLAIN, 0.60, 0.61, 0.60), 1)
			y += 16.4
	for e: Array in [[10.0, 1.0], [204.0, -1.0]]:                       # the north and the south edge: a low kerb
		var x := 92.0
		while x < 272.0:
			m = geo(x, e[0])
			var ys: float = float(e[0]) + 0.21 * float(e[1])
			m.box(g.wx(x), Q, g.wz(ys + 0.21), g.wx(x + 12.0), Q + 0.13, g.wz(ys - 0.21), LINE_Y if int(x / 12.0) % 2 else DARK, 1)
			x += 12.0
	for e: Dictionary in plan["areas"]:                                      # the pier: piles all round, ropes, tyres
		if e.get("name", "") == "the pier":
			var r: Array = e["rect"]
			for q in int(float(r[2]) / 3.4) + 1:
				for s in 2:
					var px := float(r[0]) + 0.3 + q * 3.4
					var py := float(r[1]) - 0.18 if s == 0 else float(r[1]) + float(r[3]) + 0.18
					if px < 91.0:
						m = geo(px, py)
						m.tube(W(px, py, -7.0), W(px, py, Q + 0.7), 0.21, 0.19, 9, Kit.C(Kit.WOOD, 0.36, 0.27, 0.19), false, true)
						m.tube(W(px, py, Q + 0.42), W(px, py, Q + 0.58), 0.225, 0.225, 9, PALE, false, false)
						solid(px - 0.2, py - 0.2, Q, px + 0.2, py + 0.2, Q + 0.7, "wood")
	for e: Array in [[24, 30, 0], [58, 26, 1], [26, 78, 0], [57, 58, 1], [25, 128, 0], [30, 176, 0], [52, 206, 1]]:      # buoys that mark the way in
		_buoy(W(e[0], e[1], -0.35), 1.5, [Kit.C(Kit.PLAIN, 0.84, 0.10, 0.07), Kit.C(Kit.PLAIN, 0.06, 0.50, 0.22)][e[2]], e[2] == 0)


func _buoy(o: Vector3, s: float, col: Color, pointed: bool) -> void:
	var m := geo(g.px(o.x), g.py(o.z))
	m.tube(o, o + Vector3(0, 0.9, 0) * s, 0.95 * s, 0.95 * s, 14, col, true, true)
	m.tube(o + Vector3(0, 0.38, 0) * s, o + Vector3(0, 0.55, 0) * s, 0.96 * s, 0.96 * s, 14, PALE, false, false)
	for q in 4:
		var a := q * PI * 0.5 + 0.4
		m.tube(o + Vector3(cos(a) * 0.7, 0.9, sin(a) * 0.7) * s, o + Vector3(cos(a) * 0.16, 2.5, sin(a) * 0.16) * s, 0.05 * s, 0.05 * s, 5, col, false, false)
	m.tube(o + Vector3(0, 2.5, 0) * s, o + Vector3(0, 3.15, 0) * s, 0.36 * s, 0.02 if pointed else 0.36 * s, 10, col, true, true)
	m.dome(o + Vector3(0, 3.18, 0) * s, Vector3(0.10, 0.14, 0.10) * s, 8, 4, Kit.C(Kit.GLOW, 0.9, 0.7, 0.2))


# ================================================================ painted on the ground
func markings() -> void:
	for e: Array in plan["paint"]:
		var a := deg_to_rad(float(e[4]))
		var xf := Paint.on_ground(W(e[1], e[2], Q + 0.018), Vector3(sin(a), 0, -cos(a)))
		var m := geo(e[1], e[2])
		var t := str(e[0])
		if t.length() == 1:
			Paint.picture(m, xf, "disc", float(e[3]) * 1.5, float(e[3]) * 1.5, LINE_Y)
			Paint.text(m, xf * Transform3D(Basis(), Vector3(0, 0, 0.008)), t, float(e[3]), DARK, 1.0)
		else:
			Paint.text(m, xf, t, float(e[3]), LINE_W, 1.05)
	for s: Dictionary in plan["streets"]:                               # broken lines down the middle of the roads
		var p: Array = s["pts"]
		var a := Vector2(p[0][0], p[0][1])
		var b := Vector2(p[1][0], p[1][1])
		var n := int(a.distance_to(b) / 7.0)
		var east := absf(a.x - b.x) > 1.0
		for k in n:
			var c := a.lerp(b, (k + 0.5) / n)
			if c.x > 274.0 or plan["paint"].any(func(e: Array) -> bool: return Vector2(e[1], e[2]).distance_to(c) < 5.0):
				continue
			geo(c.x, c.y).box(g.wx(c.x - (1.5 if east else 0.08)), Q, g.wz(c.y + (0.08 if east else 1.5)), g.wx(c.x + (1.5 if east else 0.08)), Q + 0.012, g.wz(c.y - (0.08 if east else 1.5)), LINE_W, 1)
	for e: Array in plan["cranes"]:                                     # "keep off" stripes under each crane's load
		var cy := float(e[1])
		for k in 12:
			var yy := cy - 7.4 + k * 1.25
			var m := geo(110.0, yy)
			m.face(W(108.6, yy, Q + 0.014), W(113.0, yy + 1.4, Q + 0.014), W(113.0, yy + 1.9, Q + 0.014), W(108.6, yy + 0.5, Q + 0.014), LINE_Y, Vector3.UP)
	for r: Array in [[92.6, 11.0, 131.8, 203.0]]:                        # the slabs of the quay, with tar between them
		var k := 0
		while float(r[1]) + k * 7.6 < float(r[3]):
			var yy := float(r[1]) + k * 7.6
			for q in 4:
				geo(97.0 + q * 9.8, yy).box(g.wx(92.6 + q * 9.8), Q, g.wz(yy + 0.045), g.wx(102.4 + q * 9.8), Q + 0.008, g.wz(yy - 0.045), JOINT, 1)
			k += 1
		for q in 5:
			for e in 24:
				geo(93.0 + q * 9.7, 15.0 + e * 8.0).box(g.wx(93.0 + q * 9.7 - 0.045), Q, g.wz(minf(19.0 + e * 8.0, 203.0)), g.wx(93.0 + q * 9.7 + 0.045), Q + 0.008, g.wz(11.0 + e * 8.0), JOINT, 1)
	for k in 46:                                                        # and what the machines leave behind
		var o := Vector2(vis.randf_range(95.0, 240.0), vis.randf_range(14.0, 200.0))
		if g.region(o.x, o.y) == 0 or g.houses.any(func(h: Array) -> bool: return o.x > float(h[0]) - 1.5 and o.x < float(h[2]) + 1.5 and o.y > float(h[1]) - 1.5 and o.y < float(h[3]) + 1.5):
			continue
		var s := vis.randf_range(0.5, 1.7)
		Paint.picture(geo(o.x, o.y), Paint.on_ground(W(o.x, o.y, Q + 0.010), Vector3(sin(k), 0, cos(k))), "disc", s, s * vis.randf_range(0.5, 1.0), Kit.C(Kit.PLAIN, 0.33, 0.32, 0.30))
	var y := 104.0                                                      # the edge of the quay's open place
	for r: Array in [[93.4, y, 127.0, y + 0.22], [93.4, 131.8, 127.0, 132.0], [126.8, y, 127.0, 114.0], [126.8, 122.0, 127.0, 132.0]]:
		geo(r[0], r[1]).box(g.wx(r[0]), Q, g.wz(r[3]), g.wx(r[2]), Q + 0.012, g.wz(r[1]), LINE_W, 1)


# ================================================================ things on wheels
func parked() -> void:
	for e: Array in plan["parked"]:
		if e[0] == "flatbed":                                          # (under the cranes: place_port.gd, they get squashed)
			take(e[1], e[2], 2.5)
			take(float(e[1]) + 3.0, e[2], 1.8)
			take(float(e[1]) - 3.0, e[2], 1.8)
			continue
		place = g.place_at(e[1], e[2])
		var yaw := -deg_to_rad(float(e[3]))
		var xf := Transform3D(Basis(Vector3.UP, yaw), W(e[1], e[2], Q))
		take(e[1], e[2], 2.2)
		for b: Array in vehicle(geo(e[1], e[2]), str(e[0]), xf):
			sol.cbox(xf * (b[0] as Vector3), b[1], yaw, "metal")
			if (b[0] as Vector3).y - (b[1] as Vector3).y * 0.5 < 0.5:
				cover_boxes.append([xf * Vector3((b[0] as Vector3).x, 0, (b[0] as Vector3).z), b[1], yaw, place])


static func _b(m: Kit.Geo, xf: Transform3D, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, c: Color, skip: int = 0) -> void:
	m.obox(xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0), c, skip)


static func _wheels(m: Kit.Geo, xf: Transform3D, r: float, x: float, wide: float, zs: Array) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			m.tube(xf * Vector3(s * (x - wide * 0.5), r, z), xf * Vector3(s * (x + wide * 0.5), r, z), r, r, 14, RUBBER, true, true)
			m.tube(xf * Vector3(s * (x + wide * 0.5), r, z), xf * Vector3(s * (x + wide * 0.5 + 0.01), r, z), r * 0.55, r * 0.5, 10, PALE, false, true)


## Something with wheels, its nose to -z. Returns its solid boxes [centre, size].
static func vehicle(m: Kit.Geo, kind: String, xf: Transform3D) -> Array:
	var yel := Color(0.95, 0.66, 0.06, 16 / 255.0)
	match kind:
		"flatbed":                                                       # 8.2 m: cab in front, an empty bed behind
			var c := Color(0.12, 0.46, 0.66, 16 / 255.0)
			_b(m, xf, -0.5, 0.62, -3.9, 0.5, 0.90, 4.1, DARK)
			_b(m, xf, -1.2, 1.02, -1.7, 1.2, 1.24, 4.1, Kit.C(Kit.METAL, 0.42, 0.40, 0.36))
			_b(m, xf, -1.2, 0.70, -4.1, 1.2, 1.70, -2.0, c)
			_b(m, xf, -1.16, 1.70, -3.9, 1.16, 2.75, -2.1, c)
			_b(m, xf, -1.17, 1.80, -3.70, 1.17, 2.50, -2.4, GLASS, 3 | 16 | 32)
			_b(m, xf, -1.05, 1.80, -3.92, 1.05, 2.55, -3.88, GLASS)
			_b(m, xf, -1.0, 0.95, -4.12, 1.0, 1.35, -4.10, DARK)
			for s: float in [-0.95, 0.95]:
				_b(m, xf, s - 0.16, 1.02, -4.14, s + 0.16, 1.24, -4.11, PALE)
			_wheels(m, xf, 0.5, 1.0, 0.34, [-3.0, 1.9, 3.2])
			return [[Vector3(0, 0.62, 1.2), Vector3(2.4, 1.24, 5.8)], [Vector3(0, 1.38, -3.05), Vector3(2.4, 2.75, 2.1)]]
		"tractor":                                                       # what pulls the boxes about: a small cab beside its engine
			_b(m, xf, -1.1, 0.55, -2.7, 1.1, 0.85, 2.7, DARK)
			_b(m, xf, -1.15, 0.85, -2.6, 0.15, 2.85, -0.9, yel)
			_b(m, xf, -1.16, 1.75, -2.40, 0.16, 2.65, -1.1, GLASS, 3 | 16 | 32)
			_b(m, xf, -1.05, 1.75, -2.62, 0.05, 2.65, -2.58, GLASS)
			_b(m, xf, 0.25, 0.85, -2.6, 1.15, 1.55, -0.9, yel)
			_b(m, xf, -0.6, 0.90, 0.6, 0.6, 1.12, 2.0, STEEL)
			_b(m, xf, -0.9, 2.85, -2.0, -0.6, 3.0, -1.7, Kit.C(Kit.GLOW, 0.9, 0.45, 0.05))
			_wheels(m, xf, 0.5, 0.95, 0.34, [-1.9, 1.3])
			return [[Vector3(0, 0.8, 0), Vector3(2.3, 1.6, 5.4)], [Vector3(-0.5, 2.1, -1.75), Vector3(1.3, 1.5, 1.7)]]
		"forklift":
			_b(m, xf, -0.6, 0.30, -0.8, 0.6, 1.05, 1.2, yel)
			_b(m, xf, -0.55, 1.05, 0.6, 0.55, 1.35, 1.2, DARK)
			for s: float in [-0.52, 0.52]:
				for z: float in [-0.65, 0.95]:
					_b(m, xf, s - 0.035, 1.05, z - 0.035, s + 0.035, 2.15, z + 0.035, DARK)
				_b(m, xf, s - 0.06, 0.1, -1.02, s + 0.06, 2.6, -0.88, STEEL)
				_b(m, xf, s * 0.6 - 0.06, 0.12, -2.1, s * 0.6 + 0.06, 0.18, -1.0, STEEL)
			_b(m, xf, -0.6, 2.15, -0.75, 0.6, 2.21, 1.05, yel)
			_b(m, xf, -0.55, 0.3, -1.08, 0.55, 0.42, -1.0, STEEL)
			_wheels(m, xf, 0.30, 0.52, 0.22, [-0.55, 0.85])
			return [[Vector3(0, 0.7, 0.1), Vector3(1.24, 1.4, 2.2)], [Vector3(0, 1.75, 0.1), Vector3(1.15, 0.95, 1.9)]]
		"reach":                                                         # it lifts a box over two others
			var c := Color(0.90, 0.30, 0.05, 16 / 255.0)
			_b(m, xf, -1.5, 0.9, -3.2, 1.5, 1.9, 3.6, c)
			_b(m, xf, -1.7, 1.2, 2.6, 1.7, 2.5, 3.9, c)
			_b(m, xf, -0.7, 1.9, -0.6, 0.7, 3.5, 1.2, c)
			_b(m, xf, -0.72, 2.4, -0.45, 0.72, 3.3, 1.0, GLASS, 3 | 16 | 32)
			_b(m, xf, -0.6, 2.3, -0.62, 0.6, 3.35, -0.58, GLASS)
			var up := Basis(Vector3.RIGHT, 0.55)
			m.obox(xf * Transform3D(up, Vector3(0, 5.0, -2.0)), Vector3(0.75, 0.85, 9.6), yel, 0)
			m.obox(xf * Transform3D(up, Vector3(0, 6.8, -4.9)), Vector3(0.5, 0.6, 5.0), PALE, 0)
			_b(m, xf, -3.0, 7.2, -7.6, 3.0, 7.6, -6.6, yel)
			_b(m, xf, -0.4, 7.6, -7.4, 0.4, 8.2, -6.8, STEEL)
			_wheels(m, xf, 0.85, 1.55, 0.6, [-2.1, 2.4])
			return [[Vector3(0, 1.1, 0.2), Vector3(3.6, 2.2, 7.4)], [Vector3(0, 2.8, 0.3), Vector3(1.5, 1.4, 1.9)]]
	# a van
	var c := Color(0.88, 0.87, 0.82, 16 / 255.0)
	_b(m, xf, -0.95, 0.35, -2.4, 0.95, 1.15, 2.4, c)
	_b(m, xf, -0.92, 1.15, -1.3, 0.92, 2.15, 2.4, c)
	_b(m, xf, -0.80, 1.20, -1.33, 0.80, 1.95, -1.29, GLASS)
	_b(m, xf, -0.93, 1.25, -1.1, 0.93, 1.85, 0.0, GLASS, 3 | 16 | 32)
	_b(m, xf, -0.965, 0.70, -2.3, 0.965, 0.95, 2.3, Color(0.10, 0.48, 0.60, 16 / 255.0), 3 | 16 | 32)
	for s: float in [-0.7, 0.7]:
		_b(m, xf, s - 0.15, 0.7, -2.42, s + 0.15, 0.9, -2.39, PALE)
	_wheels(m, xf, 0.34, 0.86, 0.22, [-1.6, 1.5])
	return [[Vector3(0, 0.75, 0), Vector3(1.9, 0.9, 4.8)], [Vector3(0, 1.65, 0.55), Vector3(1.86, 1.0, 3.7)]]


# ================================================================ tugs
func tugs() -> void:
	for e: Array in plan["tugs"]:
		var along: bool = e[2] == "x"
		var o := W(float(e[0]) + (9.0 if along else 3.2), float(e[1]) + (3.2 if along else 9.0), 0.0)
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5) if along else Basis(), o)        # nose to -z: north, or west
		_tug(xf, str(e[3]), Color(0.80, 0.12, 0.08) if along else Color(0.07, 0.42, 0.46))
	# a gangplank to each
	flight(W(73.5, 191.0, Q), W(73.5, 192.95, 1.6), 1.3, RAIL)
	flight(W(92.0, 29.0, Q), W(90.05, 29.0, 1.6), 1.3, RAIL)


## A harbour tug, 18 m: a fat round hull hung with tyres, a flat deck you can walk round, a wheelhouse, a big funnel.
func _tug(xf: Transform3D, nm: String, col: Color) -> void:
	var o := xf.origin
	var m := geo(g.px(o.x), g.py(o.z))
	var c := Kit.CK(Kit.PLAIN, col)
	var half := func(z: float) -> float:
		return 3.2 if z > -4.5 else 3.2 * sqrt(maxf(0.0, 1.0 - pow((-4.5 - z) / 4.5, 2.2)))
	var ring := []
	for k in 13:
		ring.append(-9.0 + 4.5 * (1.0 - cos(k * PI / 24.0)) if k < 12 else -4.5)
	ring = [-9.0, -8.9, -8.6, -8.0, -7.0, -5.8, -4.5, 9.0]
	var deck := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		for k in ring.size() - 1:
			var z0: float = ring[k]
			var z1: float = ring[k + 1]
			var a := Vector3(s * float(half.call(z0)), 0, z0)
			var b := Vector3(s * float(half.call(z1)), 0, z1)
			var out := Vector3(s, 0, -0.6 if z0 < -4.6 else 0.0)
			for band: Array in [[-1.2, 0.35, Kit.C(Kit.PLAIN, 0.42, 0.09, 0.06)], [0.35, 1.35, DARK], [1.35, 2.15, c]]:
				m.face(xf * (a + Vector3(0, band[1], 0)), xf * (b + Vector3(0, band[1], 0)), xf * (b + Vector3(0, band[0], 0)), xf * (a + Vector3(0, band[0], 0)), band[2], xf.basis * out)
			m.face(xf * (a + Vector3(0, 2.15, 0)), xf * (b + Vector3(0, 2.15, 0)), xf * (b + Vector3(0, 1.6, 0)), xf * (a + Vector3(0, 1.6, 0)), Kit.CK(Kit.PLAIN, col * 0.8), xf.basis * -out)
			var ln := a.distance_to(b)
			if ln > 0.4:
				var mid := (a + b) * 0.5
				if z1 > 0.0:                                              # the bulwark along the side, with a gap for the gangplank
					for r: Array in [[-4.5, -1.2], [1.2, 9.0]]:
						_tug_wall(xf, Vector3(s * 3.12, 1.6, r[0]), Vector3(s * 3.12, 1.6, r[1]))
				else:
					_tug_wall(xf, a * 0.98 + Vector3(0, 1.6, 0), b * 0.98 + Vector3(0, 1.6, 0))
			deck.append(Vector3(a.x, 0, a.z))
		for q in 7:                                                     # tyres
			var z := -3.8 + q * 2.0
			m.tube(xf * Vector3(s * 3.18, 1.0, z), xf * Vector3(s * 3.44, 1.0, z), 0.44, 0.44, 12, RUBBER, true, true)
			m.tube(xf * Vector3(s * 3.44, 1.0, z), xf * Vector3(s * 3.445, 1.0, z), 0.20, 0.20, 10, DARK, false, true)
	m.face(xf * Vector3(-3.2, 2.15, 9), xf * Vector3(3.2, 2.15, 9), xf * Vector3(3.2, -1.2, 9), xf * Vector3(-3.2, -1.2, 9), c, xf.basis * Vector3(0, 0, 1))
	_tug_wall(xf, Vector3(-3.1, 1.6, 8.92), Vector3(3.1, 1.6, 8.92))
	for k in ring.size() - 1:                                         # the deck
		var z0: float = ring[k]
		var z1: float = ring[k + 1]
		m.face(xf * Vector3(-float(half.call(z0)), 1.6, z0), xf * Vector3(float(half.call(z0)), 1.6, z0), xf * Vector3(float(half.call(z1)), 1.6, z1), xf * Vector3(-float(half.call(z1)), 1.6, z1), Kit.C(Kit.METAL, 0.30, 0.42, 0.36), Vector3.UP)
	var pts := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		for z: float in ring:
			pts.append(xf * Vector3(s * float(half.call(z)), 1.6, z))
			pts.append(xf * Vector3(s * float(half.call(z)), -1.0, z))
	sol.hull(pts, "metal")
	# the house, the wheelhouse on it, the funnel behind
	_b(m, xf, -1.5, 1.6, -3.2, 1.5, 4.1, 3.4, PALE)
	_b(m, xf, -1.35, 4.1, -2.6, 1.35, 6.4, 0.6, c)
	_b(m, xf, -1.37, 4.95, -2.4, 1.37, 5.95, 0.4, GLASS, 3 | 16 | 32)
	_b(m, xf, -1.2, 4.95, -2.62, 1.2, 5.95, 0.62, GLASS, 3 | 4 | 8)
	_b(m, xf, -1.6, 6.4, -2.9, 1.6, 6.55, 0.9, PALE)
	for z: float in [-2.0, 0.2, 2.2]:
		for s: float in [-1.51, 1.51]:
			m.tube(xf * Vector3(s * 0.99, 3.1, z), xf * Vector3(s, 3.1, z), 0.24, 0.24, 12, GLASS, true, true)
	m.tube(xf * Vector3(0, 4.1, 2.2), xf * Vector3(0, 6.9, 2.5), 0.62, 0.56, 14, c, false, true)
	m.tube(xf * Vector3(0, 5.8, 2.38), xf * Vector3(0, 6.3, 2.43), 0.60, 0.59, 14, PALE, false, false)
	m.tube(xf * Vector3(0, 6.5, -1.0), xf * Vector3(0, 9.4, -1.0), 0.07, 0.05, 6, PALE)
	_b(m, xf, -0.35, 1.6, 6.2, 0.35, 2.5, 6.9, Kit.C(Kit.METAL, 0.13, 0.14, 0.15))
	for s: float in [-1.0, 1.0]:
		Paint.text(m, xf * Paint.on_wall(Vector3(s * 3.215, 1.77, -1.2), Vector3(s, 0, 0)), nm, 0.55, PALE, 1.1)
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	sol.cbox(xf * Vector3(0, 2.85, 0.1), Vector3(3.0, 2.5, 6.6), yaw, "metal")
	sol.cbox(xf * Vector3(0, 5.3, -1.0), Vector3(2.8, 2.5, 3.3), yaw, "metal")
	sol.cbox(xf * Vector3(0, 2.05, 6.55), Vector3(0.7, 0.9, 0.7), yaw, "metal")
	cover_boxes.append([xf * Vector3(0, 1.6, 0.1), Vector3(3.0, 2.5, 6.6), yaw, g.place_at(g.px(o.x), g.py(o.z))])


func _tug_wall(xf: Transform3D, a: Vector3, b: Vector3) -> void:
	var p := xf * a
	var q := xf * b
	var d := q - p
	sol.cbox((p + q) * 0.5 + Vector3(0, 0.3, 0), Vector3(0.12, 0.6, d.length() + 0.05), atan2(d.x, d.z), "metal")


# ================================================================ where the quokkas live
## Little homes for animals 45 cm tall, each open on one side: a crate on its side full of straw, a box with a blanket and a bowl, a
## big flower pot that fell over, a pallet leaning on a wall with a bed under it. Somebody who works here looks after them.
func nests() -> void:
	var straw := Color(0.84, 0.66, 0.28)
	for i in (plan.get("nests", []) as Array).size():
		var e: Array = plan["nests"][i]
		var o := W(e[1], e[2], Q)
		var yaw := -deg_to_rad(float(e[3]))
		var xf := Transform3D(Basis(Vector3.UP, yaw), o)                   # it opens to -z
		var m := geo(e[1], e[2])
		var n := geo(e[1], e[2], true)
		take(e[1], e[2], 0.6)
		var wide := 0.46                                                 # half as wide as the bed
		match str(e[0]):
			"crate":
				for r: Array in [[-0.50, 0.0, -0.36, -0.46, 0.68, 0.38], [0.46, 0.0, -0.36, 0.50, 0.68, 0.38], [-0.50, 0.64, -0.36, 0.50, 0.68, 0.38], [-0.50, 0.0, 0.34, 0.50, 0.68, 0.38], [-0.50, 0.0, -0.36, 0.50, 0.03, 0.38]]:
					_b(m, xf, r[0], r[1], r[2], r[3], r[4], r[5], PINE)
				for x: float in [-0.51, 0.45]:
					_b(m, xf, x, 0.0, -0.39, x + 0.06, 0.70, -0.35, OAK)
				_b(m, xf, -0.51, 0.63, -0.39, 0.51, 0.70, -0.35, OAK)
				_b(m, xf, -0.51, 0.0, -0.39, 0.51, 0.09, -0.35, OAK)               # (a low sill keeps the straw in)
			"box":
				var card := Color(0.66, 0.49, 0.30, 16 / 255.0)
				for r: Array in [[-0.44, 0.0, -0.32, -0.42, 0.52, 0.34], [0.42, 0.0, -0.32, 0.44, 0.52, 0.34], [-0.44, 0.0, 0.32, 0.44, 0.52, 0.34], [-0.44, 0.0, -0.32, 0.44, 0.02, 0.34], [-0.44, 0.50, -0.05, 0.44, 0.52, 0.34]]:
					_b(m, xf, r[0], r[1], r[2], r[3], r[4], r[5], card)
				m.obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, 0.63, -0.20)), Vector3(0.88, 0.018, 0.36), card, 0)      # the lid, half open
				for s: float in [-1.0, 1.0]:
					m.obox(xf * Transform3D(Basis(Vector3.UP, s * 0.6), Vector3(s * 0.55, 0.26, -0.42)), Vector3(0.018, 0.50, 0.26), card, 0)
				_b(n, xf, -0.40, 0.02, -0.28, 0.40, 0.09, 0.30, Color(0.16, 0.42, 0.60, 12 / 255.0))      # a blanket with stripes
				for q in 4:
					_b(n, xf, -0.40, 0.088, -0.24 + q * 0.14, 0.40, 0.094, -0.20 + q * 0.14, Color(0.90, 0.88, 0.80, 12 / 255.0))
				wide = 0.0
			"tub":
				var clay := Color(0.72, 0.36, 0.22, 16 / 255.0)
				var c := Vector3(0, 0.40, 0)
				for s: float in [1.0, -1.0]:                                   # a pot on its side, seen from outside and inside
					for q in 14:
						var a0 := q * TAU / 14.0
						var a1 := (q + 1) * TAU / 14.0
						var r0 := 0.40 if s > 0.0 else 0.37
						var r1 := 0.30 if s > 0.0 else 0.27
						var pa := c + Vector3(cos(a0) * r0, sin(a0) * r0, -0.38)
						var pb := c + Vector3(cos(a1) * r0, sin(a1) * r0, -0.38)
						var pc := c + Vector3(cos(a1) * r1, sin(a1) * r1 - 0.09, 0.36)
						var pd := c + Vector3(cos(a0) * r1, sin(a0) * r1 - 0.09, 0.36)
						m.day = Vector2(1.0 if s > 0.0 else 0.55, 0.0)
						m.face(xf * pa, xf * pb, xf * pc, xf * pd, clay, xf.basis * (Vector3(cos(a0 + 0.2), sin(a0 + 0.2), 0) * s))
						if s > 0.0:
							m.face(xf * pa, xf * pb, xf * (c + (pb - c) * Vector3(0.90, 0.90, 1.0)), xf * (c + (pa - c) * Vector3(0.90, 0.90, 1.0)), clay, xf.basis * Vector3(0, 0, -1))
					m.day = Vector2(1.0, 0.0)
				m.tube(xf * Vector3(0, 0.31, 0.34), xf * Vector3(0, 0.31, 0.37), 0.30, 0.30, 14, clay, false, true)
				for s: float in [-0.36, 0.36]:                                 # two stones so it doesn't roll
					m.obox(xf * Transform3D(Basis(Vector3(1, 1, 0).normalized(), 0.5), Vector3(s, 0.05, 0.0)), Vector3(0.18, 0.14, 0.22), Kit.C(Kit.CONCRETE, 0.62, 0.60, 0.55), 0)
				wide = 0.26
				var f := xf * Vector3(0.78, 0, 0.05)                          # flowers beside it
				m.tube(f, f + Vector3(0, 0.34, 0), 0.19, 0.25, 12, clay, false, true)
				for q in 60:
					var a := vis.randf() * TAU
					var d := sqrt(vis.randf()) * 0.27
					House.leaf(n, vis, f + Vector3(cos(a) * d, 0.40 + vis.randf() * 0.26, sin(a) * d), vis.randf_range(0.05, 0.085), [Color(0.96, 0.74, 0.14), Color(0.90, 0.28, 0.40), Color(0.16, 0.42, 0.15), Color(0.16, 0.42, 0.15)][q % 4])
				solid(g.px(f.x) - 0.2, g.py(f.z) - 0.2, Q, g.px(f.x) + 0.2, g.py(f.z) + 0.2, Q + 0.5, "stone")
			_:                                                             # a pallet for a roof, on two piles of bricks
				for q in 7:
					_b(m, xf, -0.60 + q * 0.18, 0.62, -0.42, -0.47 + q * 0.18, 0.645, 0.40, PINE)
				for z: float in [-0.40, -0.05, 0.30]:
					_b(m, xf, -0.62, 0.52, z, 0.62, 0.62, z + 0.08, OAK)
				for x: float in [-0.52, 0.40]:
					for q in 5:
						for z: float in [-0.34, -0.02]:
							m.obox(xf * Transform3D(Basis(Vector3.UP, vis.randf_range(-0.07, 0.07)), Vector3(x + 0.06, 0.052 + q * 0.104, z + 0.15 + (0.05 if q % 2 else 0.0))), Vector3(0.14, 0.10, 0.30), Kit.C(Kit.PLAIN, 0.54 + vis.randf() * 0.1, 0.31, 0.23), 0)
				wide = 0.34
				_b(n, xf, -0.36, 0.0, -0.24, 0.36, 0.10, 0.34, Color(0.78, 0.26, 0.20, 12 / 255.0))      # an old cushion
		if wide > 0.0:                                                   # straw, some of it outside
			for q in 90:
				var at_ := Vector3(vis.randf_range(-wide, wide), 0.05 + vis.randf() * 0.10, vis.randf_range(-0.30, 0.32))
				if q % 6 == 0:
					at_ = Vector3(vis.randf_range(-wide, wide) * 1.2, 0.012, vis.randf_range(-0.72, -0.38))
				var a := vis.randf() * PI
				n.obox(xf * Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, vis.randf_range(-0.35, 0.35)), at_), Vector3(0.012, 0.010, vis.randf_range(0.14, 0.26)), Kit.CK(Kit.PLAIN, straw * vis.randf_range(0.78, 1.10)), 1)
		var bowl := xf * Vector3(-0.72, 0, -0.30)                          # water, and something to nibble
		n.tube(bowl, bowl + Vector3(0, 0.07, 0), 0.09, 0.13, 12, [Color(0.10, 0.46, 0.66, 16 / 255.0), Color(0.86, 0.26, 0.16, 16 / 255.0)][i % 2], false, false)
		n.tube(bowl + Vector3(0, 0.045, 0), bowl + Vector3(0, 0.05, 0), 0.115, 0.115, 12, Kit.C(Kit.PLAIN, 0.42, 0.66, 0.76), false, true)
		for q in 5:
			House.leaf(n, vis, xf * Vector3(-0.60 + q * 0.05, 0.03, -0.52 - (q % 2) * 0.05), 0.075, Color(0.26, 0.52, 0.18))
		if str(e[0]) in ["crate", "box"]:                                 # a sign, painted by somebody's child
			var board := xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.80, -0.30) if e[0] == "crate" else Vector3(1.02, 0.40, -0.52))
			if e[0] == "box":
				_b(m, xf, 1.005, 0.0, -0.51, 1.035, 0.40, -0.48, OAK)
			m.obox(board, Vector3(0.46, 0.17, 0.02), PALE, 0)
			Paint.text(m, board * Transform3D(Basis(), Vector3(0, 0, 0.014)), ["HOME", "MIND THE FEET", "", "", "NAP TIME", "QUOKKA INN", "", "HOME"][i % 8], 0.085 if i in [0, 7] else 0.048, Kit.C(Kit.PLAIN, 0.14, 0.34, 0.56), 1.0)
		sol.cbox(xf * Vector3(0, 0.33, 0.02), Vector3(1.0, 0.66, 0.72), yaw, "wood")


# ================================================================ the fence
func chain_link() -> void:
	for e: Array in plan["fence"]:
		var a := W(e[0], e[1], Q)
		var b := W(e[2], e[3], Q)
		var ln := a.distance_to(b)
		var d := (b - a) / ln
		var n := int(ln / 3.0)
		for k in n + 1:
			var p := a + d * (ln * k / n)
			geo(e[0], g.py(p.z)).tube(p, p + Vector3(0, 2.9, 0), 0.04, 0.04, 6, STEEL)
		for k in n:
			var p := a + d * (ln * k / n)
			var q := a + d * (ln * (k + 1) / n)
			var s := wire.v.size()
			wire.quad(p + Vector3(0, 2.75, 0), q + Vector3(0, 2.75, 0), q, p, d.cross(Vector3.UP), Color.WHITE)
			wire.t[s] = Vector2(3.0 * k, 2.75)
			wire.t[s + 1] = Vector2(3.0 * (k + 1), 2.75)
			wire.t[s + 2] = Vector2(3.0 * (k + 1), 0)
			wire.t[s + 3] = Vector2(3.0 * k, 0)
		stop(a, b, 3.2)
	# the gate: a small hut stands inside; two red and white arms, up
	for y: float in [93.8, 102.4]:
		var o := W(272.0, y, Q)
		var m := geo(272.0, y)
		m.box(o.x - 0.25, o.y, o.z - 0.25, o.x + 0.25, o.y + 1.2, o.z + 0.25, RAIL, 1)
		solid(271.75, y - 0.25, Q, 272.25, y + 0.25, Q + 1.2, "metal")
		var s := 1.0 if y < 98.0 else -1.0
		for q in 6:
			m.obox(Transform3D(Basis(Vector3(1, 0, 0), s * 0.30), o + Vector3(0, 1.1, 0) + Basis(Vector3(1, 0, 0), s * -0.22) * Vector3(0, 0.35 + q * 0.7, 0)), Vector3(0.10, 0.70, 0.12), Kit.C(Kit.PLAIN, 0.80, 0.10, 0.07) if q % 2 else PALE, 0)


# ================================================================ things
const OWN_RAD := {"gum": 0.7, "palm": 0.5, "picnic": 1.3, "buoy_red": 1.3, "buoy_green": 1.3, "buoy_yellow": 1.3, "anchor": 1.7, "chain": 1.1, "propeller": 1.9, "pallets": 1.0, "cones": 0.8, "barrier": 1.6, "bags": 1.0, "cargo_net": 1.0, "flagpoles": 0.6, "light_mast": 0.5, "bin": 0.6, "bikes": 1.0, "hydrant": 0.3}

func thing(kind: String, x: float, y: float, yaw: float) -> void:
	if not OWN_RAD.has(kind):
		super.thing(kind, x, y, yaw)
		return
	if not clear_of(x, y, float(OWN_RAD[kind]) * 0.6):
		push_warning("no room for the %s at %.1f, %.1f" % [kind, x, y])
		return
	take(x, y, OWN_RAD[kind])
	var o := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var n := geo(x, y, true)
	var bs := Basis(Vector3.UP, -yaw)
	var xf := Transform3D(bs, o)
	match kind:
		"buoy_red", "buoy_green", "buoy_yellow":
			_buoy(o + Vector3(0, 0.02, 0), 1.15, {"buoy_red": Kit.C(Kit.PLAIN, 0.84, 0.10, 0.07), "buoy_green": Kit.C(Kit.PLAIN, 0.06, 0.50, 0.22), "buoy_yellow": Kit.C(Kit.PLAIN, 0.96, 0.72, 0.06)}[kind], kind != "buoy_green")
			_pillar(o, 1.08, 1.05, "metal")
			_pillar(o + Vector3(0, 1.0, 0), 0.55, 2.6, "metal")
			cover_boxes.append([o, Vector3(1.9, 1.05, 1.9), 0.0, place])
		"anchor":
			var c := Kit.C(Kit.METAL, 0.16, 0.17, 0.19)
			m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.10), Vector3(0, 0.42, 0)), Vector3(3.0, 0.34, 0.36), c, 0)
			for s: float in [-1.0, 1.0]:
				m.obox(xf * Transform3D(Basis(Vector3.UP, s * 0.75), Vector3(-1.05, 0.36, s * 0.62)), Vector3(1.5, 0.42, 0.34), c, 0)
				m.obox(xf * Transform3D(Basis(Vector3.UP, s * 0.75), Vector3(-0.60, 0.44, s * 1.05)), Vector3(0.7, 0.66, 0.16), c, 0)
			m.tube(xf * Vector3(1.55, 0.5, -0.2), xf * Vector3(1.55, 0.5, 0.2), 0.30, 0.30, 10, c, true, true)
			sol.cbox(xf * Vector3(0, 0.4, 0), Vector3(3.1, 0.8, 1.7), -yaw, "metal")
			cover_boxes.append([o, Vector3(3.1, 0.8, 1.7), -yaw, place])
		"chain":
			for q in 30:
				var a := vis.randf() * TAU
				var e := sqrt(vis.randf()) * 0.85
				m.obox(Transform3D(Basis(Vector3(vis.randf() - 0.5, 1, vis.randf() - 0.5).normalized(), vis.randf() * TAU), o + Vector3(cos(a) * e, 0.08 + (0.85 - e) * 0.62, sin(a) * e)), Vector3(0.42, 0.10, 0.24), Kit.C(Kit.METAL, 0.30, 0.22, 0.17), 0)
			sol.cbox(o + Vector3(0, 0.28, 0), Vector3(1.4, 0.56, 1.4), 0.0, "metal")
		"propeller":                                                     # bronze, taller than you
			var c := Kit.C(Kit.PLAIN, 0.74, 0.52, 0.16)
			var ax := bs * Vector3(0, 0, 1)
			var hub := o + Vector3(0, 1.72, 0)
			m.tube(hub - ax * 0.35, hub + ax * 0.45, 0.36, 0.22, 14, c, true, true)
			for q in 4:
				var a := q * PI * 0.5 + 0.78
				var d := bs * Vector3(cos(a), sin(a), 0)
				var t := ax.cross(d)
				for s: float in [1.0, -1.0]:
					var last := hub + d * 0.3
					for e: Array in [[0.7, 0.42], [1.15, 0.62], [1.5, 0.50], [1.68, 0.20]]:
						var now := hub + d * float(e[0])
						var wd := float(e[1])
						var w0 := 0.18 if last.distance_to(hub) < 0.4 else ((last - hub).length() - 0.7) * 0.4 + 0.42
						m.face(last - t * w0 - ax * 0.10, last + t * w0 + ax * 0.10, now + t * wd + ax * 0.12, now - t * wd - ax * 0.12, c, ax * s)
						last = now
			m.obox(xf * Transform3D(Basis(), Vector3(0, 0.15, 0)), Vector3(2.4, 0.3, 0.9), OAK, 1)
			sol.cbox(xf * Vector3(0, 1.6, 0), Vector3(2.9, 3.2, 0.6), -yaw, "metal")
			cover_boxes.append([o, Vector3(2.9, 3.2, 0.6), -yaw, place])
		"pallets":
			var k := 0
			while k < 7:
				var hh := k * 0.145
				for s: float in [-0.42, 0.0, 0.42]:
					m.obox(xf * Transform3D(Basis(), Vector3(s, hh + 0.05, 0)), Vector3(0.1, 0.1, 1.2), OAK, 0)
				m.obox(xf * Transform3D(Basis(), Vector3(0, hh + 0.12, 0)), Vector3(1.0, 0.035, 1.2), PINE, 0)
				k += 1
			sol.cbox(o + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.2), -yaw, "wood")
			cover_boxes.append([o, Vector3(1.0, 1.0, 1.2), -yaw, place])
		"cones":
			for q in 4:
				var p := o + bs * Vector3(-0.9 + q * 0.6, 0, sin(q * 2.0) * 0.2)
				n.box(p.x - 0.17, p.y, p.z - 0.17, p.x + 0.17, p.y + 0.03, p.z + 0.17, DARK, 1)
				n.tube(p, p + Vector3(0, 0.62, 0), 0.13, 0.03, 10, Kit.C(Kit.PLAIN, 0.95, 0.34, 0.04))
				n.tube(p + Vector3(0, 0.28, 0), p + Vector3(0, 0.42, 0), 0.090, 0.066, 10, PALE, false, false)
		"barrier":                                                       # concrete, with stripes
			var c := Kit.C(Kit.CONCRETE, 0.70, 0.68, 0.62)
			m.obox(xf * Transform3D(Basis(), Vector3(0, 0.18, 0)), Vector3(3.0, 0.36, 0.66), c, 1)
			m.obox(xf * Transform3D(Basis(), Vector3(0, 0.66, 0)), Vector3(3.0, 0.72, 0.30), c, 1)
			for q in 5:
				m.obox(xf * Transform3D(Basis(Vector3(0, 0, 1), 0.6), Vector3(-1.2 + q * 0.6, 0.68, 0)), Vector3(0.18, 0.60, 0.312), Kit.C(Kit.PLAIN, 0.84, 0.14, 0.08), 0)
			sol.cbox(o + Vector3(0, 0.51, 0), Vector3(3.0, 1.02, 0.5), -yaw, "concrete")
			cover_boxes.append([o, Vector3(3.0, 1.02, 0.5), -yaw, place])
		"bags":                                                          # big white sacks of rice
			for q in 3:
				var p := o + bs * Vector3(-0.98 + (q % 2) * 0.98 + (0.49 if q == 2 else 0.0), 0.0 if q < 2 else 0.92, 0)
				var sack := Transform3D(bs * Basis(Vector3.UP, 0.05 * q), p)
				var cloth := Kit.C(Kit.BURLAP, 0.80, 0.76, 0.66)
				for e: Array in [[0.10, 0.86, 0.20], [0.46, 0.95, 0.54], [0.80, 0.84, 0.16]]:      # it bulges, and is tied up at the top
					m.obox(sack * Transform3D(Basis(), Vector3(0, e[0], 0)), Vector3(e[1], e[2], e[1]), cloth, 0)
				m.tube(sack * Vector3(0, 0.86, 0), sack * Vector3(0, 0.98, 0), 0.20, 0.10, 9, cloth, false, true)
				for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
					Paint.text(m, sack * Paint.on_wall(Vector3(0, 0.46, 0) + d * 0.482, d), "RICE", 0.24, Kit.C(Kit.PLAIN, 0.12, 0.34, 0.52), 1.0)
			sol.cbox(xf * Vector3(-0.49, 0.46, 0), Vector3(1.94, 0.92, 0.94), -yaw, "sand")
			sol.cbox(xf * Vector3(-0.49, 1.38, 0), Vector3(0.94, 0.92, 0.94), -yaw, "sand")
			cover_boxes.append([xf * Vector3(-0.49, 0, 0), Vector3(1.94, 0.92, 0.94), -yaw, place])
		"cargo_net":                                                     # crates under a net, waiting to be lifted
			for q in 4:
				_crate(m, Transform3D(bs, xf * Vector3(-0.5 + (q % 2) * 1.0, 0.48, -0.5 + (q / 2) * 1.0)), 0.94, PINE if q % 3 else OAK)
			for q in 9:
				var t := -0.96 + q * 0.24
				for e: Array in [[Vector3(t, 0.985, -1.0), Vector3(t, 0.985, 1.0)], [Vector3(-1.0, 0.985, t), Vector3(1.0, 0.985, t)], [Vector3(t, 0.985, 1.0), Vector3(t, 0.0, 1.03)], [Vector3(t, 0.985, -1.0), Vector3(t, 0.0, -1.03)], [Vector3(1.0, 0.985, t), Vector3(1.03, 0.0, t)], [Vector3(-1.0, 0.985, t), Vector3(-1.03, 0.0, t)]]:
					n.tube(xf * (e[0] as Vector3), xf * (e[1] as Vector3), 0.014, 0.014, 4, Kit.C(Kit.PLAIN, 0.10, 0.36, 0.48), false, false)
			sol.cbox(o + Vector3(0, 0.49, 0), Vector3(2.0, 0.98, 2.0), -yaw, "wood")
			cover_boxes.append([o, Vector3(2.0, 0.98, 2.0), -yaw, place])
		"picnic":
			var c := Kit.C(Kit.BOARDS, 0.62, 0.44, 0.26)
			n.obox(xf * Transform3D(Basis(), Vector3(0, 0.74, 0)), Vector3(1.8, 0.06, 0.80), c, 0)
			for s: float in [-0.68, 0.68]:
				n.obox(xf * Transform3D(Basis(), Vector3(0, 0.44, s)), Vector3(1.8, 0.05, 0.28), c, 0)
				for e: float in [-0.7, 0.7]:
					n.obox(xf * Transform3D(Basis(Vector3(1, 0, 0), s * 0.55), Vector3(e, 0.38, s * 0.42)), Vector3(0.08, 0.86, 0.08), OAK, 0)
			m.tube(o + Vector3(0, 0.7, 0), o + Vector3(0, 2.5, 0), 0.03, 0.03, 6, PALE)
			for q in 8:                                                   # a parasol
				var a0 := q * TAU / 8.0
				var a1 := (q + 1) * TAU / 8.0
				var pa := o + Vector3(cos(a0) * 1.5, 2.15, sin(a0) * 1.5)
				var pb := o + Vector3(cos(a1) * 1.5, 2.15, sin(a1) * 1.5)
				var col := PALE if q % 2 else Kit.C(Kit.CLOTH, 0.90, 0.24, 0.14) if int(x) % 2 else Kit.C(Kit.CLOTH, 0.08, 0.50, 0.62)
				m.tri(pa, pb, o + Vector3(0, 2.62, 0), Vector3.UP, col)
				m.day = Vector2(0.6, 0)
				m.tri(pa, pb, o + Vector3(0, 2.60, 0), Vector3.DOWN, col)
				m.day = Vector2(1, 0)
			sol.cbox(o + Vector3(0, 0.38, 0), Vector3(1.8, 0.77, 1.6), -yaw, "wood")
		"flagpoles":
			for q in 3:
				var p := o + Vector3((q - 1) * 3.0, 0, 0)
				m.tube(p, p + Vector3(0, 9.0, 0), 0.06, 0.035, 7, PALE)
				_pillar(p, 0.1, 4.0, "metal")
				var c: Color = [Color(0.95, 0.70, 0.08), Color(0.08, 0.44, 0.62), Color(0.86, 0.20, 0.10)][q]
				for e in 5:
					for s: float in [1.0, -1.0]:
						m.face(p + Vector3(e * 0.4, 8.8 - sin(e * 1.1) * 0.05, sin(e * 1.3) * 0.12), p + Vector3((e + 1) * 0.4, 8.8 - sin((e + 1) * 1.1) * 0.05, sin((e + 1) * 1.3) * 0.12), p + Vector3((e + 1) * 0.4, 7.55 - sin((e + 1) * 1.1) * 0.05, sin((e + 1) * 1.3) * 0.12), p + Vector3(e * 0.4, 7.55 - sin(e * 1.1) * 0.05, sin(e * 1.3) * 0.12), Kit.CK(Kit.CLOTH, c), Vector3(0, 0, s))
		"light_mast":                                                    # floodlights, 24 m up
			m.box(o.x - 0.5, o.y, o.z - 0.5, o.x + 0.5, o.y + 0.7, o.z + 0.5, Kit.C(Kit.CONCRETE, 0.66, 0.64, 0.58), 1)
			m.tube(o, o + Vector3(0, 24.0, 0), 0.24, 0.12, 9, Kit.C(Kit.PLAIN, 0.70, 0.72, 0.72))
			m.box(o.x - 1.3, o.y + 23.4, o.z - 0.14, o.x + 1.3, o.y + 24.4, o.z + 0.14, STEEL)
			for q in 8:
				m.box(o.x - 1.15 + (q % 4) * 0.62, o.y + 23.5 + (q / 4) * 0.44, o.z - 0.20, o.x - 0.72 + (q % 4) * 0.62, o.y + 23.86 + (q / 4) * 0.44, o.z + 0.20, PALE)
			solid(x - 0.5, y - 0.5, o.y, x + 0.5, y + 0.5, o.y + 0.7, "concrete")
			_pillar(o, 0.24, 8.0, "metal")
		"bin":
			for q in 2:
				m.obox(xf * Transform3D(Basis(), Vector3(-0.32 + q * 0.64, 0.55, 0)), Vector3(0.56, 1.05, 0.66), Kit.C(Kit.PLAIN, 0.90, 0.68, 0.08) if q else Kit.C(Kit.PLAIN, 0.16, 0.42, 0.20), 1)
				m.obox(xf * Transform3D(Basis(), Vector3(-0.32 + q * 0.64, 1.10, 0)), Vector3(0.60, 0.07, 0.72), DARK, 1)
			sol.cbox(o + Vector3(0, 0.56, 0), Vector3(1.2, 1.12, 0.66), -yaw, "metal")
		"bikes":
			for q in 3:
				var p := xf * Vector3(-0.8 + q * 0.7, 0, 0)
				var c: Color = [Color(0.8, 0.1, 0.1), Color(0.1, 0.4, 0.7), Color(0.95, 0.7, 0.1)][q]
				for z: float in [-0.5, 0.5]:
					for e in 12:
						var a0 := e * TAU / 12.0
						var a1 := (e + 1) * TAU / 12.0
						n.tube(p + bs * Vector3(0, 0.34 + sin(a0) * 0.33, z + cos(a0) * 0.33), p + bs * Vector3(0, 0.34 + sin(a1) * 0.33, z + cos(a1) * 0.33), 0.018, 0.018, 4, RUBBER, false, false)
				for e: Array in [[Vector3(0, 0.34, 0.5), Vector3(0, 0.78, 0.25)], [Vector3(0, 0.78, 0.25), Vector3(0, 0.80, -0.36)], [Vector3(0, 0.34, -0.5), Vector3(0, 1.0, -0.32)], [Vector3(0, 0.30, 0.02), Vector3(0, 0.80, -0.34)], [Vector3(0, 0.30, 0.02), Vector3(0, 0.90, 0.28)], [Vector3(-0.26, 1.0, -0.32), Vector3(0.26, 1.0, -0.32)]]:
					n.tube(p + bs * (e[0] as Vector3), p + bs * (e[1] as Vector3), 0.018, 0.018, 5, Kit.CK(Kit.PLAIN, c), true, true)
		"hydrant":
			m.tube(o, o + Vector3(0, 0.75, 0), 0.13, 0.12, 10, Kit.C(Kit.PLAIN, 0.84, 0.10, 0.06), false, true)
			m.dome(o + Vector3(0, 0.75, 0), Vector3(0.13, 0.11, 0.13), 10, 4, Kit.C(Kit.PLAIN, 0.84, 0.10, 0.06))
			m.tube(o + Vector3(-0.22, 0.52, 0), o + Vector3(0.22, 0.52, 0), 0.06, 0.06, 8, PALE, true, true)
			_pillar(o, 0.14, 0.8, "metal")
		"gum": _gum(o, m)
		"palm": _palm(o, m)


func _pillar(o: Vector3, r: float, h: float, surf: String) -> void:
	for a: float in [0.0, PI * 0.25]:
		sol.cbox(o + Vector3(0, h * 0.5, 0), Vector3(r * 1.72, h, r * 1.72), a, surf)


## A gum tree: a pale, crooked trunk and loose grey-green crowns that let the sky through.
func _gum(o: Vector3, m: Kit.Geo) -> void:
	var bark := Kit.C(Kit.PLAIN, 0.80, 0.74, 0.64)
	var top := o + Vector3(0.5, 4.6, 0.2)
	m.tube(o - Vector3(0, 0.1, 0), o + Vector3(0.2, 2.4, 0), 0.34, 0.26, 10, bark, false, false)
	m.tube(o + Vector3(0.2, 2.4, 0), top, 0.26, 0.19, 9, bark, false, false)
	_pillar(o, 0.32, 4.0, "wood")
	for q in 6:
		var a := q * 1.05 + 0.4
		var from := o.lerp(top, 0.62 + 0.07 * q)
		var tip := from + Vector3(cos(a) * (2.0 + 0.3 * q), 2.0 + 0.45 * q, sin(a) * (2.0 + 0.2 * q))
		m.tube(from, tip, 0.12, 0.05, 6, bark, false, false)
		for e in 130:
			var d := Vector3(vis.randfn(0.0, 0.5), vis.randfn(0.0, 0.32), vis.randfn(0.0, 0.5)) * 2.0
			House.leaf(m, vis, tip + d, vis.randf_range(0.20, 0.36), Color(0.26, 0.40, 0.20) if e % 3 else Color(0.40, 0.50, 0.28))


func _palm(o: Vector3, m: Kit.Geo) -> void:
	var bark := Kit.C(Kit.WOOD, 0.50, 0.42, 0.32)
	var top := o + Vector3(0.3, 6.4, -0.2)
	var last := o
	for q in 5:
		var p := o.lerp(top, (q + 1) / 5.0) + Vector3(sin(q * 0.8) * 0.06, 0, 0)
		m.tube(last, p, 0.24 - q * 0.018, 0.22 - q * 0.018, 9, bark, false, false)
		last = p
	_pillar(o, 0.24, 4.5, "wood")
	for q in 15:
		var a := q * TAU / 15.0 + (q % 2) * 0.1
		var up := 0.9 if q % 3 == 0 else (0.45 if q % 3 == 1 else 0.05)
		var d := Vector3(cos(a), 0, sin(a))
		var side := d.cross(Vector3.UP)
		var p0 := top
		for e in 6:
			var t := (e + 1) / 6.0
			var p1 := top + d * 2.9 * t + Vector3(0, up * 2.2 * t - 2.7 * t * t, 0)
			var w0 := 0.42 * sin(PI * minf(1.0, (t - 1.0 / 6.0) * 0.86 + 0.14))
			var w1 := 0.42 * sin(PI * minf(1.0, t * 0.86 + 0.14))
			for s: float in [-1.0, 1.0]:
				var dip := Vector3(0, -0.45, 0)
				for f: float in [1.0, -1.0]:
					m.face(p0, p1, p1 + side * s * w1 + dip * w1, p0 + side * s * w0 + dip * w0, Kit.C(Kit.LEAF, 0.20, 0.46, 0.16), Vector3.UP * f)
			p0 = p1
