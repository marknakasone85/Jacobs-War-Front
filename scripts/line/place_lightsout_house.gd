extends "res://scripts/line/place_avalanche_house.gd"
## The houses of the polar base: Avalanche Station's (steep roofs with half a metre of snow, icicles, stoves), painted in bright colours, on
## stilts so the snow blows under them, with a lamp over every door and luminous paint round it. More keys for a house in the plan:
##   "third": 0 1 2      which generator feeds it          "stilt": 0.7    how high it stands over the snow (0 = on the ground)
##   "glass": true       a greenhouse: roof of glass       "dome": [u, v, r]   a white ball for an aerial on its flat roof
##   "chimney": 0..1     where along the ridge it is (steam comes out)
## More rooms: "weather", "sauna", "messhall", "games", "sledges", "hangar", "greens", "wash", "screens".
## Filled in while it's made, for the place to turn into nodes: bulbs [position, energy, reach, colour], smoke [position, how big],
## battery (a Geo: what goes on shining when the lights are out).

const Night := preload("res://scripts/line/place_lightsout_look.gd")
const GREEN := [Color(0.10, 0.30, 0.09), Color(0.17, 0.38, 0.10), Color(0.08, 0.24, 0.12), Color(0.24, 0.40, 0.12)]
const STEEL := Color(0.30, 0.33, 0.35, 7 / 255.0)
const DARK := Color(0.07, 0.08, 0.09, 16 / 255.0)
const PALE := Color(0.80, 0.82, 0.83, 16 / 255.0)
const LAMP := Color(1.0, 0.70, 0.38, 13 / 255.0)

class High:                               # light under a high roof: many lamps far up, and it all adds up
	var at := PackedVector3Array()

	func light_at(p: Vector3) -> Vector2:
		var w := 0.0
		for l in at:
			w += 0.34 / (1.0 + p.distance_squared_to(l) * 0.045)
		return Vector2(0.24, minf(w, 1.05))

var third := 0
var stilt := 0.7
var bulbs: Array = []
var smoke: Array = []
var battery := Kit.Geo.new()
var _inside_door := false                 # this one opens into a covered way


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	third = int(cfg.get("third", 0))
	stilt = float(cfg.get("stilt", 0.7))
	if cfg.has("dome"):
		var e: Array = cfg["dome"]
		keep[floors].append(Rect2(float(e[0]) - float(e[2]) - 0.6, float(e[1]) - float(e[2]) - 0.6, float(e[2]) * 2.0 + 1.2, float(e[2]) * 2.0 + 1.2))


func make() -> void:
	battery.day = Vector2(0.40, 0.0)
	super.make()
	_real_lamps()
	if cfg.has("dome"):
		_dome(cfg["dome"])
	if not roof and not cfg.get("glass", false):                      # the chimney _gable_roof() built
		var along_u: bool = cfg.get("ridge", "ns") == "ew"
		var span := d if along_u else w
		var ln := (w if along_u else d) * float(cfg.get("chimney", 0.66))
		var top := floors * fh + span * 0.5 * float(cfg.get("pitch", 0.80)) + 1.2
		smoke.append([P(ln, span * 0.5 + 1.0, top) if along_u else P(span * 0.5 + 1.0, ln, top), 0.62])


## High halls get light that reaches the floor.
func _plan_rooms(k: int) -> Array:
	var walls := super._plan_rooms(k)
	if fh >= 4.0:
		for r: Dictionary in rooms[k]:
			if r["lit"]:
				var l := High.new()
				for c: Vector2 in (r["more"] if r.has("more") else [r["lamp"]]):
					l.at.append(P(c.x, c.y, (k + 1) * fh - 0.9))
				r["light"] = l
	return walls


## No little fir in a pot where people have to pass.
func _flowers(p: Vector3, r: float, h: float) -> void:
	if not _inside_door:
		super._flowers(p, r, h)


## One real lamp for every room (four for a hall): what's baked into the walls doesn't fall on people.
func _real_lamps() -> void:
	for k in floors:
		for r: Dictionary in rooms[k]:
			if not r["lit"]:
				continue
			var area := (float(r["u1"]) - float(r["u0"])) * (float(r["v1"]) - float(r["v0"]))
			var at: Array = r["more"] if r.has("more") else [r["lamp"]]
			var few := maxi(1, at.size() / 4)
			for q in range(0, at.size(), few):
				var c: Vector2 = at[q]
				if fh >= 4.0:
					bulbs.append([P(c.x, c.y, (k + 1) * fh - 1.0), 1.3, 13.0, Night.WARM])
				else:
					bulbs.append([P(c.x, c.y, (k + 1) * fh - 0.85), 0.75, clampf(sqrt(area) * 0.95, 4.6, 8.0), Night.WARM])


# ================================================================ outside
## A lamp over every door, and paint round it that shines a little by itself.
func _dress(k: int, f: Dictionary, a0: float, a1: float, c: float, ow: float, b0: float, b1: float, kind: String, side: String, rm: Dictionary, pid: int) -> void:
	_inside_door = side in ["W", "E"] and stilt >= 0.3
	super._dress(k, f, a0, a1, c, ow, b0, b1, kind, side, rm, pid)
	_inside_door = false
	if not kind in ["door", "wide", "gate"]:
		return
	var h := k * fh
	for s: float in [-1.0, 1.0]:
		var a := c + s * (ow + 0.135)
		fbox(battery, f, a - 0.022, a + 0.022, h + 0.05, b1 + 0.14, -0.045, -0.028, Night.PAINT_GLOW)
	fbox(battery, f, c - ow - 0.157, c + ow + 0.157, b1 + 0.115, b1 + 0.16, -0.045, -0.028, Night.PAINT_GLOW)
	if h + fh - b1 < 0.42:
		return
	var y := b1 + 0.24
	fbox(det, f, c - 0.17, c + 0.17, y, y + 0.09, -0.24, -0.04, LAMP)
	fbox(det, f, c - 0.21, c + 0.21, y + 0.09, y + 0.13, -0.29, 0.0, Rooms.IRON)
	if side in ["S", "N"] or stilt < 0.3:                             # (the others open into a covered way with its own lamps)
		bulbs.append([fp(f, c, y - 0.35, -1.0), 1.0, 7.0, Night.WARM])


## Stilts under a heavy beam, shade between them, snow blown against the sides.
func _plinth() -> void:
	if stilt < 0.3:
		super._plinth()
		return
	var post := Kit.C(Kit.WOOD, 0.27, 0.20, 0.145)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		shell.day = Vector2(0.30, 0.0)
		fq(shell, f, 0.26, ln - 0.26, -stilt - 0.25, -0.02, 0.26, 1.0, DARK)
		shell.day = Night.CLEAR
		fbox(shell, f, -0.03, ln + 0.03, -0.22, 0.0, -0.035, 0.26, post)
		var n := maxi(2, roundi(ln / 2.6))
		for q in n + 1:
			var a := lerpf(0.11, ln - 0.11, float(q) / n)
			fbox(shell, f, a - 0.09, a + 0.09, -stilt - 0.3, -0.22, 0.02, 0.20, post, 3)
			if q < n:                                                # a brace from post to post
				var b := lerpf(0.11, ln - 0.11, float(q + 1) / n)
				shell.tube(fp(f, a, -stilt - 0.05, 0.10), fp(f, b, -0.25, 0.10), 0.028, 0.028, 4, post, false, false)
		shell.day = Vector2(1.0, 0.0)
		if side == "S" or (openings[0] as Array).any(func(e: Dictionary) -> bool: return e["side"] == side and e["kind"] in ["door", "wide", "gate"]):
			continue
		var m := maxi(3, roundi(ln / 2.0))
		var pts := PackedVector3Array()
		for q in m + 1:
			pts.append(fp(f, lerpf(-0.2, ln + 0.2, float(q) / m), -stilt - 0.03, -0.20))
		Snow.heap(shell, pts, 1.10, stilt * 0.78, vis)


func _gable_roof() -> void:
	if cfg.get("glass", false):
		_glass_roof()
	else:
		super._gable_roof()


## A greenhouse's roof: panes between white ribs, snow left along the gutters, warm light inside. The ridge runs along the longer side.
func _glass_roof() -> void:
	var h := floors * fh
	var rise := d * 0.5 * float(cfg.get("pitch", 0.55))
	var white := Kit.C(Kit.PLAIN, 0.70, 0.74, 0.75)
	var n := maxi(3, roundi(w / 1.65))
	for s in 2:
		var v := -0.12 if s == 0 else d + 0.12
		var a := P(0.0, v, h - 0.04)
		var b := P(w, v, h - 0.04)
		var c := P(w, d * 0.5, h + rise)
		var e := P(0.0, d * 0.5, h + rise)
		var out := Vector3(0, 1, 1) if s == 0 else Vector3(0, 1, -1)
		glass.face(a, b, c, e, Color.WHITE, out)
		shell.day = Night.CLEAR
		for q in n + 1:
			var t := float(q) / n
			shell.tube(a.lerp(b, t), e.lerp(c, t), 0.035 if q % 3 else 0.055, 0.035 if q % 3 else 0.055, 5, white, false, false)
		for t: float in [0.34, 0.67]:
			shell.tube(a.lerp(e, t), b.lerp(c, t), 0.028, 0.028, 5, white, false, false)
		shell.day = Vector2(1.0, 0.0)
		var up := Vector3(0, 0.05, 0)
		sol.hull(PackedVector3Array([a, b, c, e, a + up, b + up, c + up, e + up]), "glass")
		var pts := PackedVector3Array()
		var m := maxi(4, roundi(w / 1.6))
		for q in m + 1:
			pts.append(a.lerp(b, float(q) / m) + (e - a) * 0.055)
		Snow.heap(shell, pts, 0.85, 0.22, vis)
		Snow.icicles(det, a, b, vis, 0.8)
	shell.tube(P(-0.05, d * 0.5, h + rise + 0.02), P(w + 0.05, d * 0.5, h + rise + 0.02), 0.09, 0.09, 8, white, true, true)
	for s in 2:                                                       # glass gables
		var u := 0.0 if s == 0 else w
		var out := Vector3(-1, 0, 0) if s == 0 else Vector3(1, 0, 0)
		glass.tri(P(u, 0, h), P(u, d, h), P(u, d * 0.5, h + rise), out, Color.WHITE)
		for t: float in [0.25, 0.5, 0.75]:
			shell.tube(P(u, d * t, h), P(u, d * t, h + rise * (1.0 - absf(t - 0.5) * 2.0)), 0.035, 0.035, 5, white, false, false)
		sol.hull(PackedVector3Array([P(u, 0, h), P(u, d, h), P(u, d * 0.5, h + rise), P(absf(u - 0.1), 0, h), P(absf(u - 0.1), d, h), P(absf(u - 0.1), d * 0.5, h + rise)]), "glass")
	smoke.append([P(w * 0.3, d * 0.5, h + rise + 0.2), 0.45])


## A white ball with an aerial in it, on a flat roof.
func _dome(e: Array) -> void:
	var r := float(e[2])
	var h := floors * fh
	var c := P(e[0], e[1], h)
	shell.day = Night.CLEAR
	shell.tube(c, c + Vector3(0, 0.75, 0), r * 0.86, r * 0.80, 20, STEEL, false, true)
	shell.dome(c + Vector3(0, 0.75 + r * 0.72, 0), Vector3(r, r, r), 20, 12, Kit.C(Kit.PLAIN, 0.74, 0.77, 0.79), -0.80)
	for q in 5:                                                       # the seams between its panels
		var a := Basis(Vector3.UP, q * PI / 5.0)
		var last := Vector3.INF
		for s in 13:
			var la := lerpf(-0.75, PI + 0.75, s / 12.0)
			var p := c + Vector3(0, 0.75 + r * 0.72, 0) + a * Vector3(cos(la), sin(la), 0) * (r + 0.005)
			if last != Vector3.INF:
				shell.tube(last, p, 0.016, 0.016, 4, Kit.C(Kit.PLAIN, 0.50, 0.53, 0.55), false, false)
			last = p
	shell.day = Vector2(1.0, 0.0)
	shell.dome(c + Vector3(0, 0.75 + r * 1.30, 0), Vector3(r * 0.78, r * 0.46, r * 0.78), 14, 4, Night.WHITE, 0.25)
	sol.cbox(c + Vector3(0, (0.75 + r * 1.7) * 0.5, 0), Vector3(r * 1.72, 0.75 + r * 1.7, r * 1.72), 0.0, "metal")
	sol.cbox(c + Vector3(0, (0.75 + r * 1.7) * 0.5, 0), Vector3(r * 1.72, 0.75 + r * 1.7, r * 1.72), PI * 0.25, "metal")
	cover_boxes.append([c, Vector3(r * 1.9, 1.9, r * 1.9), 0.0, nm])


# ================================================================ rooms
## A box of the present piece of furniture that shines by itself (it has a battery).
func lit(a0: float, b0: float, h0: float, a1: float, b1: float, h1: float, col: Color) -> void:
	var keep_inn := inn
	inn = battery
	ib(a0, b0, h0, a1, b1, h1, col, 1)
	inn = keep_inn


func _put(r: Dictionary, piece: String, n := 1) -> void:
	var s: Array = Rooms.SIZE[piece]
	for q in n:
		if place(r, s[0], s[1], s[2]):
			Rooms._draw(self, piece, r)


func _furnish_more(k: int, r: Dictionary) -> void:
	match str(r.get("role", "")):
		"weather":
			for q in 2:
				if place(r, 2.0, 1.45, "wall"):
					_screens(2)
			_put(r, "longtable")
			if place(r, 1.0, 1.0, "mid"):
				_globe()
			for e: String in ["shelf", "files", "locker"]:
				_put(r, e)
		"screens":
			for q in 3:
				if place(r, 2.0, 1.45, "wall"):
					_screens(3)
			_put(r, "files", 2)
			_put(r, "shelf")
		"sauna":
			if place(r, 1.0, 0.95, "wall"):
				_sauna_stove()
			for q in 3:
				if place(r, 2.0, 0.95, "wall"):
					for s in 2:
						ib(0.0, 0.0 + s * 0.45, 0.0, 2.0, 0.95, 0.85 - s * 0.42, Kit.C(Kit.BOARDS, 0.62, 0.46, 0.29), 1)
					isol(0.0, 0.0, 2.0, 0.95, 0.43, "wood")
					isol(0.0, 0.0, 2.0, 0.45, 0.85, "wood", true)
		"wash":
			for q in 3:
				if place(r, 0.75, 0.70, "wall"):
					_washer(q)
			_put(r, "bench")
			_put(r, "locker", 2)
			_put(r, "shelf")
		"messhall":
			_mess(k, r)
		"games":
			_table_tennis(k, r)
			_put(r, "bookcase", 3)
			_put(r, "sofa", 2)
			if place(r, 1.1, 0.95, "wall"):
				_tiled_stove()
			_put(r, "table")
			_put(r, "guitars")
		"sledges":
			for q in 3:
				if place(r, 2.0, 0.55, "wall"):
					_ski_rack()
			for q in 3:
				if place(r, 1.1, 2.1, "mid"):
					_dog_sledge()
			for e: String in ["worktable", "rack", "crates", "barrels", "rack"]:
				_put(r, e)
		"hangar":
			_hangar(k, r)
		"greens":
			_beds(k, r)
		_:
			super._furnish_more(k, r)


## A desk with n screens on it.
func _screens(n: int) -> void:
	ib(0.0, 0.55, 0.70, 2.0, 1.40, 0.75, PALE, 0)
	for a: float in [0.03, 1.91]:
		ib(a, 0.60, 0.0, a + 0.06, 1.35, 0.70, STEEL)
	for q in n:
		var a := (q + 0.5) * 2.0 / n
		var hw := 0.72 / n + 0.02
		ib(a - 0.05, 0.98, 0.75, a + 0.05, 1.05, 0.90, DARK)
		ib(a - hw, 0.98, 0.88, a + hw, 1.03, 1.30, DARK, 0)
		var c: Color = [Kit.C(Kit.GLOW, 0.10, 0.40, 0.36), Kit.C(Kit.GLOW, 0.12, 0.34, 0.50), Kit.C(Kit.GLOW, 0.18, 0.44, 0.22)][(q + int(it_rect.position.x * 3.0)) % 3]
		lit(a - hw + 0.025, 0.965, 0.905, a + hw - 0.025, 0.978, 1.275, Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, c.a))
		for s in 4:                                                  # what they say: lines, a curve
			var ww := hw * (0.4 + 0.35 * absf(sin(q * 5.0 + s * 2.3)))
			lit(a - hw + 0.06, 0.955, 0.95 + s * 0.075, a - hw + 0.06 + ww * 1.5, 0.966, 0.965 + s * 0.075, c)
	ib(0.55, 0.66, 0.75, 1.10, 0.86, 0.775, DARK)
	Rooms._chair(self, 1.0, 0.27, 0)
	isol(0.0, 0.55, 2.0, 1.40, 0.76, "wood", true)
	isol(0.1, 0.95, 1.9, 1.06, 1.30, "metal")


func _globe() -> void:
	var c := Rooms._at(self, 0.5, 0.5, 0.0)
	inn.tube(c, c + Vector3(0, 0.05, 0), 0.30, 0.26, 12, Rooms.DARKOAK, false, true)
	inn.tube(c + Vector3(0, 0.05, 0), c + Vector3(0, 0.72, 0), 0.04, 0.03, 7, Rooms.DARKOAK, false, true)
	inn.dome(c + Vector3(0, 1.04, 0), Vector3(0.32, 0.32, 0.32), 16, 10, Kit.C(Kit.PLAIN, 0.10, 0.30, 0.46), -PI * 0.5)
	for q in 6:                                                       # lands nobody has been to
		var a := q * 1.05
		var la := -0.5 + 0.35 * float(q % 4)
		var dd := Vector3(cos(a) * cos(la), sin(la), sin(a) * cos(la))
		inn.dome(c + Vector3(0, 1.04, 0) + dd * 0.265, Vector3(0.10, 0.09, 0.10), 7, 4, Kit.C(Kit.PLAIN, 0.34, 0.42, 0.18), -PI * 0.5)
	inn.dome(c + Vector3(0, 1.30, 0), Vector3(0.12, 0.07, 0.12), 8, 3, PALE, -0.4)
	isol(0.2, 0.2, 0.8, 0.8, 1.3, "wood")


func _sauna_stove() -> void:
	ib(0.05, 0.05, 0.0, 0.95, 0.85, 0.85, Rooms.IRON)
	ib(0.22, 0.85, 0.20, 0.78, 0.87, 0.55, Kit.C(Kit.GLOW, 1.0, 0.42, 0.10))
	for q in 14:
		var p := Rooms._at(self, 0.18 + (q % 4) * 0.21, 0.16 + (q / 4) * 0.19, 0.90)
		inn.dome(p, Vector3(0.12, 0.09, 0.11), 6, 3, Kit.C(Kit.ROCK, 0.42, 0.40, 0.40), -0.9)
	ic(0.5, 0.25, 0.95, fh - SLAB, 0.07, 0.07, 8, Rooms.IRON)
	isol(0.0, 0.0, 1.0, 0.92, 1.0, "stone", true)
	var p := _uv(0.5, 1.4)
	bulbs.append([P(p.x, p.y, it_h + 0.6), 0.6, 4.0, Color(1.0, 0.50, 0.22)])


func _washer(q: int) -> void:
	ib(0.02, 0.02, 0.0, 0.73, 0.68, 0.90, PALE)
	var a := Rooms._at(self, 0.375, 0.68, 0.46)
	var b := Rooms._at(self, 0.375, 0.72, 0.46)
	inn.tube(a, b, 0.24, 0.22, 16, STEEL, false, true)
	inn.tube(b, b + (b - a) * 0.3, 0.17, 0.17, 14, Kit.C(Kit.PLAIN, [0.14, 0.40, 0.10][q % 3], 0.24, [0.42, 0.16, 0.30][q % 3]), false, true)
	ib(0.48, 0.68, 0.78, 0.66, 0.69, 0.84, Kit.C(Kit.GLOW, 0.20, 0.55, 0.40))
	isol(0.0, 0.0, 0.75, 0.70, 0.90, "metal", true)


## Long tables with benches, and a counter with a big pot on it.
func _mess(k: int, r: Dictionary) -> void:
	var u0 := float(r["u0"])
	var v0 := float(r["v0"])
	var u := u0 + 1.4
	while u + 1.7 < float(r["u1"]) - 1.0:
		if place_at(k, u, v0 + 1.6, 1.7, 3.6, 0, 0.9):
			ib(0.45, 0.0, 0.72, 1.25, 3.6, 0.77, Rooms.LYING, 0)
			for s: float in [0.35, 3.1]:
				ib(0.55, s, 0.0, 1.15, s + 0.10, 0.72, Rooms.OAK)
			for a: float in [0.0, 1.35]:
				ib(a, 0.15, 0.42, a + 0.35, 3.45, 0.47, Rooms.LYING, 0)
				for s: float in [0.4, 3.05]:
					ib(a + 0.05, s, 0.0, a + 0.30, s + 0.08, 0.42, Rooms.OAK)
			for q in 5:
				ic(0.62 + 0.46 * (q % 2), 0.45 + q * 0.66, 0.77, 0.80, 0.12, 0.13, 9, PALE)
				ic(0.95 - 0.22 * (q % 2), 0.70 + q * 0.62, 0.77, 0.89, 0.045, 0.05, 7, Kit.C(Kit.PLAIN, 0.52, 0.15, 0.10))
			isol(0.4, 0.0, 1.3, 3.6, 0.77, "wood", true)
			isol(0.0, 0.1, 1.7, 3.5, 0.44, "wood")
		u += 3.3
	_put(r, "counter")
	if place(r, 1.1, 0.95, "wall"):
		_tiled_stove()
	_put(r, "shelf")
	_put(r, "cabinet")


func _table_tennis(k: int, r: Dictionary) -> void:
	var u := (float(r["u0"]) + float(r["u1"])) * 0.5 - 1.37
	var v := (float(r["v0"]) + float(r["v1"])) * 0.5 - 0.76
	if not place_at(k, u, v, 2.74, 1.52, 0, 1.0):
		return
	ib(0.0, 0.0, 0.70, 2.74, 1.52, 0.76, Kit.C(Kit.PLAIN, 0.05, 0.22, 0.34), 0)
	ib(0.0, 0.74, 0.76, 2.74, 0.78, 0.763, PALE, 1)
	ib(0.0, 0.0, 0.76, 2.74, 0.03, 0.763, PALE, 1)
	ib(0.0, 1.49, 0.76, 2.74, 1.52, 0.763, PALE, 1)
	ib(1.36, -0.10, 0.76, 1.38, 1.62, 0.91, Kit.C(Kit.PLAIN, 0.62, 0.64, 0.64), 0)
	for q in 4:
		ib(0.35 + (q % 2) * 1.96, 0.15 + (q / 2) * 1.14, 0.0, 0.43 + (q % 2) * 1.96, 0.23 + (q / 2) * 1.14, 0.70, STEEL, 3)
	for e: Vector2 in [Vector2(0.4, 0.5), Vector2(2.3, 1.0)]:          # two bats and a ball
		ic(e.x, e.y, 0.765, 0.78, 0.085, 0.085, 10, Kit.C(Kit.PLAIN, 0.55, 0.10, 0.08))
		ib(e.x + 0.07, e.y - 0.015, 0.765, e.x + 0.20, e.y + 0.015, 0.785, Rooms.PINE, 0)
	var b := Rooms._at(self, 0.62, 0.7, 0.785)
	inn.dome(b, Vector3(0.022, 0.022, 0.022), 7, 4, PALE, -PI * 0.5)
	isol(0.0, 0.0, 2.74, 1.52, 0.77, "wood", true)


## A long sledge for a team of dogs.
func _dog_sledge() -> void:
	for a: float in [0.18, 0.92]:
		ib(a - 0.025, 0.05, 0.02, a + 0.025, 2.0, 0.07, STEEL, 0)
		for b: float in [0.35, 1.0, 1.7]:
			ib(a - 0.02, b - 0.02, 0.07, a + 0.02, b + 0.02, 0.34, Rooms.PINE)
		ib(a - 0.02, 0.0, 0.07, a + 0.02, 0.06, 0.95, Rooms.PINE)
	for q in 6:
		ib(0.14 + q * 0.14, 0.12, 0.34, 0.24 + q * 0.14, 2.05, 0.365, Rooms.PINE if q % 2 else Rooms.OAK, 0)
	ib(0.12, 0.0, 0.92, 0.98, 0.05, 0.97, Rooms.OAK, 0)
	ib(0.28, 0.5, 0.365, 0.82, 1.3, 0.62, Kit.C(Kit.CLOTH, 0.44, 0.16, 0.11))
	isol(0.1, 0.0, 1.0, 2.1, 0.6, "wood", true)


## Beds of lettuce and tomatoes under warm lamps: the only green for a thousand kilometres.
func _beds(k: int, r: Dictionary) -> void:
	var u := float(r["u0"]) + 1.7
	var row := 0
	while u + 1.15 < float(r["u1"]) - 1.2:
		for j in 2:
			var v0 := float(r["v0"]) + 1.75 + j * (float(r["v1"]) - float(r["v0"]) - 2.2) * 0.5
			var ln := (float(r["v1"]) - float(r["v0"]) - 2.2) * 0.5 - 1.55
			if not place_at(k, u, v0, 1.15, ln, 0, 0.5):
				continue
			ib(0.0, 0.0, 0.0, 1.15, ln, 0.72, Kit.C(Kit.BOARDS, 0.56, 0.45, 0.31), 1)
			ib(0.05, 0.05, 0.72, 1.10, ln - 0.05, 0.74, Kit.C(Kit.DIRT, 0.20, 0.14, 0.09), 1)
			isol(0.0, 0.0, 1.15, ln, 0.76, "wood", true)
			var tall := (row + j) % 3 == 0
			var n := int(ln * (46 if tall else 34))
			for q in n:
				var b := (q + 0.5) / n * (ln - 0.2) + 0.1
				var hh := vis.randf_range(0.0, 0.95) if tall else vis.randf_range(0.0, 0.14)
				var p := Rooms._at(self, 0.575 + vis.randf_range(-0.42, 0.42) * (0.6 if tall else 1.0), b, 0.79 + hh)
				var col: Color = GREEN[(q + row) % 4]
				if tall and q % 9 == 0:
					inn.dome(p, Vector3(0.05, 0.05, 0.05), 6, 4, Kit.C(Kit.PLAIN, 0.70, 0.10, 0.05), -PI * 0.5)
				else:
					leaf(inn, vis, p, vis.randf_range(0.09, 0.17), col)
			if tall:
				for q in 4:
					ib(0.55, 0.15 + q * (ln - 0.35) / 3.0, 0.74, 0.58, 0.18 + q * (ln - 0.35) / 3.0, 1.85, Rooms.PINE, 3)
			ib(0.40, 0.1, 2.32, 0.75, ln - 0.1, 2.40, STEEL, 0)              # the lamp over it
			ib(0.44, 0.15, 2.29, 0.71, ln - 0.15, 2.32, Kit.C(Kit.GLOW, 0.95, 0.80, 0.50), 2)
			for b: float in [0.3, ln - 0.3]:
				ib(0.565, b, 2.40, 0.585, b + 0.02, fh + 1.2, STEEL, 3)
			var q0 := _uv(0.575, ln * 0.5)
			bulbs.append([P(q0.x, q0.y, it_h + 2.0), 0.85, 5.0, Color(1.0, 0.86, 0.60)])
		u += 2.55
		row += 1
	_put(r, "worktable")
	_put(r, "sacks")


## Snow cats in a row, a stack of crates, benches along the walls.
func _hangar(k: int, r: Dictionary) -> void:
	var paints := [Color(0.62, 0.12, 0.07), Color(0.10, 0.30, 0.44), Color(0.68, 0.46, 0.06)]
	for q in 3:
		if place_at(k, 7.6 + q * 7.4, 13.5, 4.0, 6.6, 0, 1.0):
			var p := _uv(2.0, 3.3)
			snowcat(inn, Transform3D(Basis(Vector3.UP, 0.0 if q != 1 else 0.12), P(p.x, p.y, it_h)), Kit.CK(Kit.METAL, paints[q]))
			isol(0.1, 0.9, 3.9, 5.6, 1.3, "metal", true)
			isol(1.0, 3.2, 3.0, 5.3, 2.6, "metal")
	for e: Vector2 in [Vector2(6.5, 6.2), Vector2(13.5, 6.8), Vector2(21.0, 5.6), Vector2(27.0, 8.0), Vector2(4.6, 11.0), Vector2(29.4, 12.0), Vector2(12.4, 21.8), Vector2(19.6, 22.4), Vector2(26.6, 21.6)]:
		if place_at(k, e.x, e.y, 2.6, 1.3, 0, 1.1):
			for q in 2:
				Rooms._crate(self, 0.02 + q * 1.3, 0.02, 0.0, 1.22, Rooms.PINE if q else Rooms.OAK)
			Rooms._crate(self, 0.6, 0.06, 1.22, 1.1, Rooms.PINE)
			isol(0.0, 0.0, 2.56, 1.26, 1.22, "wood", true)
			isol(0.6, 0.05, 1.7, 1.18, 2.32, "wood")
	for e: Array in [["worktable", 2], ["rack", 4], ["barrels", 2], ["tyres", 1], ["locker", 2], ["crates", 2]]:
		_put(r, e[0], int(e[1]))


## A snow cat, nose to -Z: broad tracks, a cab with windows all round, a blade in front.
static func snowcat(m: Kit.Geo, xf: Transform3D, paint: Color) -> void:
	var b := func(x0: float, y0: float, z0_: float, x1: float, y1: float, z1: float, col: Color) -> void:
		m.obox(xf * Transform3D(Basis(), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0_ + z1) * 0.5)), Vector3(x1 - x0, y1 - y0, z1 - z0_), col, 0)
	for s: float in [-1.0, 1.0]:
		b.call(s * 1.35 - 0.52, 0.0, -2.2, s * 1.35 + 0.52, 0.78, 2.2, DARK)
		for q in 13:
			b.call(s * 1.35 - 0.57, -0.01, -2.15 + q * 0.345, s * 1.35 + 0.57, 0.82, -2.07 + q * 0.345, STEEL)
	b.call(-0.9, 0.35, -2.3, 0.9, 1.25, 2.4, paint)
	b.call(-1.75, 0.84, -1.0, 1.75, 1.02, 2.3, paint)
	b.call(-0.95, 1.25, -1.9, 0.95, 1.65, 0.1, paint)
	b.call(-0.92, 1.65, -1.85, 0.92, 2.50, 0.05, Kit.C(Kit.PLAIN, 0.07, 0.10, 0.12))
	for e: Vector2 in [Vector2(-0.95, -1.9), Vector2(0.87, -1.9), Vector2(-0.95, 0.02), Vector2(0.87, 0.02)]:
		b.call(e.x, 1.6, e.y, e.x + 0.08, 2.55, e.y + 0.08, paint)
	b.call(-1.05, 2.50, -2.05, 1.05, 2.63, 0.2, paint)
	for s: float in [-0.8, -0.3, 0.3, 0.8]:
		b.call(s - 0.1, 2.63, -2.0, s + 0.1, 2.79, -1.9, Kit.C(Kit.PLAIN, 0.86, 0.84, 0.74))
	m.obox(xf * Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, 0.55, -3.0)), Vector3(3.9, 1.05, 0.10), Kit.C(Kit.METAL, 0.70, 0.47, 0.05), 0)
	for s: float in [-0.7, 0.7]:
		m.tube(xf * Vector3(s, 0.6, -2.2), xf * Vector3(s, 0.5, -2.95), 0.07, 0.07, 6, STEEL)
