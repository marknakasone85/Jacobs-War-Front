extends "res://scripts/line/town_house.gd"
## The airfield's buildings: a house of the general builder in a skin of corrugated iron, with a tin roof, verandas, and the
## things an airfield keeps indoors. place_airfield.gd puts these in the place of the plain houses whose plan row has a "make"
## (shed, hangar, tower, lookout, hut). More keys for a row or a style, besides those of town_rooms.gd:
##   "corr": true               corrugated iron outside          "feel": "metal"      what bullets hit
##   "tin": true                a tin roof instead of tiles ("roof_col"); "pitch": 0.46 how steep
##   "veranda": [["S", 2.4]]    a lean-to roof on posts along that side, that deep
##   "mound": ["W", "E"]        earth heaped against these walls up to the roof (a bunker)
## and roles of its own: see MORE.

const RIDGE := 0.30                      # corrugated iron, from one wave to the next
const WAVE := 0.036
const TIN := Color(0.42, 0.40, 0.36, 7 / 255.0)
const STEEL := Color(0.24, 0.25, 0.24, 7 / 255.0)
const DARK := Color(0.09, 0.09, 0.09, 7 / 255.0)
const OLIVE := Color(0.23, 0.26, 0.17, 7 / 255.0)
const RED := Color(0.42, 0.09, 0.06, 7 / 255.0)
const YELLOW := Color(0.62, 0.44, 0.07, 7 / 255.0)
const RUBBER := Color(0.045, 0.045, 0.045, 16 / 255.0)
const CANVAS := Color(0.36, 0.34, 0.24, 12 / 255.0)
const POLE := Color(0.38, 0.29, 0.20, 2 / 255.0)

## role -> what goes in, in this order: [piece, how many]
const MORE := {
	"barrack": [["locker", 4], ["table", 3], ["cabinet", 1]],
	"messroom": [["longtable", 3], ["table", 2], ["counter", 1], ["shelf", 1], ["cabinet", 1]],
	"galley": [["stove", 1], ["worktable", 1], ["rack", 2], ["sacks", 2], ["barrels", 1], ["table", 1]],
	"waiting": [["seats", 5], ["counter", 1], ["files", 1], ["crates", 1], ["luggage", 3]],
	"dusty_cafe": [["bar", 1], ["table", 5], ["shelf", 2], ["seats", 1]],
	"guard": [["desk", 1], ["cot", 1], ["locker", 1], ["files", 1]],
	"generator": [["genset", 1], ["switchboard", 1], ["drums", 1], ["rack", 1]],
	"pumps": [["pump", 2], ["switchboard", 1], ["drums", 1], ["parts", 1], ["worktable", 1]],
	"works": [["gantry", 1], ["engine", 2], ["blades", 1], ["pallet", 5], ["trolley", 2], ["sawbench", 1], ["drums", 2], ["parts", 5], ["toolbox", 3], ["tyres", 2]],
	"bunker": [["ammo", 7], ["shells", 4], ["pallet", 2], ["crates", 2]],
	"rangers": [["desk", 1], ["radio", 1], ["shelf", 1], ["table", 1], ["chest", 1]],
	"rangers_bunk": [["bunk", 2], ["locker", 1], ["chest", 1], ["table", 1]],
	"radio_room": [["safe", 1], ["radio", 3], ["longtable", 1], ["switchboard", 2], ["files", 3], ["desk", 1], ["parts", 1]],
	"entry": [["counter", 1], ["pallet", 3], ["parts", 2], ["bench", 2], ["locker", 2], ["crates", 2], ["parts", 1]],
	"tower_store": [["pallet", 4], ["parts", 3], ["crates", 2], ["ammo", 3], ["drums", 1]],
	"tower_bunk": [["table", 2], ["locker", 3], ["chest", 2]],
	"tower_map": [["longtable", 2], ["files", 3], ["bookcase", 2], ["radio", 1], ["desk", 1]],
	"wash": [["troughs", 2], ["barrels", 1], ["bench", 2], ["locker", 1]],
	"cab": [["console", 1]],
}
const OWN_SIZE := {
	"toolbench": [2.4, 0.85, "wall"], "toolboard": [2.0, 0.28, "wall"], "genset": [3.0, 1.3, "mid"], "switchboard": [1.5, 0.35, "wall"], "toolbox": [0.9, 0.5, "wall"],
	"engine": [1.9, 1.0, "mid"], "pallet": [1.25, 1.25, "mid"], "drums": [1.3, 1.3, "mid"], "blades": [6.2, 0.9, "mid"], "seats": [2.4, 0.6, "mid"], "luggage": [0.9, 0.6, "wall"],
	"parts": [1.6, 0.55, "wall"], "troughs": [2.2, 0.5, "wall"], "console": [3.2, 1.5, "mid"], "tail": [5.0, 1.4, "mid"], "trolley": [1.3, 0.8, "mid"], "gantry": [5.2, 1.6, "mid"],
}


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	for k: String in ["leaf", "gable"]:                         # (colours town_rooms.gd doesn't know)
		if cfg.has(k):
			cfg[k] = Rooms.colour(cfg[k])


func _sbox(f: Dictionary, a0: float, a1: float, h0: float, h1: float, t0: float, t1: float, surf: String, tag: int) -> void:
	super._sbox(f, a0, a1, h0, h1, t0, t1, str(cfg.get("feel", surf)) if surf == "concrete" else surf, tag)


# ================================================================ corrugated iron
static func _tri(x: float) -> float:                            # 0 .. 1 .. 0 along one wave
	return 1.0 - absf(fposmod(x / RIDGE, 1.0) * 2.0 - 1.0)


static func _tint(col: Color, a: float, b: float) -> Color:       # every sheet weathers in its own way
	var k := fposmod(sin(floorf(a / 0.9) * 12.9 + floorf(b) * 78.2) * 43758.5, 1.0)
	return Color(col.r * (0.84 + 0.28 * k), col.g * (0.84 + 0.26 * k), col.b * (0.85 + 0.24 * k), col.a)


## Waves over a piece of wall. holes: [from, to, bottom, top] left open.
func _ridges(m: Kit.Geo, f: Dictionary, a0: float, a1: float, h0: float, h1: float, holes: Array, col: Color, out: float = 0.006) -> void:
	var xs := [a0, a1]
	var x := ceilf(a0 / (RIDGE * 0.5)) * RIDGE * 0.5
	while x < a1:
		xs.append(x)
		x += RIDGE * 0.5
	for e: Array in holes:
		xs.append_array([float(e[0]), float(e[1])])
	var xl := Ground._lines(xs, a0, a1)
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	var flip := Vector3.UP.cross(N).dot(A) < 0.0
	for k in xl.size() - 1:
		var p := xl[k]
		var q := xl[k + 1]
		var tp := _tri(p)
		var tq := _tri(q)
		var n := (N - A * signf(tq - tp) * 0.62).normalized()
		var spans := [[h0, h1]]
		for e: Array in holes:
			if (p + q) * 0.5 > float(e[0]) and (p + q) * 0.5 < float(e[1]):
				spans = [[h0, e[2]], [e[3], h1]]
		for s: Array in spans:
			if float(s[1]) - float(s[0]) < 0.02:
				continue
			var c := _tint(col, (p + q) * 0.5, float(s[0]))
			var tl := fp(f, p, s[1], -out - tp * WAVE)
			var tr := fp(f, q, s[1], -out - tq * WAVE)
			var br := fp(f, q, s[0], -out - tq * WAVE)
			var bl := fp(f, p, s[0], -out - tp * WAVE)
			if flip:
				m.quad(tr, tl, bl, br, n, c)
			else:
				m.quad(tl, tr, br, bl, n, c)


## Waves on a slope: from the low edge a-b to the high edge d-c (a to b runs along the roof).
func _sheet_roof(m: Kit.Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, rows: int = 2) -> void:
	var ln := a.distance_to(b)
	var al := (b - a) / ln
	var n := (b - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	var k := 0
	var steps := roundi(ln / (RIDGE * 0.5))
	while k < steps:
		var t0 := float(k) / steps
		var t1 := float(k + 1) / steps
		var up0 := n * (WAVE if k % 2 else 0.0)
		var up1 := n * (0.0 if k % 2 else WAVE)
		var nn := (n - al * (0.55 if k % 2 == 0 else -0.55)).normalized()
		for r in rows:
			var s0 := float(r) / rows
			var s1 := float(r + 1) / rows
			var lift := n * 0.012 * r
			var p0 := a.lerp(d, s0).lerp(b.lerp(c, s0), t0) + up0 + lift
			var p1 := a.lerp(d, s0).lerp(b.lerp(c, s0), t1) + up1 + lift
			var q0 := a.lerp(d, s1).lerp(b.lerp(c, s1), t0) + up0 + lift
			var q1 := a.lerp(d, s1).lerp(b.lerp(c, s1), t1) + up1 + lift
			m.face(p0, p1, q1, q0, _tint(col, ln * t0, r + s0 + a.x), nn)
		k += 1


func _panel(k: int, f: Dictionary, a0: float, a1: float, op: Dictionary, th: float, col: Color, ra: Dictionary, rb: Dictionary, side: String) -> void:
	super._panel(k, f, a0, a1, op, th, col, ra, rb, side)
	if side == "" or not cfg.get("corr", false):
		return
	var p: Dictionary = panels[-1]
	var holes := []
	if not op.is_empty():
		var b1 := float(OPEN[op["kind"]][2]) * float(cfg.get("tall", 1.0))
		b1 = float(p["h0"]) + minf(b1, fh - 0.4)
		if op["kind"] == "gate" and fh > 3.5:
			b1 = float(p["h0"]) + 3.3
		holes = [[float(op["at"]) - float(op["w"]) * 0.5, float(op["at"]) + float(op["w"]) * 0.5, float(p["h0"]) + float(OPEN[op["kind"]][1]), b1]]
	_ridges(shell, f, a0, a1, p["h0"], p["top"], holes, col)
	p["ranges"][0][2] = shell.i.size() - int(p["ranges"][0][1])


## A door stands open outside, flat against the wall: nobody gets caught on it in these small rooms.
func _dress(k: int, f: Dictionary, a0: float, a1: float, c: float, ow: float, b0: float, b1: float, kind: String, side: String, rm: Dictionary, pid: int) -> void:
	if kind != "door":
		super._dress(k, f, a0, a1, c, ow, b0, b1, kind, side, rm, pid)
		return
	var h0 := k * fh
	var ln := w if side in ["S", "N"] else d
	var inner := _inner(side, c, 0.0)
	var hw := ow + 0.25
	match side:
		"S": keep[k].append(Rect2(inner.x - hw, T, hw * 2.0, 1.45))
		"N": keep[k].append(Rect2(inner.x - hw, d - T - 1.45, hw * 2.0, 1.45))
		"W": keep[k].append(Rect2(T, inner.y - hw, 1.45, hw * 2.0))
		"E": keep[k].append(Rect2(w - T - 1.45, inner.y - hw, 1.45, hw * 2.0))
	posts.append({"pos": fp(f, c, h0, T + 0.95), "look": f["N"], "place": nm, "floor": k, "kind": "door"})
	var trim: Color = cfg["trim"]
	var rim := Kit.C(Kit.PAINT, 0.66, 0.62, 0.52) if not cfg.get("corr", false) else trim
	for s: float in [-1.0, 1.0]:
		fbox(det, f, minf(c + s * ow, c + s * (ow + 0.10)), maxf(c + s * ow, c + s * (ow + 0.10)), h0, b1 + 0.10, -0.06, 0.02, rim, 1)
	fbox(det, f, c - ow, c + ow, b1, b1 + 0.10, -0.06, 0.02, rim)
	var hs := -1.0 if c > ln * 0.5 else 1.0
	var l0 := c + hs * (ow + 0.13)
	var l1 := c + hs * (ow + 0.13 + 1.22)
	fbox(det, f, minf(l0, l1), maxf(l0, l1), h0 + 0.04, b1 - 0.02, -0.115, -0.065, trim)
	for hh: float in [0.35, 1.15, 1.9]:
		fbox(det, f, minf(l0, l1) + 0.03, maxf(l0, l1) - 0.03, h0 + hh, h0 + hh + 0.09, -0.135, -0.11, trim)
	var lc := c - hs * (ow + 0.32)
	var lp := fp(f, lc, h0 + 2.12, -0.14)
	fbox(det, f, lc - 0.02, lc + 0.02, h0 + 2.2, h0 + 2.24, -0.16, 0.0, DARK)
	det.box(lp.x - 0.06, lp.y - 0.09, lp.z - 0.06, lp.x + 0.06, lp.y + 0.07, lp.z + 0.06, Kit.C(Kit.PLAIN, 0.72, 0.69, 0.58))
	if cfg.get("flowers", false):
		_flowers(fp(f, lc, h0, -0.35), 0.19, 0.36)


# ================================================================ all of it
func make() -> void:
	super.make()
	_own_furniture()
	for v: Array in cfg.get("veranda", []):
		_veranda(v[0], float(v[1]))
	for s: String in cfg.get("mound", []):
		_mound(s)


func _own_furniture() -> void:
	var rooms_mesh := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			var role := str(r.get("role", ""))
			_first(k, r, role)
			for e: Array in MORE.get(role, []):
				put(r, str(e[0]), int(e[1]))
			inn.lit = null
	inn = rooms_mesh


func put(r: Dictionary, piece: String, n: int) -> int:
	var s: Array = OWN_SIZE.get(piece, Rooms.SIZE.get(piece, [1.0, 1.0, "mid"]))
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			draw(piece, r)
			done += 1
	return done


## Rows that have their own order go in before the rest.
func _first(k: int, r: Dictionary, role: String) -> void:
	match role:
		"barrack":                                                 # bunks with their heads to both long walls, between the windows
			for side in 2:
				var u := float(r["u0"]) + 0.12
				while u < float(r["u1"]) - 1.0:
					var v := float(r["v0"]) + 0.02 if side == 0 else float(r["v1"]) - 2.02
					if place_at(k, u, v, 2.0, 0.95, 1, 0.62):
						draw("bunk", r)
						u += 1.0
					u += 0.12
			for q in 5:                                            # lamps down the middle
				_hang(Vector2(lerpf(r["u0"], r["u1"], (q + 0.5) / 5.0), d * 0.5), k, 0.35, q % 2 == 0)
		"tower_bunk":                                              # two-storey beds with their heads between the windows
			for i in range(1, nu):
				for v: float in [T + 0.02, d - T - 2.02]:
					if place_at(k, i * bw - 0.475, v, 2.0, 0.95, 1, 0.4):
						draw("bunk", r)
			for i in range(1, nv):
				if place_at(k, w - T - 2.02, i * bh - 0.475, 2.0, 0.95, 0, 0.4):
					draw("bunk", r)
		"waiting":
			keep[k].append(Rect2(float(r["u0"]), d * 0.5 - 0.7, float(r["u1"]) - float(r["u0"]), 1.4))
		"works":
			keep[k].append(Rect2(w * 0.5 - 1.1, T, 2.2, d - T * 2.0))
			for q in 3:
				_hang(Vector2(w * (q + 0.5) / 3.0, d * 0.45), k, 0.5, true)


## A lamp on a cable, `drop` metres under the ceiling.
func _hang(c: Vector2, k: int, drop: float, lit: bool, top: float = -1.0) -> void:
	var h := (k + 1) * fh - SLAB if top < 0.0 else top
	_ibox(c.x - 0.01, c.y - 0.01, h - drop, c.x + 0.01, c.y + 0.01, h, DARK, 3)
	inn.tube(P(c.x, c.y, h - drop - 0.16), P(c.x, c.y, h - drop), 0.27, 0.07, 12, Kit.C(Kit.METAL, 0.10, 0.17, 0.14), false, false)
	inn.dome(P(c.x, c.y, h - drop - 0.13), Vector3(0.07, 0.07, 0.07), 8, 4, Kit.C(Kit.GLOW, 1.0, 0.72, 0.42) if lit else Kit.C(Kit.PLAIN, 0.6, 0.58, 0.52), -PI * 0.5)


# ================================================================ roofs, verandas, earth
func _gable_roof() -> void:
	if not cfg.get("tin", false):
		super._gable_roof()
		return
	var h := floors * fh
	var along_u := w >= d
	var span := d if along_u else w
	var ln := w if along_u else d
	var rise := span * 0.5 * float(cfg.get("pitch", 0.46))
	var over := 0.42
	var under := Kit.C(Kit.BOARDS, 0.34, 0.27, 0.19)
	var pt := func(a: float, b: float, hh: float) -> Vector3:
		return P(a, b, hh) if along_u else P(b, a, hh)
	var dir := (pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)
	var li := Light.new()
	li.base = 0.20
	var tin: Color = cfg.get("roof_col", TIN)
	for s in 2:
		var eave := -over if s == 0 else span + over
		var eh := h - over * rise / (span * 0.5)
		var a := pt.call(-over, eave, eh) as Vector3
		var b := pt.call(ln + over, eave, eh) as Vector3
		var c := pt.call(ln + over, span * 0.5, h + rise) as Vector3
		var e := pt.call(-over, span * 0.5, h + rise) as Vector3
		var up := Vector3(0, 0.06, 0)
		_sheet_roof(shell, a + up, b + up, c + up, e + up, tin)
		shell.face(a, b, b + up, a + up, tin, (pt.call(0, eave, 0) as Vector3) - (pt.call(0, span * 0.5, 0) as Vector3))
		for q: Array in [[a, e, -1.0], [b, c, 1.0]]:                # a barge board
			shell.face((q[0] as Vector3) - up * 2.0, (q[1] as Vector3) - up * 2.0, (q[1] as Vector3) + up * 1.6, (q[0] as Vector3) + up * 1.6, cfg["trim"], dir * float(q[2]))
			shell.face((q[0] as Vector3) - up * 2.0, (q[1] as Vector3) - up * 2.0, (q[1] as Vector3) + up * 1.6, (q[0] as Vector3) + up * 1.6, cfg["trim"], dir * -float(q[2]))
		inn.lit = li
		inn.face(a, b, c, e, under, Vector3.DOWN)
		inn.lit = null
		sol.hull(PackedVector3Array([a, b, c, e, a + up * 2.0, b + up * 2.0, c + up * 2.0, e + up * 2.0]), "metal")
	var r0 := pt.call(-over, span * 0.5, h + rise + 0.09) as Vector3
	var r1 := pt.call(ln + over, span * 0.5, h + rise + 0.09) as Vector3
	shell.tube(r0, r1, 0.09, 0.09, 7, _tint(tin, 3.0, 2.0), true, true)
	var col: Color = cfg.get("gable", cfg["wall"])
	for s in 2:
		var aa := 0.0 if s == 0 else ln
		var ai := T if s == 0 else ln - T
		var out := dir * (-1.0 if s == 0 else 1.0)
		shell.tri(pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), out, col)
		inn.lit = li
		inn.tri(pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise), -out, _room_wall(rooms[floors - 1][0]))
		inn.lit = null
		sol.hull(PackedVector3Array([pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise)]), "wood")
	inn.lit = li
	var nt := maxi(2, roundi(ln / 2.6))
	for q in nt:
		var a := ln * (q + 0.5) / nt
		for e: Array in [[a - 0.05, 0.0, h - 0.04, a + 0.05, span, h + 0.12, 0], [a - 0.05, span * 0.5 - 0.05, h + 0.12, a + 0.05, span * 0.5 + 0.05, h + rise - 0.03, 3]]:
			var b0 := pt.call(e[0], e[1], e[2]) as Vector3
			var b1 := pt.call(e[3], e[4], e[5]) as Vector3
			inn.box(minf(b0.x, b1.x), b0.y, minf(b0.z, b1.z), maxf(b0.x, b1.x), b1.y, maxf(b0.z, b1.z), POLE, e[6])
		for s: float in [0.0, span]:                                  # the sloping timbers under the tin
			var p := pt.call(a, s, h + 0.02) as Vector3
			var t := pt.call(a, span * 0.5, h + rise - 0.03) as Vector3
			inn.tube(p, t, 0.06, 0.05, 5, POLE, false, false)
	inn.lit = null


var loose: Array = []                                           # parts of it that explosions bring down by themselves (breakables.gd)

func _veranda(side: String, deep: float) -> void:
	var tag := id * 1000 + 900 + loose.size()
	var was := [shell.v.size(), shell.i.size(), det.v.size(), det.i.size()]
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	var h1 := minf(fh * floors - 0.12, 2.95)
	var h0 := h1 - deep * 0.17
	var tin: Color = cfg.get("roof_col", TIN)
	var a := fp(f, -0.2, h0, -deep - 0.25)
	var b := fp(f, ln + 0.2, h0, -deep - 0.25)
	var c := fp(f, ln + 0.2, h1, 0.0)
	var e := fp(f, -0.2, h1, 0.0)
	var up := Vector3(0, 0.05, 0)
	_sheet_roof(shell, a + up, b + up, c + up, e + up, tin, 1)
	shell.face(a, b, b + up * 1.6, a + up * 1.6, tin, f["N"])
	shell.day = Vector2(0.42, 0.0)
	shell.face(a, b, c, e, Kit.C(Kit.BOARDS, 0.40, 0.32, 0.23), Vector3.DOWN)
	shell.day = Vector2(1.0, 0.0)
	sol.hull(PackedVector3Array([a, b, c, e, a + up * 2.0, b + up * 2.0, c + up * 2.0, e + up * 2.0]), "metal", tag)
	fbox(det, f, -0.1, ln + 0.1, h0 - 0.10, h0 + 0.02, -deep - 0.06, -deep + 0.06, POLE)
	var n := maxi(2, roundi(ln / 3.4))
	for q in n + 1:
		var x_ := lerpf(0.12, ln - 0.12, float(q) / n)
		var near := false
		for o_: Dictionary in openings[0]:                          # no post in front of a door
			if o_["side"] == side and o_["kind"] in ["door", "wide", "gate"] and absf(float(o_["at"]) - x_) < float(o_["w"]) * 0.5 + 0.35:
				near = true
		if near:
			x_ += 0.9 if x_ < ln - 1.4 else -0.9
		var p := fp(f, x_, 0.0, -deep)
		p.y = g.ground(g.px(p.x), g.py(p.z)) - 0.1
		var t := fp(f, x_, h0 - 0.06, -deep)
		shell.tube(p, t, 0.085, 0.07, 7, POLE, false, false)
		shell.tube(t - Vector3(0, 0.55, 0), t + (f["A"] as Vector3) * 0.5, 0.035, 0.035, 5, POLE, false, false)
		sol.box(p.x - 0.09, p.y, p.z - 0.09, p.x + 0.09, t.y, p.z + 0.09, "wood", tag)
	loose.append({"kind": "porch", "tag": tag, "ranges": [[0, was[0], shell.v.size() - int(was[0]), was[1], shell.i.size() - int(was[1])], [2, was[2], det.v.size() - int(was[2]), was[3], det.i.size() - int(was[3])]]})


## Earth against a wall, up to the edge of the roof. People can run up it.
func _mound(side: String) -> void:
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	var top := floors * fh
	var out := _outside(side, ln * 0.5, 2.0)
	var gr := g.ground(out.x, out.y) - z0
	var run_ := (top - gr) / 0.55
	var c := Kit.C(Kit.DIRT, 0.72, 0.53, 0.35)
	var a := fp(f, 0.0, top - 0.02, 0.0)
	var b := fp(f, ln, top - 0.02, 0.0)
	var p := fp(f, -run_ * 0.7, gr - 0.1, -run_)
	var q := fp(f, ln + run_ * 0.7, gr - 0.1, -run_)
	var p0 := fp(f, -run_ * 0.7, gr - 0.1, 0.0)
	var q0 := fp(f, ln + run_ * 0.7, gr - 0.1, 0.0)
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	shell.face(p, q, b, a, c, N + Vector3.UP)
	shell.tri(p, a, p0, -A + Vector3.UP * 0.6, c)
	shell.tri(q, b, q0, A + Vector3.UP * 0.6, c)
	sol.hull(PackedVector3Array([a, b, p, q, p0, q0]), "grass")


# ================================================================ things
func draw(nm_: String, r: Dictionary) -> void:
	match nm_:
		"toolbench":
			ib(0, 0, 0.80, 2.4, 0.80, 0.88, Kit.C(Kit.BOARDS, 0.40, 0.31, 0.22), 0)
			for q in 4:
				ib(0.05 + (q % 2) * 2.2, 0.05 + (q / 2) * 0.62, 0, 0.15 + (q % 2) * 2.2, 0.15 + (q / 2) * 0.62, 0.80, STEEL, 3)
			ib(0.1, 0.1, 0.22, 2.3, 0.72, 0.27, STEEL, 0)
			ib(0.3, 0.15, 0.27, 0.9, 0.6, 0.55, OLIVE)
			ib(1.2, 0.2, 0.27, 1.9, 0.6, 0.48, Kit.C(Kit.GOODS, 0.5, 0.5, 0.5))
			ib(1.75, 0.5, 0.88, 2.0, 0.76, 1.06, Kit.C(Kit.METAL, 0.12, 0.20, 0.30))                # a vice
			ib(1.80, 0.72, 0.96, 1.95, 0.90, 1.02, STEEL, 0)
			ib(0.2, 0.15, 0.88, 0.75, 0.42, 1.10, RED)
			ib(0.95, 0.3, 0.88, 1.35, 0.34, 0.90, STEEL)
			ib(1.0, 0.45, 0.88, 1.5, 0.48, 0.90, STEEL)
			isol(0, 0, 2.4, 0.84, 0.90, "wood", true)
		"toolboard":                                               # spanners, hammers and saws on a painted board
			ib(0, 0, 0.95, 2.0, 0.04, 2.15, Kit.C(Kit.PAINT, 0.30, 0.36, 0.34), 0)
			for q in 11:
				var a := 0.12 + q * 0.17
				var l: float = [0.30, 0.22, 0.42, 0.26, 0.36][q % 5]
				ib(a, 0.04, 2.0 - l, a + 0.035, 0.065, 2.0, STEEL if q % 3 else Kit.C(Kit.METAL, 0.50, 0.50, 0.48), 0)
				ib(a - 0.025, 0.04, 2.0 - l - 0.05, a + 0.06, 0.07, 2.0 - l + 0.03, STEEL if q % 2 else RED, 0)
			for q in 4:
				ib(0.2 + q * 0.45, 0.04, 1.1, 0.5 + q * 0.45, 0.06, 1.32, Kit.C(Kit.METAL, 0.42, 0.42, 0.40), 0)
			ib(0, 0, 0, 2.0, 0.26, 0.80, OLIVE)
			for q in 4:
				ib(0.06 + q * 0.48, 0.26, 0.08, 0.50 + q * 0.48, 0.27, 0.72, Kit.C(Kit.METAL, 0.28, 0.31, 0.21), 0)
			isol(0, 0, 2.0, 0.28, 0.82, "metal")
		"toolbox":                                                 # a red chest of drawers on wheels
			ib(0, 0.02, 0.12, 0.9, 0.48, 1.02, RED)
			for q in 5:
				ib(0.04, 0.48, 0.18 + q * 0.165, 0.86, 0.49, 0.32 + q * 0.165, Kit.C(Kit.METAL, 0.52, 0.12, 0.08), 0)
				ib(0.2, 0.49, 0.27 + q * 0.165, 0.7, 0.505, 0.29 + q * 0.165, Kit.C(Kit.METAL, 0.55, 0.55, 0.52), 0)
			for q in 4:
				ib(0.05 + (q % 2) * 0.72, 0.05 + (q / 2) * 0.32, 0, 0.13 + (q % 2) * 0.72, 0.13 + (q / 2) * 0.32, 0.12, RUBBER)
			ib(0.1, 0.1, 1.02, 0.4, 0.35, 1.12, STEEL)
			isol(0, 0, 0.9, 0.5, 1.04, "metal", true)
		"parts":                                                   # steel shelves full of spares
			for q in 4:
				ib((q % 2) * 1.56, (q / 2) * 0.49, 0, (q % 2) * 1.56 + 0.04, (q / 2) * 0.49 + 0.04, 2.05, STEEL, 3)
			for q in 5:
				var hh := 0.12 + q * 0.46
				ib(0, 0, hh, 1.6, 0.53, hh + 0.03, STEEL, 0)
				if q == 4:
					continue
				var a := 0.06
				while a < 1.35:
					var wd := rng.randf_range(0.18, 0.42)
					var c: Color = [OLIVE, Kit.C(Kit.PLAIN, 0.46, 0.36, 0.23), RED, Kit.C(Kit.METAL, 0.36, 0.37, 0.36), Kit.C(Kit.METAL, 0.14, 0.22, 0.30)][rng.randi() % 5]
					if rng.randf() < 0.85:
						ib(a, 0.05, hh + 0.03, minf(a + wd, 1.54), rng.randf_range(0.34, 0.5), hh + rng.randf_range(0.16, 0.36), c)
					a += wd + 0.05
			isol(0, 0, 1.6, 0.55, 2.05, "metal", true)
		"trolley":
			ib(0.05, 0.05, 0.62, 1.25, 0.75, 0.66, STEEL, 0)
			ib(0.05, 0.05, 0.22, 1.25, 0.75, 0.26, STEEL, 0)
			for q in 4:
				ib(0.06 + (q % 2) * 1.14, 0.06 + (q / 2) * 0.64, 0.08, 0.10 + (q % 2) * 1.14, 0.10 + (q / 2) * 0.64, 0.95 if q % 2 == 0 else 0.66, STEEL, 3)
			ib(0.2, 0.15, 0.66, 0.7, 0.6, 0.90, OLIVE)
			ic(0.95, 0.4, 0.66, 0.95, 0.12, 0.12, 10, YELLOW)
			isol(0.05, 0.05, 1.25, 0.75, 0.90, "metal", true)
		"engine":                                                  # a turbine on a stand
			var a := _at(0.12, 0.5, 1.02)
			var b := _at(1.78, 0.5, 1.02)
			var x_ := (b - a).normalized()
			inn.tube(a, a + x_ * 0.30, 0.20, 0.33, 16, Kit.C(Kit.METAL, 0.42, 0.42, 0.40), true, false)
			inn.tube(a + x_ * 0.30, a + x_ * 0.95, 0.36, 0.36, 16, Kit.C(Kit.METAL, 0.30, 0.32, 0.31), true, true)
			inn.tube(a + x_ * 0.95, a + x_ * 1.30, 0.30, 0.24, 16, Kit.C(Kit.METAL, 0.40, 0.30, 0.20), true, true)
			inn.tube(a + x_ * 1.30, b, 0.17, 0.26, 16, Kit.C(Kit.METAL, 0.22, 0.17, 0.14), false, true)
			for q in 5:
				inn.tube(a + x_ * (0.36 + q * 0.13), a + x_ * (0.40 + q * 0.13), 0.39, 0.39, 16, STEEL, true, true)
			for q in 4:
				var ang := q * PI * 0.5 + 0.6
				var off := Vector3(0, sin(ang), 0) * 0.40 + x_.cross(Vector3.UP) * cos(ang) * 0.40
				inn.tube(a + x_ * 0.45 + off, a + x_ * 1.2 + off * 0.8, 0.025, 0.025, 5, Kit.C(Kit.METAL, 0.50, 0.38, 0.16), true, true)
			for s: float in [0.35, 1.35]:
				ib(s, 0.12, 0, s + 0.07, 0.19, 0.72, YELLOW, 3)
				ib(s, 0.81, 0, s + 0.07, 0.88, 0.72, YELLOW, 3)
				ib(s, 0.12, 0.62, s + 0.07, 0.88, 0.69, YELLOW, 0)
			ib(0.35, 0.12, 0.10, 1.42, 0.17, 0.16, YELLOW, 0)
			ib(0.35, 0.83, 0.10, 1.42, 0.88, 0.16, YELLOW, 0)
			isol(0.1, 0.12, 1.8, 0.88, 1.38, "metal", true)
		"pallet":                                                  # crates under a strap
			var n := 1 + rng.randi() % 2
			for q in 3:
				ib(0.03, 0.05 + q * 0.5, 0, 1.22, 0.17 + q * 0.5, 0.10, PINE_, 0)
			ib(0.0, 0.0, 0.10, 1.25, 1.25, 0.14, PINE_, 0)
			var wood := [Kit.C(Kit.WOOD, 0.27, 0.30, 0.18), Kit.C(Kit.WOOD, 0.45, 0.36, 0.25)]
			for q in n:
				ib(0.06, 0.06, 0.14 + q * 0.62, 1.19, 1.19, 0.72 + q * 0.62, wood[(rng.randi()) % 2])
				ib(0.04, 0.04, 0.14 + q * 0.62, 1.21, 1.21, 0.21 + q * 0.62, Rooms.DARKOAK, 0)
				ib(0.04, 0.04, 0.65 + q * 0.62, 1.21, 1.21, 0.73 + q * 0.62, Rooms.DARKOAK, 0)
			for s: float in [0.32, 0.86]:
				ib(s, 0.03, 0.14, s + 0.05, 1.22, 0.15 + n * 0.62, Kit.C(Kit.PLAIN, 0.40, 0.30, 0.08), 0)
			isol(0, 0, 1.25, 1.25, 0.14 + n * 0.61, "wood", true)
		"drums":
			for q in 4:
				var col: Color = [Kit.C(Kit.METAL, 0.10, 0.20, 0.30), RED, OLIVE, YELLOW][(q + rng.randi()) % 4]
				if q == 3 and rng.randf() < 0.5:
					continue
				var a := 0.32 + (q % 2) * 0.64
				var b := 0.32 + (q / 2) * 0.64
				ic(a, b, 0.0, 0.88, 0.29, 0.29, 14, col)
				for e: float in [0.02, 0.30, 0.58, 0.84]:
					ic(a, b, e, e + 0.035, 0.305, 0.305, 14, col)
			isol(0.03, 0.03, 1.27, 1.27, 0.88, "metal", true)
		"seats":                                                   # a row of wooden seats
			ib(0.0, 0.14, 0.42, 2.4, 0.56, 0.47, Kit.C(Kit.BOARDS, 0.44, 0.31, 0.20), 0)
			ib(0.0, 0.06, 0.55, 2.4, 0.11, 0.92, Kit.C(Kit.BOARDS, 0.44, 0.31, 0.20), 0)
			for q in 4:
				ib(0.06 + q * 0.745, 0.05, 0, 0.11 + q * 0.745, 0.55, 0.06, STEEL)
				ib(0.06 + q * 0.745, 0.10, 0, 0.11 + q * 0.745, 0.15, 0.90, STEEL)
				ib(0.06 + q * 0.745, 0.12, 0.60, 0.11 + q * 0.745, 0.55, 0.64, STEEL)
			isol(0, 0.05, 2.4, 0.57, 0.90, "wood", true)
		"luggage":
			ib(0.05, 0.05, 0, 0.6, 0.5, 0.62, Kit.C(Kit.PLAIN, 0.26, 0.15, 0.09))
			ib(0.62, 0.08, 0, 0.88, 0.55, 0.45, Kit.C(Kit.PLAIN, 0.14, 0.22, 0.26))
			ib(0.12, 0.1, 0.62, 0.55, 0.45, 0.85, Kit.C(Kit.CLOTH, 0.42, 0.34, 0.20))
			isol(0, 0, 0.9, 0.58, 0.62)
		"troughs":
			ib(0, 0, 0.75, 2.2, 0.48, 0.92, Kit.C(Kit.METAL, 0.48, 0.48, 0.46), 0)
			ib(0.06, 0.06, 0.90, 2.14, 0.42, 0.925, Kit.C(Kit.METAL, 0.10, 0.12, 0.12), 0)
			ib(0.0, 0.0, 1.25, 2.2, 0.04, 1.30, Kit.C(Kit.METAL, 0.40, 0.28, 0.16), 0)
			for q in 4:
				ib(0.25 + q * 0.55, 0.0, 1.10, 0.29 + q * 0.55, 0.16, 1.14, Kit.C(Kit.METAL, 0.45, 0.34, 0.16), 0)
			for q in 2:
				ib(0.15 + q * 1.8, 0.05, 0, 0.25 + q * 1.8, 0.4, 0.75, STEEL)
			ib(0.1, 0.0, 1.45, 2.1, 0.02, 1.95, Kit.C(Kit.METAL, 0.62, 0.64, 0.64), 0)
			isol(0, 0, 2.2, 0.5, 0.92, "metal", true)
		"switchboard":
			ib(0, 0, 0.15, 1.5, 0.30, 1.95, Kit.C(Kit.METAL, 0.30, 0.34, 0.33))
			for q in 3:
				ib(0.06 + q * 0.48, 0.30, 0.25, 0.48 + q * 0.48, 0.31, 1.30, Kit.C(Kit.METAL, 0.24, 0.28, 0.27), 0)
				ib(0.18 + q * 0.48, 0.30, 1.42, 0.36 + q * 0.48, 0.315, 1.62, Kit.C(Kit.PLAIN, 0.78, 0.76, 0.66), 0)
				ib(0.20 + q * 0.48, 0.30, 1.70, 0.25 + q * 0.48, 0.32, 1.75, Kit.C(Kit.GLOW, 0.9, 0.16, 0.05) if q % 2 else Kit.C(Kit.GLOW, 0.15, 0.7, 0.2), 0)
				ib(0.24 + q * 0.48, 0.31, 0.70, 0.30 + q * 0.48, 0.40, 0.95, RED, 0)
			isol(0, 0, 1.5, 0.35, 1.95, "metal", true)
		"genset":                                                  # a big old diesel generator
			ib(0, 0.1, 0, 3.0, 1.2, 0.22, Kit.C(Kit.CONCRETE, 0.46, 0.43, 0.37))
			ib(0.15, 0.30, 0.22, 1.75, 1.0, 1.05, Kit.C(Kit.METAL, 0.12, 0.26, 0.17))
			for q in 6:
				ib(0.22 + q * 0.25, 0.38, 1.05, 0.40 + q * 0.25, 0.92, 1.28, Kit.C(Kit.METAL, 0.16, 0.32, 0.21))
			var a := _at(1.75, 0.65, 0.70)
			var b := _at(2.70, 0.65, 0.70)
			inn.tube(a, b, 0.42, 0.42, 18, Kit.C(Kit.METAL, 0.20, 0.22, 0.24), true, true)
			inn.tube(b, b + (b - a).normalized() * 0.12, 0.30, 0.22, 14, STEEL, false, true)
			var e := _at(0.02, 0.65, 0.70)
			inn.tube(e, e + (b - a).normalized() * 0.12, 0.46, 0.46, 18, DARK, true, true)
			ic(0.55, 0.65, 1.28, fh + 0.5, 0.07, 0.07, 9, Kit.C(Kit.METAL, 0.30, 0.18, 0.11))
			ib(0.7, 1.0, 0.45, 1.5, 1.12, 0.85, YELLOW)
			isol(0, 0.1, 3.0, 1.2, 1.2, "metal", true)
		"blades":                                                  # rotor blades across two trestles
			for s: float in [1.0, 4.9]:
				ib(s, 0.05, 0.70, s + 0.10, 0.85, 0.80, PINE_, 0)
				for q in 2:
					ib(s - 0.02, 0.08 + q * 0.62, 0, s + 0.12, 0.17 + q * 0.62, 0.70, PINE_, 3)
			for q in 2:
				ib(0.1 + q * 0.12, 0.12 + q * 0.36, 0.80, 6.0 + q * 0.1, 0.42 + q * 0.36, 0.85, Kit.C(Kit.METAL, 0.10, 0.10, 0.10), 0)
				ib(5.6 + q * 0.1, 0.12 + q * 0.36, 0.80, 6.0 + q * 0.1, 0.42 + q * 0.36, 0.855, YELLOW, 0)
			isol(0.1, 0.1, 6.1, 0.82, 0.86, "metal", true, 0.62)
			isol(0.95, 0.05, 1.15, 0.85, 0.70, "wood")
			isol(4.85, 0.05, 5.05, 0.85, 0.70, "wood")
		"tail":                                                    # a helicopter's tail boom on trestles, its panels off
			var a := _at(0.1, 0.7, 1.15)
			var b := _at(4.2, 0.7, 1.28)
			inn.tube(a, b, 0.36, 0.16, 12, OLIVE, true, true)
			var up := Vector3.UP
			var x_ := (b - a).normalized()
			var fin := [b - x_ * 0.35, b + x_ * 0.25, b + x_ * 0.55 + up * 0.85, b + x_ * 0.15 + up * 0.85]
			for s: float in [1.0, -1.0]:
				inn.face(fin[0], fin[1], fin[2], fin[3], OLIVE, x_.cross(up) * s)
			for q in 3:
				inn.tube(a.lerp(b, 0.12 + q * 0.2), a.lerp(b, 0.14 + q * 0.2), 0.38 - q * 0.045, 0.375 - q * 0.045, 12, DARK, true, true)
			for s: float in [0.7, 3.3]:
				ib(s, 0.25, 0, s + 0.1, 0.35, 0.92, YELLOW, 3)
				ib(s, 1.05, 0, s + 0.1, 1.15, 0.92, YELLOW, 3)
				ib(s, 0.25, 0.80, s + 0.1, 1.15, 0.90, YELLOW, 0)
			isol(0.1, 0.35, 4.5, 1.05, 1.5, "metal", true)
		"gantry":                                                  # a hoist on wheels with an engine hanging in it
			for s: float in [0.1, 4.95]:
				for q in 2:
					ib(s, 0.1 + q * 1.2, 0.12, s + 0.12, 0.24 + q * 1.2, 3.3, YELLOW, 3)
				ib(s, 0.05, 0.05, s + 0.12, 1.5, 0.16, YELLOW, 0)
				ib(s, 0.1, 3.18, s + 0.12, 1.45, 3.30, YELLOW, 0)
				isol(s - 0.02, 0.05, s + 0.14, 1.5, 0.95, "metal", true)
			ib(0.1, 0.70, 3.30, 5.07, 0.86, 3.56, YELLOW, 0)
			ib(2.45, 0.66, 3.05, 2.75, 0.90, 3.30, DARK, 0)
			ic(2.6, 0.78, 1.95, 3.05, 0.02, 0.02, 5, STEEL)
			var a := _at(1.95, 0.78, 1.55)
			var b := _at(3.25, 0.78, 1.55)
			inn.tube(a, b, 0.36, 0.30, 16, Kit.C(Kit.METAL, 0.34, 0.35, 0.33), true, true)
			inn.tube(a.lerp(b, 0.3), a.lerp(b, 0.36), 0.40, 0.40, 16, STEEL, true, true)
			inn.tube(b, b + (b - a) * 0.22, 0.20, 0.28, 14, Kit.C(Kit.METAL, 0.24, 0.17, 0.13), false, true)
			isol(1.95, 0.42, 3.45, 1.14, 1.92, "metal", false, 1.18)
			ib(1.6, 0.4, 0, 3.4, 1.2, 0.30, Kit.C(Kit.WOOD, 0.35, 0.28, 0.20))
			isol(1.6, 0.4, 3.4, 1.2, 1.2, "wood", true)
		"console":                                                 # the controllers' desk in the glass cab
			ib(0, 0.35, 0, 3.2, 1.15, 0.72, Kit.C(Kit.METAL, 0.22, 0.27, 0.27))
			ib(-0.04, 0.30, 0.72, 3.24, 1.20, 0.77, OAK_, 0)
			for q in 4:
				ib(0.12 + q * 0.78, 0.80, 0.77, 0.74 + q * 0.78, 1.10, 1.02, Kit.C(Kit.METAL, 0.16, 0.18, 0.18))
				ib(0.18 + q * 0.78, 0.785, 0.81, 0.68 + q * 0.78, 0.80, 0.98, Kit.C(Kit.GLOW, 0.10, 0.34, 0.20) if q % 2 == 0 else Kit.C(Kit.PLAIN, 0.05, 0.07, 0.07), 0)
			ic(0.5, 0.5, 0.77, 0.80, 0.05, 0.05, 8, DARK)
			ic(0.5, 0.5, 0.80, 1.08, 0.012, 0.012, 5, DARK)
			ib(1.3, 0.42, 0.77, 1.75, 0.70, 0.785, Kit.C(Kit.PLAIN, 0.76, 0.73, 0.62))
			ib(2.3, 0.42, 0.77, 2.5, 0.66, 0.86, DARK)
			isol(0, 0.32, 3.2, 1.18, 1.0, "metal", true)
		_:
			Rooms._draw(self, nm_, r)


const PINE_ := Color(0.53, 0.45, 0.34, 2 / 255.0)
const OAK_ := Color(0.41, 0.33, 0.25, 2 / 255.0)

func _at(a: float, b: float, hh: float) -> Vector3:
	var p := _uv(a, b)
	return P(p.x, p.y, it_h + hh)
