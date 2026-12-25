extends RefCounted
## One vehicle of the Admiral's armoured train: 0 the guards' wagon (the last one) ... 8 his own, 9 the engine with its tender.
## Looks are in the vehicle's own space (origin: the top of the rails under its middle, -Z = forwards; the engine: under its back end),
## so the same meshes stand at the station and on the ride. Solid shapes, posts and covers are in the world.
##   make()       safe on a worker thread         out, det, inn, glass: Geo         sol: Sol        bars: edges for people only [centre, size]
## Everybody can walk through all of it: 1.0 m or more beside every piece of furniture, doors 1.3 x 2.2 m, the roofs 3.1 m wide with
## a rail, stairs of 41 degrees. The first two metres behind every back door are empty: people start again there.
##
##   0 guards   1 goods (open, stairs up)   2 kitchen (lock0)   3 berths   4 guns (open, stairs down and up)   5 ammunition (lock1)
##   6 radio    7 lounge (stairs up to a hatch)   8 the Admiral   9 engine

const Kit := preload("res://scripts/line/town_kit.gd")
const House := preload("res://scripts/line/town_house.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")

const NAMES := ["Guards' Wagon", "Goods Wagon", "Kitchen Wagon", "Sleeping Wagon", "Gun Wagon", "Ammo Wagon", "Radio Wagon", "Lounge", "Admiral's Wagon", "the engine"]
const PITCH := 15.0          # from the middle of one wagon to the next
const HL := 6.9              # half a wagon, buffers left out
const HB := 6.3              # half its body: the rest is a little platform at each end
const HW := 1.64             # half its width, outside and inside
const IW := 1.50
const F := 1.15              # the floor above the rails
const H := 2.70              # height inside
const RF := 4.0              # the roof people walk on
const OPEN := [1, 4]         # wagons without a roof
const STAIR := [-1.50, -0.30]          # where the stairs are on the open wagons (x)
const RUN := 3.30

const BLACK := Color(0.060, 0.064, 0.070, 7 / 255.0)
const PLATE := Color(0.105, 0.112, 0.122, 7 / 255.0)
const STEEL := Color(0.22, 0.24, 0.25, 7 / 255.0)
const RED := Color(0.46, 0.055, 0.045, 7 / 255.0)
const GOLD := Color(0.74, 0.53, 0.18, 7 / 255.0)
const BRASS := Color(0.66, 0.47, 0.18, 7 / 255.0)
const COAL := Color(0.030, 0.030, 0.034, 16 / 255.0)
const OAK := Color(0.33, 0.215, 0.13, 2 / 255.0)
const DARK := Color(0.17, 0.105, 0.065, 2 / 255.0)
const GREEN := Color(0.26, 0.29, 0.17, 2 / 255.0)
const LINEN := Color(0.74, 0.71, 0.64, 16 / 255.0)
const GLOWW := Color(1.0, 0.66, 0.34, 13 / 255.0)
## outside, stripe, walls inside, floor, ceiling
const PAINT := [
	[BLACK, RED, Color(0.40, 0.44, 0.40, 16 / 255.0), Color(0.36, 0.30, 0.24, 22 / 255.0), Color(0.52, 0.53, 0.50, 16 / 255.0)],
	[BLACK, RED, PLATE, Color(0.33, 0.27, 0.21, 22 / 255.0), PLATE],
	[Color(0.070, 0.115, 0.085, 7 / 255.0), GOLD, Color(0.66, 0.66, 0.60, 16 / 255.0), Color(0.46, 0.45, 0.42, 14 / 255.0), Color(0.66, 0.65, 0.60, 16 / 255.0)],
	[Color(0.070, 0.115, 0.085, 7 / 255.0), GOLD, Color(0.36, 0.245, 0.15, 2 / 255.0), Color(0.32, 0.25, 0.18, 22 / 255.0), Color(0.62, 0.58, 0.50, 16 / 255.0)],
	[BLACK, RED, PLATE, Color(0.16, 0.17, 0.175, 7 / 255.0), PLATE],
	[BLACK, RED, Color(0.23, 0.245, 0.24, 7 / 255.0), Color(0.19, 0.20, 0.205, 7 / 255.0), Color(0.30, 0.31, 0.31, 7 / 255.0)],
	[Color(0.085, 0.095, 0.115, 7 / 255.0), RED, Color(0.34, 0.38, 0.38, 16 / 255.0), Color(0.24, 0.255, 0.26, 14 / 255.0), Color(0.48, 0.50, 0.50, 16 / 255.0)],
	[Color(0.225, 0.050, 0.050, 7 / 255.0), GOLD, Color(0.30, 0.17, 0.10, 2 / 255.0), Color(0.36, 0.085, 0.075, 16 / 255.0), Color(0.72, 0.64, 0.50, 16 / 255.0)],
	[Color(0.050, 0.075, 0.150, 7 / 255.0), GOLD, Color(0.24, 0.135, 0.080, 2 / 255.0), Color(0.075, 0.115, 0.235, 16 / 255.0), Color(0.74, 0.68, 0.56, 16 / 255.0)],
	[BLACK, RED, PLATE, Color(0.16, 0.17, 0.175, 7 / 255.0), PLATE]]

var k := 0
var nm := ""
var o := Vector3.ZERO                   # where its origin stands in the world
var out := Kit.Geo.new()
var det := Kit.Geo.new()
var inn := Kit.Geo.new()
var glass := Kit.Geo.new()
var sol := Kit.Sol.new()
var bars: Array = []
var posts: Array = []
var covers: Array = []
var panes: Array = []                   # {"c", "size", "n", "range", "broken"} in the world
var lights: Array = []                  # [local position, energy, reach, colour]
var swings: Array = []                  # local positions of lamps that swing
var rng := RandomNumberGenerator.new()
var li := House.Light.new()


func setup(index: int, origin: Vector3) -> void:
	k = index
	nm = NAMES[k]
	o = origin
	rng.seed = 700 + k * 13


static func covered(i: int) -> bool:
	return i >= 0 and i <= 8 and not i in OPEN


func make() -> void:
	if k == 9:
		_engine()
		return
	_underneath()
	if covered(k):
		_body()
	match k:
		0: _guards()
		1: _goods()
		2: _kitchen()
		3: _berths()
		4: _guns()
		5: _ammo()
		6: _radio()
		7: _lounge()
		8: _admiral()
	_ways_on()


# ================================================================ small helpers
## Something solid (world), in the wagon's own coordinates.
func so(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, surf := "metal") -> void:
	sol.box(o.x + x0, o.y + y0, o.z + z0, o.x + x1, o.y + y1, o.z + z1, surf)


func bar(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	bars.append([o + Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0)])


## A box standing on the floor (h above it) in the inside mesh; surf != "" = solid too, and cover if it's high enough.
func ib(x0: float, h0: float, z0: float, x1: float, h1: float, z1: float, col: Color, surf := "", skip := 1) -> void:
	inn.box(x0, F + h0, z0, x1, F + h1, z1, col, skip)
	if surf != "":
		so(x0, F + h0, z0, x1, F + h1, z1, surf)
		if h1 > 0.7 and h0 < 0.2:
			cov(x0, z0, x1, z1, h1)


func cov(x0: float, z0: float, x1: float, z1: float, h: float, y := F) -> void:
	covers.append([o + Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0, h, z1 - z0), 0.0, nm])


func it(x: float, h0: float, h1: float, z: float, r0: float, r1: float, sides: int, col: Color) -> void:
	inn.tube(Vector3(x, F + h0, z), Vector3(x, F + h1, z), r0, r1, sides, col, false, true)


func ball(x: float, h: float, z: float, r: Vector3, col: Color, sides := 9, rings := 5) -> void:
	inn.dome(Vector3(x, F + h, z), r, sides, rings, col, -PI * 0.5)


func post(x: float, y: float, z: float, look: Vector3, kind := "window", floor_ := 0) -> void:
	posts.append({"pos": o + Vector3(x, y, z), "look": look, "place": nm, "floor": floor_, "kind": kind})


# ================================================================ the frame, the wheels
func _underneath() -> void:
	var c: Array = PAINT[k]
	out.day = Vector2(0.72, 0)
	out.box(-1.36, 0.70, -HL, 1.36, F - 0.06, HL, BLACK, 0)
	out.day = Vector2(0.55, 0)
	for s: float in [-1.0, 1.0]:
		for z: float in [-4.4, 4.4]:
			_bogie(s, z)
		out.box(s * 0.9 - 0.42, 0.34, -1.5, s * 0.9 + 0.42, 0.72, 1.5, STEEL, 2)          # boxes for tools, batteries
	out.day = Vector2(0.9, 0)
	for s: float in [-1.0, 1.0]:                                       # the edge of the floor with the stripe on it
		out.box(s * HW - 0.03, F - 0.30, -HL, s * HW + 0.03, F, HL, c[0], 0)
		out.box(s * (HW + 0.035) - 0.012, F - 0.22, -HL + 0.05, s * (HW + 0.035) + 0.012, F - 0.10, HL - 0.05, c[1], 0)
	for z: float in [-1.0, 1.0]:                                       # buffers, coupling, the little platforms
		out.box(-1.55, F - 0.42, z * HL - 0.06, 1.55, F - 0.06, z * HL + 0.06, BLACK, 0)
		for s: float in [-0.88, 0.88]:
			out.tube(Vector3(s, 0.92, z * HL), Vector3(s, 0.92, z * (HL + 0.44)), 0.075, 0.075, 8, STEEL)
			out.tube(Vector3(s, 0.92, z * (HL + 0.44)), Vector3(s, 0.92, z * (HL + 0.50)), 0.20, 0.20, 12, STEEL, true, true)
		out.tube(Vector3(0, 0.86, z * HL), Vector3(0, 0.82, z * (HL + 0.6)), 0.09, 0.07, 7, STEEL)
	so(-HW, F - 0.22, -HL, HW, F, HL)


func _bogie(s: float, z: float) -> void:
	for e: float in [-0.95, 0.95]:
		out.tube(Vector3(s * 0.66, 0.43, z + e), Vector3(s * 0.80, 0.43, z + e), 0.43, 0.43, 16, Kit.C(Kit.METAL, 0.17, 0.165, 0.16), true, true)
		out.tube(Vector3(s * 0.80, 0.43, z + e), Vector3(s * 0.86, 0.43, z + e), 0.13, 0.10, 8, STEEL, true, true)
	out.box(s * 0.88 - 0.05, 0.36, z - 1.35, s * 0.88 + 0.05, 0.58, z + 1.35, BLACK, 0)
	for e: float in [-0.32, 0.0, 0.32]:
		out.tube(Vector3(s * 0.88, 0.56, z + e), Vector3(s * 0.88, 0.74, z + e), 0.09, 0.09, 8, STEEL)


# ================================================================ walls and roof
## Windows for this wagon: [z0, z1, h0, h1, "glass" or "port"] on the west and the east side.
func _windows() -> Array:
	match k:
		0: return [[[-4.6, -3.8, 1.10, 1.68, "port"], [-0.6, 0.2, 1.10, 1.68, "port"], [2.6, 3.4, 1.10, 1.68, "port"]], [[-4.6, -3.8, 1.10, 1.68, "port"], [-0.6, 0.2, 1.10, 1.68, "port"], [2.6, 3.4, 1.10, 1.68, "port"]]]
		2: return [[[-4.5, -3.4, 1.0, 1.75, "glass"], [-2.6, -1.5, 1.0, 1.75, "glass"], [0.6, 1.5, 1.22, 1.80, "glass"], [4.3, 5.3, 1.0, 1.75, "glass"]], [[-4.5, -3.4, 1.0, 1.75, "glass"], [-2.2, -1.1, 1.0, 1.75, "glass"], [0.4, 1.5, 1.0, 1.75, "glass"], [3.6, 4.7, 1.0, 1.75, "glass"]]]
		3: return [[[4.4, 5.3, 1.0, 1.75, "glass"]], [[-5.2, -4.2, 1.0, 1.75, "glass"], [-3.0, -2.0, 1.0, 1.75, "glass"], [-0.8, 0.2, 1.0, 1.75, "glass"], [1.4, 2.4, 1.0, 1.75, "glass"], [3.8, 4.8, 1.0, 1.75, "glass"]]]
		5: return [[[-5.6, -4.9, 1.15, 1.60, "port"], [4.3, 5.0, 1.15, 1.60, "port"]], [[-5.6, -4.9, 1.15, 1.60, "port"], [4.3, 5.0, 1.15, 1.60, "port"]]]
		6: return [[[4.2, 5.2, 1.0, 1.72, "glass"], [-5.8, -5.0, 1.0, 1.72, "glass"]], [[-4.8, -3.7, 1.0, 1.72, "glass"], [-2.2, -1.1, 1.0, 1.72, "glass"], [3.7, 4.8, 1.0, 1.72, "glass"]]]
		7: return [[[-5.9, -4.7, 0.88, 1.88, "glass"], [-0.9, 0.2, 0.88, 1.88, "glass"], [3.9, 5.4, 0.88, 1.88, "glass"]], [[-0.8, 0.6, 0.88, 1.88, "glass"], [1.3, 2.9, 0.88, 1.88, "glass"], [3.7, 5.3, 0.88, 1.88, "glass"]]]
		8: return [[[-3.4, -2.1, 0.90, 1.88, "glass"], [-0.8, 0.8, 0.90, 1.88, "glass"], [3.6, 5.1, 0.90, 1.88, "glass"]], [[-5.6, -4.3, 0.90, 1.88, "glass"], [-3.0, -1.7, 0.90, 1.88, "glass"], [-0.6, 0.9, 0.90, 1.88, "glass"], [2.0, 3.4, 0.90, 1.88, "glass"], [4.2, 5.5, 0.90, 1.88, "glass"]]]
	return [[], []]


func _body() -> void:
	var c: Array = PAINT[k]
	var win := _windows()
	li.base = 0.50 if k != 5 else 0.34
	for s in 2:
		var sx := -1.0 if s == 0 else 1.0
		for e: Array in win[s]:
			li.win.append(Vector3(sx * 1.30, F + 1.5, (float(e[0]) + float(e[1])) * 0.5))
			li.pow.append(0.50 * (float(e[1]) - float(e[0])))
	for z: float in [-HB, HB]:                                         # the open doors
		li.win.append(Vector3(0, F + 1.2, z))
		li.pow.append(0.38)
	var lamps := [-4.2, 0.0, 4.2] if k != 7 else [-5.2, 0.2, 4.2]
	for z: float in lamps:
		li.lamps.append(Vector3(0, F + 2.35, z))
		li.warm.append(0.80)
		swings.append(Vector3(0, F + H - 0.01, z))
	lights.append([Vector3(0, F + 2.1, 0.4), 0.9, 7.0, Color(1.0, 0.70, 0.42) if k != 5 else Color(1.0, 0.34, 0.20)])
	for s in 2:
		_side(-1.0 if s == 0 else 1.0, win[s])
	for s: float in [-1.0, 1.0]:
		_end(s)
	# the floor and the ceiling, in squares so that the light can fall off
	inn.lit = li
	var nz := 9
	for q in nz:
		var a := lerpf(-HB, HB, float(q) / nz)
		var b := lerpf(-HB, HB, float(q + 1) / nz)
		for e in 2:
			var x0 := -IW + e * IW
			inn.quad(Vector3(x0, F + 0.004, a), Vector3(x0 + IW, F + 0.004, a), Vector3(x0 + IW, F + 0.004, b), Vector3(x0, F + 0.004, b), Vector3.UP, c[3])
			if k == 7 and e == 1 and a < -1.9 and b > -4.6:           # (the hatch)
				continue
			inn.quad(Vector3(x0, F + H, b), Vector3(x0 + IW, F + H, b), Vector3(x0 + IW, F + H, a), Vector3(x0, F + H, a), Vector3.DOWN, c[4])
	inn.lit = null
	_roof(c)
	# ladders at the corners, for the eye: people take the stairs
	for z: float in [-1.0, 1.0]:
		var x := 1.22 * z
		for e: float in [-0.17, 0.17]:
			det.tube(Vector3(x + e, F + 0.1, z * (HB + 0.09)), Vector3(x + e, RF + 0.75, z * (HB + 0.09)), 0.018, 0.018, 5, STEEL)
		for q in 10:
			det.tube(Vector3(x - 0.17, F + 0.3 + q * 0.31, z * (HB + 0.09)), Vector3(x + 0.17, F + 0.3 + q * 0.31, z * (HB + 0.09)), 0.014, 0.014, 4, STEEL)


## One long wall: plates outside, panels inside, holes for the windows.
func _side(sx: float, holes: Array) -> void:
	var c: Array = PAINT[k]
	var X := sx * HW
	var I := sx * IW
	var N := Vector3(sx, 0, 0)
	var zs := [-HB, HB]
	for e: Array in holes:
		zs.append_array([e[0], e[1]])
	zs.sort()
	for q in zs.size() - 1:
		var a := float(zs[q])
		var b := float(zs[q + 1])
		if b - a < 0.01:
			continue
		var hole := []
		for e: Array in holes:
			if (a + b) * 0.5 > float(e[0]) and (a + b) * 0.5 < float(e[1]):
				hole = e
		var spans := [[0.0, H]] if hole.is_empty() else [[0.0, float(hole[2])], [float(hole[3]), H]]
		for sp: Array in spans:
			var y0 := F + float(sp[0])
			var y1 := F + float(sp[1])
			var low := y0 - (0.02 if sp[0] == 0.0 else 0.0)
			var high := RF if sp[1] == H else y1
			out.face(Vector3(X, high, a), Vector3(X, high, b), Vector3(X, low, b), Vector3(X, low, a), c[0], N)
			inn.lit = li
			var n := maxi(1, roundi((b - a) / 1.5))
			for e in n:
				var za := lerpf(a, b, float(e) / n)
				var zb := lerpf(a, b, float(e + 1) / n)
				var parts := [[y0, y1]] if y1 - y0 < 1.6 else [[y0, F + 1.0], [F + 1.0, y1]]
				for p: Array in parts:
					var low_half := float(p[1]) < F + 1.05
					inn.face(Vector3(I, p[1], za), Vector3(I, p[1], zb), Vector3(I, p[0], zb), Vector3(I, p[0], za), (c[2] as Color) if not low_half or not k in [2, 3, 7, 8] else _panel_colour(), -N)
			inn.lit = null
			so(minf(X, I), y0, a, maxf(X, I), high, b)
		if hole:
			_window(sx, hole)
	# seams with rivets
	var step := 1.8 if k in [0, 5] else 3.15
	var z := -HB
	while z < HB + 0.01:
		var free := true
		for e: Array in holes:
			free = free and (z < float(e[0]) - 0.1 or z > float(e[1]) + 0.1)
		if free:
			det.box(X - 0.012 if sx > 0.0 else X - 0.022, F, z - 0.05, X + 0.022 if sx > 0.0 else X + 0.012, RF - 0.05, z + 0.05, c[0], 0)
			for q in 11:
				det.box(X + sx * 0.022 - 0.012, F + 0.10 + q * 0.26, z - 0.014, X + sx * 0.022 + 0.012, F + 0.128 + q * 0.26, z + 0.014, STEEL, 0)
		z += step
	for h: float in [0.42, 2.30]:                                      # two lines all along: the stripe's colour
		det.box(X - 0.012, F + h, -HB, X + 0.012, F + h + (0.10 if h < 1.0 else 0.05), HB, c[1], 0)
	if k in [0, 5]:                                                    # thick armour, bolted on
		for e in 7:
			var za := -HB + 0.16 + e * 1.8
			var zb := za + 1.48
			if holes.any(func(w: Array) -> bool: return zb > float(w[0]) - 0.06 and za < float(w[1]) + 0.06):
				continue
			out.box(X - 0.02 if sx > 0.0 else X - 0.06, F + 0.62, za, X + 0.06 if sx > 0.0 else X + 0.02, F + 2.18, zb, PLATE, 0)


func _panel_colour() -> Color:
	return {2: Color(0.30, 0.42, 0.36, 16 / 255.0), 3: Color(0.27, 0.175, 0.105, 2 / 255.0), 7: Color(0.22, 0.12, 0.07, 2 / 255.0), 8: Color(0.17, 0.095, 0.055, 2 / 255.0)}.get(k, PAINT[k][2])


func _window(sx: float, e: Array) -> void:
	var X := sx * HW
	var I := sx * IW
	var N := Vector3(sx, 0, 0)
	var a := float(e[0])
	var b := float(e[1])
	var y0 := F + float(e[2])
	var y1 := F + float(e[3])
	var rim: Color = GOLD if k in [7, 8] else (STEEL if e[4] == "port" else DARK)
	inn.day = Vector2(0.75, 0)
	inn.face(Vector3(X, y0, a), Vector3(X, y0, b), Vector3(I, y0, b), Vector3(I, y0, a), rim, Vector3.UP)
	inn.face(Vector3(X, y1, a), Vector3(X, y1, b), Vector3(I, y1, b), Vector3(I, y1, a), rim, Vector3.DOWN)
	inn.face(Vector3(X, y0, a), Vector3(X, y1, a), Vector3(I, y1, a), Vector3(I, y0, a), rim, Vector3(0, 0, 1))
	inn.face(Vector3(X, y0, b), Vector3(X, y1, b), Vector3(I, y1, b), Vector3(I, y0, b), rim, Vector3(0, 0, -1))
	inn.day = Vector2(1, 0)
	for s: float in [X + sx * 0.012, I - sx * 0.012]:                  # a frame outside and one inside
		var m := det if s == X + sx * 0.012 else inn
		m.lit = null if m == det else li
		m.box(s - 0.014, y0 - 0.06, a - 0.06, s + 0.014, y0, b + 0.06, rim, 0)
		m.box(s - 0.014, y1, a - 0.06, s + 0.014, y1 + 0.06, b + 0.06, rim, 0)
		m.box(s - 0.014, y0, a - 0.06, s + 0.014, y1, a, rim, 0)
		m.box(s - 0.014, y0, b, s + 0.014, y1, b + 0.06, rim, 0)
		m.lit = null
	if e[4] == "port":                                                 # an iron shutter, folded up outside
		det.obox(Transform3D(Basis(Vector3(0, 0, 1), sx * 0.95), Vector3(X + sx * 0.24, y1 + 0.22, (a + b) * 0.5)), Vector3(0.05, 0.58, b - a), PLATE, 0)
		for z: float in [a + 0.12, b - 0.12]:
			det.tube(Vector3(X, y1 - 0.10, z), Vector3(X + sx * 0.40, y1 + 0.06, z), 0.012, 0.012, 4, STEEL)
	else:
		var at := glass.i.size()
		var gx := sx * (HW + IW) * 0.5
		glass.face(Vector3(gx, y1, a), Vector3(gx, y1, b), Vector3(gx, y0, b), Vector3(gx, y0, a), Color.WHITE, N)
		panes.append({"c": o + Vector3(gx, (y0 + y1) * 0.5, (a + b) * 0.5), "size": Vector3(0.05, y1 - y0, b - a), "n": N, "range": [at, glass.i.size() - at], "broken": false})
		if k in [7, 8]:                                                # curtains with a gold edge
			var cloth := Kit.C(Kit.PLAIN, 0.42, 0.07, 0.07) if k == 7 else Kit.C(Kit.PLAIN, 0.09, 0.15, 0.36)
			inn.lit = li
			for z: float in [a - 0.10, b + 0.10]:
				for q in 3:
					var zz := z + (q - 1) * 0.075
					inn.tube(Vector3(I - sx * 0.055, y1 + 0.14, zz), Vector3(I - sx * 0.055, y0 - 0.24, zz), 0.036, 0.046, 6, cloth, false, true)
				inn.box(I - sx * 0.055 - 0.05, y0 + 0.32, z - 0.13, I - sx * 0.055 + 0.05, y0 + 0.37, z + 0.13, GOLD, 0)
			inn.box(I - sx * 0.055 - 0.055, y1 + 0.13, a - 0.24, I - sx * 0.055 + 0.055, y1 + 0.24, b + 0.24, cloth, 0)
			inn.box(I - sx * 0.055 - 0.06, y1 + 0.11, a - 0.24, I - sx * 0.055 + 0.06, y1 + 0.135, b + 0.24, GOLD, 0)
			inn.lit = null
	bar(minf(X, I) + 0.02, y0, a, maxf(X, I) - 0.02, y1, b)             # (nobody climbs out: bullets don't mind it)
	post(sx * 0.98, F, (a + b) * 0.5, N)


## The wall at one end with its door (1.3 x 2.2 m).
func _end(s: float) -> void:
	var c: Array = PAINT[k]
	var Z := s * HB
	var J := s * (HB - 0.14)
	var N := Vector3(0, 0, s)
	for e: Array in [[-HW, -0.65, 0.0, H], [0.65, HW, 0.0, H], [-0.65, 0.65, 2.2, H]]:
		var x0 := float(e[0])
		var x1 := float(e[1])
		var y0 := F + float(e[2])
		var y1 := F + float(e[3])
		out.face(Vector3(x0, RF, Z), Vector3(x1, RF, Z), Vector3(x1, y0, Z), Vector3(x0, y0, Z), c[0], N)
		inn.lit = li
		var i0 := maxf(x0, -IW)
		var i1 := minf(x1, IW)
		inn.face(Vector3(i0, y1, J), Vector3(i1, y1, J), Vector3(i1, y0, J), Vector3(i0, y0, J), c[2], -N)
		inn.lit = null
		so(x0, y0, minf(Z, J), x1, RF, maxf(Z, J))
	var rim: Color = GOLD if k in [7, 8] else STEEL
	inn.day = Vector2(0.8, 0)
	for x: float in [-0.65, 0.65]:
		inn.face(Vector3(x, F, Z), Vector3(x, F + 2.2, Z), Vector3(x, F + 2.2, J), Vector3(x, F, J), rim, Vector3(-signf(x), 0, 0))
	inn.face(Vector3(-0.65, F + 2.2, Z), Vector3(0.65, F + 2.2, Z), Vector3(0.65, F + 2.2, J), Vector3(-0.65, F + 2.2, J), rim, Vector3.DOWN)
	inn.day = Vector2(1, 0)
	for x: float in [-0.70, 0.70]:
		out.box(x - 0.05, F, Z - 0.02, x + 0.05, F + 2.28, Z + 0.02, rim, 0)
	out.box(-0.75, F + 2.2, Z - 0.02, 0.75, F + 2.3, Z + 0.02, rim, 0)
	if not (s > 0.0 and k in [2, 5]):                                  # the door, slid open beside its hole (locked ones: place_train.gd)
		out.box(-1.42, F + 0.02, Z + s * 0.025 - 0.02, -0.72, F + 2.18, Z + s * 0.025 + 0.02, OAK if k in [7, 8] else (c[0] as Color), 0)
	out.box(0.82, F + 1.95, Z + s * 0.02 - 0.05, 0.98, F + 2.20, Z + s * 0.02 + 0.05, GLOWW, 0)          # a lamp beside it
	post(0.0, F, s * (HB - 1.0), N, "door")


func _roof(c: Array) -> void:
	var grip := Kit.C(Kit.METAL, 0.135, 0.145, 0.155)
	var pieces := [[-HW - 0.05, -HB - 0.05, HW + 0.05, HB + 0.05]]
	if k == 7:
		pieces = [[-HW - 0.05, -HB - 0.05, 0.28, HB + 0.05], [0.28, -HB - 0.05, HW + 0.05, -4.5], [0.28, -1.95, HW + 0.05, HB + 0.05]]
	for p: Array in pieces:
		out.day = Vector2(0.94, 0)                                      # (swept by the wind: a little under full daylight keeps the snow off)
		out.box(p[0], F + H, p[1], p[2], RF, p[3], grip, 1)
		out.day = Vector2(1, 0)
		so(p[0], F + H, p[1], p[2], RF, p[3])
	for q in 8:                                                        # ribs across, low enough to step over, and snow in the corners
		var z := -HB + 0.8 + q * 1.55
		if k == 7 and z > -4.9 and z < -1.7:
			continue
		det.day = Snow.CLEAR
		det.box(-HW, RF, z - 0.03, HW, RF + 0.018, z + 0.03, c[0], 1)
		det.day = Vector2(1, 0)
	var r := RandomNumberGenerator.new()
	r.seed = 90 + k
	for q in 7:
		var side := -1.0 if q % 2 == 0 else 1.0
		var z := r.randf_range(-HB + 0.9, HB - 0.9)
		if k == 7 and z > -5.4 and z < -1.0:
			continue
		_drift(Vector3(side * r.randf_range(1.38, 1.50), RF, z), r.randf_range(0.22, 0.40), r.randf_range(0.07, 0.14), r.randf_range(0.8, 2.2), r)
	# a rail along both sides
	for s: float in [-1.0, 1.0]:
		var x := s * 1.60
		for h: float in [0.45, 0.90]:
			det.tube(Vector3(x, RF + h, -HB), Vector3(x, RF + h, HB), 0.02, 0.02, 5, STEEL, true, true)
		for q in 9:
			var z := lerpf(-HB, HB, q / 8.0)
			det.tube(Vector3(x, RF, z), Vector3(x, RF + 0.92, z), 0.022, 0.022, 5, STEEL)
		bar(x - 0.05, RF - 0.1, -HB, x + 0.05, RF + 1.35, HB)
	# ventilators and boxes: something to get behind up there
	if k == 7:
		_vent(-1.18, 2.2)
		_vent(1.12, 4.4)
		for e: Array in [[0.20, -4.5, 0.20, -1.90], [0.20, -1.90, HW, -1.90]]:      # a rail round the hatch
			for h: float in [0.45, 0.90]:
				det.tube(Vector3(e[0], RF + h, e[1]), Vector3(e[2], RF + h, e[3]), 0.02, 0.02, 5, STEEL, true, true)
			for q in 4:
				var p := Vector3(e[0], RF, e[1]).lerp(Vector3(e[2], RF, e[3]), q / 3.0)
				det.tube(p, p + Vector3(0, 0.92, 0), 0.022, 0.022, 5, STEEL)
			bar(minf(e[0], e[2]) - 0.04, RF - 0.1, minf(e[1], e[3]) - 0.04, maxf(e[0], e[2]) + 0.04, RF + 1.2, maxf(e[1], e[3]) + 0.04)
	elif k in [2, 3, 6, 8]:
		_vent(-1.12, 2.8 if k != 6 else 3.4)
		_vent(1.12, -2.2)
		if k == 3:
			_vent(-1.12, -4.8)
	# k == 5: nothing at all, a helicopter comes down there


## A little snow the wind has left.
func _drift(p: Vector3, w: float, h: float, ln: float, r: RandomNumberGenerator) -> void:
	var line := PackedVector3Array()
	for q in 5:
		line.append(p + Vector3(r.randf_range(-0.02, 0.02), 0, (q / 4.0 - 0.5) * ln))
	Snow.heap(out, line, w, h, r)


func _vent(x: float, z: float) -> void:
	out.box(x - 0.36, RF, z - 0.46, x + 0.36, RF + 0.92, z + 0.46, PLATE, 1)
	out.box(x - 0.42, RF + 0.92, z - 0.52, x + 0.42, RF + 1.0, z + 0.52, BLACK, 0)
	for q in 4:
		det.box(x - 0.375, RF + 0.18 + q * 0.17, z - 0.34, x + 0.375, RF + 0.23 + q * 0.17, z + 0.34, STEEL, 0)
	out.dome(Vector3(x, RF + 0.99, z), Vector3(0.36, 0.10, 0.44), 9, 3, Snow.WHITE)
	so(x - 0.38, RF, z - 0.48, x + 0.38, RF + 1.0, z + 0.48)
	cov(x - 0.38, z - 0.48, x + 0.38, z + 0.48, 1.0, RF)


# ================================================================ from one to the next
func _rail(x0: float, z0: float, x1: float, z1: float, y: float, stop := true) -> void:
	var a := Vector3(x0, y, z0)
	var b := Vector3(x1, y, z1)
	for h: float in [0.5, 0.98]:
		det.tube(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.02, 0.02, 5, STEEL, true, true)
	var n := maxi(1, roundi(a.distance_to(b) / 0.6))
	for q in n + 1:
		det.tube(a.lerp(b, float(q) / n), a.lerp(b, float(q) / n) + Vector3(0, 1.0, 0), 0.02, 0.02, 5, STEEL)
	if stop:
		bar(minf(x0, x1) - 0.04, y - 0.1, minf(z0, z1) - 0.04, maxf(x0, x1) + 0.04, y + 1.35, maxf(z0, z1) + 0.04)


## The platforms at both ends, the plate to the wagon in front, and the planks from roof to roof.
func _ways_on() -> void:
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.56, 1.56]:
			if covered(k):
				_rail(x, s * HB, x, s * HL, F)
		if k == 0 and s > 0.0:                                         # the very end of the train: a rail all across, a red lamp
			_rail(-1.56, HL, 1.56, HL, F)
			for x: float in [-1.2, 1.2]:
				out.box(x - 0.08, F + 1.02, HL - 0.06, x + 0.08, F + 1.24, HL + 0.06, Kit.C(Kit.GLOW, 1.0, 0.10, 0.06), 0)
			continue
		for x: float in [-1.0, 1.0]:
			_rail(x * 1.56, s * HL, x * 0.98, s * HL, F)
	var za := -HL
	var zb := -HL - (PITCH - HL * 2.0)
	out.day = Snow.CLEAR
	out.box(-0.96, F - 0.05, zb - 0.02, 0.96, F, za + 0.02, STEEL, 0)
	out.day = Vector2(1, 0)
	so(-0.98, F - 0.10, zb - 0.05, 0.98, F, za + 0.05)
	for x: float in [-0.98, 0.98]:
		_rail(x, za, x, zb, F)
	# up on the roofs
	var ra := -HB
	var rb := HB - PITCH
	if covered(k) and covered(k + 1):
		for q in 5:
			out.box(-0.70 + q * 0.28, RF - 0.05, rb - 0.35, -0.44 + q * 0.28, RF + 0.012, ra + 0.35, Kit.C(Kit.BOARDS, 0.36 + 0.03 * (q % 2), 0.28, 0.20), 0)
		so(-0.70, RF - 0.12, rb - 0.05, 0.70, RF, ra + 0.05, "wood")
		for x: float in [-0.74, 0.74]:
			_rail(x, ra, x, rb, RF)
	if covered(k):
		for s: float in [-1.0, 1.0]:                                   # and a rail along the ends of the roof, with a gap for the way on
			var gap := []
			var other := k - int(s)                                     # (+Z is backwards: the wagon behind)
			if other >= 0 and other <= 8 and not (k == 0 and s < 0.0):          # (nothing leads up to the last wagon's roof)
				gap = [-0.72, 0.72] if covered(other) else [-1.52, -0.20]
			if gap.is_empty():
				_rail(-1.60, s * HB, 1.60, s * HB, RF)
			else:
				if float(gap[0]) > -1.5:
					_rail(-1.60, s * HB, gap[0], s * HB, RF)
				_rail(gap[1], s * HB, 1.60, s * HB, RF)


## Stairs on an open wagon, up to the roof of the next one. s = -1: at the front end, 1: at the back end.
func _stairs_up(s: float) -> void:
	var x0: float = STAIR[0]
	var x1: float = STAIR[1]
	var foot := s * 2.7
	var top := s * (2.7 + RUN)
	_flight(x0, x1, foot, top, PLATE)
	var end := s * (PITCH - HB)                                        # where the next roof begins
	out.box(x0, RF - 0.06, minf(top, end), x1 + 0.10, RF, maxf(top, end), STEEL, 0)
	so(x0 - 0.05, RF - 0.10, minf(top + s * 0.005, end + s * 0.04), x1 + 0.10, RF, maxf(top + s * 0.005, end + s * 0.04))          # (nothing sticks out over the last step)
	for e: Vector2 in [Vector2(x1 - 0.08, top + s * 0.06), Vector2(x0, s * 6.8)]:          # (the inner corner stays free: that's the way to the next wagon)
		out.box(e.x, F, e.y - 0.04, e.x + 0.08, RF - 0.05, e.y + 0.04, STEEL, 0)
		so(e.x, F, e.y - 0.04, e.x + 0.08, RF - 0.05, e.y + 0.04)
	out.tube(Vector3(x1 - 0.04, RF - 0.9, top + s * 0.06), Vector3(x1 - 0.04, RF - 0.08, s * 6.9), 0.03, 0.03, 5, STEEL)
	_rail(x1 + 0.10, top, x1 + 0.10, end, RF)
	_rail(x0 - 0.06, top, x0 - 0.06, end, RF)
	bar(x0 - 0.10, F, minf(foot, top), x0 - 0.02, RF + 1.35, maxf(foot, top))
	for x: float in [x0 + 0.02, x1 - 0.02]:                            # handrails
		det.tube(Vector3(x, F + 0.95, foot), Vector3(x, RF + 0.95, top), 0.02, 0.02, 5, BRASS, true, true)
		for q in 5:
			var p := Vector3(x, F, foot).lerp(Vector3(x, RF, top), q / 4.0)
			det.tube(p, p + Vector3(0, 0.95, 0), 0.018, 0.018, 5, STEEL)


## A flight of steps from the floor to the height of the roof; you walk on a smooth slope. Closed underneath.
func _flight(x0: float, x1: float, foot: float, top: float, col: Color, m: Kit.Geo = null) -> void:
	if m == null:
		m = out
	var n := 15
	var d := signf(top - foot)
	for q in n:
		var za := lerpf(foot, top, float(q) / n)
		var zb := lerpf(foot, top, float(q + 1) / n)
		var y := F + (RF - F) * (q + 0.5) / n
		m.box(x0, F, minf(za, zb), x1, y - 0.03, maxf(za, zb), col, 1)
		m.box(x0 - 0.01, y - 0.03, minf(za, zb) - (0.02 if d > 0.0 else 0.0), x1 + 0.01, y, maxf(za, zb) + (0.02 if d < 0.0 else 0.0), STEEL if m == out else Kit.C(Kit.WOOD, 0.36, 0.22, 0.12), 0)
	var pts := PackedVector3Array()
	for x: float in [x0, x1]:
		pts.append(o + Vector3(x, F - 0.02, foot))
		pts.append(o + Vector3(x, RF, top))
		pts.append(o + Vector3(x, F - 0.02, top))
	sol.hull(pts, "metal")


# ================================================================ 0: the guards
func _guards() -> void:
	inn.lit = li
	# a round stove with a pipe
	it(-1.05, 0.0, 0.75, 0.75, 0.26, 0.24, 12, Rooms.IRON)
	it(-1.05, 0.75, H, 0.75, 0.07, 0.07, 8, Rooms.IRON)
	ib(-0.90, 0.24, 0.62, -0.785, 0.46, 0.88, Kit.C(Kit.GLOW, 1.0, 0.36, 0.09))
	so(-1.33, F, 0.47, -0.77, F + 0.8, 1.03)
	cov(-1.33, 0.47, -0.77, 1.03, 0.8)
	lights.append([Vector3(-0.6, F + 0.5, 0.75), 0.8, 3.5, Color(1.0, 0.45, 0.18)])
	# a table with cards and mugs, two boxes to sit on
	ib(-1.48, 0.70, -2.55, -0.55, 0.76, -1.25, OAK, "", 0)
	for e: Vector2 in [Vector2(-1.42, -2.48), Vector2(-0.66, -2.48), Vector2(-1.42, -1.37), Vector2(-0.66, -1.37)]:
		ib(e.x, 0.0, e.y, e.x + 0.06, 0.70, e.y + 0.06, DARK, "", 3)
	so(-1.48, F, -2.55, -0.55, F + 0.76, -1.25, "wood")
	cov(-1.48, -2.55, -0.55, -1.25, 0.76)
	for q in 9:
		inn.obox(Transform3D(Basis(Vector3.UP, q * 1.1), Vector3(-1.0 + sin(q * 2.1) * 0.30, F + 0.763, -1.9 + cos(q * 1.7) * 0.42)), Vector3(0.065, 0.004, 0.095), LINEN if q % 3 else Kit.C(Kit.PLAIN, 0.55, 0.10, 0.08), 0)
	for q in 3:
		it(-1.25 + q * 0.27, 0.76, 0.86, -1.55 - q * 0.33, 0.04, 0.04, 8, Kit.C(Kit.PLAIN, 0.60, 0.60, 0.56))
	ib(-1.25, 0.0, -1.12, -0.85, 0.42, -0.76, GREEN)
	# lockers and a rack with rifles
	for q in 3:
		ib(1.08, 0.0, -3.3 + q * 0.62, 1.49, 1.88, -2.72 + q * 0.62, Kit.C(Kit.METAL, 0.24, 0.29, 0.27))
		ib(1.065, 1.45, -3.12 + q * 0.62, 1.08, 1.62, -2.92 + q * 0.62, Rooms.IRON)
	so(1.08, F, -3.3, 1.5, F + 1.9, -1.48)
	cov(1.08, -3.3, 1.5, -1.48, 1.88)
	ib(1.30, 0.34, 0.75, 1.49, 0.42, 2.35, OAK)
	ib(1.40, 1.22, 0.75, 1.49, 1.30, 2.35, OAK)
	for q in 6:
		var z := 0.92 + q * 0.26
		inn.tube(Vector3(1.38, F + 0.42, z), Vector3(1.42, F + 1.46, z), 0.022, 0.014, 5, Rooms.IRON)
		ib(1.33, 0.42, z - 0.03, 1.43, 0.80, z + 0.03, DARK)
	# two bunks at the front, coats on hooks, a lantern on the wall
	for h: float in [0.42, 1.42]:
		ib(-1.49, h, -5.95, -0.78, h + 0.08, -4.0, STEEL, "", 0)
		ib(-1.47, h + 0.08, -5.93, -0.80, h + 0.20, -4.02, Kit.C(Kit.PLAIN, 0.27, 0.31, 0.24), "", 1)
		ib(-1.44, h + 0.20, -5.88, -0.86, h + 0.30, -5.50, LINEN)
	for z: float in [-5.95, -4.05]:
		ib(-0.84, 0.0, z, -0.78, 1.72, z + 0.06, STEEL, "", 3)
	so(-1.5, F, -6.1, -0.78, F + 1.7, -3.98)
	cov(-1.5, -6.1, -0.78, -3.98, 1.7)
	for q in 4:
		var z := 2.0 + q * 0.30 if q < 2 else 3.7 + q * 0.30
		var coat: Color = [Kit.C(Kit.PLAIN, 0.17, 0.18, 0.19), Kit.C(Kit.PLAIN, 0.24, 0.23, 0.20)][q % 2]
		it(-1.38, 0.72, 1.52, z + 0.12, 0.17, 0.11, 9, coat)
		it(-1.38, 1.52, 1.64, z + 0.12, 0.11, 0.03, 9, coat)
		for e: float in [-0.06, 0.30]:
			inn.tube(Vector3(-1.38, F + 1.50, z + 0.12 + (e - 0.12) * 0.5), Vector3(-1.36, F + 0.95, z + e), 0.05, 0.045, 6, coat, false, true)
		ib(-1.49, 1.66, z + 0.10, -1.34, 1.69, z + 0.14, BRASS)
		it(-1.38, 1.70, 1.80, z + 0.12, 0.13, 0.10, 10, Kit.C(Kit.PLAIN, 0.11, 0.12, 0.13))
	ib(1.2, 0.0, 4.3, 1.49, 0.45, 5.6, OAK, "wood")                      # a bench along the wall by the back door
	for e: Array in [[1.34, 1.72, 3.7, 5.9], [-1.34, 1.90, 2.75, 3.6]]:           # shelves up high: helmets, boxes, a radio, a cap
		var x := float(e[0])
		ib(minf(x, signf(x) * 1.49), e[1], e[2], maxf(x, signf(x) * 1.49), float(e[1]) + 0.03, e[3], OAK, "", 0)
	for q in 5:
		if q % 2:
			ib(1.33, 1.75, 3.8 + q * 0.42, 1.48, 1.93, 4.1 + q * 0.42, [GREEN, OAK][q / 2])
		else:
			inn.dome(Vector3(1.40, F + 1.75, 3.98 + q * 0.42), Vector3(0.10, 0.13, 0.14), 10, 4, Kit.C(Kit.METAL, 0.17, 0.19, 0.17))
	_notes(Vector3(-1.49, F + 1.42, 5.50))
	_notes(Vector3(1.49, F + 1.30, 4.60))
	ib(-1.49, 0.0, 5.0, -1.2, 0.45, 5.9, OAK, "wood")
	inn.lit = null


## A board with papers pinned to it: lines instead of words, a drawing of a very angry stick man with a big hat.
func _notes(p: Vector3) -> void:
	var s := -signf(p.x)
	var n := Vector3(s, 0, 0)
	var r := func(z0: float, y0: float, z1: float, y1: float, d: float, col: Color) -> void:
		inn.face(p + Vector3(s * d, y1, z0), p + Vector3(s * d, y1, z1), p + Vector3(s * d, y0, z1), p + Vector3(s * d, y0, z0), col, n)
	r.call(-0.52, -0.38, 0.52, 0.38, 0.012, Kit.C(Kit.PLAIN, 0.24, 0.16, 0.10))
	r.call(-0.48, -0.34, 0.48, 0.34, 0.016, Kit.C(Kit.BURLAP, 0.50, 0.38, 0.24))
	for q in 3:
		var z := -0.43 + q * 0.31
		var y := -0.24 + 0.05 * (q % 2)
		r.call(z, y, z + 0.24, y + 0.36, 0.020, LINEN)
		r.call(z + 0.11, y + 0.33, z + 0.14, y + 0.36, 0.026, RED)
		if q == 1:
			r.call(z + 0.07, y + 0.24, z + 0.17, y + 0.28, 0.024, COAL)
			r.call(z + 0.09, y + 0.17, z + 0.15, y + 0.24, 0.024, COAL)
			r.call(z + 0.11, y + 0.04, z + 0.13, y + 0.17, 0.024, COAL)
			r.call(z + 0.04, y + 0.12, z + 0.20, y + 0.14, 0.024, COAL)
		else:
			for e in 5:
				r.call(z + 0.03, y + 0.05 + e * 0.05, z + (0.21 if e % 2 else 0.17), y + 0.065 + e * 0.05, 0.024, COAL)


# ================================================================ 1: the open goods wagon
func _boards(h: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for q in 3:
			out.box(s * 1.56 - 0.045, F + 0.02 + q * h / 3.0, -HL + 0.02, s * 1.56 + 0.045, F + (q + 1) * h / 3.0 - 0.01, HL - 0.02, col, 0)
		for q in 7:
			var z := lerpf(-HL + 0.1, HL - 0.1, q / 6.0)
			out.box(s * 1.62 - 0.03, F - 0.25, z - 0.05, s * 1.62 + 0.03, F + h + 0.03, z + 0.05, STEEL, 0)
		so(s * 1.56 - 0.05, F, -HL, s * 1.56 + 0.05, F + h, HL)
		bar(s * 1.60 - 0.04, F, -HL, s * 1.60 + 0.04, F + 1.45, HL)
		cov(s * 1.56 - 0.05, -HL + 0.3, s * 1.56 + 0.05, HL - 0.3, h)
	out.quad(Vector3(-1.52, F + 0.003, -HL), Vector3(1.52, F + 0.003, -HL), Vector3(1.52, F + 0.003, HL), Vector3(-1.52, F + 0.003, HL), Vector3.UP, PAINT[k][3])


func _crate(x0: float, z0: float, x1: float, z1: float, h: float, col: Color, y := 0.0) -> void:
	out.box(x0, F + y, z0, x1, F + y + h, z1, col, 1)
	for e: float in [0.03, h - 0.09]:
		out.box(x0 - 0.015, F + y + e, z0 - 0.015, x1 + 0.015, F + y + e + 0.07, z1 + 0.015, DARK, 0)
	for e: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		out.box(e.x - 0.04, F + y, e.y - 0.04, e.x + 0.04, F + y + h, e.y + 0.04, DARK, 3)
	so(x0 - 0.02, F + y, z0 - 0.02, x1 + 0.02, F + y + h, z1 + 0.02, "wood")
	if y < 0.1:
		cov(x0, z0, x1, z1, h)


func _goods() -> void:
	_boards(0.92, Kit.C(Kit.WOOD, 0.20, 0.145, 0.10))
	_crate(-1.48, 3.4, -0.46, 4.5, 1.0, GREEN)
	_crate(-1.40, 3.55, -0.72, 4.25, 0.62, OAK, 1.0)
	_crate(0.50, 1.2, 1.48, 2.3, 1.05, OAK)
	# something under a tarpaulin, tied down with ropes: a snowmobile, by the look of its skis
	var tarp := Kit.C(Kit.PLAIN, 0.17, 0.20, 0.13)
	for e: Array in [[-1.46, -0.52, -1.5, 0.42, 0.0, 0.50], [-1.34, -0.64, -1.30, 0.20, 0.50, 0.74], [-1.20, -0.78, -0.95, -0.40, 0.74, 0.95]]:
		out.box(e[0], F + float(e[4]), e[2], e[1], F + float(e[5]), e[3], tarp, 1)
	for z: float in [-1.0, -0.2]:
		out.box(-1.48, F, z - 0.02, -0.50, F + 0.52, z + 0.02, Kit.C(Kit.BURLAP, 0.52, 0.44, 0.30), 1)
	for x: float in [-1.25, -0.75]:
		out.box(x - 0.06, F + 0.03, -1.85, x + 0.06, F + 0.07, -1.45, RED, 0)
	so(-1.48, F, -1.52, -0.50, F + 0.92, 0.44, "wood")
	cov(-1.48, -1.52, -0.50, 0.44, 0.92)
	Rooms.sandbags(out, Transform3D(Basis(), Vector3(1.03, F, -1.55)), 0.94, rng)
	so(0.56, F, -1.86, 1.50, F + 1.02, -1.24, "sand")
	cov(0.56, -1.86, 1.50, -1.24, 1.02)
	for q in 5:                                                        # snow has blown into the corners
		_drift(Vector3((-1.36 if q % 2 else 1.36), F, [-6.2, 6.0, 5.4, 1.9, 0.4][q]), 0.42, 0.20 + 0.03 * q, 1.4, rng)
	_stairs_up(-1.0)
	lights.append([Vector3(-0.2, F + 2.2, -5.2), 0.5, 5.0, Color(1.0, 0.66, 0.36)])
	out.box(-0.36, F + 2.30, -6.10, -0.20, F + 2.55, -5.94, GLOWW, 0)


# ================================================================ 2: the kitchen
func _kitchen() -> void:
	inn.lit = li
	var steel := Kit.C(Kit.METAL, 0.50, 0.51, 0.51)
	# a long range, sinks, a chopping block; pots hang over them
	ib(-1.49, 0.0, -0.2, -0.86, 0.88, 1.2, Kit.C(Kit.METAL, 0.12, 0.125, 0.13), "metal")
	ib(-1.49, 0.88, -0.2, -0.84, 0.92, 1.2, steel)
	for q in 4:
		it(-1.33 + (q % 2) * 0.32, 0.92, 0.935, 0.05 + (q / 2) * 0.55, 0.12, 0.12, 12, Rooms.IRON)
	for q in 3:
		ib(-0.855, 0.12, -0.10 + q * 0.44, -0.845, 0.42, 0.24 + q * 0.44, Kit.C(Kit.GLOW, 0.80, 0.26, 0.06) if q == 1 else Rooms.IRON)
	it(-1.17, 0.93, 1.18, 0.05, 0.16, 0.17, 12, Kit.C(Kit.METAL, 0.46, 0.24, 0.13))
	it(-1.17, 0.93, 1.30, 0.60, 0.19, 0.19, 12, steel)
	ib(-1.49, 0.0, 1.2, -0.86, 0.86, 3.6, Kit.C(Kit.PLAIN, 0.42, 0.52, 0.47), "wood")
	ib(-1.49, 0.86, 1.2, -0.83, 0.91, 3.6, Kit.C(Kit.PLAIN, 0.62, 0.60, 0.54), "", 0)
	ib(-1.38, 0.905, 1.5, -0.95, 0.915, 2.0, Rooms.IRON)
	for q in 5:
		ball(-1.30 + (q % 2) * 0.13, 0.95, 2.35 + q * 0.10, Vector3(0.055, 0.045, 0.055), Kit.C(Kit.PLAIN, 0.60, 0.30, 0.10) if q % 2 else Kit.C(Kit.PLAIN, 0.36, 0.48, 0.18), 7, 4)
	inn.obox(Transform3D(Basis(Vector3.UP, 0.4), Vector3(-1.08, F + 0.925, 3.1)), Vector3(0.30, 0.03, 0.42), OAK, 0)
	for q in 4:
		ball(-1.10, 0.98, 2.98 + q * 0.09, Vector3(0.05, 0.05, 0.05), Kit.C(Kit.PLAIN, 0.70, 0.12, 0.08), 7, 4)
	ib(-1.10, 2.10, -0.1, -1.06, 2.13, 3.4, steel, "", 0)
	for q in 9:                                                        # (high enough not to bump your head)
		var z := 0.0 + q * 0.38
		inn.tube(Vector3(-1.08, F + 2.10, z), Vector3(-1.08, F + 1.98, z), 0.006, 0.006, 3, steel)
		inn.tube(Vector3(-1.08, F + 1.98, z), Vector3(-1.08, F + 1.86, z), 0.05, 0.10 + 0.02 * (q % 3), 10, [steel, Kit.C(Kit.METAL, 0.46, 0.24, 0.13), Rooms.IRON][q % 3], true, false)
	# shelves with tins across from it
	for h: float in [1.92, 2.28]:
		ib(1.24, h, -0.9, 1.49, h + 0.03, 3.3, OAK, "", 0)
		for q in 14:
			it(1.37, h + 0.03, h + 0.19 + 0.04 * (q % 3), -0.75 + q * 0.30, 0.06, 0.06, 7, [Kit.C(Kit.PLAIN, 0.60, 0.14, 0.09), Kit.C(Kit.PLAIN, 0.12, 0.28, 0.46), Kit.C(Kit.PLAIN, 0.66, 0.54, 0.22), Kit.C(Kit.PLAIN, 0.22, 0.40, 0.24)][(q * 3) % 4])
	for q in 2:                                                        # sacks of rice and a barrel, low
		ib(1.06, 0.0, 2.2 + q * 0.5, 1.48, 0.44, 2.66 + q * 0.5, Kit.C(Kit.BURLAP, 0.60, 0.52, 0.38), "sand")
	# three tables with benches, bowls and chopsticks still on them
	for q in 2:
		var z := -4.75 + q * 2.0
		ib(-1.49, 0.70, z + 0.42, -0.62, 0.75, z + 1.10, OAK, "", 0)
		ib(-0.76, 0.0, z + 0.70, -0.68, 0.70, z + 0.82, STEEL, "", 3)
		so(-1.49, F, z + 0.42, -0.62, F + 0.75, z + 1.10, "wood")
		cov(-1.49, z + 0.42, -0.62, z + 1.10, 0.75)
		for e: float in [0.0, 1.22]:
			ib(-1.49, 0.36, z + e, -0.70, 0.42, z + e + 0.30, DARK, "", 0)
			ib(-0.80, 0.0, z + e + 0.10, -0.74, 0.36, z + e + 0.20, STEEL, "", 3)
			so(-1.49, F, z + e, -0.70, F + 0.42, z + e + 0.30, "wood")
		for e in 4:
			var p := Vector2(-1.25 + (e % 2) * 0.38, z + 0.58 + (e / 2) * 0.36)
			it(p.x, 0.75, 0.81, p.y, 0.045, 0.075, 9, LINEN if e % 2 else Kit.C(Kit.PLAIN, 0.14, 0.22, 0.40))
			ib(p.x + 0.10, 0.75, p.y - 0.10, p.x + 0.107, 0.757, p.y + 0.12, DARK)
			ib(p.x + 0.12, 0.75, p.y - 0.10, p.x + 0.127, 0.757, p.y + 0.12, DARK)
	inn.lit = null


# ================================================================ 3: the berths
func _berths() -> void:
	inn.lit = li
	for q in 4:
		var z0 := -4.95 + q * 2.14
		var z1 := z0 + 2.02
		for h: float in [0.36, 1.08, 1.80]:
			ib(-1.49, h - 0.06, z0, -0.74, h, z1, OAK, "", 0)
			ib(-1.47, h, z0 + 0.02, -0.78, h + 0.10, z1 - 0.02, LINEN)
			ib(-1.47, h + 0.06, z0 + 0.55, -0.77, h + 0.15, z1 - 0.02, [Kit.C(Kit.PLAIN, 0.20, 0.26, 0.40), Kit.C(Kit.PLAIN, 0.40, 0.14, 0.12), Kit.C(Kit.PLAIN, 0.26, 0.32, 0.22)][(q + int(h * 2.0)) % 3])
			ib(-1.40, h + 0.10, z0 + 0.10, -0.95, h + 0.20, z0 + 0.42, Kit.C(Kit.PLAIN, 0.82, 0.80, 0.74))
			ib(-0.78, h, z0, -0.74, h + 0.14, z1, OAK, "", 0)
		for z: float in [z0 - 0.03, z1 - 0.03]:
			ib(-1.49, 0.0, z, -0.72, 2.34, z + 0.06, DARK, "", 1)
		for e in 4:                                                    # a curtain, half drawn
			inn.tube(Vector3(-0.70, F + 2.30, z1 - 0.12 - e * 0.09), Vector3(-0.70, F + 0.30, z1 - 0.12 - e * 0.09), 0.035, 0.045, 6, Kit.C(Kit.PLAIN, 0.12, 0.26, 0.20), false, true)
		ib(-0.73, 2.30, z0, -0.68, 2.34, z1, BRASS, "", 0)
		for e in 6:                                                    # rungs up to the top bunk
			ib(-0.71, 0.30 + e * 0.30, z0 + 0.05, -0.68, 0.33 + e * 0.30, z0 + 0.36, BRASS, "", 0)
		so(-1.5, F, z0 - 0.03, -0.72, F + 2.36, z1 + 0.03, "wood")
		cov(-1.5, z0, -0.72, z1, 2.3)
	# boots in a row, cupboards under the windows, a map of the stars somebody drew
	for q in 5:
		var z := -4.9 + q * 1.75
		ib(1.16, 0.0, z, 1.49, 0.80, z + 1.45, Kit.C(Kit.WOOD, 0.29, 0.185, 0.11), "wood")
		ib(1.14, 0.80, z - 0.02, 1.49, 0.84, z + 1.47, DARK, "", 0)
		ib(1.145, 0.38, z + 0.68, 1.16, 0.44, z + 0.78, BRASS)
	for q in 5:
		ib(-0.66, 0.0, -4.7 + q * 0.16 + (q / 2) * 1.9, -0.42, 0.10, -4.59 + q * 0.16 + (q / 2) * 1.9, Kit.C(Kit.PLAIN, 0.07, 0.065, 0.06))
	it(1.32, 0.84, 1.02, -1.4, 0.06, 0.09, 9, Kit.C(Kit.PLAIN, 0.62, 0.62, 0.58))
	ib(1.22, 0.84, 0.9, 1.44, 0.90, 1.2, Kit.C(Kit.PLAIN, 0.46, 0.12, 0.10))
	for q in 3:                                                        # a bear made of cloth: somebody here has children
		ball(1.33, [0.93, 1.06, 1.10][q], 3.0 + [0.0, 0.0, 0.05][q], [Vector3(0.08, 0.09, 0.08), Vector3(0.065, 0.06, 0.065), Vector3(0.022, 0.022, 0.022)][q], Kit.C(Kit.PLAIN, 0.44, 0.29, 0.16), 8, 5)
	inn.lit = null


# ================================================================ 4: the guns
func _guns() -> void:
	_boards(0.90, PLATE)
	_stairs_up(1.0)
	_stairs_up(-1.0)
	# a twin gun against aircraft on a round base, its barrels up in the snow
	var c := Vector3(-0.68, F, 0.0)
	out.tube(c, c + Vector3(0, 0.22, 0), 0.80, 0.78, 22, BLACK, false, true)
	out.tube(c + Vector3(0, 0.22, 0), c + Vector3(0, 0.80, 0), 0.34, 0.26, 14, PLATE, false, true)
	for s: float in [-1.0, 1.0]:
		out.box(c.x + s * 0.30 - 0.05, F + 0.70, -0.45, c.x + s * 0.30 + 0.05, F + 1.42, 0.40, PLATE, 0)
	var up := Basis(Vector3.RIGHT, 0.86)
	var mid := c + Vector3(0, 1.18, 0)
	for s: float in [-0.14, 0.14]:
		out.obox(Transform3D(up, mid + up * Vector3(s, 0.0, 0.15)), Vector3(0.18, 0.22, 1.05), BLACK, 0)
		out.tube(mid + up * Vector3(s, 0, -0.35), mid + up * Vector3(s, 0, -2.35), 0.055, 0.036, 10, STEEL)
		out.tube(mid + up * Vector3(s, 0, -2.35), mid + up * Vector3(s, 0, -2.55), 0.062, 0.062, 9, BLACK, true, true)
		out.box(mid.x + s * 2.4 - 0.10, mid.y - 0.10, 0.02, mid.x + s * 2.4 + 0.10, mid.y + 0.26, 0.40, GREEN, 0)
	for s: float in [-1.0, 1.0]:                                       # its shield, two plates
		out.obox(Transform3D(Basis(Vector3.UP, s * -0.30) * Basis(Vector3.RIGHT, -0.18), c + Vector3(s * 0.42, 1.12, -0.62)), Vector3(0.62, 0.86, 0.05), PLATE, 0)
	out.box(c.x - 0.16, F + 0.52, 0.62, c.x + 0.16, F + 0.58, 0.92, BLACK, 0)
	so(-1.48, F, -0.80, 0.10, F + 0.24, 0.80)
	so(-1.30, F, -0.78, -0.06, F + 1.50, 0.62)
	cov(-1.40, -0.80, 0.05, 0.70, 1.45)
	# shells in wooden racks along the west side, between the gun and the stairs
	for z: float in [-1.75, 1.45]:
		out.box(-1.48, F, z, -0.95, F + 0.10, z + 0.55, OAK, 1)
		for q in 6:
			var p := Vector3(-1.38 + (q % 3) * 0.17, F + 0.10, z + 0.14 + (q / 3) * 0.26)
			out.tube(p, p + Vector3(0, 0.34, 0), 0.06, 0.06, 8, BRASS)
			out.tube(p + Vector3(0, 0.34, 0), p + Vector3(0, 0.52, 0), 0.055, 0.008, 8, STEEL)
	for q in 4:
		_drift(Vector3([1.36, 1.38, -1.34, 1.38][q], F, [5.6, -5.9, 2.0, 1.2][q]), 0.36, 0.17, 1.5, rng)


# ================================================================ 5: ammunition
func _ammo() -> void:
	inn.lit = li
	for s: float in [-1.0, 1.0]:
		for q in 3:
			var z0 := -4.55 + q * 2.75
			var z1 := z0 + 2.55
			var x0 := minf(s * 0.98, s * 1.49)
			var x1 := maxf(s * 0.98, s * 1.49)
			for e: Vector2 in [Vector2(x0, z0), Vector2(x1 - 0.05, z0), Vector2(x0, z1 - 0.05), Vector2(x1 - 0.05, z1 - 0.05)]:
				ib(e.x, 0.0, e.y, e.x + 0.05, 2.2, e.y + 0.05, STEEL, "", 3)
			for h in 4:
				var y := 0.10 + h * 0.56
				ib(x0, y, z0, x1, y + 0.04, z1, STEEL, "", 0)
				if (q + h + int(s)) % 3 == 0:                            # boxes ...
					for e in 4:
						ib(x0 + 0.06, y + 0.04, z0 + 0.10 + e * 0.60, x1 - 0.06, y + 0.36, z0 + 0.62 + e * 0.60, GREEN)
						ib(s * 0.975 - 0.008 if s > 0.0 else s * 0.975 - 0.002, y + 0.14, z0 + 0.22 + e * 0.60, s * 0.975 + 0.002 if s > 0.0 else s * 0.975 + 0.008, y + 0.24, z0 + 0.50 + e * 0.60, Kit.C(Kit.PLAIN, 0.78, 0.60, 0.10))
				else:                                                  # ... or shells lying side by side
					for e in 9:
						var z := z0 + 0.18 + e * 0.275
						var a := Vector3(s * 1.46, F + y + 0.14, z)
						var b := Vector3(s * 1.16, F + y + 0.14, z)
						var tip := Vector3(s * 0.99, F + y + 0.14, z)
						inn.tube(a, b, 0.095, 0.095, 8, BRASS, false, false)
						inn.tube(b, tip, 0.09, 0.012, 8, [Kit.C(Kit.METAL, 0.30, 0.31, 0.32), RED][(q + h) % 2], false, true)
			so(x0 - 0.02, F, z0, x1 + 0.02, F + 2.25, z1)
			cov(x0, z0, x1, z1, 2.2)
	for z: float in [-5.4, 5.6]:                                       # yellow signs with a black flash: keep fire away
		for s: float in [-1.0, 1.0]:
			var p := Vector3(s * 1.485, F + 1.95, z)
			var n := Vector3(-s, 0, 0)
			inn.tri(p + Vector3(0, 0.24, 0), p + Vector3(0, -0.16, 0.25), p + Vector3(0, -0.16, -0.25), n, Kit.C(Kit.PLAIN, 0.86, 0.64, 0.06))
			inn.tri(p + n * 0.004 + Vector3(0, 0.13, 0.03), p + n * 0.004 + Vector3(0, -0.03, 0.06), p + n * 0.004 + Vector3(0, -0.12, -0.02), n, COAL)
	inn.lit = null


# ================================================================ 6: the radio
func _radio() -> void:
	inn.lit = li
	ib(-1.49, 0.70, -4.6, -0.86, 0.76, 3.4, OAK, "", 0)
	for q in 5:
		ib(-1.45, 0.0, -4.58 + q * 1.97, -0.90, 0.70, -4.52 + q * 1.97, DARK, "", 3)
	so(-1.49, F, -4.6, -0.86, F + 0.76, 3.4, "wood")
	so(-1.49, F + 0.76, -4.6, -1.10, F + 1.86, 3.4)
	cov(-1.49, -4.6, -0.86, 3.4, 1.8)
	for q in 8:                                                        # a wall of sets: dials, lights, plugs
		var z0 := -4.55 + q * 0.99
		var tall := 0.62 + 0.16 * (q % 3)
		ib(-1.49, 0.76, z0, -1.12, 0.76 + tall, z0 + 0.93, [Kit.C(Kit.METAL, 0.17, 0.20, 0.19), Kit.C(Kit.METAL, 0.12, 0.13, 0.14), Kit.C(Kit.METAL, 0.23, 0.25, 0.22)][q % 3])
		ib(-1.49, 0.80 + tall, z0, -1.20, 1.86, z0 + 0.93, Kit.C(Kit.METAL, 0.10, 0.105, 0.11))
		var face := Vector3(-1.12, F + 0.76, z0)
		for e in 2 + q % 2:
			var c := face + Vector3(0, tall * 0.66, 0.20 + e * 0.27)
			inn.tube(c, c + Vector3(0.012, 0, 0), 0.095, 0.095, 12, Kit.C(Kit.GLOW, 0.42, 0.62, 0.36) if (q + e) % 3 else Kit.C(Kit.GLOW, 0.75, 0.48, 0.18), false, true)
			inn.obox(Transform3D(Basis(Vector3.RIGHT, 0.5 + e * 1.1 + q), c + Vector3(0.016, 0.0, 0)), Vector3(0.004, 0.14, 0.012), COAL, 0)
		for e in 7:
			inn.box(-1.12, F + 0.86, z0 + 0.10 + e * 0.115, -1.095, F + 0.90, z0 + 0.14 + e * 0.115, [Kit.C(Kit.GLOW, 0.80, 0.08, 0.05), Kit.C(Kit.GLOW, 0.10, 0.55, 0.16), STEEL, STEEL][(e * 3 + q * 5) % 4], 0)
		for e in 3:
			ib(-1.20, 1.52 + e * 0.10, z0 + 0.12, -1.19, 1.56 + e * 0.10, z0 + 0.80, STEEL)
	for q in 3:                                                        # chairs, headphones, papers, a morse key
		var z := -3.6 + q * 2.7
		ib(-0.80, 0.42, z - 0.2, -0.42, 0.47, z + 0.2, DARK, "", 0)
		it(-0.61, 0.0, 0.42, z, 0.03, 0.03, 6, STEEL)
		ib(-0.46, 0.60, z - 0.18, -0.42, 0.92, z + 0.18, DARK, "", 0)
		ib(-1.05, 0.76, z - 0.35, -0.90, 0.765, z - 0.10, LINEN)
		ib(-1.02, 0.76, z + 0.12, -0.92, 0.80, z + 0.22, BRASS)
	for q in 2:                                                        # tape machines and a cabinet opposite
		var z0 := 0.05 + q * 1.45
		ib(1.08, 0.0, z0, 1.49, 1.86, z0 + 1.3, Kit.C(Kit.METAL, 0.20, 0.23, 0.24), "metal")
		for e in 2:
			var c := Vector3(1.08, F + 1.42, z0 + 0.36 + e * 0.58)
			inn.tube(c, c - Vector3(0.03, 0, 0), 0.22, 0.22, 16, Kit.C(Kit.METAL, 0.46, 0.47, 0.48), false, true)
			inn.tube(c - Vector3(0.03, 0, 0), c - Vector3(0.045, 0, 0), 0.06, 0.06, 9, RED, false, true)
		for e in 5:
			ib(1.065, 0.35 + e * 0.13, z0 + 0.15, 1.08, 0.40 + e * 0.13, z0 + 1.15, [STEEL, Kit.C(Kit.GLOW, 0.60, 0.40, 0.12)][1 if e == 2 else 0])
	_wall_map(Vector3(1.49, F + 1.52, -3.58))
	inn.lit = null
	# aerials along both edges of the roof, wires high over your head
	for s: float in [-1.0, 1.0]:
		for z: float in [-5.9, 0.0, 5.9]:
			out.tube(Vector3(s * 1.60, RF, z), Vector3(s * 1.60, RF + 3.1, z), 0.035, 0.020, 6, STEEL)
			out.dome(Vector3(s * 1.60, RF + 3.1, z), Vector3(0.05, 0.07, 0.05), 6, 3, RED, -PI * 0.5)
		for e in 3:
			det.tube(Vector3(s * (1.60 - e * 0.5), RF + 3.0, -5.9), Vector3(s * (1.60 - e * 0.5), RF + 3.0, 5.9), 0.008, 0.008, 3, STEEL)
	for z: float in [-5.9, 0.0, 5.9]:
		det.tube(Vector3(-1.60, RF + 3.0, z), Vector3(1.60, RF + 3.0, z), 0.014, 0.014, 4, STEEL)


## A chart on the east wall: land, sea, pins.
func _wall_map(p: Vector3) -> void:
	var n := Vector3(-1, 0, 0)
	var r := func(z0: float, y0: float, z1: float, y1: float, d: float, col: Color) -> void:
		inn.face(p + Vector3(-d, y1, z0), p + Vector3(-d, y1, z1), p + Vector3(-d, y0, z1), p + Vector3(-d, y0, z0), col, n)
	r.call(-0.06, -0.52, 1.36, 0.52, 0.012, DARK)
	r.call(0.0, -0.46, 1.30, 0.46, 0.016, Kit.C(Kit.PLAIN, 0.42, 0.56, 0.62))
	for e: Array in [[0.10, -0.30, 0.52, 0.28], [0.36, -0.10, 0.80, 0.38], [0.92, -0.38, 1.18, -0.02]]:
		r.call(e[0], e[1], e[2], e[3], 0.019, Kit.C(Kit.PLAIN, 0.62, 0.60, 0.42))
	for q in 5:
		inn.tube(p + Vector3(-0.022, -0.2 + q * 0.12, 0.2 + q * 0.21), p + Vector3(-0.05, -0.2 + q * 0.12, 0.2 + q * 0.21), 0.014, 0.014, 6, RED)


# ================================================================ 7: the lounge
func _armchair(x: float, z: float, col: Color) -> void:                # its back to the east wall
	ib(x, 0.10, z, x + 0.70, 0.42, z + 0.74, col)
	ib(x + 0.52, 0.42, z, x + 0.72, 0.96, z + 0.74, col)
	for e: float in [0.0, 0.60]:
		ib(x, 0.42, z + e, x + 0.58, 0.62, z + e + 0.14, col)
	for e: Vector2 in [Vector2(0.03, 0.04), Vector2(0.03, 0.64)]:
		ib(x + e.x, 0.0, z + e.y, x + e.x + 0.06, 0.10, z + e.y + 0.06, GOLD)
	so(x, F, z, x + 0.72, F + 0.62, z + 0.74, "wood")
	so(x + 0.52, F, z, x + 0.72, F + 0.96, z + 0.74, "wood")


func _lounge() -> void:
	inn.lit = li
	# a bar with a mirror: lemonade in every colour there is
	ib(-1.12, 0.0, 0.5, -0.80, 1.02, 3.5, DARK, "wood")
	ib(-1.18, 1.02, 0.44, -0.74, 1.08, 3.56, Kit.C(Kit.PLAIN, 0.10, 0.09, 0.085), "", 0)
	ib(-0.79, 0.14, 0.5, -0.775, 0.18, 3.5, GOLD)
	so(-1.5, F, 0.44, -1.12, F + 1.08, 3.56, "wood")
	ib(-1.49, 0.0, 0.5, -1.30, 0.95, 3.5, OAK)
	ib(-1.495, 1.12, 0.7, -1.485, 2.1, 3.3, Kit.C(Kit.METAL, 0.62, 0.66, 0.70))
	for h: float in [1.15, 1.55]:
		ib(-1.49, h, 0.6, -1.34, h + 0.025, 3.4, GOLD, "", 0)
		for q in 13:
			var z := 0.72 + q * 0.215
			var c: Color = [Kit.C(Kit.PLAIN, 0.10, 0.30, 0.16), Kit.C(Kit.PLAIN, 0.46, 0.22, 0.06), Kit.C(Kit.PLAIN, 0.55, 0.52, 0.48), Kit.C(Kit.PLAIN, 0.40, 0.06, 0.08), Kit.C(Kit.PLAIN, 0.10, 0.18, 0.42)][(q * 3 + int(h * 4.0)) % 5]
			it(-1.415, h + 0.025, h + 0.19, z, 0.038, 0.038, 7, c)
			it(-1.415, h + 0.19, h + 0.29, z, 0.016, 0.014, 6, c)
	for q in 3:                                                        # stools and glasses
		it(-0.52, 0.0, 0.66, 0.95 + q * 0.95, 0.03, 0.03, 6, GOLD)
		it(-0.52, 0.66, 0.74, 0.95 + q * 0.95, 0.16, 0.16, 11, Kit.C(Kit.PLAIN, 0.42, 0.07, 0.07))
		it(-0.92, 1.08, 1.19, 1.1 + q * 0.8, 0.025, 0.035, 7, Kit.C(Kit.PLAIN, 0.60, 0.66, 0.68))
	_armchair(0.76, 2.55, Kit.C(Kit.PLAIN, 0.40, 0.085, 0.070))
	_armchair(0.76, 0.75, Kit.C(Kit.PLAIN, 0.40, 0.085, 0.070))
	it(1.12, 0.0, 0.50, 2.02, 0.04, 0.04, 7, GOLD)
	it(1.12, 0.50, 0.54, 2.02, 0.30, 0.30, 16, DARK)
	ib(1.0, 0.54, 1.93, 1.24, 0.555, 2.11, Kit.C(Kit.PLAIN, 0.78, 0.74, 0.62))
	# a gramophone with a golden horn by the back door
	ib(1.02, 0.0, 5.5, 1.46, 0.66, 5.95, DARK, "wood")
	ib(1.08, 0.66, 5.56, 1.40, 0.80, 5.90, OAK)
	it(1.24, 0.80, 0.815, 5.73, 0.14, 0.14, 14, COAL)
	inn.tube(Vector3(1.32, F + 0.82, 5.86), Vector3(1.16, F + 1.26, 5.62), 0.02, 0.05, 8, GOLD, false, false)
	inn.tube(Vector3(1.16, F + 1.26, 5.62), Vector3(0.94, F + 1.44, 5.34), 0.05, 0.23, 14, GOLD, false, false)
	inn.tube(Vector3(0.94, F + 1.44, 5.34), Vector3(1.16, F + 1.26, 5.62), 0.22, 0.045, 14, Kit.C(Kit.METAL, 0.40, 0.27, 0.08), false, false)
	# an aquarium: small fish that have seen a lot of mountains
	ib(-1.49, 0.0, -3.5, -1.06, 0.82, -1.7, DARK, "wood")
	ib(-1.47, 0.82, -3.48, -1.08, 0.86, -1.72, Kit.C(Kit.PLAIN, 0.60, 0.52, 0.34))
	ib(-1.485, 0.86, -3.48, -1.47, 1.46, -1.72, Kit.C(Kit.GLOW, 0.07, 0.24, 0.30))
	ib(-1.49, 1.46, -3.5, -1.06, 1.54, -1.7, GOLD, "", 0)
	for z: float in [-3.5, -1.73]:
		ib(-1.10, 0.82, z, -1.06, 1.46, z + 0.03, GOLD, "", 3)
	for q in 9:
		var p := Vector3(-1.38 + 0.05 * (q % 4), F + 0.98 + 0.052 * ((q * 5) % 8), -3.32 + q * 0.18)
		var c: Color = [Kit.C(Kit.GLOW, 0.62, 0.22, 0.05), Kit.C(Kit.GLOW, 0.60, 0.50, 0.10), Kit.C(Kit.GLOW, 0.20, 0.34, 0.62)][q % 3]
		inn.dome(p, Vector3(0.016, 0.028, 0.05), 7, 4, c, -PI * 0.5)
		inn.tri(p + Vector3(0, 0, 0.04), p + Vector3(0, 0.03, 0.09), p + Vector3(0, -0.03, 0.09), Vector3(1, 0, 0), c)
	for q in 5:
		inn.tube(Vector3(-1.40, F + 0.86, -3.3 + q * 0.36), Vector3(-1.37 + 0.02 * (q % 2), F + 1.10 + 0.05 * q, -3.27 + q * 0.36), 0.014, 0.004, 4, Kit.C(Kit.PLAIN, 0.14, 0.36, 0.16))
	so(-1.5, F + 0.82, -3.5, -1.06, F + 1.54, -1.7, "glass")
	# the stairs to the hatch
	_flight(0.30, 1.50, -1.2, -4.5, Kit.C(Kit.WOOD, 0.24, 0.13, 0.075), inn)
	so(0.30, F, -4.62, 1.50, F + H, -4.50, "wood")
	ib(0.30, 0.0, -4.62, 1.50, H, -4.50, Kit.C(Kit.WOOD, 0.24, 0.13, 0.075))
	inn.tube(Vector3(0.33, F + 0.95, -1.2), Vector3(0.33, F + H, -3.2), 0.024, 0.024, 6, GOLD, true, true)
	for q in 4:
		var p := Vector3(0.33, F, -1.2).lerp(Vector3(0.33, F + H - 0.95, -3.2), q / 3.0)
		inn.tube(p, p + Vector3(0, 0.95, 0), 0.016, 0.016, 5, GOLD)
	inn.lit = null
	inn.day = Vector2(0.75, 0)                                          # the edges of the hatch
	var c4: Color = PAINT[7][4]
	inn.face(Vector3(0.28, F + H, -4.5), Vector3(0.28, F + H, -1.95), Vector3(0.28, RF, -1.95), Vector3(0.28, RF, -4.5), c4, Vector3(1, 0, 0))
	inn.face(Vector3(0.28, F + H, -1.95), Vector3(IW, F + H, -1.95), Vector3(IW, RF, -1.95), Vector3(0.28, RF, -1.95), c4, Vector3(0, 0, -1))
	inn.face(Vector3(IW, F + H, -4.5), Vector3(IW, F + H, -1.95), Vector3(IW, RF, -1.95), Vector3(IW, RF, -4.5), c4, Vector3(-1, 0, 0))
	inn.quad(Vector3(0.0, F + H, -1.90), Vector3(0.28, F + H, -1.90), Vector3(0.28, F + H, -4.60), Vector3(0.0, F + H, -4.60), Vector3.DOWN, c4)
	inn.lit = li                                                        # and what's left of the ceiling beside it
	for e: Array in [[-1.95, -0.65], [-4.95, -4.5]]:
		inn.quad(Vector3(0.0, F + H, e[1]), Vector3(IW, F + H, e[1]), Vector3(IW, F + H, e[0]), Vector3(0.0, F + H, e[0]), Vector3.DOWN, c4)
	inn.lit = null
	inn.day = Vector2(1, 0)
	li.win.append(Vector3(0.9, F + H, -3.2))                            # (light falls in, for what's drawn after this)
	li.pow.append(0.8)
	out.obox(Transform3D(Basis(Vector3(0, 0, 1), 1.35), Vector3(1.55, RF + 0.62, -3.2)), Vector3(1.15, 0.05, 2.4), PLATE, 0)          # its lid, open


# ================================================================ 8: the Admiral's own
func _admiral() -> void:
	inn.lit = li
	ib(-0.92, 0.006, -6.0, 0.92, 0.012, 5.9, Kit.C(Kit.PLAIN, 0.36, 0.07, 0.065))          # a red carpet with golden edges
	for x: float in [-0.86, 0.80]:
		ib(x, 0.012, -6.0, x + 0.06, 0.015, 5.9, GOLD)
	# the map table, lit from above, with little ships and a train on it
	ib(-0.40, 0.0, -1.10, 0.40, 0.80, 0.90, DARK, "wood")
	ib(-0.46, 0.80, -1.30, 0.46, 0.86, 1.10, OAK, "", 0)
	so(-0.46, F + 0.70, -1.30, 0.46, F + 0.86, 1.10, "wood")
	ib(-0.42, 0.86, -1.24, 0.42, 0.866, 1.04, Kit.C(Kit.PLAIN, 0.40, 0.56, 0.64))
	for e: Array in [[-0.40, -1.20, -0.10, -0.55], [-0.36, -0.62, 0.06, 0.10], [0.10, 0.45, 0.38, 0.95], [-0.38, 0.55, -0.22, 0.80]]:
		ib(e[0], 0.866, e[1], e[2], 0.873, e[3], Kit.C(Kit.PLAIN, 0.60, 0.58, 0.38))
	for q in 7:                                                        # every line on it ends in the same place
		var a := Vector3([-0.38, -0.38, -0.30, 0.36, 0.38, -0.12, 0.10][q], F + 0.878, [-1.0, -0.3, 0.7, -1.1, 0.9, -1.15, 0.98][q])
		inn.tube(a, Vector3(0.26, F + 0.878, -0.30), 0.006, 0.006, 4, RED)
		inn.dome(a, Vector3(0.018, 0.018, 0.018), 6, 3, BRASS)
	inn.tube(Vector3(0.26, F + 0.872, -0.30), Vector3(0.26, F + 0.884, -0.30), 0.055, 0.055, 12, RED)
	for q in 3:
		var p := Vector3(0.18 + q * 0.07, F + 0.90, -0.75 + q * 0.16)
		inn.box(p.x - 0.018, p.y - 0.02, p.z - 0.05, p.x + 0.018, p.y, p.z + 0.05, COAL, 0)
		inn.box(p.x - 0.010, p.y, p.z - 0.02, p.x + 0.010, p.y + 0.025, p.z + 0.02, LINEN, 0)
	ib(-0.42, 0.866, 0.90, -0.14, 0.95, 1.0, Kit.C(Kit.PLAIN, 0.42, 0.08, 0.07))
	lights.append([Vector3(0, F + 1.75, -0.1), 1.1, 4.0, Color(1.0, 0.78, 0.50)])
	inn.tube(Vector3(0, F + 1.98, -0.1), Vector3(0, F + 2.14, -0.1), 0.30, 0.10, 14, Kit.C(Kit.METAL, 0.10, 0.28, 0.18), false, true)
	inn.tube(Vector3(0, F + 1.985, -0.1), Vector3(0, F + 1.99, -0.1), 0.26, 0.26, 14, GLOWW, true, false)
	inn.tube(Vector3(0, F + 2.14, -0.1), Vector3(0, F + H, -0.1), 0.012, 0.012, 5, GOLD)
	# a very big desk. There's room under it.
	ib(-1.49, 0.74, -4.95, 0.16, 0.80, -4.05, DARK, "", 0)
	ib(-1.49, 0.0, -4.93, -1.02, 0.74, -4.07, OAK)
	ib(-0.30, 0.0, -4.93, 0.14, 0.74, -4.07, OAK)
	ib(-1.02, 0.0, -4.12, -0.30, 0.74, -4.07, OAK)
	for x: float in [-1.30, -0.13]:
		for q in 3:
			ib(x, 0.12 + q * 0.20, -4.07, x + 0.13, 0.15 + q * 0.20, -4.055, GOLD)
	so(-1.5, F, -4.95, 0.16, F + 0.80, -4.05, "wood")
	cov(-1.5, -4.95, 0.16, -4.05, 0.80)
	ib(-1.0, 0.80, -4.75, -0.55, 0.812, -4.40, LINEN)
	it(-1.28, 0.80, 0.86, -4.5, 0.09, 0.08, 12, GOLD)
	it(-1.28, 0.86, 1.10, -4.5, 0.015, 0.015, 6, GOLD)
	ib(-1.40, 1.10, -4.58, -1.16, 1.20, -4.42, Kit.C(Kit.GLOW, 0.16, 0.44, 0.20), "", 0)
	inn.tube(Vector3(-0.42, F + 0.88, -4.65), Vector3(-0.08, F + 0.88, -4.65), 0.075, 0.075, 10, Kit.C(Kit.PLAIN, 0.46, 0.56, 0.58), true, true)          # a bottle, and the ship that wouldn't go in
	ib(-0.36, 0.955, -4.67, -0.18, 0.99, -4.63, RED)
	ib(-0.28, 0.99, -4.655, -0.22, 1.08, -4.645, LINEN)
	ib(-0.12, 0.80, -4.35, 0.08, 0.92, -4.18, COAL)
	ib(-0.16, 0.92, -4.31, 0.12, 0.96, -4.24, COAL, "", 0)
	ib(-0.92, 0.0, -5.75, -0.36, 0.46, -5.25, Kit.C(Kit.PLAIN, 0.36, 0.07, 0.06))          # his chair: more of a throne
	ib(-0.96, 0.46, -5.83, -0.32, 1.52, -5.70, Kit.C(Kit.PLAIN, 0.36, 0.07, 0.06))
	ib(-0.98, 1.52, -5.85, -0.30, 1.60, -5.68, GOLD, "", 0)
	so(-0.96, F, -5.85, -0.32, F + 0.46, -5.25, "wood")
	so(-0.96, F, -5.85, -0.32, F + 1.55, -5.68, "wood")
	# a portrait of himself between the windows, bigger than life; a globe; books; a bath with a toy ship
	_portrait(Vector3(-1.49, F + 1.50, 2.15))
	_globe(-1.24, -5.84)
	ib(-1.49, 0.0, 1.35, -0.80, 0.58, 2.95, Kit.C(Kit.PLAIN, 0.78, 0.77, 0.72), "stone")
	ib(-1.41, 0.50, 1.45, -0.88, 0.585, 2.85, Kit.C(Kit.METAL, 0.22, 0.42, 0.46))
	ib(-1.52, 0.56, 1.31, -0.77, 0.61, 1.43, GOLD, "", 0)
	ib(-1.52, 0.56, 2.87, -0.77, 0.61, 2.99, GOLD, "", 0)
	ib(-1.22, 0.585, 1.95, -1.08, 0.64, 2.25, Kit.C(Kit.PLAIN, 0.62, 0.10, 0.07))
	ib(-1.18, 0.64, 2.05, -1.12, 0.70, 2.16, LINEN)
	it(-1.15, 0.70, 0.80, 2.10, 0.02, 0.02, 6, COAL)
	ball(-1.05, 0.63, 2.55, Vector3(0.05, 0.045, 0.05), Kit.C(Kit.PLAIN, 0.90, 0.68, 0.08), 8, 4)
	ball(-1.02, 0.69, 2.55, Vector3(0.03, 0.03, 0.03), Kit.C(Kit.PLAIN, 0.90, 0.68, 0.08), 7, 4)
	inn.lit = null


## The Admiral, painted by somebody who wanted to keep his job: a big hat, a big chin, a lot of medals.
func _portrait(p: Vector3) -> void:
	var n := Vector3(1, 0, 0)
	var r := func(z0: float, y0: float, z1: float, y1: float, d: float, col: Color) -> void:
		inn.face(p + Vector3(d, y1, z0), p + Vector3(d, y1, z1), p + Vector3(d, y0, z1), p + Vector3(d, y0, z0), col, n)
	r.call(-0.52, -0.62, 0.52, 0.66, 0.02, GOLD)
	r.call(-0.44, -0.54, 0.44, 0.58, 0.03, Kit.C(Kit.PLAIN, 0.17, 0.12, 0.09))
	r.call(-0.34, -0.54, 0.34, -0.10, 0.034, Kit.C(Kit.PLAIN, 0.08, 0.12, 0.26))
	r.call(-0.13, -0.16, 0.13, 0.22, 0.038, Kit.C(Kit.PLAIN, 0.62, 0.42, 0.32))
	r.call(-0.10, -0.02, 0.10, 0.02, 0.042, Kit.C(Kit.PLAIN, 0.70, 0.68, 0.64))
	r.call(-0.24, 0.20, 0.24, 0.36, 0.044, Kit.C(Kit.PLAIN, 0.07, 0.10, 0.22))
	r.call(-0.24, 0.18, 0.24, 0.22, 0.048, GOLD)
	for q in 8:
		r.call(-0.28 + (q % 4) * 0.075, -0.30 - (q / 4) * 0.09, -0.225 + (q % 4) * 0.075, -0.235 - (q / 4) * 0.09, 0.042, [GOLD, Kit.C(Kit.PLAIN, 0.62, 0.10, 0.07)][q % 2])


## A globe on a foot. Somebody has painted one more island on it.
func _globe(x: float, z: float) -> void:
	it(x, 0.0, 0.10, z, 0.22, 0.20, 12, DARK)
	it(x, 0.10, 0.62, z, 0.03, 0.03, 7, GOLD)
	ball(x, 0.88, z, Vector3(0.25, 0.25, 0.25), Kit.C(Kit.PLAIN, 0.16, 0.34, 0.46), 16, 9)
	for q in 5:
		var a := q * 1.26
		inn.dome(Vector3(x + cos(a) * 0.155, F + 0.88 + 0.07 * sin(q * 2.0), z + sin(a) * 0.155), Vector3(0.11, 0.12, 0.11), 7, 4, Kit.C(Kit.PLAIN, 0.42, 0.44, 0.22), -PI * 0.5)
	so(x - 0.22, F, z - 0.22, x + 0.22, F + 1.1, z + 0.22, "wood")


# ================================================================ 9: the engine (z = 0 is the back of the tender, the front is at -18)
func _engine() -> void:
	var c: Array = PAINT[9]
	var grate := Kit.C(Kit.METAL, 0.16, 0.17, 0.175)
	# the tender: coal on both sides of a way through
	out.day = Vector2(0.72, 0)
	out.box(-1.36, 0.70, -5.7, 1.36, F - 0.06, 0.0, BLACK, 0)
	out.day = Vector2(0.55, 0)
	for s: float in [-1.0, 1.0]:
		_bogie(s, -1.5)
		_bogie(s, -4.3)
	out.day = Vector2(1, 0)
	so(-HW, F - 0.22, -10.0, HW, F, 0.0)
	out.day = Snow.CLEAR
	out.box(-1.58, F - 0.05, -10.0, 1.58, F + 0.003, 0.0, grate, 0)
	out.day = Vector2(1, 0)
	for s: float in [-1.0, 1.0]:
		var x0 := minf(s * 0.72, s * 1.62)
		var x1 := maxf(s * 0.72, s * 1.62)
		out.box(minf(s * 0.72, s * 0.78), F, -5.5, maxf(s * 0.72, s * 0.78), F + 1.45, -0.25, PLATE, 1)
		out.box(minf(s * 1.56, s * 1.64), F - 0.3, -5.5, maxf(s * 1.56, s * 1.64), F + 1.55, -0.25, BLACK, 0)
		for z: float in [-5.5, -0.31]:
			out.box(x0, F, z, x1, F + 1.50, z + 0.06, BLACK, 0)
		out.box(s * 1.65 - 0.012, F + 0.42, -5.5, s * 1.65 + 0.012, F + 0.52, -0.25, RED, 0)
		out.quad(Vector3(x0, F + 1.18, -5.5), Vector3(x1, F + 1.18, -5.5), Vector3(x1, F + 1.18, -0.25), Vector3(x0, F + 1.18, -0.25), Vector3.UP, COAL)
		for q in 34:
			var p := Vector3(s * rng.randf_range(0.86, 1.48), F + 1.14 + rng.randf() * 0.16, rng.randf_range(-5.3, -0.45))
			var e := rng.randf_range(0.10, 0.24)
			out.obox(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU), p), Vector3(e, e * 0.8, e * 1.1), Kit.C(Kit.METAL, 0.035, 0.036, 0.042), 0)
		for q in 3:
			_drift(Vector3(s * 1.2, F + 1.28, -4.7 + q * 1.9), 0.42, 0.13, 1.5, rng)
		so(x0, F, -5.52, x1, F + 1.55, -0.22)
		cov(x0, -5.5, x1, -0.25, 1.5)
		bar(minf(s * 1.58, s * 1.66), F, -6.1, maxf(s * 1.58, s * 1.66), F + 3.2, 0.0)
		_rail(s * 1.56, 0.0, s * 0.98, 0.0, F)
		_rail(s * 1.56, -0.25, s * 1.56, 0.0, F)
	# the cab
	li.base = 0.34
	for s: float in [-1.0, 1.0]:
		li.win.append(Vector3(s * 1.4, F + 1.4, -7.6))
		li.pow.append(0.6)
	li.win.append(Vector3(0, F + 1.3, -6.0))
	li.pow.append(0.6)
	li.lamps.append(Vector3(0.0, F + 0.8, -9.4))
	li.warm.append(1.3)
	li.lamps.append(Vector3(0.0, F + 2.3, -7.6))
	li.warm.append(0.5)
	for s: float in [-1.0, 1.0]:
		var X := s * HW
		var I := s * IW
		for e: Array in [[-10.0, -8.6, 0.0, H], [-6.6, -6.0, 0.0, H], [-8.6, -6.6, 0.0, 1.02], [-8.6, -6.6, 1.95, H]]:
			var y0 := F + float(e[2])
			var y1 := F + float(e[3])
			out.face(Vector3(X, y1, e[0]), Vector3(X, y1, e[1]), Vector3(X, y0, e[1]), Vector3(X, y0, e[0]), c[0], Vector3(s, 0, 0))
			inn.lit = li
			inn.face(Vector3(I, y1, e[0]), Vector3(I, y1, e[1]), Vector3(I, y0, e[1]), Vector3(I, y0, e[0]), Kit.C(Kit.METAL, 0.20, 0.215, 0.21), Vector3(-s, 0, 0))
			inn.lit = null
			so(minf(X, I), y0, e[0], maxf(X, I), y1, e[1])
		out.box(s * 1.57 - 0.10, F + 1.0, -8.62, s * 1.57 + 0.10, F + 1.05, -6.58, OAK, 0)
		for z: float in [-8.6, -6.6]:
			out.box(minf(X, I), F + 1.02, z - 0.02, maxf(X, I), F + 1.95, z + 0.02, STEEL, 0)
		out.box(minf(X, I), F + 1.93, -8.6, maxf(X, I), F + 1.97, -6.6, STEEL, 0)
		det.box(X - 0.012, F + 0.42, -10.0, X + 0.012, F + 0.52, -6.0, c[1], 0)
		bar(minf(X, I) + 0.02, F + 1.02, -8.6, maxf(X, I) - 0.02, F + 1.95, -6.6)
		post(s * 0.98, F, -7.6, Vector3(s, 0, 0))
		out.box(minf(s * 0.78, s * 1.64), F, -6.06, maxf(s * 0.78, s * 1.64), F + H, -6.0, c[0], 0)          # beside the way in from the tender
		so(minf(s * 0.78, s * 1.64), F, -6.10, maxf(s * 0.78, s * 1.64), F + H, -5.98)
	so(-0.80, F - 0.1, -6.1, 0.80, F, -5.4)
	out.day = Vector2(0.94, 0)
	out.box(-1.78, F + H, -10.1, 1.78, F + H + 0.12, -5.7, BLACK, 0)
	out.day = Vector2(1, 0)
	so(-1.70, F + H, -10.1, 1.70, F + H + 0.14, -5.7)
	out.box(-1.80, F + H - 0.05, -10.12, 1.80, F + H + 0.02, -10.02, RED, 0)
	_controls()
	_boiler()


## The back of the boiler: the fire, dials, wheels and levers. The big red one is the brake.
func _controls() -> void:
	inn.lit = li
	var iron := Kit.C(Kit.METAL, 0.10, 0.105, 0.11)
	inn.quad(Vector3(-IW, F + H - 0.002, -6.0), Vector3(IW, F + H - 0.002, -6.0), Vector3(IW, F + H - 0.002, -10.0), Vector3(-IW, F + H - 0.002, -10.0), Vector3.DOWN, Kit.C(Kit.METAL, 0.24, 0.25, 0.24))
	for e: Array in [[-IW, -0.88, 0.0, 1.25], [0.88, IW, 0.0, 1.25], [-IW, IW, 2.02, H], [-0.88, 0.88, 0.0, 2.02], [-IW, -1.42, 1.25, 2.02], [1.42, IW, 1.25, 2.02]]:
		inn.face(Vector3(e[0], F + float(e[3]), -9.9), Vector3(e[1], F + float(e[3]), -9.9), Vector3(e[1], F + float(e[2]), -9.9), Vector3(e[0], F + float(e[2]), -9.9), Kit.C(Kit.METAL, 0.17, 0.18, 0.18), Vector3(0, 0, 1))
	inn.tube(Vector3(0, F + 1.12, -9.92), Vector3(0, F + 1.12, -9.52), 0.86, 0.82, 26, iron, false, true)          # the boiler's end
	for q in 16:
		var a := q * TAU / 16.0
		inn.dome(Vector3(cos(a) * 0.72, F + 1.12 + sin(a) * 0.72, -9.53), Vector3(0.028, 0.028, 0.03), 6, 3, BRASS, -PI * 0.5)
	ib(-0.34, 0.42, -9.53, 0.34, 0.90, -9.46, iron, "", 0)                # the fire door, a hand open
	ib(-0.25, 0.49, -9.47, 0.25, 0.83, -9.445, Kit.C(Kit.GLOW, 1.0, 0.38, 0.08), "", 0)
	ib(0.10, 0.44, -9.44, 0.42, 0.88, -9.40, iron, "", 0)
	lights.append([Vector3(0, F + 0.8, -8.9), 1.6, 5.0, Color(1.0, 0.46, 0.16)])
	for q in 5:                                                        # dials
		var p := Vector3(-0.52 + q * 0.26, F + 1.56 + 0.10 * sin(q * PI / 4.0), -9.50)
		inn.tube(p, p + Vector3(0, 0, 0.06), 0.105, 0.105, 14, BRASS, false, true)
		inn.tube(p + Vector3(0, 0, 0.06), p + Vector3(0, 0, 0.066), 0.086, 0.086, 14, Kit.C(Kit.PLAIN, 0.84, 0.82, 0.74), false, true)
		inn.obox(Transform3D(Basis(Vector3(0, 0, 1), 0.8 - q * 0.7), p + Vector3(0, 0, 0.070)), Vector3(0.010, 0.12, 0.004), RED if q == 2 else COAL, 0)
	for q in 4:                                                        # pipes and wheels to turn
		var x := -0.66 + q * 0.44
		inn.tube(Vector3(x, F + 1.86, -9.60), Vector3(x, F + H, -9.60), 0.03, 0.03, 6, Kit.C(Kit.METAL, 0.50, 0.28, 0.14), false, false)
		inn.tube(Vector3(x, F + 1.98, -9.56), Vector3(x, F + 1.98, -9.44), 0.012, 0.012, 5, STEEL)
		inn.tube(Vector3(x, F + 1.98, -9.45), Vector3(x, F + 1.98, -9.42), 0.075, 0.075, 10, [RED, BRASS][q % 2], true, true)
	inn.tube(Vector3(-0.70, F + 1.20, -9.50), Vector3(-0.28, F + 1.26, -9.34), 0.018, 0.018, 6, BRASS)          # the throttle
	inn.dome(Vector3(-0.28, F + 1.26, -9.34), Vector3(0.04, 0.04, 0.04), 8, 5, COAL, -PI * 0.5)
	# the brake: a tall red lever in a quadrant on the floor
	ib(0.62, 0.0, -9.42, 0.78, 0.30, -9.02, iron, "", 1)
	for q in 7:
		var a := -0.6 + q * 0.2
		inn.box(0.60, F + 0.30 + cos(a) * 0.10, -9.22 + sin(a) * 0.24 - 0.012, 0.80, F + 0.33 + cos(a) * 0.10, -9.22 + sin(a) * 0.24 + 0.012, BRASS, 0)
	inn.tube(Vector3(0.70, F + 0.22, -9.22), Vector3(0.70, F + 1.10, -9.46), 0.028, 0.024, 8, Kit.C(Kit.PLAIN, 0.72, 0.06, 0.04))
	inn.tube(Vector3(0.70, F + 1.10, -9.46), Vector3(0.70, F + 1.32, -9.52), 0.034, 0.034, 9, Kit.C(Kit.METAL, 0.64, 0.64, 0.64), true, true)
	ib(-1.46, 0.0, -9.75, -1.0, 0.52, -9.2, OAK, "", 1)                    # the driver's box, his tea on it, a shovel
	it(-1.22, 0.52, 0.62, -9.45, 0.045, 0.045, 8, Kit.C(Kit.PLAIN, 0.60, 0.60, 0.56))
	inn.tube(Vector3(1.38, F + 0.05, -8.9), Vector3(1.44, F + 1.15, -9.05), 0.018, 0.018, 6, OAK)
	inn.obox(Transform3D(Basis(Vector3(0, 0, 1), -0.1), Vector3(1.37, F + 0.18, -8.88)), Vector3(0.05, 0.36, 0.26), STEEL, 0)
	inn.lit = null
	so(-IW, F, -10.0, IW, F + 1.25, -9.50)
	so(-0.90, F, -10.0, 0.90, F + H, -9.50)
	so(-IW, F + 2.02, -10.0, IW, F + H, -9.86)
	bar(-IW, F, -10.0, IW, F + H, -9.55)
	so(0.60, F, -9.50, 0.80, F + 0.5, -9.0)
	so(-1.5, F, -9.5, -1.0, F + 0.52, -9.2, "wood")


func _boiler() -> void:
	var y := 2.42
	var skin := Kit.C(Kit.METAL, 0.050, 0.053, 0.058)
	out.day = Vector2(0.90, 0)
	out.tube(Vector3(0, y, -10.0), Vector3(0, y, -15.2), 0.98, 0.98, 26, skin, false, false)
	out.tube(Vector3(0, y, -15.2), Vector3(0, y, -16.9), 1.06, 1.06, 26, BLACK, true, true)
	out.tube(Vector3(0, y, -16.9), Vector3(0, y, -17.05), 0.84, 0.74, 22, PLATE, false, true)
	out.tube(Vector3(0, y, -17.05), Vector3(0, y, -17.12), 0.12, 0.10, 10, BRASS, false, true)
	for q in 12:
		var a := q * TAU / 12.0
		out.dome(Vector3(cos(a) * 0.90, y + sin(a) * 0.90, -16.92), Vector3(0.05, 0.05, 0.05), 6, 3, STEEL, -PI * 0.5)
	for z: float in [-10.9, -12.3, -13.7, -15.1]:
		out.tube(Vector3(0, y, z - 0.05), Vector3(0, y, z + 0.05), 1.0, 1.0, 26, BRASS, true, true)
	out.tube(Vector3(0, y + 0.95, -16.1), Vector3(0, y + 1.75, -16.1), 0.30, 0.25, 16, BLACK, false, false)          # the chimney
	out.tube(Vector3(0, y + 1.75, -16.1), Vector3(0, y + 1.98, -16.1), 0.25, 0.40, 16, BLACK, false, false)
	out.tube(Vector3(0, y + 1.98, -16.1), Vector3(0, y + 2.03, -16.1), 0.42, 0.42, 16, RED, true, false)
	out.tube(Vector3(0, y + 2.02, -16.1), Vector3(0, y + 1.75, -16.1), 0.36, 0.22, 16, COAL, false, true)
	out.dome(Vector3(0, y + 0.90, -13.6), Vector3(0.38, 0.52, 0.46), 14, 6, BRASS)                              # the dome, the whistle, the bell
	out.dome(Vector3(0, y + 0.90, -11.7), Vector3(0.32, 0.40, 0.40), 14, 6, skin)
	out.tube(Vector3(0.30, y + 0.90, -10.6), Vector3(0.30, y + 1.35, -10.6), 0.035, 0.035, 7, BRASS)
	out.tube(Vector3(0.30, y + 1.35, -10.6), Vector3(0.30, y + 1.55, -10.6), 0.06, 0.05, 8, BRASS, true, true)
	# armour along both sides, like skirts, with holes for the wheels to look out of
	for s: float in [-1.0, 1.0]:
		out.box(s * 1.42 - 0.16, F + 0.02, -17.2, s * 1.42 + 0.16, F + 0.10, -10.0, PLATE, 0)
		out.face(Vector3(s * 1.62, F + 0.95, -16.6), Vector3(s * 1.62, F + 0.95, -10.0), Vector3(s * 1.62, F - 0.05, -10.0), Vector3(s * 1.62, F - 0.05, -16.6), BLACK, Vector3(s, 0, 0))
		out.face(Vector3(s * 1.18, F + 1.70, -16.2), Vector3(s * 1.18, F + 1.70, -10.0), Vector3(s * 1.62, F + 0.95, -10.0), Vector3(s * 1.62, F + 0.95, -16.6), PLATE, Vector3(s, 0.6, 0))
		out.face(Vector3(s * 1.18, F + 1.70, -16.2), Vector3(s * 1.18, F + 1.70, -10.0), Vector3(s * 0.95, F + 1.60, -10.0), Vector3(s * 0.95, F + 1.60, -16.2), BLACK, Vector3.UP)
		out.box(s * 1.63 - 0.012, F + 0.42, -16.6, s * 1.63 + 0.012, F + 0.54, -10.0, RED, 0)
		for q in 14:
			det.box(s * 1.63 - 0.02, F + 0.80, -16.4 + q * 0.47, s * 1.63 + 0.02, F + 0.83, -16.37 + q * 0.47, STEEL, 0)
		out.tube(Vector3(s * 1.36, 0.95, -15.6), Vector3(s * 1.36, 0.95, -17.0), 0.36, 0.36, 14, BLACK, true, true)          # a cylinder
		out.tube(Vector3(s * 0.70, 0.40, -16.4), Vector3(s * 0.84, 0.40, -16.4), 0.40, 0.40, 14, STEEL, true, true)
		out.box(s * 0.95 - 0.30, y - 1.95, -17.3, s * 0.95 + 0.30, y - 1.65, -17.1, BLACK, 0)
		out.box(s * 0.95 - 0.16, F + 0.10, -17.5, s * 0.95 + 0.16, F + 0.40, -17.2, BLACK, 0)
		out.tube(Vector3(s * 0.95, F + 0.25, -17.5), Vector3(s * 0.95, F + 0.25, -17.54), 0.14, 0.14, 12, Kit.C(Kit.GLOW, 1.0, 0.86, 0.58), false, true)
	out.tube(Vector3(0, y + 1.10, -16.95), Vector3(0, y + 1.10, -17.25), 0.20, 0.24, 14, BLACK, true, false)          # the big lamp
	out.tube(Vector3(0, y + 1.10, -17.24), Vector3(0, y + 1.10, -17.26), 0.21, 0.21, 14, Kit.C(Kit.GLOW, 1.0, 0.90, 0.66), false, true)
	# a plough for the snow
	var tip := -18.0
	for s: float in [-1.0, 1.0]:
		out.face(Vector3(0, 1.55, tip + 0.45), Vector3(s * 1.70, 1.30, -17.0), Vector3(s * 1.70, 0.10, -16.9), Vector3(0, 0.10, tip), PLATE, Vector3(s * 0.5, 0.2, -1))
		out.face(Vector3(0, 1.55, tip + 0.45), Vector3(s * 1.70, 1.30, -17.0), Vector3(s * 1.70, 1.30, -16.8), Vector3(0, 1.55, tip + 0.7), RED, Vector3.UP)
		out.box(s * 1.2 - 0.4, 0.75, -17.2, s * 1.2 + 0.4, F + 0.02, -16.9, BLACK, 0)
	out.day = Vector2(1, 0)
	so(-1.64, 0.0, -17.9, 1.64, F + 1.7, -10.0)
	so(-1.0, F + 1.7, -17.2, 1.0, y + 1.0, -10.0)


## One axle of driving wheels with its cranks (origin: the axle's middle). They turn when the train moves.
static func wheels_mesh() -> Kit.Geo:
	var m := Kit.Geo.new()
	m.day = Vector2(0.7, 0)
	var r := 0.74
	for s: float in [-1.0, 1.0]:
		var n := 22
		for q in n:                                                    # the rim
			var a := q * TAU / n
			var b := (q + 1) * TAU / n
			for e: Array in [[r, r, 0.68, 0.84, 1.0], [r - 0.09, r - 0.09, 0.68, 0.84, -1.0]]:
				var p := Vector3(0, cos(a), sin(a)) * float(e[0])
				var t := Vector3(0, cos(b), sin(b)) * float(e[0])
				m.face(p + Vector3(s * 0.68, 0, 0), t + Vector3(s * 0.68, 0, 0), t + Vector3(s * 0.84, 0, 0), p + Vector3(s * 0.84, 0, 0), STEEL, (p + t) * float(e[4]))
			for x: float in [0.68, 0.84]:
				var u := Vector3(s * x, 0, 0)
				m.face(u + Vector3(0, cos(a), sin(a)) * r, u + Vector3(0, cos(b), sin(b)) * r, u + Vector3(0, cos(b), sin(b)) * (r - 0.09), u + Vector3(0, cos(a), sin(a)) * (r - 0.09), RED if x > 0.7 else BLACK, Vector3(s * (1.0 if x > 0.7 else -1.0), 0, 0))
		for q in 10:                                                   # spokes
			var a := q * TAU / 10.0
			m.tube(Vector3(s * 0.76, 0, 0), Vector3(s * 0.76, cos(a) * (r - 0.07), sin(a) * (r - 0.07)), 0.045, 0.035, 5, RED, false, false)
		m.tube(Vector3(s * 0.66, 0, 0), Vector3(s * 0.92, 0, 0), 0.15, 0.13, 12, BLACK, true, true)
		m.tube(Vector3(s * 0.84, 0.32, 0), Vector3(s * 1.04, 0.32, 0), 0.07, 0.07, 9, STEEL, true, true)          # the crank pin
		m.obox(Transform3D(Basis(), Vector3(s * 0.86, -0.36, 0)), Vector3(0.05, 0.26, 0.62), BLACK, 0)
	return m


## The rod that joins the wheels: it goes round without turning.
static func rod_mesh(length: float) -> Kit.Geo:
	var m := Kit.Geo.new()
	m.day = Vector2(0.75, 0)
	for s: float in [-1.0, 1.0]:
		m.box(s * 1.0 - 0.03, -0.07, -length * 0.5, s * 1.0 + 0.03, 0.07, length * 0.5, STEEL, 0)
		for z: float in [-length * 0.5, 0.0, length * 0.5]:
			m.tube(Vector3(s * 0.95, 0, z), Vector3(s * 1.07, 0, z), 0.12, 0.12, 12, STEEL, true, true)
	return m


## A lamp in an iron cage that hangs from the ceiling (origin: the hook).
static func lamp_mesh() -> Kit.Geo:
	var m := Kit.Geo.new()
	m.day = Vector2(0.6, 0.6)
	m.tube(Vector3.ZERO, Vector3(0, -0.16, 0), 0.008, 0.008, 4, STEEL)
	m.tube(Vector3(0, -0.22, 0), Vector3(0, -0.15, 0), 0.10, 0.04, 10, STEEL, false, true)
	m.tube(Vector3(0, -0.36, 0), Vector3(0, -0.22, 0), 0.055, 0.065, 9, GLOWW, true, false)
	for q in 4:
		var a := q * TAU / 4.0
		m.tube(Vector3(cos(a) * 0.075, -0.22, sin(a) * 0.075), Vector3(cos(a) * 0.065, -0.38, sin(a) * 0.065), 0.006, 0.006, 3, STEEL)
	m.tube(Vector3(0, -0.39, 0), Vector3(0, -0.37, 0), 0.07, 0.07, 9, STEEL, true, true)
	return m


## A locked door: steel, bolts, a big padlock. Origin: the middle of the threshold, looking backwards (+Z).
static func door_mesh() -> Kit.Geo:
	var m := Kit.Geo.new()
	m.day = Vector2(0.9, 0)
	m.box(-0.66, 0.02, -0.03, 0.66, 2.19, 0.03, PLATE, 0)
	for h: float in [0.35, 1.10, 1.85]:
		m.box(-0.64, h - 0.05, 0.03, 0.64, h + 0.05, 0.055, BLACK, 0)
		for q in 5:
			m.box(-0.56 + q * 0.28 - 0.016, h - 0.016, 0.055, -0.56 + q * 0.28 + 0.016, h + 0.016, 0.07, STEEL, 0)
	m.box(-0.70, 1.20, 0.05, 0.70, 1.30, 0.10, Kit.C(Kit.PLAIN, 0.76, 0.56, 0.08), 0)
	for q in 5:
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3(-0.5 + q * 0.25, 1.25, 0.102)), Vector3(0.06, 0.12, 0.006), COAL, 0)
	m.box(-0.10, 0.90, 0.10, 0.10, 1.12, 0.17, BRASS, 0)
	m.tube(Vector3(-0.06, 1.12, 0.135), Vector3(-0.06, 1.24, 0.135), 0.014, 0.014, 6, STEEL)
	m.tube(Vector3(0.06, 1.12, 0.135), Vector3(0.06, 1.24, 0.135), 0.014, 0.014, 6, STEEL)
	m.tube(Vector3(-0.07, 1.24, 0.135), Vector3(0.07, 1.24, 0.135), 0.014, 0.014, 6, STEEL, true, true)
	m.box(-0.015, 0.95, 0.17, 0.015, 1.02, 0.175, COAL, 0)
	return m
