extends "res://scripts/line/place_fortress_house.gd"
## The Keep (level 13): Scorn's own house, five floors of polished black stone built against the terrace with the landing pad: from its
## roof you walk straight onto the pad. The stairs climb its west end, floor by floor: the great hall with his machines, the guards,
## the war room and the computers, his own rooms, and on top the control room: one long hall with a wall of screens, consoles, a strip
## of windows to the south, and at its east end nothing but glass, the sea, and the big chair with its back to you.
##   chair, chair_look, seat (where you stand beside it), screens: [[top left, top right, bottom right, bottom left, which picture], ...]
##   plinths: [[position, turned, which vehicle], ...]     what stands on them are nodes (place_fortress.gd)

const WIDE := 1.72                     # the stairs

var chair := Vector3.ZERO
var chair_look := Vector3(1, 0, 0)
var seat := Vector3.ZERO
var screens: Array = []
var plinths: Array = []


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	su1 = su0 + WIDE
	for k in floors:                                                 # nobody puts a sofa at the foot of the stairs
		keep[k].append(Rect2(0.0, 0.0, bw - PT, VS + run + 2.2))
	var top := floors - 1
	keep[top].append(Rect2(w - 7.6, T, 7.6 - T, d - T * 2.0))         # the end with the chair
	keep[top].append(Rect2(bw, d - T - 1.3, w - bw - T, 1.3))         # in front of the screens
	keep[top].append(Rect2(bw, d * 0.5 - 0.9, w - bw, 1.9))           # and the way through the middle


## The two great rooms have rows of lights in the ceiling instead of one lamp in the middle.
func _plan_rooms(k: int) -> Array:
	var walls := super._plan_rooms(k)
	if k == 0 or k == floors - 1:
		var r: Dictionary = rooms[k][0]
		r["paint"] = Color(0.34, 0.325, 0.32, 48 / 255.0) if k == 0 else Color(0.27, 0.265, 0.28, 48 / 255.0)
		var l: Light = r["light"]
		for q: Vector2 in _strips(k):
			l.lamps.append(P(q.x, q.y, (k + 1) * fh - SLAB - 0.5))
			l.warm.append(0.80 if k == 0 else 0.62)
	return walls


func _strips(k: int) -> Array:
	var out := []
	if k == 0:
		for v: float in [4.4, d - 4.4]:
			for q in 4:
				out.append(Vector2(lerpf(bw + 2.4, w - 3.0, q / 3.0), v))
	else:
		for q in 4:
			out.append(Vector2(lerpf(bw + 2.4, w - 9.0, q / 3.0), d * 0.5 - 0.05))
		out.append(Vector2(w - 3.3, d * 0.5 - 0.05))                   # over the big chair
	return out


func _draw_strips(k: int) -> void:
	for q: Vector2 in _strips(k):
		var top := (k + 1) * fh - SLAB
		_ibox(q.x - 0.95, q.y - 0.13, top - 0.06, q.x + 0.95, q.y + 0.13, top, Gates.PLATE_DARK, 0)
		_ibox(q.x - 0.90, q.y - 0.05, top - 0.075, q.x + 0.90, q.y + 0.05, top - 0.06, Gates.LIT, 0)


func _hole(k: int) -> Rect2:
	var r := super._hole(k)
	return Rect2(r.position, Vector2(su1 - su0, r.size.y)) if r.size.x > 0.0 else r


func _floor_col(k: int, r: Dictionary) -> Color:
	return Color(0.20, 0.195, 0.205, 48 / 255.0) if k == floors - 1 else super._floor_col(k, r)


func _own_furniture() -> void:
	super._own_furniture()
	var rooms_mesh := inn
	inn = things
	inn.lit = rooms[0][0]["light"]
	_great_hall()
	inn.lit = rooms[floors - 1][0]["light"]
	_control_room()
	inn.lit = null
	inn = rooms_mesh


# ================================================================ the great hall
func _great_hall() -> void:
	var red := Gates.CRIMSON
	var cu := w * 0.5
	_draw_strips(0)
	_ibox(cu - 1.5, T, 0.0, cu + 1.5, d - 3.6, 0.014, red, 1)          # a carpet from the gate, and one to the stairs
	_ibox(bw + 0.2, d - 5.2, 0.0, cu + 1.5, d - 2.6, 0.016, red, 1)
	for s: float in [-1.34, 1.34]:
		_ibox(cu + s - 0.05, T, 0.0, cu + s + 0.05, d - 3.6, 0.018, Gates.BRASS, 1)
	for q in 3:                                                       # pillars in two rows
		for s: float in [-1.0, 1.0]:
			var u := cu + s * (3.6 + q * 3.9)
			if u < bw + 1.6:
				continue
			for v: float in [4.4, d - 4.4]:
				_ibox(u - 0.36, v - 0.36, 0.0, u + 0.36, v + 0.36, 0.30, Gates.BRASS, 1)
				_ibox(u - 0.28, v - 0.28, 0.30, u + 0.28, v + 0.28, fh - SLAB, Black.SLAB, 3)
				_ibox(u - 0.03, v - 0.30, 0.9, u + 0.03, v + 0.30, fh - 0.8, Gates.LIT, 3)
				_ibox(u - 0.40, v - 0.40, fh - SLAB - 0.22, u + 0.40, v + 0.40, fh - SLAB, Gates.BRASS, 2)
				sol.box(o.x + u - 0.32, z0, o.z - v - 0.32, o.x + u + 0.32, z0 + fh - SLAB, o.z - v + 0.32, "stone")
				cover_boxes.append([P(u, v, 0.0), Vector3(0.64, fh - SLAB, 0.64), 0.0, nm])
	for e: Array in [[cu - 7.6, 7.9, "mbt", 2.2], [cu + 7.6, 7.9, "attack_jet", -2.2], [cu + 0.0, d - 1.9, "scout_heli", 3.1]]:      # his machines on plinths, a fifth of their size
		var u := float(e[0])
		var v := float(e[1])
		var half := 1.15 if v < d - 3.0 else 0.95
		_ibox(u - half, v - half, 0.0, u + half, v + half, 0.72, Black.SLAB, 1)
		_ibox(u - half - 0.06, v - half - 0.06, 0.72, u + half + 0.06, v + half + 0.06, 0.80, Gates.BRASS, 0)
		_ibox(u - half * 0.6, v - half - 0.012, 0.28, u + half * 0.6, v - half, 0.48, Gates.BRASS, 0)
		sol.box(o.x + u - half, z0, o.z - v - half, o.x + u + half, z0 + 0.8, o.z - v + half, "stone")
		cover_boxes.append([P(u, v, 0.0), Vector3(half * 2.0, 0.8, half * 2.0), 0.0, nm])
		plinths.append([P(u, v, 0.80), float(e[3]), str(e[2])])
	for s: float in [-1.0, 1.0]:                                      # his sign, on both sides of the gate
		var u := cu + s * 5.2
		_ibox(u - 1.0, T, 0.7, u + 1.0, T + 0.05, 3.1, Gates.PLATE_DARK, 0)
		Gates.meridian(inn, Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), P(u, T + 0.05, 2.0)), 0.66, Gates.BLACK, Gates.BRASS, Gates.BRASS)


# ================================================================ the control room
func _control_room() -> void:
	var k := floors - 1
	var h := k * fh
	var black := Kit.C(Kit.PLAIN, 0.028, 0.030, 0.034)
	_draw_strips(k)
	# the wall of screens along the blind north wall: two rows, the lower one leaning back
	var n := 9
	var u0 := bw + 0.9
	var u1 := w - 7.9
	var each := (u1 - u0) / n
	_ibox(u0 - 0.15, d - T - 0.20, h + 0.55, u1 + 0.15, d - T, h + fh - 0.34, black, 0)
	for i in n:
		for j in 2:
			var a := u0 + i * each + 0.05
			var b := a + each - 0.10
			var lo := h + (0.70 if j == 0 else 2.02)
			var hi := lo + (1.24 if j == 0 else 1.18)
			var t := 0.21
			var which: int = [0, 3, 1, 5, 2, 4, 3, 5, 1, 3, 4, 2, 0, 5, 1, 3, 4, 2][i + j * n]
			if j == 1 and i in [3, 4, 5]:                             # the big one in the middle: the world, and strings to one place
				if i == 3:
					screens.append([P(a, d - T - t, hi), P(a + each * 3.0 - 0.10, d - T - t, hi), P(a + each * 3.0 - 0.10, d - T - t, lo), P(a, d - T - t, lo), 0])
				continue
			screens.append([P(a, d - T - t, hi), P(b, d - T - t, hi), P(b, d - T - t, lo), P(a, d - T - t, lo), which])
	_ibox(u0 - 0.2, d - T - 0.26, h + 0.42, u1 + 0.2, d - T, h + 0.56, Gates.BRASS, 0)
	for i in 6:                                                       # their light on the floor in front of them
		var u := lerpf(u0, u1, (i + 0.5) / 6.0)
		lamps_real.append([P(u, d - 2.4, h + 1.6), 0.55, 5.5, Color(0.36, 0.95, 0.85)])
	# two rows of consoles: one looks at the screens, the other out of the windows
	for e: Array in [[d * 0.5 + 2.35, 1.0, 5], [d * 0.5 - 2.55, -1.0, 5]]:
		for i in int(e[2]):
			var u := lerpf(u0 + 1.2, u1 - 1.2, float(i) / (int(e[2]) - 1))
			_console(k, u, float(e[0]), float(e[1]))
	# lines of brass in the floor, a carpet to the chair
	_ibox(bw + 0.6, d * 0.5 - 0.95, h, w - 5.2, d * 0.5 + 0.85, h + 0.014, Gates.CRIMSON, 1)
	for v: float in [d * 0.5 - 0.95, d * 0.5 + 0.77]:
		_ibox(bw + 0.6, v, h, w - 5.2, v + 0.08, h + 0.018, Gates.BRASS, 1)
	# the end with the glass: his chair looks at the sea, with its back to whoever comes in
	var cu := w - 3.3
	var cv := d * 0.5 - 0.05
	chair = P(cu, cv, h)
	seat = P(cu - 1.35, cv - 0.75, h)
	lamps_real.append([P(cu - 3.5, cv - 1.5, h + 2.35), 5.5, 6.5, Color(1.0, 0.82, 0.62)])      # you see his face when he turns round
	lamps_real.append([P(cu + 1.6, cv + 0.9, h + 2.6), 1.5, 5.0, Color(0.62, 0.78, 1.0)])      # and his outline against the dark window wall
	for q in 3:
		lamps_real.append([P(lerpf(bw + 2.4, w - 11.0, q / 2.0), cv, h + fh - SLAB - 0.6), 1.3, 7.5, Color(1.0, 0.76, 0.50)])
	inn.tube(P(cu, cv, h), P(cu, cv, h + 0.05), 2.3, 2.25, 40, Black.SLAB, false, true)
	inn.tube(P(cu, cv, h + 0.05), P(cu, cv, h + 0.056), 2.12, 2.12, 40, Gates.BRASS, false, true)
	inn.tube(P(cu, cv, h + 0.056), P(cu, cv, h + 0.062), 2.02, 2.02, 40, Gates.CRIMSON, false, true)
	var hide := Kit.C(Kit.PLAIN, 0.070, 0.045, 0.040)
	var bit := func(a0: float, b0: float, h0: float, a1: float, b1: float, h1: float, c: Color) -> void:      # a towards the window, b north
		_ibox(cu + a0, cv + b0, h + h0, cu + a1, cv + b1, h + h1, c, 0)
	inn.tube(P(cu, cv, h + 0.06), P(cu, cv, h + 0.40), 0.10, 0.10, 12, Gates.BRASS, false, false)
	for q in 5:
		var an := q * TAU / 5.0
		inn.obox(Transform3D(Basis(Vector3.UP, an), P(cu, cv, h + 0.12) + Vector3(cos(an), 0, -sin(an)) * 0.24), Vector3(0.50, 0.06, 0.08), Gates.BRASS, 0)
	bit.call(-0.42, -0.44, 0.40, 0.42, 0.44, 0.56, hide)
	bit.call(-0.56, -0.48, 0.52, -0.38, 0.48, 1.78, hide)
	bit.call(-0.60, -0.40, 1.70, -0.40, 0.40, 1.92, hide)
	bit.call(-0.60, -0.02, 0.60, -0.565, 0.02, 1.86, Gates.BRASS)
	for s: float in [-1.0, 1.0]:
		bit.call(-0.42, s * 0.50 - 0.07, 0.56, 0.34, s * 0.50 + 0.07, 0.80, hide)
		bit.call(-0.44, s * 0.50 - 0.08, 0.80, 0.38, s * 0.50 + 0.08, 0.85, Gates.BRASS)
	Gates.meridian(inn, Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), P(cu - 0.60, cv, h + 1.30)), 0.24, Gates.BLACK, Gates.BRASS, Gates.BRASS)
	sol.box(o.x + cu - 0.58, z0 + h, o.z - cv - 0.52, o.x + cu + 0.42, z0 + h + 0.85, o.z - cv + 0.52, "wood")
	sol.box(o.x + cu - 0.60, z0 + h + 0.85, o.z - cv - 0.48, o.x + cu - 0.38, z0 + h + 1.92, o.z - cv + 0.48, "wood")
	# beside it: a little table with a chess game he has nearly won, and a telescope
	var tu := cu + 0.7
	var tv := cv + 1.25
	inn.tube(P(tu, tv, h + 0.06), P(tu, tv, h + 0.62), 0.05, 0.05, 10, Gates.BRASS, false, false)
	inn.tube(P(tu, tv, h + 0.62), P(tu, tv, h + 0.66), 0.36, 0.36, 20, Black.SLAB, true, true)
	for q in 9:
		var a := rng.randf() * TAU
		var p := P(tu + cos(a) * 0.20, tv + sin(a) * 0.20, h + 0.66)
		var c := Gates.BLACK if q % 3 else Kit.C(Kit.PLAIN, 0.70, 0.66, 0.56)
		inn.tube(p, p + Vector3(0, 0.07, 0), 0.020, 0.010, 7, c, false, true)
	sol.box(o.x + tu - 0.30, z0 + h, o.z - tv - 0.30, o.x + tu + 0.30, z0 + h + 0.66, o.z - tv + 0.30, "wood")
	var su := w - 1.7
	var sv := d - 3.3
	for q in 3:
		var a := q * TAU / 3.0 + 0.4
		inn.tube(P(su + cos(a) * 0.45, sv + sin(a) * 0.45, h), P(su, sv, h + 1.25), 0.025, 0.025, 6, Rooms.DARKOAK, true, true)
	inn.tube(P(su - 0.55, sv, h + 1.22), P(su + 0.60, sv, h + 1.52), 0.055, 0.080, 12, Gates.BRASS, true, true)
	sol.box(o.x + su - 0.35, z0 + h, o.z - sv - 0.35, o.x + su + 0.35, z0 + h + 1.3, o.z - sv + 0.35, "wood")


## A desk with lit instruments and a chair. s = 1: whoever sits there looks north, -1: south.
func _console(k: int, u: float, v: float, s: float) -> void:
	var h := k * fh
	var steel := Gates.PLATE_DARK
	var lo := v if s > 0.0 else v - 0.9
	_ibox(u - 1.15, lo, h, u + 1.15, lo + 0.9, h + 0.74, steel, 1)
	_ibox(u - 1.20, lo - 0.04, h + 0.74, u + 1.20, lo + 0.94, h + 0.79, Kit.C(Kit.PLAIN, 0.045, 0.048, 0.052), 0)
	_ibox(u - 1.18, lo + (0.88 if s > 0.0 else -0.05), h + 0.10, u + 1.18, lo + (0.95 if s > 0.0 else 0.02), h + 0.16, Gates.LIT, 0)
	for q in 3:
		var a := u - 0.74 + q * 0.74
		var b := lo + (0.62 if s > 0.0 else 0.28)
		_ibox(a - 0.30, b - 0.03, h + 0.84, a + 0.30, b + 0.03, h + 1.24, Kit.C(Kit.PLAIN, 0.025, 0.026, 0.030), 0)
		var z := b - 0.036 * s
		if s > 0.0:
			screens.append([P(a - 0.27, z, h + 1.21), P(a + 0.27, z, h + 1.21), P(a + 0.27, z, h + 0.87), P(a - 0.27, z, h + 0.87), 1 + (q + int(u)) % 5])
		else:
			screens.append([P(a + 0.27, z, h + 1.21), P(a - 0.27, z, h + 1.21), P(a - 0.27, z, h + 0.87), P(a + 0.27, z, h + 0.87), 1 + (q + int(u)) % 5])
		_ibox(a - 0.02, b - 0.02, h + 0.79, a + 0.02, b + 0.02, h + 0.86, steel, 0)
		for e in 4:
			_ibox(a - 0.24 + e * 0.13, lo + (0.18 if s > 0.0 else 0.62), h + 0.79, a - 0.17 + e * 0.13, lo + (0.25 if s > 0.0 else 0.69), h + 0.81, [Gates.GREEN, Gates.LIT, Gates.RED, Gates.PALE][(e + q) % 4], 0)
	var cv := lo - 0.42 if s > 0.0 else lo + 1.32                      # its chair
	inn.tube(P(u, cv, h), P(u, cv, h + 0.44), 0.05, 0.05, 8, Gates.STEEL, false, false)
	_ibox(u - 0.24, cv - 0.24, h + 0.44, u + 0.24, cv + 0.24, h + 0.52, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.065), 0)
	_ibox(u - 0.24, cv - 0.24 * s - 0.03, h + 0.60, u + 0.24, cv - 0.24 * s + 0.03, h + 1.08, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.065), 0)
	sol.box(o.x + u - 1.18, z0 + h, o.z - lo - 0.92, o.x + u + 1.18, z0 + h + 1.02, o.z - lo + 0.02, "metal")
	cover_boxes.append([P(u, lo + 0.45, h), Vector3(2.36, 1.02, 0.94), 0.0, nm])


# ================================================================ from outside
## (No long red banners here, on purpose: with a black sign on them they'd look like the flags of a real, terrible time.)
## Fins from the ground to over the roof, a brow over the control room, his sign, light that runs up the stone. You see this from
## the beach: small and lit at first, then bigger with every gate.
func _more_outside() -> void:
	var top := floors * fh
	var f := _frame("S")
	var stone := Black.SLAB
	for i in range(0, nu + 1):                                        # fins between the windows
		var a := i * bw
		if i in [nu / 2, nu / 2 + 1]:
			continue
		var wide := 0.34 if i > 0 and i < nu else 0.8
		var from := clampf(a - wide * 0.5, -0.06, w - wide + 0.06)
		var deep := 0.62 if i > 0 and i < nu else 1.0
		fbox(shell, f, from, from + wide, -0.3, top - 0.9, -deep, 0.0, stone, 1)
		fbox(shell, f, from + wide * 0.5 - 0.035, from + wide * 0.5 + 0.035, 0.6, top - fh - 0.6, -deep - 0.02, -deep, Gates.LIT, 1)
		_sbox(f, from, from + wide, -0.3, top - 0.9, -deep, 0.0, "stone", -1)
	# the brow, and brass under the great window
	fbox(shell, f, -0.8, w + 0.8, top - 0.95, top - 0.35, -1.5, 0.0, stone, 0)
	fbox(shell, f, -0.84, w + 0.84, top - 1.05, top - 0.95, -1.54, 0.0, Gates.BRASS, 0)
	fbox(shell, f, -0.8, w + 0.8, top - 0.36, top - 0.02, -1.1, 0.0, Black.CAST_DARK, 0)
	fbox(shell, f, -0.4, w + 0.4, top - fh + 0.10, top - fh + 0.62, -0.72, 0.0, stone, 0)
	fbox(shell, f, -0.4, w + 0.4, top - fh + 0.62, top - fh + 0.70, -0.76, 0.0, Gates.BRASS, 0)
	for q in 12:                                                      # lamps under the brow
		var a := lerpf(0.8, w - 0.8, q / 11.0)
		fbox(det, f, a - 0.16, a + 0.16, top - 1.08, top - 1.05, -1.2, -0.9, Gates.LIT, 0)
	# the gate: a frame of black stone three metres deep, his sign over it
	var c := (nu / 2 + 0.5) * bw
	for s: float in [-1.0, 1.0]:
		var p := c + s * 2.55
		fbox(shell, f, p - 0.75, p + 0.75, -0.3, 6.9, -1.7, 0.0, stone, 1)
		fbox(shell, f, p - 0.06, p + 0.06, 0.4, 6.4, -1.72, -1.70, Gates.LIT, 1)
		_sbox(f, p - 0.75, p + 0.75, -0.3, 6.9, -1.7, 0.0, "stone", -1)
	fbox(shell, f, c - 3.3, c + 3.3, 6.9, 8.9, -1.8, 0.0, stone, 0)
	fbox(shell, f, c - 3.36, c + 3.36, 6.82, 6.95, -1.86, 0.0, Gates.BRASS, 0)
	fbox(shell, f, c - 1.8, c + 1.8, 3.5, 6.9, -0.5, 0.0, Black.CAST_DARK, 0)
	_sbox(f, c - 3.3, c + 3.3, 6.9, 8.9, -1.8, 0.0, "stone", -1)
	Gates.meridian(shell, Transform3D(Basis(Vector3(1, 0, 0), Vector3.UP, Vector3(0, 0, 1)), fp(f, c, 11.2, -0.66)), 1.75, Gates.BLACK, Gates.BRASS, Gates.BRASS)
	fbox(shell, f, c - 2.1, c + 2.1, 9.0, 13.4, -0.64, 0.0, stone, 0)
	# the east end is all glass on top: a frame of brass round it
	var e := _frame("E")
	fbox(shell, e, 0.0, d, top - 0.95, top - 0.30, -0.9, 0.0, stone, 0)
	fbox(shell, e, 0.0, d, top - fh + 0.10, top - fh + 0.62, -0.5, 0.0, stone, 0)
	for i in nv + 1:
		var a := clampf(i * bh, 0.12, d - 0.12)
		fbox(shell, e, a - 0.10, a + 0.10, top - fh + 0.6, top - 0.9, -0.34, 0.0, Gates.BRASS, 3)
	# pylons at the corners, with red lamps for whoever flies here
	for q: Vector2 in [Vector2(-0.35, -0.35), Vector2(w - 0.85, -0.35)]:
		var p := P(q.x, q.y, 0.0)
		shell.box(p.x, p.y - 0.3, p.z - 1.2, p.x + 1.2, p.y + top + 3.4, p.z, stone, 1)
		shell.box(p.x - 0.05, p.y + top + 3.4, p.z - 1.25, p.x + 1.25, p.y + top + 3.55, p.z + 0.05, Gates.BRASS, 0)
		shell.dome(Vector3(p.x + 0.6, p.y + top + 3.55, p.z - 0.6), Vector3(0.20, 0.26, 0.20), 12, 5, Gates.RED, 0.0)
		sol.box(p.x, p.y - 0.3, p.z - 1.2, p.x + 1.2, p.y + top + 3.4, p.z, "stone")
