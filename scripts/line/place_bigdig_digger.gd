extends RefCounted
## The great digger: a bucket-wheel excavator, 50 m from the wheel to the end of its tail and 24 m high, that you can climb. All of it
## is drawn in world coordinates where it stands, looking north; place_bigdig.gd hangs it in a node that can lean and fall.
##   geo, sol, walls     the whole machine but its wheel          wheel   the wheel, round its own middle at `hub`, turning about x
##   feet                [spot beside the east crawler, beside the west one]
##   decks               the heights people can stand at (above the ground), lowest first

const Kit := preload("res://scripts/line/town_kit.gd")
const Steel := preload("res://scripts/line/place_bigdig_steel.gd")

const PAINT := Color(0.66, 0.36, 0.07, 7 / 255.0)
const PAINT2 := Color(0.58, 0.30, 0.07, 7 / 255.0)
const PALE := Color(0.62, 0.57, 0.46, 7 / 255.0)
const DARK := Color(0.12, 0.12, 0.125, 7 / 255.0)
const STEEL := Color(0.27, 0.26, 0.25, 7 / 255.0)
const LIT := Color(1.0, 0.70, 0.36, 13 / 255.0)
const WINDOW := Color(0.62, 0.36, 0.14, 13 / 255.0)
const TEETH := Color(0.40, 0.40, 0.39, 7 / 255.0)

const DECK := 5.9
const ROOF := 9.2
const HIGH := 24.0
const R := 5.2                          # the wheel

var geo := Kit.Geo.new()
var sol := Kit.Sol.new()
var walls: Array = []
var wheel := Kit.Geo.new()
var hub := Vector3.ZERO
var feet: Array = []
var o := Vector3.ZERO                   # the middle of its crawlers, on the ground
var st: Steel


func L(u: float, v: float, h: float) -> Vector3:                    # u metres east, v north, h up
	return o + Vector3(u, h, -v)


func bx(u0: float, v0: float, h0: float, u1: float, v1: float, h1: float, col: Color, hard: bool = true, skip: int = 0) -> void:
	geo.box(o.x + u0, o.y + h0, o.z - v1, o.x + u1, o.y + h1, o.z - v0, col, skip)
	if hard:
		sol.box(o.x + u0, o.y + h0, o.z - v1, o.x + u1, o.y + h1, o.z - v0, "metal")


func make(at: Vector3) -> void:
	o = at
	st = Steel.new(geo, sol, walls)
	hub = L(0.0, 27.5, 6.9)
	feet = [L(7.8, 0.0, 0.0), L(-7.8, 0.0, 0.0)]
	_feet_and_frame()
	_main_deck()
	_house()
	_mast()
	_boom()
	_tail()
	_wheel()


func _feet_and_frame() -> void:
	for s: float in [-1.0, 1.0]:
		st.crawler(L(s * 5.2, 0, 0), 3.2, 12.0, 2.7, STEEL)
		bx(s * 5.2 - 1.2, -2.4, 2.72, s * 5.2 + 1.2, 2.4, 3.5, PAINT2)
		for v: float in [-2.6, 2.6]:
			st.strut(L(s * 5.2, v, 2.6), L(s * 2.2, v * 0.7, 4.6), 0.55, PAINT)
	bx(-6.2, -2.0, 3.4, 6.2, 2.0, 4.5, PAINT)
	geo.tube(L(0, 0, 2.2), L(0, 0, 4.4), 1.6, 2.6, 20, DARK, true, false)
	geo.tube(L(0, 0, 4.4), L(0, 0, 5.2), 4.0, 4.0, 32, STEEL, true, true)
	geo.tube(L(0, 0, 5.2), L(0, 0, DECK - 0.3), 3.6, 3.7, 32, PAINT2, false, false)
	for q in 28:                                                   # the great ring's teeth
		var a := TAU * q / 28.0
		geo.obox(Transform3D(Basis(Vector3.UP, -a), L(0, 0, 4.8) + Vector3(cos(a), 0, sin(a)) * 4.05), Vector3(0.22, 0.5, 0.34), DARK, 0)
	sol.cbox(L(0, 0, 4.9), Vector3(6.8, 1.6, 6.8), 0.0, "metal")
	sol.cbox(L(0, 0, 4.9), Vector3(6.8, 1.6, 6.8), PI * 0.25, "metal")


func _main_deck() -> void:
	bx(-6.0, -11.0, DECK - 0.45, 6.0, 9.0, DECK - 0.06, PAINT2, false)
	bx(-6.0, -11.0, DECK - 0.06, 6.0, 9.0, DECK, Steel.GRATE, false)
	sol.box(o.x - 6.0, o.y + DECK - 0.45, o.z - 9.0, o.x + 6.0, o.y + DECK, o.z + 11.0, "metal")
	var h := DECK
	# railings: openings for the stairs (east), and the way out along the boom (north)
	for e: Array in [[-6, -10.95, 6, -10.95], [-5.95, -11, -5.95, 9], [5.95, -11, 5.95, -6.0], [5.95, -4.2, 5.95, 9], [-6, 8.95, 1.4, 8.95], [3.1, 8.95, 6, 8.95]]:
		st.rail(L(e[0], e[1], h), L(e[2], e[3], h))
	# up from the ground: two flights along the east side
	st.flight(L(7.15, -16.4, 0.0), L(7.15, -12.0, 2.95), 1.8)
	st.deck(L(6.25, -12.0, 2.95), L(8.05, -10.4, 0), [["N"], ["S"]])
	st.flight(L(7.15, -10.4, 2.95), L(7.15, -6.0, h), 1.8)
	st.deck(L(6.0, -6.0, h), L(8.05, -4.2, 0), [["W"], ["S", 0.2, 2.05]])
	for v: float in [-11.9, -10.5]:
		for u: float in [6.3, 8.0]:
			st.strut(L(u, v, -0.1), L(u, v, 2.8), 0.12, DARK, true)
	# things on the deck
	bx(-5.6, 5.2, h, -4.2, 7.9, h + 1.05, STEEL)
	bx(3.6, 4.4, h, 5.4, 5.8, h + 1.15, PALE)
	bx(3.7, 6.2, h, 5.0, 7.3, h + 0.8, PAINT)
	bx(-5.7, -10.4, h, -4.6, -8.6, h + 1.2, PALE)
	geo.tube(L(4.9, -8.9, h), L(4.9, -8.9, h + 1.5), 0.55, 0.55, 14, PAINT, false, true)
	sol.cbox(L(4.9, -8.9, h + 0.75), Vector3(0.95, 1.5, 0.95), 0.0, "metal")


## The machine house: a room with an engine in it, doors at both ends; stairs up to its roof on the west side.
func _house() -> void:
	var h := DECK
	var t := 0.14
	var top := ROOF - 0.12
	# walls: [u0, v0, u1, v1, doors as [from, to]]
	bx(-4.0, -9.9, h, -4.0 + t, -1.2, top, PAINT)
	bx(4.0 - t, -9.9, h, 4.0, -1.2, top, PAINT)
	for e: Array in [[-1.2 - t, -1.2, 0.7], [-9.9, -9.9 + t, -0.7]]:
		var c := float(e[2])
		bx(-4.0, e[0], h, c - 0.7, e[1], top, PAINT)
		bx(c + 0.7, e[0], h, 4.0, e[1], top, PAINT)
		bx(c - 0.7, e[0], h + 2.3, c + 0.7, e[1], top, PAINT)
		bx(c - 0.82, float(e[0]) - 0.03, h, c - 0.7, float(e[1]) + 0.03, h + 2.42, DARK, false)
		bx(c + 0.7, float(e[0]) - 0.03, h, c + 0.82, float(e[1]) + 0.03, h + 2.42, DARK, false)
	bx(-4.25, -10.15, top, 4.25, -0.95, ROOF, PALE)
	for q in 5:                                                    # lit windows, seen from far away
		var v := -8.9 + q * 1.65
		for s: float in [-1.0, 1.0]:
			bx(s * 4.02 - 0.02, v, h + 1.35, s * 4.02 + 0.02, v + 1.1, h + 2.15, WINDOW, false)
	for q in 9:                                                    # ribs
		var v := -9.7 + q * 1.05
		for s: float in [-1.0, 1.0]:
			bx(s * 4.03 - 0.03, v, h, s * 4.03 + 0.03, v + 0.08, top, PAINT2, false)
	geo.day = Vector2(0.55, 0.55)                                  # inside: an engine, a drum of cable, a switchboard
	bx(-1.9, -7.6, h, 0.1, -3.6, h + 1.3, STEEL)
	bx(-1.6, -7.2, h + 1.3, -0.2, -4.0, h + 1.75, PAINT)
	geo.tube(L(1.6, -7.4, h + 0.75), L(1.6, -5.4, h + 0.75), 0.72, 0.72, 18, DARK, true, true)
	geo.tube(L(1.6, -7.5, h + 0.75), L(1.6, -7.4, h + 0.75), 0.92, 0.92, 18, PAINT, true, true)
	geo.tube(L(1.6, -5.4, h + 0.75), L(1.6, -5.3, h + 0.75), 0.92, 0.92, 18, PAINT, true, true)
	sol.box(o.x + 0.9, o.y + h, o.z + 5.2, o.x + 2.4, o.y + h + 1.6, o.z + 7.6, "metal")
	bx(-3.84, -8.8, h, -3.4, -6.4, h + 1.95, PALE)
	for q in 4:
		bx(-3.4, -8.6 + q * 0.55, h + 1.3, -3.37, -8.35 + q * 0.55, h + 1.5, LIT if q % 2 else Color(0.2, 0.8, 0.3, 13 / 255.0), false)
	geo.tube(L(0, -5.5, top - 0.15), L(0, -5.5, top - 0.05), 0.3, 0.3, 12, LIT, true, false)
	geo.day = Vector2(1.0, 0.0)
	# the roof: railings, and the stairs up to it
	for e: Array in [[-4.2, -10.1, 4.2, -10.1], [4.2, -10.1, 4.2, -1.0], [-4.2, -1.0, 4.2, -1.0], [-4.2, -10.1, -4.2, -8.1], [-4.2, -6.5, -4.2, -1.0]]:
		st.rail(L(e[0], e[1], ROOF), L(e[2], e[3], ROOF))
	st.flight(L(-5.1, -1.9, h), L(-5.1, -6.5, ROOF), 1.6)
	st.deck(L(-5.9, -8.1, ROOF), L(-4.25, -6.5, 0), [["E"], ["N"]])
	bx(1.6, -8.8, ROOF, 3.4, -6.8, ROOF + 1.1, STEEL)
	geo.tube(L(-2.6, -8.9, ROOF), L(-2.6, -8.9, ROOF + 2.6), 0.24, 0.20, 12, DARK, false, true)
	sol.cbox(L(-2.6, -8.9, ROOF + 1.2), Vector3(0.45, 2.4, 0.45), 0.0, "metal")


func _mast() -> void:
	var foot := DECK
	for s: float in [-1.0, 1.0]:
		st.strut(L(s * 3.3, 3.4, foot), L(s * 0.9, 1.2, HIGH), 0.42, PAINT, true)
		st.strut(L(s * 3.3, 0.0, foot), L(s * 0.9, 0.6, HIGH), 0.34, PAINT, true)
		var n := 6
		for k in n:
			var a := float(k) / n
			var b := float(k + 1) / n
			var p := func(t: float, back: bool) -> Vector3:
				return L(s * lerpf(3.3, 0.9, t), lerpf(0.0 if back else 3.4, 0.6 if back else 1.2, t), lerpf(foot, HIGH, t))
			st.strut(p.call(a, k % 2 == 0), p.call(b, k % 2 == 1), 0.12, PAINT2)
			st.strut(p.call(b, true), p.call(b, false), 0.12, PAINT2)
	for k in 5:
		var t := (k + 1) / 5.0
		var w := lerpf(3.3, 0.9, t)
		var h := lerpf(foot, HIGH, t)
		if k > 0:
			st.strut(L(-w, lerpf(3.4, 1.2, t), h), L(w, lerpf(3.4, 1.2, t), h), 0.16, PAINT2)
	bx(-1.3, 0.2, HIGH - 0.3, 1.3, 1.6, HIGH + 0.25, PAINT)
	for s: float in [-0.7, 0.7]:
		geo.tube(L(s - 0.12, 0.9, HIGH + 0.75), L(s + 0.12, 0.9, HIGH + 0.75), 0.75, 0.75, 20, STEEL, true, true)
	geo.dome(L(0, 0.9, HIGH + 1.6), Vector3(0.14, 0.18, 0.14), 8, 4, Color(1.0, 0.10, 0.04, 13 / 255.0), -PI * 0.5)
	# the ropes that carry both ends
	for s: float in [-0.75, 0.75]:
		for e: Array in [[L(s, 1.0, HIGH + 1.4), L(s * 1.6, 22.0, 9.9)], [L(s, 1.0, HIGH + 1.4), L(s * 1.6, 14.0, 9.7)], [L(s, 0.8, HIGH + 1.4), L(s * 3.0, -15.6, 13.0)], [L(s, 0.8, HIGH + 1.4), L(s * 3.0, -13.2, 13.0)]]:
			geo.tube(e[0], e[1], 0.055, 0.055, 5, DARK, false, false)


## The arm with the wheel at its end: a lattice, the belt inside it, a walkway along it, the driver's cab.
func _boom() -> void:
	var a := L(-0.6, 4.0, 6.6)
	var b := L(-0.6, 24.5, 7.0)
	st.girder(a, b, 2.5, 2.7, PAINT, 2.3, 0.17)
	st.strut(L(-0.6, 4.0, 7.0), L(-0.6, 25.0, 7.25), 0.9, DARK)
	sol.hull(PackedVector3Array([a + Vector3(-1.2, 0, 0), a + Vector3(1.2, 0, 0), a + Vector3(-1.2, 2.7, 0), a + Vector3(1.2, 2.7, 0), b + Vector3(-1.2, 0, 0), b + Vector3(1.2, 0, 0), b + Vector3(-1.2, 2.7, 0), b + Vector3(1.2, 2.7, 0)]), "metal")
	for s: float in [-1.0, 1.0]:                                    # the fork that holds the wheel
		st.strut(L(-0.6 + s * 1.2, 23.6, 7.6), hub + Vector3(s * 1.45, 0, 0), 0.5, PAINT, true)
		st.strut(L(-0.6 + s * 1.2, 23.6, 9.6), hub + Vector3(s * 1.45, 0.3, 0), 0.3, PAINT2)
		geo.tube(hub + Vector3(s * 1.15, 0, 0), hub + Vector3(s * 1.95, 0, 0), 0.75, 0.60, 18, STEEL, true, true)
	geo.tube(hub + Vector3(1.9, 0, 0), hub + Vector3(3.0, 0, 0), 0.62, 0.62, 16, PAINT, true, true)
	# the walkway: out over the edge of the ground the wheel eats
	st.flight(L(2.25, 9.0, DECK), L(2.25, 11.2, 7.0), 1.7)
	st.deck(L(1.4, 11.2, 7.0), L(3.1, 21.4, 0), [["S"], ["N"]])
	st.deck(L(1.4, 21.4, 7.0), L(4.4, 23.6, 0), [["S", 0.0, 1.7]])
	for v: float in [12.5, 16.5, 20.5, 23.0]:
		st.strut(L(0.4, v, 6.7), L(2.9, v, 6.85), 0.14, DARK)
	# the driver's cab, hung on the west side: glass all round, lit
	bx(-4.2, 10.2, 6.2, -2.1, 13.0, 6.5, PAINT)
	bx(-4.2, 10.2, 8.5, -2.1, 13.0, 8.75, PAINT)
	bx(-4.15, 10.25, 6.5, -2.15, 12.95, 7.0, PALE)
	bx(-4.12, 10.3, 7.0, -2.18, 12.9, 8.5, Color(0.42, 0.27, 0.12, 13 / 255.0), false)
	for u: float in [-4.15, -2.2]:
		for v: float in [10.25, 11.6, 12.9]:
			st.strut(L(u, v, 6.5), L(u, v, 8.5), 0.09, DARK)
	sol.box(o.x - 4.2, o.y + 6.2, o.z - 13.0, o.x - 2.1, o.y + 8.75, o.z - 10.2, "metal")
	for q in 2:                                                    # lamps that look at the wheel
		geo.tube(L(-1.9 + q * 2.6, 24.6, 10.2), L(-1.9 + q * 2.6, 24.9, 10.05), 0.2, 0.26, 10, LIT, false, true)


func _tail() -> void:
	# the counterweight, on the back of the machine house
	for s: float in [-1.0, 1.0]:
		st.strut(L(s * 3.0, -4.0, ROOF), L(s * 2.6, -16.6, 10.0), 0.4, PAINT)
		st.strut(L(s * 3.0, -9.8, DECK), L(s * 2.6, -13.6, 10.0), 0.3, PAINT2)
	bx(-3.4, -17.2, 9.7, 3.4, -13.0, 12.9, STEEL)
	for q in 5:
		bx(-3.46, -17.0 + q * 0.95, 9.9, 3.46, -16.4 + q * 0.95, 12.7, PAINT if q % 2 == 0 else DARK, false)
	# the belt that carries the ore away: under the deck and out to the south
	var a := L(0, -5.0, 3.6)
	var b := L(0, -29.6, 6.0)
	st.girder(a, b, 1.7, 1.5, PAINT2, 2.0, 0.11)
	st.strut(a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0), 0.7, DARK)
	sol.hull(PackedVector3Array([a + Vector3(-0.85, 0, 0), a + Vector3(0.85, 0, 0), a + Vector3(-0.85, 1.5, 0), a + Vector3(0.85, 1.5, 0), b + Vector3(-0.85, 0, 0), b + Vector3(0.85, 0, 0), b + Vector3(-0.85, 1.5, 0), b + Vector3(0.85, 1.5, 0)]), "metal")
	bx(-1.1, -30.6, 5.6, 1.1, -29.2, 7.9, PAINT, true)


## The wheel: a drum with ten buckets, each with teeth.
func _wheel() -> void:
	var w := wheel
	var half := 0.95
	for s: float in [-1.0, 1.0]:
		w.tube(Vector3(s * half, 0, 0), Vector3(s * (half - 0.16), 0, 0), R - 0.55, R - 0.55, 40, PAINT, true, true)
		w.tube(Vector3(s * (half + 0.02), 0, 0), Vector3(s * (half + 0.10), 0, 0), R - 1.6, R - 1.7, 32, PAINT2, false, true)
		w.tube(Vector3(s * (half + 0.10), 0, 0), Vector3(s * (half + 0.24), 0, 0), 1.3, 1.1, 24, STEEL, false, true)
		for q in 10:
			var a := TAU * q / 10.0
			w.obox(Transform3D(Basis(Vector3.RIGHT, a), Basis(Vector3.RIGHT, a) * Vector3(s * (half + 0.10), 2.5, 0)), Vector3(0.12, 2.6, 0.30), DARK, 0)
	w.tube(Vector3(-half, 0, 0), Vector3(half, 0, 0), R - 0.9, R - 0.9, 40, DARK, false, false)
	for q in 10:
		var a := TAU * (q + 0.5) / 10.0
		var b := Basis(Vector3.RIGHT, a)
		var c := func(x: float, y: float, z: float) -> Vector3: return b * Vector3(x, y, z)
		var col := PAINT if q % 2 == 0 else PAINT2
		var ha := half + 0.22
		# a scoop: back, floor, two sides
		for e: Array in [[[-ha, R - 0.7, -0.75], [ha, R - 0.7, -0.75], [ha, R + 0.05, -0.62], [-ha, R + 0.05, -0.62]], [[-ha, R + 0.05, -0.62], [ha, R + 0.05, -0.62], [ha, R + 0.02, 0.72], [-ha, R + 0.02, 0.72]]]:
			var p: Array = e.map(func(v: Array) -> Vector3: return c.call(v[0], v[1], v[2]))
			for s: float in [-1.0, 1.0]:
				w.face(p[0], p[1], p[2], p[3], col, ((p[2] as Vector3) - (p[0] as Vector3)).cross((p[1] as Vector3) - (p[0] as Vector3)) * s)
		for x: float in [-ha, ha]:
			for s: float in [-1.0, 1.0]:
				w.face(c.call(x, R - 0.7, -0.75), c.call(x, R + 0.05, -0.62), c.call(x, R + 0.02, 0.72), c.call(x, R - 0.7, 0.55), col, b * Vector3(s, 0, 0))
		for k in 5:
			var x := lerpf(-ha + 0.1, ha - 0.1, k / 4.0)
			w.obox(Transform3D(b, c.call(x, R + 0.10, 0.80)), Vector3(0.13, 0.16, 0.52), TEETH, 0)
