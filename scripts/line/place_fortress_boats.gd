extends RefCounted
## The boats of everybody who came to help (level 13). Everything about 4 to 14 m long, drawn from boxes and hulls, a lantern on each.
##   draw(m, kind, xf, r) -> [[centre, size], ...]      its bow at -z, the water at 0; what comes back is what's solid about it
## kinds: landing (our own grey landing craft, its ramp down), caique (the harbour's fishing boats), longtail (the village on stilts),
##   trawler, ferry, patrol, raft (the rangers' rubber boat), junk (red sails with ribs), tug

const Kit := preload("res://scripts/line/town_kit.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const Gates := preload("res://scripts/line/place_fortress_walls.gd")

const LANTERN := Color(1.0, 0.62, 0.26, 13 / 255.0)
const WINDOW := Color(1.0, 0.70, 0.36, 13 / 255.0)
const RED_LAMP := Color(1.0, 0.10, 0.05, 13 / 255.0)
const GREEN_LAMP := Color(0.10, 1.0, 0.35, 13 / 255.0)
const PLANKS := Color(0.44, 0.33, 0.21, 22 / 255.0)
const ROPE := Color(0.50, 0.42, 0.28, 12 / 255.0)
const NAVY := Color(0.24, 0.27, 0.29, 7 / 255.0)
const NAVY_DARK := Color(0.12, 0.135, 0.15, 7 / 255.0)
const GLASS := Color(0.03, 0.045, 0.055, 16 / 255.0)


static func _b(m: Kit.Geo, xf: Transform3D, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, c: Color, skip: int = 0) -> void:
	m.obox(xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0), c, skip)


static func _paint(r: float, g: float, b: float) -> Color:
	return Color(r, g, b, Kit.PAINT / 255.0)


static func _lantern(m: Kit.Geo, p: Vector3) -> void:
	m.box(p.x - 0.09, p.y - 0.13, p.z - 0.09, p.x + 0.09, p.y + 0.11, p.z + 0.09, LANTERN, 0)
	m.box(p.x - 0.11, p.y + 0.11, p.z - 0.11, p.x + 0.11, p.y + 0.16, p.z + 0.11, NAVY_DARK, 0)


static func draw(m: Kit.Geo, kind: String, xf: Transform3D, r: RandomNumberGenerator) -> Array:
	var iron := Kit.C(Kit.METAL, 0.10, 0.105, 0.11)
	match kind:
		"landing":                                                       # 8.4 m, flat, the ramp lies on the sand
			for s: float in [-1.0, 1.0]:
				_b(m, xf, s * 1.55 - 0.10, -0.45, -3.4, s * 1.55 + 0.10, 1.30, 4.2, NAVY)
				_b(m, xf, s * 1.55 - 0.15, 1.28, -3.4, s * 1.55 + 0.15, 1.38, 4.2, NAVY_DARK)
				for q in 5:
					_b(m, xf, s * 1.68 - 0.04, 0.1, -2.9 + q * 1.6, s * 1.68 + 0.04, 1.25, -2.75 + q * 1.6, NAVY_DARK)
			_b(m, xf, -1.5, -0.5, -3.4, 1.5, -0.10, 4.2, NAVY_DARK)
			_b(m, xf, -1.5, -0.10, -3.4, 1.5, -0.05, 4.2, Color(0.30, 0.31, 0.32, 49 / 255.0), 1)
			_b(m, xf, -1.55, -0.45, 4.1, 1.55, 1.30, 4.3, NAVY)
			m.obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, -0.20, -4.3)), Vector3(2.8, 0.09, 1.9), Color(0.30, 0.31, 0.32, 49 / 255.0), 0)
			_b(m, xf, -0.7, -0.05, 2.6, 0.7, 1.15, 3.3, NAVY)                    # the wheel stands behind this
			_b(m, xf, -0.6, 1.15, 2.7, 0.6, 1.60, 2.76, GLASS)
			for s: float in [-0.5, 0.5]:
				_b(m, xf, s - 0.18, 0.5, 4.3, s + 0.18, 1.25, 4.85, NAVY_DARK)
			m.tube(xf * Vector3(1.4, 1.3, 3.9), xf * Vector3(1.4, 3.4, 3.9), 0.03, 0.025, 6, iron)
			_lantern(m, xf * Vector3(1.4, 3.3, 3.75))
			_b(m, xf, -1.62, 1.38, -3.3, -1.50, 1.48, -3.2, RED_LAMP)
			_b(m, xf, 1.50, 1.38, -3.3, 1.62, 1.48, -3.2, GREEN_LAMP)
			return [[Vector3(-1.55, 0.45, 0.4), Vector3(0.24, 1.86, 7.6)], [Vector3(1.55, 0.45, 0.4), Vector3(0.24, 1.86, 7.6)], [Vector3(0, 0.45, 4.2), Vector3(3.1, 1.86, 0.3)], [Vector3(0, -0.28, 0.0), Vector3(3.0, 0.46, 8.2)], [Vector3(0, 0.55, 2.95), Vector3(1.4, 1.2, 0.7)]]
		"caique":                                                        # 7 m, white and blue
			var hue: Color = [Color(0.76, 0.73, 0.66), Color(0.10, 0.30, 0.48), Color(0.55, 0.16, 0.10)][r.randi() % 3]
			var low := xf * Transform3D(Basis(), Vector3(0, -0.42, 0))
			Rooms.hull(m, low, 7.0, 2.4, 1.15, Kit.CK(Kit.PAINT, hue), PLANKS, _paint(0.10, 0.30, 0.48))
			_b(m, low, -0.95, 0.60, -1.9, 0.95, 0.66, 2.5, PLANKS)
			_b(m, low, -0.62, 0.66, 0.5, 0.62, 2.24, 1.75, _paint(0.80, 0.77, 0.70))
			_b(m, low, -0.64, 1.58, 0.65, 0.64, 2.02, 1.6, WINDOW, 3 | 16 | 32)
			_b(m, low, -0.76, 2.24, 0.35, 0.76, 2.33, 1.9, _paint(0.10, 0.30, 0.48))
			m.tube(low * Vector3(0, 0.6, -0.7), low * Vector3(0, 4.4, -0.6), 0.055, 0.035, 7, Kit.C(Kit.WOOD, 0.45, 0.33, 0.20))
			_lantern(m, low * Vector3(0, 3.5, -0.42))
			return [[Vector3(0, 0.15, 0), Vector3(2.2, 1.3, 6.0)], [Vector3(0, 1.1, 1.1), Vector3(1.3, 1.6, 1.3)]]
		"longtail":                                                      # 8 m, narrow, its nose up in the air with ribbons on it
			var hue: Color = [Color(0.12, 0.42, 0.34), Color(0.62, 0.22, 0.10), Color(0.14, 0.30, 0.52), Color(0.68, 0.48, 0.12)][r.randi() % 4]
			var low := xf * Transform3D(Basis(), Vector3(0, -0.26, 0))
			Rooms.hull(m, low, 8.2, 1.35, 0.74, Kit.CK(Kit.PAINT, hue), PLANKS, _paint(0.80, 0.68, 0.36))
			m.tube(low * Vector3(0, 0.70, -3.9), low * Vector3(0, 1.75, -4.9), 0.07, 0.04, 7, Kit.CK(Kit.PAINT, hue))
			for q in 3:
				m.tube(low * Vector3(0, 1.10 + q * 0.12, -4.27 - q * 0.115), low * Vector3(0, 1.16 + q * 0.12, -4.33 - q * 0.115), 0.09, 0.09, 8, _paint([0.8, 0.9, 0.2][q], [0.15, 0.65, 0.5][q], [0.2, 0.1, 0.6][q]), true, true)
			for q in 4:
				for s: float in [-0.55, 0.55]:
					m.tube(low * Vector3(s, 0.62, -0.9 + q * 0.95), low * Vector3(s, 1.95, -0.9 + q * 0.95), 0.025, 0.025, 5, Kit.C(Kit.WOOD, 0.36, 0.27, 0.17))
			_b(m, low, -0.75, 1.95, -1.2, 0.75, 2.00, 2.3, Kit.C(Kit.BURLAP, 0.46, 0.38, 0.22))
			m.tube(low * Vector3(0.1, 0.95, 3.4), low * Vector3(0.6, -0.1, 6.6), 0.03, 0.03, 6, iron, true, true)
			_b(m, low, -0.25, 0.75, 3.0, 0.30, 1.20, 3.6, iron)
			_lantern(m, low * Vector3(0, 1.75, -1.0))
			_lantern(m, low * Vector3(0, 1.75, 2.1))
			return [[Vector3(0, 0.1, 0), Vector3(1.2, 0.9, 7.0)]]
		"trawler":                                                       # 13 m, a wheelhouse aft, booms with nets
			var hue: Color = [Color(0.10, 0.26, 0.34), Color(0.44, 0.12, 0.08), Color(0.14, 0.30, 0.20)][r.randi() % 3]
			var low := xf * Transform3D(Basis(), Vector3(0, -0.75, 0))
			Rooms.hull(m, low, 13.2, 4.1, 2.15, Kit.CK(Kit.METAL, hue), PLANKS, _paint(0.78, 0.74, 0.66))
			_b(m, low, -1.75, 1.25, -3.6, 1.75, 1.33, 5.4, PLANKS)
			_b(m, low, -1.35, 1.33, 1.6, 1.35, 3.9, 4.7, _paint(0.80, 0.78, 0.72))
			_b(m, low, -1.37, 2.75, 1.8, 1.37, 3.45, 4.2, WINDOW, 3 | 16 | 32)
			_b(m, low, -1.15, 2.75, 1.57, 1.15, 3.45, 1.62, WINDOW)
			_b(m, low, -1.55, 3.9, 1.3, 1.55, 4.0, 4.9, Kit.CK(Kit.METAL, hue))
			m.tube(low * Vector3(0, 1.3, -1.4), low * Vector3(0, 7.2, -1.4), 0.10, 0.07, 8, Kit.C(Kit.METAL, 0.52, 0.42, 0.20))
			for s: float in [-1.0, 1.0]:
				m.tube(low * Vector3(0, 2.6, -1.4), low * Vector3(s * 3.3, 5.9, -1.0), 0.06, 0.05, 7, Kit.C(Kit.METAL, 0.52, 0.42, 0.20), true, true)
				m.tube(low * Vector3(0, 7.0, -1.4), low * Vector3(s * 3.3, 5.9, -1.0), 0.014, 0.014, 4, iron)
				m.dome(low * Vector3(s * 0.8, 1.35, -2.6), Vector3(0.7, 0.55, 0.7), 10, 4, Kit.C(Kit.BURLAP, 0.16, 0.36, 0.36))
			_lantern(m, low * Vector3(0, 6.6, -1.2))
			_lantern(m, low * Vector3(0, 3.6, -4.9))
			_b(m, low, -1.62, 3.5, 2.4, -1.40, 3.7, 2.6, RED_LAMP)
			_b(m, low, 1.40, 3.5, 2.4, 1.62, 3.7, 2.6, GREEN_LAMP)
			return [[Vector3(0, 0.3, 0), Vector3(3.8, 2.2, 11.6)], [Vector3(0, 1.8, 3.1), Vector3(2.8, 2.8, 3.2)]]
		"ferry":                                                         # 14 m, two decks of lit windows
			var low := xf * Transform3D(Basis(), Vector3(0, -0.7, 0))
			Rooms.hull(m, low, 15.0, 4.6, 1.9, _paint(0.10, 0.28, 0.30), PLANKS, _paint(0.84, 0.80, 0.68))
			_b(m, low, -1.95, 1.2, -4.2, 1.95, 1.3, 6.4, PLANKS)
			_b(m, low, -1.8, 1.3, -2.9, 1.8, 3.5, 5.9, _paint(0.84, 0.80, 0.68))
			_b(m, low, -1.82, 2.05, -2.6, 1.82, 2.95, 5.6, WINDOW, 3 | 16 | 32)
			for q in 8:
				for s: float in [-1.84, 1.76]:
					_b(m, low, s, 2.05, -2.5 + q * 1.1, s + 0.08, 2.95, -2.35 + q * 1.1, _paint(0.84, 0.80, 0.68))
			_b(m, low, -2.0, 3.5, -3.3, 2.0, 3.62, 6.2, _paint(0.62, 0.30, 0.10))
			_b(m, low, -1.2, 3.62, -2.4, 1.2, 5.3, 0.0, _paint(0.84, 0.80, 0.68))
			_b(m, low, -1.05, 4.3, -2.43, 1.05, 5.0, -2.38, WINDOW)
			_b(m, low, -1.22, 4.3, -2.1, 1.22, 5.0, -0.3, WINDOW, 3 | 16 | 32)
			_b(m, low, -1.35, 5.3, -2.7, 1.35, 5.4, 0.2, _paint(0.62, 0.30, 0.10))
			m.tube(low * Vector3(0, 3.6, 2.6), low * Vector3(0, 5.9, 2.8), 0.55, 0.50, 14, _paint(0.62, 0.30, 0.10), false, true)
			for q in 7:                                                    # a string of lamps from the bow to the stern
				var t := q / 6.0
				_lantern(m, low * Vector3(0, 3.0 + 3.6 * sin(t * PI) + 0.2, lerpf(-6.4, 6.8, t)))
			return [[Vector3(0, 0.3, 0), Vector3(4.2, 2.0, 13.4)], [Vector3(0, 1.9, 1.5), Vector3(3.6, 2.4, 8.8)]]
		"patrol":                                                        # the river patrol: green, sandbags, a small bridge
			var green := Kit.C(Kit.METAL, 0.20, 0.26, 0.17)
			var low := xf * Transform3D(Basis(), Vector3(0, -0.42, 0))
			Rooms.hull(m, low, 9.4, 2.8, 1.3, green, Kit.C(Kit.METAL, 0.26, 0.29, 0.22), NAVY_DARK)
			_b(m, low, -1.15, 0.72, -2.4, 1.15, 0.78, 4.0, Kit.C(Kit.METAL, 0.30, 0.30, 0.25))
			_b(m, low, -0.75, 0.78, -0.5, 0.75, 1.9, 0.8, green)
			_b(m, low, -0.78, 2.7, -0.8, 0.78, 2.78, 1.1, green)
			for q: Vector2 in [Vector2(-0.7, -0.45), Vector2(0.7, -0.45), Vector2(-0.7, 0.75), Vector2(0.7, 0.75)]:
				m.tube(low * Vector3(q.x, 1.9, q.y), low * Vector3(q.x, 2.7, q.y), 0.03, 0.03, 5, iron)
			_b(m, low, -0.6, 1.95, -0.48, 0.6, 2.5, -0.44, GLASS)
			m.tube(low * Vector3(0.5, 2.78, 0.6), low * Vector3(0.5, 4.4, 0.6), 0.02, 0.02, 5, iron)
			_lantern(m, low * Vector3(0, 2.55, 0.9))
			_b(m, low, -1.25, 1.25, -2.2, -1.10, 1.38, -2.05, RED_LAMP)
			_b(m, low, 1.10, 1.25, -2.2, 1.25, 1.38, -2.05, GREEN_LAMP)
			return [[Vector3(0, 0.2, 0), Vector3(2.6, 1.5, 8.0)], [Vector3(0, 1.1, 0.1), Vector3(1.6, 1.4, 1.4)]]
		"raft":                                                          # a fat rubber boat
			var rub := Kit.C(Kit.PLAIN, 0.17, 0.19, 0.17)
			for s: float in [-1.0, 1.0]:
				m.tube(xf * Vector3(s * 0.85, 0.18, 2.2), xf * Vector3(s * 0.85, 0.18, -1.3), 0.30, 0.30, 12, rub, true, false)
				m.tube(xf * Vector3(s * 0.85, 0.18, -1.3), xf * Vector3(s * 0.20, 0.42, -2.5), 0.30, 0.22, 12, rub, false, true)
			_b(m, xf, -0.75, -0.06, -1.6, 0.75, 0.02, 2.1, NAVY_DARK)
			_b(m, xf, -0.6, 0.30, 0.6, 0.6, 0.36, 0.9, PLANKS)
			_b(m, xf, -0.22, 0.25, 2.1, 0.22, 0.95, 2.55, NAVY_DARK)
			_lantern(m, xf * Vector3(0, 0.62, -2.2))
			return [[Vector3(0, 0.2, 0), Vector3(2.2, 0.7, 4.4)]]
		"junk":                                                          # 12 m, red sails with ribs like a fan
			var low := xf * Transform3D(Basis(), Vector3(0, -0.6, 0))
			Rooms.hull(m, low, 12.4, 3.6, 1.9, Kit.C(Kit.WOOD, 0.30, 0.19, 0.11), PLANKS, _paint(0.52, 0.12, 0.08))
			_b(m, low, -1.5, 1.05, -3.4, 1.5, 1.12, 5.2, PLANKS)
			_b(m, low, -1.35, 1.12, 2.8, 1.35, 3.0, 5.4, Kit.C(Kit.WOOD, 0.34, 0.22, 0.13))
			_b(m, low, -1.37, 1.9, 3.1, 1.37, 2.5, 5.1, WINDOW, 3 | 16 | 32)
			_b(m, low, -1.6, 3.0, 2.6, 1.6, 3.1, 5.7, _paint(0.52, 0.12, 0.08))
			for e: Array in [[-2.9, 6.2, 2.2], [0.9, 8.6, 3.0]]:                 # two sails: z of the mast, how high, how wide
				var z := float(e[0])
				var hh := float(e[1])
				var ww := float(e[2])
				m.tube(low * Vector3(0, 1.0, z), low * Vector3(0, hh + 1.0, z), 0.10, 0.06, 8, Kit.C(Kit.WOOD, 0.40, 0.28, 0.17))
				var ribs := 6
				for q in ribs:
					var t0 := float(q) / ribs
					var t1 := float(q + 1) / ribs
					var a := low * Vector3(0.10, 1.9 + (hh - 1.6) * t0, z - ww * 0.35)
					var b := low * Vector3(0.10, 1.9 + (hh - 1.6) * t0 + 0.5 * t0, z + ww * (0.95 - 0.25 * t0))
					var c := low * Vector3(0.10, 1.9 + (hh - 1.6) * t1 + 0.5 * t1, z + ww * (0.95 - 0.25 * t1))
					var d := low * Vector3(0.10, 1.9 + (hh - 1.6) * t1, z - ww * 0.35)
					var k := 0.88 + 0.12 * (q % 2)
					var red := Color(0.50 * k, 0.13 * k, 0.07 * k, Kit.PLAIN / 255.0)
					m.face(a, b, c, d, red, xf.basis.x)
					m.face(a, b, c, d, red, -xf.basis.x)
					m.tube(a, b, 0.035, 0.03, 5, Kit.C(Kit.WOOD, 0.40, 0.28, 0.17), true, true)
			_lantern(m, low * Vector3(-1.0, 2.7, 5.75))
			_lantern(m, low * Vector3(1.0, 2.7, 5.75))
			_lantern(m, low * Vector3(0, 2.6, -5.7))
			return [[Vector3(0, 0.3, 0), Vector3(3.3, 1.8, 11.0)], [Vector3(0, 1.4, 4.1), Vector3(2.7, 2.0, 2.6)]]
	# a tug: a fat hull, a tall house, tyres all round
	var low := xf * Transform3D(Basis(), Vector3(0, -0.8, 0))
	Rooms.hull(m, low, 12.0, 4.4, 2.1, Kit.C(Kit.METAL, 0.09, 0.10, 0.11), PLANKS, Kit.C(Kit.METAL, 0.50, 0.12, 0.07))
	_b(m, low, -1.85, 1.2, -3.0, 1.85, 1.3, 5.0, Kit.C(Kit.METAL, 0.24, 0.32, 0.28))
	_b(m, low, -1.3, 1.3, -2.2, 1.3, 3.4, 2.2, _paint(0.82, 0.79, 0.70))
	_b(m, low, -1.15, 3.4, -1.9, 1.15, 5.3, 0.6, Kit.C(Kit.METAL, 0.50, 0.12, 0.07))
	_b(m, low, -1.17, 4.0, -1.7, 1.17, 4.9, 0.4, WINDOW, 3 | 16 | 32)
	_b(m, low, -1.0, 4.0, -1.93, 1.0, 4.9, -1.88, WINDOW)
	m.tube(low * Vector3(0, 3.4, 1.5), low * Vector3(0, 6.1, 1.7), 0.52, 0.46, 14, Kit.C(Kit.METAL, 0.50, 0.12, 0.07), false, true)
	m.tube(low * Vector3(0, 5.3, -0.8), low * Vector3(0, 7.6, -0.8), 0.05, 0.04, 6, iron)
	_lantern(m, low * Vector3(0, 7.3, -0.95))
	_lantern(m, low * Vector3(0, 2.9, 2.35))
	for s: float in [-1.0, 1.0]:
		for q in 5:
			m.tube(low * Vector3(s * 2.12, 1.35, -1.8 + q * 1.5), low * Vector3(s * 2.36, 1.35, -1.8 + q * 1.5), 0.40, 0.40, 11, Kit.C(Kit.PLAIN, 0.03, 0.03, 0.032), true, true)
	return [[Vector3(0, 0.3, 0), Vector3(4.4, 2.2, 10.6)], [Vector3(0, 2.0, 0), Vector3(2.6, 3.0, 4.4)]]
