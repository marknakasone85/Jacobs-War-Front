extends "res://scripts/line/place_airfield_props.gd"
## What stands about in the Big Dig: the mine train's track and its trestle bridge, stairs up the walls, conveyor belts, the lift's
## tower, haul trucks, heaps of ore, lamps, cactuses, and the invisible edges. The plan's own keys:
##   "rails": [[x, y, h], ...]                      the top of the track, a point every few metres
##   "towers": [{"at": [x, y], "from", "to", "off": [heights above "from"], "east": x}]     stairs in a steel tower (place_bigdig_steel.gd):
##                                                  x, y = its south-west corner; a bridge goes from its top to "east"
##   "decks_steel": [{"rect": [x, y, w, d], "h", "open": [["N"] or ["N", from, to]], "legs": height they stand on, "roof": true}]
##   "belts": [{"from": [x, y, h], "to": [x, y, h], "w": 2.4, "roof": true, "legs": [metres along it, ...]}]
##   "lift": {"x", "y", "w", "d", "low", "high", "top", "edge": x of the platform's edge}
##   "heaps": [[x, y, rx, ry, h], ...]              ore and spoil: too steep to stand on
##   "slabs": [[x, y, w, d], ...]                   concrete laid on the ground, with a warning stripe round it
##   "guard": [[rim, y0, y1], ...]                  an invisible edge along a rim where it's too deep to fall
##   "lookout": [x0, y0, x1, y1]                    the terrace on the rim
## and in "things": hauler, lamp_mast, cactus, washing (length), sign (text), cones, spool, silo (height), pipes_stack, goal, telescope, flag

const Steel := preload("res://scripts/line/place_bigdig_steel.gd")
const Stone := preload("res://scripts/line/place_bigdig_look.gd")
const Digger := preload("res://scripts/line/place_bigdig_digger.gd")

const GOLD := Color(0.74, 0.44, 0.05, 7 / 255.0)
const GOLD2 := Color(0.60, 0.35, 0.05, 7 / 255.0)
const TIMBER := Color(0.36, 0.25, 0.16, 2 / 255.0)
const RAIL_COL := Color(0.42, 0.34, 0.28, 7 / 255.0)
const LAMP := Color(1.0, 0.72, 0.40, 13 / 255.0)
const DUSK := Color(0.52, 0.31, 0.13, 13 / 255.0)       # a lit window by daylight
const GREEN := Color(0.20, 0.29, 0.15, 18 / 255.0)

var belt := Kit.Geo.new()              # the moving belts (UV: place_bigdig_look.gd belt())
var digger := Digger.new()
var fences: Array = []                 # railings I made: they're in `walls`


func parts() -> Array:
	return [_slabs, _track, _towers, _belts, _lift, _great_digger, _low_places, sandbag_walls, low_walls, things, _heaps, _ends, edges]


func _reserve() -> void:
	super._reserve()
	for e: Array in plan.get("mounts", []):
		take(e[0], e[1], 1.4)


# ================================================================ things by name
func things() -> void:
	for e: Array in plan.get("things", []):
		var x := float(e[1])
		var y := float(e[2])
		var yaw := deg_to_rad(float(e[3])) if e.size() > 3 else 0.0
		place = g.place_at(x, y)
		match str(e[0]):
			"hauler": _hauler(x, y, yaw)
			"lamp_mast": _lamp_mast(x, y, yaw)
			"cactus": _cactus(x, y, float(e[4]) if e.size() > 4 else 1.0)
			"washing": _washing(x, y, yaw, float(e[4]) if e.size() > 4 else 5.0)
			"sign": _sign_board(x, y, yaw, str(e[4]))
			"cones": _cones(x, y, yaw)
			"spool": _spool(x, y, yaw)
			"pipes": _pipe_stack(x, y, yaw)
			"goal": _goal(x, y, yaw)
			"telescope": _telescope(x, y, yaw)
			"flag": _flag(x, y)
			"pallets": _pallets(x, y)
			"silo": _silo(x, y, float(e[4]) if e.size() > 4 else 12.0)
			_: put_thing(str(e[0]), x, y, yaw)


func _steel(x: float, y: float) -> Steel:
	return Steel.new(geo(x, y), sol, walls)


## A dump truck as big as a house: its nose at -Z.
func _hauler(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-1.0, 1.0]:
		for e: Array in [[-3.1, 1.05, 2.45], [2.5, 1.9, 2.15]]:
			var c := Vector3(s * float(e[2]), 1.62, e[0])
			var hw := float(e[1]) * 0.5
			m.tube(xf * (c - Vector3(hw, 0, 0)), xf * (c + Vector3(hw, 0, 0)), 1.62, 1.62, 24, RUBBER, true, true)
			for k in 3:
				m.tube(xf * (c + Vector3(s * (hw - 0.02), 0, 0)), xf * (c + Vector3(s * (hw + 0.03 + k * 0.05), 0, 0)), 0.95 - k * 0.22, 0.90 - k * 0.22, 16, GOLD if k != 1 else DARK, true, true)
			for q in 14:                                            # its tread
				var a := TAU * q / 14.0
				m.obox(xf * Transform3D(Basis(Vector3.RIGHT, a), c + Vector3(0, cos(a) * 1.62, sin(a) * 1.62)), Vector3(float(e[1]) * 0.96, 0.14, 0.26), RUBBER, 0)
	_b(m, xf, -1.35, 1.2, -4.4, 1.35, 2.3, 4.4, DARK)
	_b(m, xf, -2.3, 2.3, -4.9, 2.3, 3.7, -2.2, GOLD)                                           # bonnet and grille
	for q in 9:
		_b(m, xf, -1.35 + q * 0.31, 1.5, -5.0, -1.15 + q * 0.31, 3.5, -4.88, DARK)
	_b(m, xf, -3.0, 3.7, -5.1, 3.0, 3.86, -1.9, GOLD2)                                         # the deck round the cab
	_b(m, xf, -2.9, 1.25, -5.2, 2.9, 1.65, -4.7, GOLD2)
	for s: float in [-1.0, 1.0]:
		_b(m, xf, s * 2.45 - 0.28, 1.9, -5.02, s * 2.45 + 0.28, 2.3, -4.85, Kit.C(Kit.PLAIN, 0.80, 0.76, 0.62))
		m.tube(xf * Vector3(s * 2.95, 3.86, -5.05), xf * Vector3(s * 2.95, 4.9, -5.05), 0.03, 0.03, 5, DARK)
	m.tube(xf * Vector3(-2.95, 4.86, -5.05), xf * Vector3(2.95, 4.86, -5.05), 0.03, 0.03, 5, DARK, true, true)
	m.tube(xf * Vector3(-2.95, 4.4, -5.05), xf * Vector3(2.95, 4.4, -5.05), 0.03, 0.03, 5, DARK, true, true)
	for q in 10:                                                                              # the ladder across its nose
		_b(m, xf, -1.9 + q * 0.34, 1.65 + q * 0.21, -5.5, -1.5 + q * 0.34, 1.70 + q * 0.21, -5.1, STEEL)
	m.tube(xf * Vector3(-1.9, 2.5, -5.5), xf * Vector3(1.6, 4.7, -5.5), 0.03, 0.03, 5, DARK, true, true)
	_b(m, xf, -2.6, 3.86, -4.6, -0.5, 5.55, -2.3, GOLD)                                       # the cab
	_b(m, xf, -2.45, 4.5, -4.64, -0.65, 5.35, -4.58, Kit.C(Kit.PLAIN, 0.08, 0.10, 0.12))
	_b(m, xf, -2.64, 4.5, -4.4, -2.58, 5.35, -2.6, Kit.C(Kit.PLAIN, 0.08, 0.10, 0.12))
	_b(m, xf, 0.6, 3.86, -3.9, 2.5, 4.7, -2.3, GOLD2)
	# the body it tips: a deep tray with a lip over the cab
	var lo := [Vector3(-2.7, 3.55, -1.9), Vector3(2.7, 3.55, -1.9), Vector3(2.7, 2.65, 4.6), Vector3(-2.7, 2.65, 4.6)]
	var hi := [Vector3(-3.1, 5.75, -2.1), Vector3(3.1, 5.75, -2.1), Vector3(3.1, 4.75, 5.2), Vector3(-3.1, 4.75, 5.2)]
	for q in 4:
		var a: Vector3 = lo[q]
		var b: Vector3 = lo[(q + 1) % 4]
		var c: Vector3 = hi[(q + 1) % 4]
		var d: Vector3 = hi[q]
		var out := (a + b) * 0.5 - Vector3(0, 3.0, 1.5)
		m.face(xf * a, xf * b, xf * c, xf * d, GOLD, xf.basis * Vector3(out.x, 0, out.z))
		if q != 2:
			m.face(xf * a, xf * b, xf * c, xf * d, STEEL, xf.basis * -Vector3(out.x, 0, out.z))
	m.face(xf * lo[0], xf * lo[1], xf * lo[2], xf * lo[3], GOLD2, Vector3.DOWN)
	_b(m, xf, -3.1, 5.72, -5.0, 3.1, 5.92, -2.05, GOLD)
	for q in 5:                                                                               # ribs down its sides
		var t := q / 4.0
		for s: float in [-1.0, 1.0]:
			var p := (lo[0] as Vector3).lerp(lo[3], t)
			var r := (hi[0] as Vector3).lerp(hi[3], t)
			m.tube(xf * Vector3(s * absf(p.x), p.y, p.z), xf * Vector3(s * absf(r.x), r.y, r.z), 0.10, 0.10, 5, GOLD2, true, true)
	if rng.randf() < 0.7:                                                                     # a load of ore
		m.dome(xf * Vector3(0, 4.4, 1.2), Vector3(2.5, 1.7, 3.0), 13, 5, Stone.RUBBLE, 0.0)
	_s(xf, yaw, -2.95, 0.0, -5.1, 2.95, 3.9, 4.5, "metal")
	_s(xf, yaw, -3.0, 3.9, -4.9, 3.0, 5.9, 5.1, "metal")
	cover_boxes.append([xf.origin, Vector3(5.9, 3.9, 9.6), yaw, place])
	for q in 5:
		var p := xf * Vector3(0, 0, -4.0 + q * 2.0)
		take(g.px(p.x), g.py(p.z), 3.2)


func _lamp_mast(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 0.5):
		return
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var bs := Basis(Vector3.UP, yaw)
	m.box(c.x - 0.5, c.y - 0.2, c.z - 0.5, c.x + 0.5, c.y + 0.5, c.z + 0.5, Kit.C(Kit.CONCRETE, 0.52, 0.45, 0.38), 1)
	m.tube(c + Vector3(0, 0.5, 0), c + Vector3(0, 8.6, 0), 0.13, 0.08, 8, STEEL, false, true)
	m.obox(Transform3D(bs, c + Vector3(0, 8.5, 0)), Vector3(2.4, 0.10, 0.10), STEEL, 0)
	for q in 4:
		var o := c + Vector3(0, 8.62, 0) + bs * Vector3(-0.95 + q * 0.63, 0, -0.1)
		var t := Transform3D(bs * Basis(Vector3.RIGHT, -0.55), o)
		m.obox(t, Vector3(0.48, 0.36, 0.22), DARK, 0)
		m.obox(t * Transform3D(Basis(), Vector3(0, 0, -0.115)), Vector3(0.40, 0.28, 0.02), LAMP, 0)
	sol.cbox(c + Vector3(0, 0.25, 0), Vector3(1.0, 0.6, 1.0), 0.0, "concrete")
	sol.cbox(c + Vector3(0, 4.4, 0), Vector3(0.22, 8.2, 0.22), 0.0, "metal")
	take(x, y, 0.6)


## A cardon: one thick ribbed stem, a few arms.
func _cactus(x: float, y: float, s: float) -> void:
	var c := W(x, y, g.ground(x, y) - 0.1)
	var m := geo(x, y)
	var stem := func(a: Vector3, b: Vector3, r: float) -> void:
		m.tube(a, b, r, r * 0.94, 9, GREEN, false, false)
		m.dome(b, Vector3(r * 0.94, r * 0.9, r * 0.94), 9, 4, GREEN, 0.0)
		for q in 9:
			var an := TAU * q / 9.0
			m.tube(a + Vector3(cos(an), 0, sin(an)) * r, b + Vector3(cos(an), 0, sin(an)) * r * 0.94, 0.028 * s, 0.024 * s, 3, Color(0.42, 0.42, 0.24, 18 / 255.0), false, false)
	var tall := rng.randf_range(3.0, 4.6) * s
	stem.call(c, c + Vector3(0, tall, 0), 0.26 * s)
	for q in 2 + rng.randi() % 3:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var h := tall * rng.randf_range(0.32, 0.6)
		var e := c + Vector3(0, h, 0) + d * 0.75 * s
		m.tube(c + Vector3(0, h - 0.15, 0) + d * 0.2 * s, e, 0.16 * s, 0.17 * s, 8, GREEN, false, false)
		m.dome(e, Vector3.ONE * 0.175 * s, 8, 6, GREEN, -PI * 0.5)
		stem.call(e, e + Vector3(0, tall * rng.randf_range(0.25, 0.45), 0), 0.17 * s)
	sol.cbox(c + Vector3(0, tall * 0.5, 0), Vector3(0.5, tall, 0.5) * Vector3(s, 1, s), 0.0, "wood")
	take(x, y, 0.5 * s)


func _washing(x: float, y: float, yaw: float, ln: float) -> void:
	var d := Vector3(cos(yaw), 0, -sin(yaw)) * ln * 0.5
	var c := W(x, y, g.ground(x, y))
	Rooms.laundry(geo(x, y), c - d, c + d, 2.25, vis, true)
	for s: float in [-1.0, 1.0]:
		sol.cbox(c + d * s + Vector3(0, 1.1, 0), Vector3(0.12, 2.2, 0.12), 0.0, "wood")
		take(x + d.x * s, y - d.z * s, 0.3)


func _sign_board(x: float, y: float, yaw: float, text: String) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var look := Vector3(sin(yaw), 0, -cos(yaw))                    # compass
	var side := look.cross(Vector3.UP)
	var hw := 0.105 * text.length() + 0.3
	for s: float in [-1.0, 1.0]:
		var p := c + side * s * (hw - 0.15)
		m.tube(p - Vector3(0, 0.2, 0), p + Vector3(0, 2.3, 0), 0.05, 0.05, 6, STEEL, false, true)
		sol.cbox(p + Vector3(0, 1.1, 0), Vector3(0.12, 2.3, 0.12), 0.0, "metal")
	m.obox(Transform3D(Basis(Vector3.UP, atan2(look.x, look.z)), c + Vector3(0, 1.95, 0) + look * 0.02), Vector3(hw * 2.0, 0.62, 0.03), GOLD, 0)
	for q: float in [0.045, -0.005]:                                 # on both sides
		labels.append([text, c + Vector3(0, 1.95, 0) + look * q, look * (1.0 if q > 0.01 else -1.0), 0.34, Color(0.08, 0.07, 0.06)])
	take(x, y, 0.8)


func _cones(x: float, y: float, yaw: float) -> void:
	for q in 4:
		var p := W(x + cos(yaw) * (q - 1.5) * 1.5, y + sin(yaw) * (q - 1.5) * 1.5, 0)
		p.y = g.ground(g.px(p.x), g.py(p.z))
		var m := geo(x, y, true)
		m.box(p.x - 0.2, p.y, p.z - 0.2, p.x + 0.2, p.y + 0.04, p.z + 0.2, Kit.C(Kit.PLAIN, 0.72, 0.22, 0.03), 1)
		m.tube(p + Vector3(0, 0.04, 0), p + Vector3(0, 0.62, 0), 0.15, 0.035, 10, Kit.C(Kit.PLAIN, 0.80, 0.25, 0.03), false, true)
		m.tube(p + Vector3(0, 0.26, 0), p + Vector3(0, 0.40, 0), 0.108, 0.080, 10, Kit.C(Kit.PLAIN, 0.82, 0.78, 0.70), false, false)


## A cable drum, lying on its rim.
func _spool(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.1):
		return
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for s: float in [-1.0, 1.0]:
		m.tube(xf * Vector3(s * 0.62, 1.05, 0), xf * Vector3(s * 0.72, 1.05, 0), 1.05, 1.05, 22, OAK, true, true)
		m.tube(xf * Vector3(s * 0.72, 1.05, 0), xf * Vector3(s * 0.75, 1.05, 0), 0.2, 0.2, 10, STEEL, true, true)
	m.tube(xf * Vector3(-0.62, 1.05, 0), xf * Vector3(0.62, 1.05, 0), 0.78, 0.78, 20, DARK, false, false)
	_s(xf, yaw, -0.75, 0.0, -0.95, 0.75, 1.95, 0.95, "wood")
	cover_boxes.append([xf.origin, Vector3(1.5, 1.95, 1.9), yaw, place])
	take(x, y, 1.1)


func _pipe_stack(x: float, y: float, yaw: float) -> void:
	if not clear_of(x, y, 1.6):
		return
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	for e: Vector2 in [Vector2(-0.66, 0.32), Vector2(0, 0.32), Vector2(0.66, 0.32), Vector2(-0.33, 0.88), Vector2(0.33, 0.88)]:
		m.tube(xf * Vector3(e.x, e.y, -2.6), xf * Vector3(e.x, e.y, 2.6), 0.32, 0.32, 14, Kit.C(Kit.METAL, 0.36, 0.33, 0.29), false, false)
		for s: float in [-1.0, 1.0]:
			m.tube(xf * Vector3(e.x, e.y, s * 2.58), xf * Vector3(e.x, e.y, s * 2.60), 0.27, 0.27, 14, Kit.C(Kit.PLAIN, 0.02, 0.02, 0.02), true, true)
	for s: float in [-1.8, 1.8]:
		_b(m, xf, -1.05, 0.0, s - 0.08, 1.05, 0.12, s + 0.08, OAK, 1)
	_s(xf, yaw, -0.98, 0.0, -2.6, 0.98, 1.18, 2.6, "metal")
	cover_boxes.append([xf.origin, Vector3(1.96, 1.18, 5.2), yaw, place])
	for q in 3:
		var p := xf * Vector3(0, 0, -1.8 + q * 1.8)
		take(g.px(p.x), g.py(p.z), 1.1)


## A football goal: miners play too.
func _goal(x: float, y: float, yaw: float) -> void:
	var xf := _xf(x, y, yaw)
	var m := geo(x, y)
	var white := Kit.C(Kit.PAINT, 0.80, 0.77, 0.70)
	for s: float in [-1.0, 1.0]:
		m.tube(xf * Vector3(s * 1.6, -0.1, 0), xf * Vector3(s * 1.6, 2.0, 0), 0.05, 0.05, 7, white)
		m.tube(xf * Vector3(s * 1.6, 2.0, 0), xf * Vector3(s * 1.6, 0.0, 1.0), 0.03, 0.03, 5, white)
		sol.cbox(xf * Vector3(s * 1.6, 1.0, 0), Vector3(0.12, 2.0, 0.12), yaw, "wood")
	m.tube(xf * Vector3(-1.6, 2.0, 0), xf * Vector3(1.6, 2.0, 0), 0.05, 0.05, 7, white, true, true)
	take(x, y, 1.8)


func _telescope(x: float, y: float, yaw: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var d := Vector3(sin(yaw), -0.12, -cos(yaw)).normalized()
	m.tube(c, c + Vector3(0, 0.1, 0), 0.26, 0.22, 12, STEEL, false, true)
	m.tube(c + Vector3(0, 0.1, 0), c + Vector3(0, 1.15, 0), 0.07, 0.06, 9, STEEL, false, true)
	m.tube(c + Vector3(0, 1.32, 0) - d * 0.32, c + Vector3(0, 1.32, 0) + d * 0.42, 0.10, 0.15, 12, GOLD, true, true)
	m.box(c.x - 0.12, c.y + 1.1, c.z - 0.12, c.x + 0.12, c.y + 1.28, c.z + 0.12, DARK)
	sol.cbox(c + Vector3(0, 0.7, 0), Vector3(0.3, 1.4, 0.3), 0.0, "metal")
	take(x, y, 0.4)


func _flag(x: float, y: float) -> void:                           # a wind sock, not a country's flag
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.tube(c, c + Vector3(0, 6.2, 0), 0.06, 0.04, 7, GALV, false, true)
	var p := c + Vector3(0.05, 6.0, 0)
	for q in 5:
		var a := p + Vector3(q * 0.36, -q * 0.05, q * 0.05)
		m.tube(a, a + Vector3(0.36, -0.05, 0.05), 0.24 - q * 0.03, 0.21 - q * 0.03, 10, Kit.C(Kit.CLOTH, 0.76, 0.26, 0.05) if q % 2 == 0 else Kit.C(Kit.CLOTH, 0.80, 0.76, 0.68), false, false)
	sol.cbox(c + Vector3(0, 1.5, 0), Vector3(0.14, 3.0, 0.14), 0.0, "metal")
	take(x, y, 0.3)


## An ore silo: a steel cylinder on a concrete ring, a ladder, a pointed roof.
func _silo(x: float, y: float, tall: float) -> void:
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	var r := 2.7
	var tin := Kit.C(Kit.METAL, 0.50, 0.38, 0.28)
	m.tube(c - Vector3(0, 0.3, 0), c + Vector3(0, 0.7, 0), r + 0.25, r + 0.2, 24, Kit.C(Kit.CONCRETE, 0.55, 0.46, 0.38), false, true)
	m.tube(c + Vector3(0, 0.7, 0), c + Vector3(0, tall, 0), r, r, 28, tin, false, false)
	m.tube(c + Vector3(0, tall, 0), c + Vector3(0, tall + 1.7, 0), r + 0.12, 0.5, 28, Kit.C(Kit.METAL, 0.44, 0.27, 0.18), false, true)
	m.tube(c + Vector3(0, tall + 1.7, 0), c + Vector3(0, tall + 2.1, 0), 0.55, 0.55, 12, STEEL, false, true)
	var bands := roundi(tall / 1.5)
	for q in bands:
		var h := 0.9 + q * (tall - 1.1) / (bands - 1)
		m.tube(c + Vector3(0, h, 0), c + Vector3(0, h + 0.12, 0), r + 0.05, r + 0.05, 28, STEEL if q % 3 else GOLD2, true, true)
	var d := Vector3(0, 0, 1)                                          # the ladder: looks only
	for s: float in [-0.22, 0.22]:
		m.tube(c + d * (r + 0.16) + Vector3(s, 0.6, 0), c + d * (r + 0.16) + Vector3(s, tall + 0.9, 0), 0.03, 0.03, 5, GOLD, true, true)
	for q in int(tall / 0.4):
		m.tube(c + d * (r + 0.16) + Vector3(-0.22, 0.8 + q * 0.4, 0), c + d * (r + 0.16) + Vector3(0.22, 0.8 + q * 0.4, 0), 0.018, 0.018, 4, GOLD, false, false)
	for q in 2:                                                        # (round: two boxes)
		sol.cbox(c + Vector3(0, tall * 0.5, 0), Vector3(r * 1.86, tall + 0.6, r * 1.86), q * PI * 0.25, "metal")
		cover_boxes.append([c, Vector3(r * 1.86, 3.0, r * 1.86), q * PI * 0.25, place])
	take(x, y, r + 0.5)


func _pallets(x: float, y: float) -> void:                        # sacks of explosive on a pallet, under a net
	if not clear_of(x, y, 1.0):
		return
	var c := W(x, y, g.ground(x, y))
	var m := geo(x, y)
	m.box(c.x - 0.75, c.y, c.z - 0.6, c.x + 0.75, c.y + 0.14, c.z + 0.6, PINE, 1)
	for q in 12:
		Rooms.bag(m, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), c + Vector3(-0.36 + (q % 2) * 0.72, 0.28 + (q / 4) * 0.27, -0.29 + ((q / 2) % 2) * 0.58)), Vector3(0.70, 0.30, 0.55), Kit.C(Kit.BURLAP, 0.66, 0.60, 0.46))
	sol.cbox(c + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.2), 0.0, "sand")
	cover(x, y, c.y, Vector3(1.5, 0.98, 1.2), 0.0)
	take(x, y, 1.0)


# ================================================================ the mine train's track
func _track() -> void:
	var way: Array = plan.get("rails", [])
	if way.size() < 2:
		return
	var pts := way.map(func(e: Array) -> Vector3: return W(e[0], e[1], e[2]))
	var acc := 0.0
	var next_sleeper := 0.0
	var next_leg := 0.0
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		var ln := a.distance_to(b)
		var dir := (b - a) / ln
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		var side := flat.cross(Vector3.UP)
		var mid := (a + b) * 0.5
		var m := geo(g.px(mid.x), g.py(mid.z))
		var tilt := Basis(side, side.cross(dir), -dir)
		for s: float in [-0.55, 0.55]:
			m.obox(Transform3D(tilt, mid + side * s - Vector3(0, 0.055, 0)), Vector3(0.075, 0.11, ln + 0.03), RAIL_COL, 0)
		var gm := g.ground(g.px(mid.x), g.py(mid.z))
		var high := mid.y - gm
		take(g.px(mid.x), g.py(mid.z), 1.5)
		while next_sleeper < acc + ln:
			var p := a + dir * (next_sleeper - acc)
			m.obox(Transform3D(Basis(side, Vector3.UP, -flat), p - Vector3(0, 0.17, 0)), Vector3(1.75 + rng.randf() * 0.12, 0.13, 0.22), TIMBER, 0)
			next_sleeper += 0.68
		if high < 0.35:                                            # on the ground: only what sticks out of it
			if high > 0.18:
				sol.cbox(mid - Vector3(0, 0.12 + high * 0.5, 0), Vector3(1.8, high, ln), atan2(flat.x, flat.z), "wood")
		elif high < 1.6:                                           # a bank of ballast
			var hw := 1.1
			var g0 := g.ground(g.px(a.x), g.py(a.z))
			var g1 := g.ground(g.px(b.x), g.py(b.z))
			var top := [a - side * hw - Vector3(0, 0.16, 0), a + side * hw - Vector3(0, 0.16, 0), b + side * hw - Vector3(0, 0.16, 0), b - side * hw - Vector3(0, 0.16, 0)]
			var low := [a - side * (hw + (a.y - g0) * 0.8), a + side * (hw + (a.y - g0) * 0.8), b + side * (hw + (b.y - g1) * 0.8), b - side * (hw + (b.y - g1) * 0.8)]
			for q in 4:
				low[q].y = (g0 if q < 2 else g1) - 0.1
			m.face(top[0], top[1], top[2], top[3], Stone.RUBBLE, Vector3.UP)
			m.face(top[1], top[2], low[2], low[1], Stone.RUBBLE, side + Vector3.UP)
			m.face(top[0], top[3], low[3], low[0], Stone.RUBBLE, -side + Vector3.UP)
			sol.hull(PackedVector3Array(top + low), "gravel")
		else:                                                      # the trestle
			for s: float in [-0.62, 0.62]:
				m.obox(Transform3D(tilt, mid + side * s - Vector3(0, 0.44, 0)), Vector3(0.24, 0.40, ln + 0.05), TIMBER, 0)
			sol.cbox(mid - Vector3(0, 0.42, 0), Vector3(1.7, 0.6 + absf(b.y - a.y), ln), atan2(flat.x, flat.z), "wood")
			for s: float in [-1.0, 1.0]:                           # a thin rail for the men who mend it
				m.tube(a + side * s * 1.02 + Vector3(0, 0.75, 0), b + side * s * 1.02 + Vector3(0, 0.75, 0), 0.025, 0.025, 4, TIMBER, false, false)
			while next_leg < acc + ln:
				var p := a + dir * (next_leg - acc)
				_bent(m, p, flat, side)
				next_leg += 5.2
		acc += ln
		next_leg = maxf(next_leg, acc)
	# buffers at the end
	var e: Vector3 = pts[-1]
	var d: Vector3 = (pts[-1] - pts[-2] as Vector3).normalized()
	var sd := d.cross(Vector3.UP)
	var m2 := geo(g.px(e.x), g.py(e.z))
	e += d * 5.4
	m2.obox(Transform3D(Basis(sd, Vector3.UP, -d), e + Vector3(0, 0.75, 0)), Vector3(2.0, 0.34, 0.34), RED, 0)
	for s: float in [-0.6, 0.6]:
		m2.obox(Transform3D(Basis(sd, Vector3.UP, -d), e + sd * s + Vector3(0, 0.35, 0.0)), Vector3(0.22, 0.9, 0.22), TIMBER, 0)
	sol.cbox(e + Vector3(0, 0.45, 0), Vector3(2.0, 1.0, 0.4), atan2(d.x, d.z), "wood")
	take(g.px(e.x), g.py(e.z), 1.2)


## One frame of the trestle: two legs, a cap, crosses.
func _bent(m: Kit.Geo, p: Vector3, flat: Vector3, side: Vector3) -> void:
	var top := p - Vector3(0, 0.66, 0)
	m.obox(Transform3D(Basis(side, Vector3.UP, -flat), top), Vector3(2.3, 0.26, 0.28), TIMBER, 0)
	var st := Steel.new(m, sol, walls)
	var feet := []
	for s: float in [-1.0, 1.0]:
		var t := top + side * s * 0.75
		var tall := t.y - g.ground(g.px(t.x), g.py(t.z))
		var f := t + side * s * tall * 0.13
		f.y = g.ground(g.px(f.x), g.py(f.z)) - 0.15
		st.strut(f, t, 0.28, TIMBER)
		sol.cbox(Vector3((f.x + t.x) * 0.5, f.y + minf(1.6, tall * 0.5), (f.z + t.z) * 0.5) + side * s * tall * 0.03, Vector3(0.34, minf(3.2, tall), 0.34), atan2(flat.x, flat.z), "wood")
		feet.append(f)
		m.box(p.x + side.x * s * 1.02 - 0.05, p.y - 0.6, p.z + side.z * s * 1.02 - 0.05, p.x + side.x * s * 1.02 + 0.05, p.y + 0.82, p.z + side.z * s * 1.02 + 0.05, TIMBER)
		take(g.px(f.x), g.py(f.z), 0.5)
	var h := top.y - minf((feet[0] as Vector3).y, (feet[1] as Vector3).y)
	if h > 3.2:
		var a0: Vector3 = (feet[0] as Vector3).lerp(top - side * 0.75, 0.42 if h > 5.0 else 0.62)
		var a1: Vector3 = (feet[1] as Vector3).lerp(top + side * 0.75, 0.42 if h > 5.0 else 0.62)
		st.strut(a0, a1, 0.16, TIMBER)
		st.strut(a0, top + side * 0.75, 0.13, TIMBER)
		st.strut(a1, top - side * 0.75, 0.13, TIMBER)


# ================================================================ stairs up the walls
func _towers() -> void:
	for e: Dictionary in plan.get("towers", []):
		var x := float(e["at"][0])
		var y := float(e["at"][1])
		var st := _steel(x + 2.0, y + 2.9)
		st.bars = GOLD
		st.tower(g.wx(x), g.wz(y), float(e["from"]), float(e["to"]), e.get("off", []), g.wx(float(e["east"])))
		for q in 3:
			for r in 2:
				take(x + 0.9 + r * 2.2, y + 0.9 + q * 2.0, 1.1)
		take(x - 1.0, y + 5.0, 0.8)
	for e: Dictionary in plan.get("decks_steel", []):
		var r: Array = e["rect"]
		var h := float(e["h"])
		var a := W(r[0], r[1], h)
		var b := W(float(r[0]) + float(r[2]), float(r[1]) + float(r[3]), h)
		var st := _steel((float(r[0]) + float(r[2]) * 0.5), float(r[1]) + float(r[3]) * 0.5)
		st.bars = GOLD
		st.deck(a, b, e.get("open", []))
		if not e.has("legs"):
			continue
		var low := float(e["legs"])
		var c := [Vector3(a.x + 0.15, 0, a.z - 0.15), Vector3(b.x - 0.15, 0, a.z - 0.15), Vector3(b.x - 0.15, 0, b.z + 0.15), Vector3(a.x + 0.15, 0, b.z + 0.15)]
		var up := h + (2.7 if e.get("roof", false) else 0.0)
		for q in 4:
			var p: Vector3 = c[q]
			var n: Vector3 = c[(q + 1) % 4]
			st.m.box(p.x - 0.12, low - 0.2, p.z - 0.12, p.x + 0.12, up, p.z + 0.12, STEEL)
			sol.box(p.x - 0.13, low - 0.2, p.z - 0.13, p.x + 0.13, up, p.z + 0.13, "metal")
			var levels_ := maxi(1, roundi((h - low) / 4.5))
			for k in levels_:
				var h0 := lerpf(low, h - 0.2, float(k) / levels_)
				var h1 := lerpf(low, h - 0.2, float(k + 1) / levels_)
				if k > 0:
					st.strut(Vector3(p.x, h0, p.z), Vector3(n.x, h1, n.z), 0.10, STEEL)
				st.strut(Vector3(n.x, h0 if k > 0 else h0 + 2.4, n.z), Vector3(p.x, h1, p.z), 0.10, STEEL)
			take(g.px(p.x), g.py(p.z), 0.4)
		if e.get("roof", false):
			var mid := (a + b) * 0.5
			for q in 4:
				var p: Vector3 = (c[q] as Vector3) + ((c[q] as Vector3) - Vector3(mid.x, 0, mid.z)).normalized() * 0.9 + Vector3(0, up - 0.2, 0)
				var n: Vector3 = (c[(q + 1) % 4] as Vector3) + ((c[(q + 1) % 4] as Vector3) - Vector3(mid.x, 0, mid.z)).normalized() * 0.9 + Vector3(0, up - 0.2, 0)
				var t := Vector3(mid.x, up + 1.3, mid.z)
				var out := (p + n) * 0.5 - t
				st.m.tri(p, n, t, Vector3(out.x, 4.0, out.z), Kit.C(Kit.METAL, 0.50, 0.29, 0.18))
				st.m.tri(p, n, t, Vector3(-out.x, -4.0, -out.z), Kit.C(Kit.BOARDS, 0.36, 0.28, 0.20))


# ================================================================ conveyor belts
func _belts() -> void:
	for e: Dictionary in plan.get("belts", []):
		_belt(W(e["from"][0], e["from"][1], e["from"][2]), W(e["to"][0], e["to"][1], e["to"][2]), float(e.get("w", 2.4)), e.get("roof", true), e.get("legs", []))
		if e.has("hopper"):
			_hopper(e["hopper"][0], e["hopper"][1], e["hopper"][2])
		if e.has("bin"):
			_bin(e["bin"][0], e["bin"][1])


## What the digger's tail pours into, over the foot of the long belt.
func _hopper(x: float, y: float, h: float) -> void:
	var m := geo(x, y)
	var st := Steel.new(m, sol, walls)
	var g0 := g.ground(x, y)
	var lo := g0 + 2.2
	var hi := g0 + h
	var r := 2.1
	var s := 0.7
	for e: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
		var a := W(x + float(e[0]) * r, y + float(e[1]) * r, hi)
		var b := W(x + float(e[2]) * r, y + float(e[3]) * r, hi)
		var c := W(x + float(e[2]) * s, y + float(e[3]) * s, lo)
		var d := W(x + float(e[0]) * s, y + float(e[1]) * s, lo)
		var out := (a + b) * 0.5 - W(x, y, hi)
		m.face(a, b, c, d, GOLD2, out)
		m.face(a, b, c, d, STEEL, -out)
		st.strut(a, b, 0.2, GOLD)
		var f := W(x + float(e[0]) * (r + 0.1), y + float(e[1]) * (r + 0.1), g0 - 0.1)
		m.box(f.x - 0.14, f.y, f.z - 0.14, f.x + 0.14, hi, f.z + 0.14, GOLD)
		sol.box(f.x - 0.16, f.y, f.z - 0.16, f.x + 0.16, hi, f.z + 0.16, "metal")
	m.dome(W(x, y, hi - 0.9), Vector3(1.7, 0.9, 1.7), 12, 4, Stone.RUBBLE, 0.0)
	sol.box(g.wx(x - 1.4), g0, g.wz(y + 1.4), g.wx(x + 1.4), hi, g.wz(y - 1.4), "metal")
	take(x, y, 3.2)


## The bin on the rim where the ore waits for the trains: seen from everywhere below.
func _bin(x: float, y: float) -> void:
	var m := geo(x, y)
	var st := Steel.new(m, sol, walls)
	var g0 := g.ground(x, y)
	var c := W(x, y, g0)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.strut(c + Vector3(e.x * 2.6, -0.2, e.y * 2.6), c + Vector3(e.x * 2.6, 9.4, e.y * 2.6), 0.36, STEEL, true)
	m.tube(c + Vector3(0, 1.6, 0), c + Vector3(0, 3.4, 0), 0.8, 2.7, 24, RAIL_COL, true, false)
	m.tube(c + Vector3(0, 3.4, 0), c + Vector3(0, 8.6, 0), 2.7, 2.7, 24, Kit.C(Kit.METAL, 0.50, 0.36, 0.24), false, false)
	m.tube(c + Vector3(0, 8.6, 0), c + Vector3(0, 10.2, 0), 2.9, 0.5, 24, Kit.C(Kit.METAL, 0.44, 0.27, 0.17), false, true)
	for q in 4:
		m.tube(c + Vector3(0, 3.9 + q * 1.4, 0), c + Vector3(0, 4.05 + q * 1.4, 0), 2.76, 2.76, 24, STEEL, true, true)
	sol.cbox(c + Vector3(0, 6.0, 0), Vector3(4.6, 6.4, 4.6), 0.0, "metal")
	take(x, y, 4.0)


func _slabs() -> void:
	for e: Array in plan.get("slabs", []):
		var x := float(e[0])
		var y := float(e[1])
		var w := float(e[2])
		var d := float(e[3])
		var h := g.ground(x + w * 0.5, y + d * 0.5)
		var nx := maxi(1, roundi(w / 5.0))
		var ny := maxi(1, roundi(d / 5.0))
		var m := geo(x + w * 0.5, y + d * 0.5)
		for i in nx:
			for j in ny:
				var a := x + w * i / nx
				var b := y + d * j / ny
				var t := 0.86 + 0.14 * vis.randf()
				var c := Kit.C(Kit.CONCRETE, 0.55 * t, 0.46 * t, 0.38 * t)
				m.quad(W(a + 0.03, b + d / ny - 0.03, h + 0.025), W(a + w / nx - 0.03, b + d / ny - 0.03, h + 0.025), W(a + w / nx - 0.03, b + 0.03, h + 0.025), W(a + 0.03, b + 0.03, h + 0.025), Vector3.UP, c)
		for side in 4:                                               # yellow and black
			var ln := w if side < 2 else d
			var n := roundi(ln / 0.8)
			for q in n:
				var a := ln * q / n
				var c := Kit.C(Kit.PLAIN, 0.62, 0.42, 0.07) if q % 2 == 0 else Kit.C(Kit.PLAIN, 0.08, 0.075, 0.07)
				var r: Array = [[x + a, y + 0.1, x + ln * (q + 1.0) / n, y + 0.5], [x + a, y + d - 0.5, x + ln * (q + 1.0) / n, y + d - 0.1], [x + 0.1, y + a, x + 0.5, y + ln * (q + 1.0) / n], [x + w - 0.5, y + a, x + w - 0.1, y + ln * (q + 1.0) / n]][side]
				m.quad(W(r[0], r[3], h + 0.04), W(r[2], r[3], h + 0.04), W(r[2], r[1], h + 0.04), W(r[0], r[1], h + 0.04), Vector3.UP, c)


## "stone": a wall of field stones, chest high.
func wall_line(kind: String, x0: float, y0: float, x1: float, y1: float) -> void:
	if kind != "stone":
		super.wall_line(kind, x0, y0, x1, y1)
		return
	var h := g.ground((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	place = g.place_at((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var r := [minf(x0, x1) - 0.2, minf(y0, y1) - 0.2, maxf(x0, x1) + 0.2, maxf(y0, y1) + 0.2]
	bx(r[0], r[1], h - 0.3, r[2], r[3], h + 0.98, Kit.C(Kit.MASONRY, 0.56, 0.42, 0.32), "stone", Kit.SKIP_BOTTOM)
	cover((x0 + x1) * 0.5, (y0 + y1) * 0.5, h, Vector3(float(r[2]) - float(r[0]), 0.98, float(r[3]) - float(r[1])), 0.0)
	for q in maxi(1, int(Vector2(x1 - x0, y1 - y0).length() / 1.5)):
		var p := Vector2(x0, y0).lerp(Vector2(x1, y1), (q + 0.5) / maxi(1, int(Vector2(x1 - x0, y1 - y0).length() / 1.5)))
		take(p.x, p.y, 0.6)


func _belt(a: Vector3, b: Vector3, w: float, roof: bool, legs: Array) -> void:
	var ln := a.distance_to(b)
	var fwd := (b - a) / ln
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd)
	var pieces := maxi(1, roundi(ln / 14.0))
	for k in pieces:                                               # in lengths, so far ones can be left out
		var p := a.lerp(b, float(k) / pieces)
		var q := a.lerp(b, float(k + 1) / pieces)
		var mid := (p + q) * 0.5
		var m := geo(g.px(mid.x), g.py(mid.z))
		var st := Steel.new(m, sol, walls)
		st.girder(p - up * 1.0, q - up * 1.0, w, 1.6, STEEL, 2.8, 0.13)
		var hw := w * 0.5
		if roof:
			var iron := Kit.C(Kit.METAL, 0.52, 0.38, 0.24)
			var n := 7
			for i in n:                                            # a round tin roof, open at the sides from knee to shoulder
				var t0 := PI * (0.02 + 0.96 * i / n)
				var t1 := PI * (0.02 + 0.96 * (i + 1) / n)
				var o0 := side * cos(t0) * hw * 1.12 + up * (1.25 + sin(t0) * 1.0)
				var o1 := side * cos(t1) * hw * 1.12 + up * (1.25 + sin(t1) * 1.0)
				var out := (o0 + o1) * 0.5 - up * 1.25
				m.face(p + o0, q + o0, q + o1, p + o1, iron, out)
				m.day = Vector2(0.5, 0.1)
				m.face(p + o0, q + o0, q + o1, p + o1, DARK, -out)
				m.day = Vector2(1, 0)
			for s: float in [-1.0, 1.0]:
				var f0 := side * s * hw * 1.02 + up * 0.55
				m.face(p + f0, q + f0, q + f0 + up * 0.35, p + f0 + up * 0.35, GOLD2, side * s)
				m.face(p + f0, q + f0, q + f0 + up * 0.35, p + f0 + up * 0.35, GOLD2, side * -s)
			var arches := roundi((q - p).length() / 2.8)
			for i in arches:
				var c := p.lerp(q, (i + 0.5) / arches)
				for s: float in [-1.0, 1.0]:
					st.strut(c + side * s * hw * 1.05 + up * 0.5, c + side * s * hw * 1.10 + up * 1.35, 0.09, DARK)
		var base := belt.v.size()                                   # the belt itself
		for e: Array in [[p, -1.0, 0.0], [p, 1.0, 0.0], [q, 1.0, 1.0], [q, -1.0, 1.0]]:
			belt.v.append((e[0] as Vector3) + side * float(e[1]) * hw * 0.62 + up * 0.62)
			belt.n.append(up)
			belt.c.append(Color.WHITE)
			belt.t.append(Vector2(ln * (k + float(e[2])) / pieces, e[1]))
		belt.i.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
		var pts := PackedVector3Array()
		for c: Vector3 in [p, q]:
			for s: float in [-1.0, 1.0]:
				pts.append(c + side * s * hw * 1.1 - up * 1.05)
				pts.append(c + side * s * hw * 1.1 + up * (2.1 if roof else 0.7))
		sol.hull(pts, "metal")
	for d: float in legs:                                          # a pair of legs with crosses, down to the ground
		var top := a + fwd * d - up * 1.05
		var m := geo(g.px(top.x), g.py(top.z))
		var st := Steel.new(m, sol, walls)
		var feet := []
		for s: float in [-1.0, 1.0]:
			var t := top + side * s * w * 0.42
			var f := top + side * s * (w * 0.42 + (top.y - g.ground(g.px(top.x), g.py(top.z))) * 0.10)
			f.y = g.ground(g.px(f.x), g.py(f.z)) - 0.2
			st.strut(f, t, 0.34, STEEL)
			m.box(f.x - 0.6, f.y - 0.3, f.z - 0.6, f.x + 0.6, f.y + 0.65, f.z + 0.6, Kit.C(Kit.CONCRETE, 0.55, 0.46, 0.38), 1)
			sol.box(f.x - 0.6, f.y - 0.3, f.z - 0.6, f.x + 0.6, f.y + 0.65, f.z + 0.6, "concrete")
			sol.cbox(f + Vector3(0, 2.4, 0) - side * s * 0.2, Vector3(0.42, 3.6, 0.42), 0.0, "metal")
			feet.append([f, t])
			take(g.px(f.x), g.py(f.z), 0.9)
		var n := maxi(1, roundi((top.y - (feet[0][0] as Vector3).y) / 5.0))
		for i in n:
			var t0 := maxf(float(i) / n, 0.0)
			var t1 := float(i + 1) / n
			var p0 := (feet[0][0] as Vector3).lerp(feet[0][1], t0)
			var p1 := (feet[1][0] as Vector3).lerp(feet[1][1], t1)
			var q0 := (feet[1][0] as Vector3).lerp(feet[1][1], t0)
			var q1 := (feet[0][0] as Vector3).lerp(feet[0][1], t1)
			if i > 0 or n == 1 and top.y - p0.y > 6.0:
				st.strut(p0, p1, 0.13, STEEL)
				st.strut(q0, q1, 0.13, STEEL)
			st.strut(q1, p1, 0.16, STEEL)


# ================================================================ the lift
## The tower the cage hangs in, with its great wheels; the bridge from the platform. (The cage is a node: cage_node().)
func _lift() -> void:
	var e: Dictionary = plan.get("lift", {})
	if e.is_empty():
		return
	place = "the lift"
	var x0 := float(e["x"])
	var y0 := float(e["y"])
	var x1 := x0 + float(e["w"])
	var y1 := y0 + float(e["d"])
	var low := float(e["low"])
	var high := float(e["high"])
	var top := float(e["top"])
	var st := _steel((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var m := st.m
	var corners := [Vector2(x0 - 0.3, y0 - 0.3), Vector2(x1 + 0.3, y0 - 0.3), Vector2(x1 + 0.3, y1 + 0.3), Vector2(x0 - 0.3, y1 + 0.3)]
	for c: Vector2 in corners:
		var p := W(c.x, c.y, low)
		m.box(p.x - 0.24, low - 0.2, p.z - 0.24, p.x + 0.24, top, p.z + 0.24, GOLD)
		m.box(p.x - 0.7, low - 0.3, p.z - 0.7, p.x + 0.7, low + 0.5, p.z + 0.7, Kit.C(Kit.CONCRETE, 0.55, 0.46, 0.38), 1)
		sol.cbox(Vector3(p.x, (low + top) * 0.5, p.z), Vector3(0.5, top - low, 0.5), 0.0, "metal")
		sol.cbox(Vector3(p.x, low + 0.2, p.z), Vector3(1.4, 0.7, 1.4), 0.0, "concrete")
	for q in 4:
		var a: Vector2 = corners[q]
		var b: Vector2 = corners[(q + 1) % 4]
		var n := roundi((top - low) / 5.4)
		for k in n:
			var h0 := lerpf(low, top, float(k) / n)
			var h1 := lerpf(low, top, float(k + 1) / n)
			if not (k == 0 and q in [1, 3]):                         # (you get in from the west)
				if not (q == 1 and h0 < high + 3.0 and h1 > high):
					st.strut(W(a.x, a.y, h0), W(b.x, b.y, h1), 0.15, GOLD2)
					st.strut(W(b.x, b.y, h0), W(a.x, a.y, h1), 0.15, GOLD2)
			st.strut(W(a.x, a.y, h1), W(b.x, b.y, h1), 0.24, GOLD2)
	# the top: a floor, two wheels, a tin hat
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	bx(x0 - 0.7, y0 - 0.7, top, x1 + 0.7, y1 + 0.7, top + 0.3, STEEL, "metal")
	for s: float in [-1.6, 1.6]:
		var c := W(cx, cy + s, top + 2.7)
		m.tube(c - Vector3(0, 0, 0.16), c + Vector3(0, 0, 0.16), 2.3, 2.3, 32, GOLD2, false, false)
		m.tube(c - Vector3(0, 0, 0.16), c + Vector3(0, 0, 0.16), 2.05, 2.05, 32, GOLD2, false, false)
		for f: float in [-0.16, 0.16]:
			for q in 32:
				var a0 := TAU * q / 32.0
				var a1 := TAU * (q + 1) / 32.0
				var p := func(a: float, r: float) -> Vector3: return c + Vector3(cos(a) * r, sin(a) * r, f)
				m.face(p.call(a0, 2.05), p.call(a1, 2.05), p.call(a1, 2.3), p.call(a0, 2.3), GOLD, Vector3(0, 0, f))
		for q in 8:
			var a := TAU * q / 8.0
			st.strut(c, c + Vector3(cos(a), sin(a), 0) * 2.1, 0.12, GOLD)
		m.tube(c - Vector3(0, 0, 0.5), c + Vector3(0, 0, 0.5), 0.3, 0.3, 14, DARK, true, true)
		for t: float in [-0.5, 0.5]:
			st.strut(W(cx - 1.4, cy + s + t, top + 0.2), c + Vector3(0, 0, -t), 0.2, STEEL)
			st.strut(W(cx + 1.4, cy + s + t, top + 0.2), c + Vector3(0, 0, -t), 0.2, STEEL)
		m.tube(c + Vector3(2.2, 0.6, 0), W(e["winch"][0], float(e["winch"][1]) + s * 0.5, e["winch"][2]), 0.05, 0.05, 5, DARK, false, false)
	for q in 4:
		var c: Vector2 = corners[q]
		m.dome(W(c.x, c.y, top + 0.45), Vector3(0.18, 0.24, 0.18), 8, 4, Color(1.0, 0.14, 0.05, 13 / 255.0), 0.0)
	# the bridge
	var by0 := float(e["bridge"][0])
	var by1 := float(e["bridge"][1])
	st.bars = GOLD
	st.deck(W(x1 + 0.15, by0, high), W(float(e["edge"]) + 0.2, by1, high), [["E"]])
	for y: float in [by0 + 0.3, by1 - 0.3]:
		st.strut(W(x1 + 0.4, y, high - 0.2), W(float(e["edge"]) - 0.1, y, high - 2.6), 0.18, GOLD2)
	take(cx, cy, 4.6)
	take(x0 - 1.0, cy, 1.6)


## The cage: a floor, a roof, wire sides. Its origin is the middle of its floor.
static func cage_node(w: float, d: float) -> Node3D:
	var root := Node3D.new()
	var m := Kit.Geo.new()
	var s := Kit.Sol.new()
	var st := Steel.new(m, s, [])
	var hx := w * 0.5 - 0.25
	var hz := d * 0.5 - 0.25
	m.box(-hx, 0.0, -hz, hx, 0.13, hz, Kit.C(Kit.METAL, 0.34, 0.33, 0.30))
	s.box(-hx, -0.02, -hz, hx, 0.13, hz, "metal")
	m.box(-hx, 3.3, -hz, hx, 3.5, hz, GOLD)
	s.box(-hx, 3.3, -hz, hx, 3.5, hz, "metal")
	for q in 8:
		m.box(-hx - 0.02, 3.32, -hz + (q + 0.1) * hz * 0.25, -hx + 0.0, 3.48, -hz + (q + 0.6) * hz * 0.25, DARK)
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.box(e.x * hx - 0.1, 0.13, e.y * hz - 0.1, e.x * hx + 0.1, 3.3, e.y * hz + 0.1, GOLD)
		s.box(e.x * hx - 0.1, 0.13, e.y * hz - 0.1, e.x * hx + 0.1, 3.3, e.y * hz + 0.1, "metal")
	for z: float in [-hz, hz]:
		for hh: float in [0.6, 1.1, 2.2]:
			m.tube(Vector3(-hx, hh, z), Vector3(hx, hh, z), 0.035, 0.035, 5, GOLD2, false, false)
		for q in 9:
			var x := lerpf(-hx, hx, (q + 0.5) / 9.0)
			m.tube(Vector3(x, 0.13, z), Vector3(x, 2.2, z), 0.018, 0.018, 4, DARK, false, false)
		s.box(-hx, 0.13, z - 0.05, hx, 2.2, z + 0.05, "metal")
	for hh: float in [0.6, 1.1, 2.2]:
		m.tube(Vector3(hx, hh, -hz), Vector3(hx, hh, hz), 0.035, 0.035, 5, GOLD2, false, false)
	s.box(hx - 0.05, 0.13, -hz, hx + 0.05, 2.2, hz, "metal")
	for q in 2:
		m.tube(Vector3(-0.8 + q * 1.6, 3.29, 0), Vector3(-0.8 + q * 1.6, 3.22, 0), 0.2, 0.2, 12, LAMP, false, true)
	for z: float in [-1.6, 1.6]:
		m.tube(Vector3(0, 3.5, z), Vector3(0, 4.3, z), 0.2, 0.08, 8, DARK, false, true)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Stone.solid())
	root.add_child(mi)
	Kit.bodies(s, root, 1, {})
	return root


static func cage_solid(w: float, d: float) -> Kit.Sol:              # for the walking map
	var s := Kit.Sol.new()
	var hx := w * 0.5 - 0.25
	var hz := d * 0.5 - 0.25
	s.box(-hx, -0.02, -hz, hx, 0.13, hz, "metal")
	for z: float in [-hz, hz]:
		s.box(-hx, 0.13, z - 0.05, hx, 2.2, z + 0.05, "metal")
	s.box(hx - 0.05, 0.13, -hz, hx + 0.05, 2.2, hz, "metal")
	return s


# ================================================================ the great digger, heaps
func _great_digger() -> void:
	var e: Array = plan["digger"]
	digger.make(W(e[0], e[1], g.ground(e[0], e[1])))
	place = "the great digger"
	for v: float in [-14.0, -9.0, -4.0, 0.0, 4.0]:
		for u: float in [-5.2, 0.0, 5.2]:
			take(float(e[0]) + u, float(e[1]) + v, 2.2)
	for v: float in [9.0, 14.0, 19.0, 24.0, 28.0, 32.0]:
		take(float(e[0]), float(e[1]) + v, 2.0)
	cover_boxes.append([digger.L(5.2, 0, 0), Vector3(3.3, 2.7, 11.6), 0.0, place])
	cover_boxes.append([digger.L(-5.2, 0, 0), Vector3(3.3, 2.7, 11.6), 0.0, place])


func _heaps() -> void:
	for e: Array in plan.get("heaps", []):
		_heap(e[0], e[1], e[2], e[3])


## Ore, tipped here: the ground script knows its shape, so whoever runs up it stands on it.
func _heap(x: float, y: float, rx: float, ry: float) -> void:
	var m := geo(x, y)
	var base := m.v.size()
	var sides := 28
	var rings := 8
	var hh := g.ground(x + rx * 1.3, y)
	hh = minf(hh, g.ground(x, y))
	for k in rings + 1:
		var t := float(k) / rings
		for q in sides + 1:
			var a := float(q % sides) / sides * TAU
			var u := x + cos(a) * rx * (1.0 - t) * 0.999
			var v := y + sin(a) * ry * (1.0 - t) * 0.999
			m.v.append(W(u, v, hh + float(g.call("heap_h", u, v)) - (0.12 if k == 0 else 0.0)))
			m.n.append(Vector3.UP)
			m.c.append(Stone.RUBBLE if k > 0 else Stone.SCREE_COL)
			m.t.append(Vector2(0.80 + 0.20 * t, 0.08 * (1.0 - t)))
	var f := PackedVector3Array()
	var sum := PackedVector3Array()
	sum.resize(m.v.size() - base)
	for k in rings:
		for q in sides:
			var a := base + k * (sides + 1) + q
			var b := a + sides + 1
			for t: Array in [[a, b, b + 1], [a, b + 1, a + 1]]:
				var n := (m.v[t[2]] - m.v[t[0]]).cross(m.v[t[1]] - m.v[t[0]])
				if n.length() < 1.0e-5:
					continue
				m.i.append_array(PackedInt32Array(t))
				f.append_array(PackedVector3Array([m.v[t[0]], m.v[t[1]], m.v[t[2]]]))
				for e in 3:
					sum[t[e] - base] += n
	for k in rings + 1:                                              # (the seam's two sides look the same way)
		var a := k * (sides + 1)
		sum[a] += sum[a + sides]
		sum[a + sides] = sum[a]
	for q in sum.size():
		m.n[base + q] = sum[q].normalized() if sum[q].length_squared() > 1.0e-9 else Vector3.UP
	sol.add_faces("gravel", f)
	for q in 8:
		var a := TAU * q / 8.0
		take(x + cos(a) * rx * 0.6, y + sin(a) * ry * 0.6, minf(rx, ry) * 0.45)
	take(x, y, minf(rx, ry) * 0.6)


# ================================================================ edges
## Rims where a fall would be too deep, and the lookout's railings.
func _low_places() -> void:
	for e: Array in plan.get("guard", []):
		_along_rim(int(e[0]), float(e[1]), float(e[2]), 0.45, float((g.get("levels") as Array)[int(e[0])]) - 0.4, float((g.get("levels") as Array)[int(e[0])]) + 3.4)


func _along_rim(k: int, y0: float, y1: float, in_: float, h0: float, h1: float) -> void:
	var y := y0
	while y < y1 - 0.01:
		var z := minf(y + 4.0, y1)
		edge(float(g.call("edge", k, y)) + in_, y, float(g.call("edge", k, z)) + in_, z, h0, h1)
		y = z


## Where the terraces run on past the map: boulders and concrete, so it looks like an end.
func _ends() -> void:
	var lv: Array = g.get("levels")
	for y: float in [3.4, 256.2]:
		for k in range(1, 6):
			var x := float(g.call("edge", k, y)) + 3.0
			var end: float = float(g.call("edge", k - 1, y)) - 5.5
			while x < end:
				var on_road := false
				for r: Array in g.get("roads"):
					for q in range(1, (r[1] as PackedVector2Array).size()):
						if Geometry2D.get_closest_point_to_segment(Vector2(x, y), r[1][q - 1], r[1][q]).distance_to(Vector2(x, y)) < float(r[0]) + 1.6:
							on_road = true
				if not on_road and absf(g.ground(x, y) - float(lv[k])) < 0.3:
					if rng.randf() < 0.45:
						_rock(x, y, float(lv[k]) + 0.25, rng.randf_range(1.8, 3.0), true)
					else:
						_barrier(x, y, rng.randf_range(-0.12, 0.12))
				x += 3.4


func edges() -> void:
	super.edges()
	var hh: Array = plan["heights"]
	_along_rim(5, 3.0, 257.0, 0.3, float(hh[0]) - 3.0, float(hh[1]) + 12.0)
	edge(float(g.call("edge", 5, 5.0)), 5.0, 246.0, 5.0, float(hh[0]) - 3.0, float(hh[1]) + 12.0)
	edge(float(g.call("edge", 5, 254.6)), 254.6, 246.0, 254.6, float(hh[0]) - 3.0, float(hh[1]) + 12.0)
	var l: Array = plan["lookout"]
	for e: Array in [[l[0], l[1], l[2], l[1]], [l[0], l[3], l[2], l[3]], [l[2], l[1], l[2], l[3]]]:
		edge(e[0], e[1], e[2], e[3], 47.0, 62.0)
