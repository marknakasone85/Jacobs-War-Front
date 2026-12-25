extends "res://scripts/line/place_jungle_house.gd"
## The houses of level 10: dark wooden houses with steep roofs, shutters propped up on sticks, porches, and paper lamps that are
## already lit at four in the afternoon. The builder of the jungle's village (place_jungle_house.gd) with a few more keys:
##   "up": 1.2                      the floor is this high above the ground, on posts ("stilts": true); 0.06 = level with the street
##   "porch", "steps"               see place_bridge_ground.gd
##   "lanterns": [["S", 4], ...]    so many round paper lamps under the edge of the roof on that side
##   "rack": "S"                    something hangs there to dry that nobody took in
## and the trades of the town: TRADES. `eaves` = where water runs off its roofs (place_bridge.gd makes curtains of it).

const TRADES := {
	"noodles": [["noodle_bar", 1], ["low_table", 4], ["shelf", 1], ["jars", 1], ["stool_pair", 2], ["fruit_bowls", 1]],
	"noodles_up": [["low_table", 4], ["cabinet", 1], ["shelf", 1], ["stool_pair", 1]],
	"tea": [["tea_bar", 1], ["low_table", 4], ["dresser", 1], ["shelf", 1], ["basket_row", 1]],
	"tea_up": [["low_table", 5], ["bookcase", 1], ["cabinet", 1]],
	"loom": [["loom", 2], ["cloth_rolls", 2], ["basket_row", 1], ["stool_pair", 1], ["chest", 1], ["quilt_bed", 1]],
	"umbrellas": [["umb_open", 4], ["worktable", 1], ["umb_rack", 2], ["paint_pots", 1], ["stool_pair", 1], ["shelf", 1]],
	"lanterns": [["worktable", 1], ["lamp_shelf", 2], ["paint_pots", 1], ["round_table", 1], ["stool_pair", 1], ["chest", 1], ["quilt_bed", 1]],
	"rice": [["rice_bin", 2], ["sacks", 4], ["basket_row", 2], ["jars", 1], ["rack", 1]],
	"post": [["counter", 1], ["rack", 2], ["sacks", 1], ["desk", 1], ["bench", 1], ["shelf", 1]],
	"sawmill": [["sawbench", 1], ["planks", 3], ["worktable", 2], ["rack", 1], ["crates", 2], ["barrels", 1]],
	"inn": [["bar", 1], ["low_table", 3], ["sofa", 1], ["shelf", 1], ["dresser", 1]],
	"inn_up": [["quilt_bed", 2], ["wardrobe", 1], ["dresser", 1], ["chest", 1]],
	"toll": [["desk", 1], ["lamp_shelf", 1], ["files", 1], ["quilt_bed", 1], ["round_table", 1], ["clay_stove", 1], ["rods", 1]],
	"study": [["desk", 1], ["bookcase", 2], ["round_table", 1], ["chest", 1], ["cabinet", 1]],
	"boats10": [["rack", 1], ["worktable", 1], ["planks", 1], ["paddles", 2], ["barrels", 1], ["basket_row", 1]],
}
const B_SIZE := {
	"noodle_bar": [3.0, 0.8, "wall"], "tea_bar": [2.4, 0.7, "wall"], "low_table": [1.7, 1.7, "mid"], "loom": [1.9, 1.9, "mid"], "cloth_rolls": [1.5, 0.5, "wall"], "umb_open": [1.5, 1.5, "mid"],
	"umb_rack": [1.1, 0.5, "wall"], "paint_pots": [1.3, 0.5, "wall"], "lamp_shelf": [1.6, 0.4, "wall"], "rice_bin": [1.9, 1.5, "wall"],
}
const PAPER := [Color(0.62, 0.16, 0.05), Color(0.74, 0.44, 0.10), Color(0.80, 0.62, 0.34), Color(0.70, 0.28, 0.08)]
const DYES := [Color(0.80, 0.16, 0.16), Color(0.93, 0.62, 0.12), Color(0.14, 0.42, 0.62), Color(0.62, 0.20, 0.44), Color(0.22, 0.52, 0.30), Color(0.93, 0.88, 0.74), Color(0.90, 0.42, 0.18)]

var eaves: Array = []                    # [from, to, how far it falls]


func make() -> void:
	super.make()
	for e: Array in cfg.get("lanterns", []):
		_lanterns(e[0], int(e[1]))
	if cfg.has("rack"):
		_forgotten(str(cfg["rack"]))
	_find_eaves()
	for m: Kit.Geo in [inn, things]:                                # it's dry in here: whatever sees more sky than this gets puddles (town_kit.gd)
		var tt := m.t
		for k in tt.size():
			if tt[k].x > 0.70:
				tt[k] = Vector2(0.70, tt[k].y)
		m.t = tt
	for e: Array in cfg.get("lamps_out", []):                      # a real light under the roof: [side, metres along]
		var p := fp(_frame(e[0]), float(e[1]), 2.05, -1.1)
		lamps_real.append([p, 1.15, 8.5, Color(1.0, 0.62, 0.30)])


func put(r: Dictionary, piece: String, n: int) -> int:
	if not B_SIZE.has(piece):
		return super.put(r, piece, n)
	var s: Array = B_SIZE[piece]
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			draw(piece, r)
			done += 1
	return done


func _first(k: int, r: Dictionary, role: String) -> void:
	super._first(k, r, role)
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	if role == "boats10" and place_at(k, w * 0.5 - 3.1, d * 0.5 - 1.2, 6.2, 1.5, 0):
		_canoe_on_trestles()
	for e: Array in TRADES.get(role, []):
		put(r, str(e[0]), int(e[1]))
	var top := (k + 1) * fh - (SLAB if k < floors - 1 else 0.02)
	match role:
		"umbrellas":                                               # they hang from the beams like big flowers
			for q in 9:
				var p := P(lerpf(u0 + 0.9, u1 - 0.9, vis.randf()), lerpf(v0 + 0.9, v1 - 0.9, vis.randf()), top - vis.randf_range(0.15, 0.40))
				_umbrella(inn, p, vis.randf_range(0.45, 0.70), DYES[q % 7], true)
		"lanterns", "noodles", "noodles_up", "tea", "tea_up", "inn":
			for q in (10 if role == "lanterns" else 4):
				var p := P(lerpf(u0 + 0.7, u1 - 0.7, (q + 0.5) / (10.0 if role == "lanterns" else 4.0)), lerpf(v0 + 0.8, v1 - 0.8, vis.randf()), top)
				_paper_lamp(inn, p, vis.randf_range(0.22, 0.55), vis.randf_range(0.13, 0.21), PAPER[q % 4])


# ================================================================ lamps, umbrellas
static func _paper_lamp(m: Kit.Geo, top: Vector3, drop: float, r: float, c: Color) -> void:
	var o := top - Vector3(0, drop + r, 0)
	m.tube(top, o + Vector3(0, r, 0), 0.006, 0.006, 3, DARK, false, false)
	m.dome(o, Vector3(r, r * 1.08, r), 10, 6, Kit.C(Kit.GLOW, minf(c.r * 0.96, 1.0), c.g * 0.92, c.b * 0.90), -PI * 0.5)
	m.tube(o + Vector3(0, r * 0.98, 0), o + Vector3(0, r * 1.14, 0), r * 0.42, r * 0.42, 8, DARK, false, true)
	m.tube(o - Vector3(0, r * 1.14, 0), o - Vector3(0, r * 0.98, 0), r * 0.42, r * 0.42, 8, DARK, true, false)
	m.tube(o - Vector3(0, r * 1.75, 0), o - Vector3(0, r * 1.14, 0), 0.02, 0.012, 5, Kit.C(Kit.CLOTH, 0.62, 0.12, 0.08), false, false)


## An open paper umbrella: top = its tip. hung = without its stick.
static func _umbrella(m: Kit.Geo, top: Vector3, r: float, c: Color, hung: bool, lean := Vector3.UP) -> void:
	var n := 12
	var ax := lean.normalized()
	var p := ax.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var q := ax.cross(p)
	var rim := top - ax * r * 0.36
	for k in n:
		var a := k * TAU / n
		var b := (k + 1) * TAU / n
		var d0 := p * cos(a) + q * sin(a)
		var d1 := p * cos(b) + q * sin(b)
		var m0 := top.lerp(rim, 0.62) + d0 * r * 0.66
		var m1 := top.lerp(rim, 0.62) + d1 * r * 0.66
		var out := (d0 + d1 + ax * 2.4).normalized()
		var c1 := Kit.CK(Kit.PLAIN, c)
		var c2 := Kit.CK(Kit.PLAIN, c.lerp(Color(0.95, 0.90, 0.76), 0.72) if k % 2 == 0 else c * 0.86)
		m.tri(top, m0, m1, out, c1)
		m.face(m0, m1, rim + d1 * r, rim + d0 * r, c2, out)
		m.tri(top - ax * 0.012, m0 - ax * 0.012, m1 - ax * 0.012, -out, shade(c1, 0.7))
		m.face(m0 - ax * 0.012, m1 - ax * 0.012, rim + d1 * r - ax * 0.012, rim + d0 * r - ax * 0.012, shade(c2, 0.7), -out)
	m.tube(top, top + ax * 0.07, 0.022, 0.012, 6, DARK, false, true)
	if not hung:
		m.tube(top - ax * (r * 1.35), top, 0.013, 0.013, 5, POST, true, false)


## Round lamps in a row under the edge of the roof.
func _lanterns(side: String, n: int) -> void:
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	var deep := 0.55
	var h := minf(fh * floors - 0.3, 2.62)
	for v: Array in cfg.get("veranda", []):
		if v[0] == side:
			deep = float(v[1]) - 0.15
			h = minf(fh * floors - 0.12, 2.95) - deep * 0.17 - 0.12
	for q in n:
		var a := ln * (q + 0.5) / n
		_paper_lamp(det, fp(f, a, h, -deep), 0.10, 0.17 if q % 2 == 0 else 0.14, PAPER[(q + id) % 4])


## Shirts and cloths on a line under the porch roof (or out in the rain).
func _forgotten(side: String) -> void:
	var f := _frame(side)
	var ln := w if side in ["S", "N"] else d
	var a := fp(f, 0.3, 2.05, -0.75)
	var b := fp(f, ln - 0.3, 2.10, -0.75)
	det.tube(a, b, 0.008, 0.008, 3, STRAW_, false, false)
	var s := 0.35
	while s < ln - 1.4:
		var wd := vis.randf_range(0.42, 0.78)
		var dn := Vector3(0, -vis.randf_range(0.45, 0.85), 0)
		det.hanging(a.lerp(b, s / ln), a.lerp(b, (s + wd) / ln), dn, Kit.CK(Kit.CLOTH, DYES[vis.randi() % 7]))
		s += wd + vis.randf_range(0.15, 0.9)


# ================================================================ where the rain runs off
func _find_eaves() -> void:
	var h := floors * fh
	var along_u := w >= d
	var span := d if along_u else w
	var ln := w if along_u else d
	var rise := span * 0.5 * float(cfg.get("pitch", 0.46))
	var over := 0.86 if cfg.get("thatch", false) and not cfg.get("tin_only", false) else 0.44
	var porches := {}
	for v: Array in cfg.get("veranda", []):
		porches[v[0]] = float(v[1])
	for s in 2:
		var side: String = (["S", "N"] if along_u else ["W", "E"])[s]
		var eave := -over if s == 0 else span + over
		var eh := h - over * rise / (span * 0.5) - 0.02
		var a := P(-0.3, eave, eh) if along_u else P(eave, -0.3, eh)
		var b := P(ln + 0.3, eave, eh) if along_u else P(eave, ln + 0.3, eh)
		if porches.has(side):
			if floors > 1:
				eaves.append([a, b, fh * (floors - 1) + 0.2])
		else:
			_eave(a, b)
	for side: String in porches:
		var f := _frame(side)
		var ln2 := w if side in ["S", "N"] else d
		var deep: float = porches[side]
		var h0 := minf(fh * floors - 0.12, 2.95) - deep * 0.17
		_eave(fp(f, -0.2, h0, -deep - 0.27), fp(f, ln2 + 0.2, h0, -deep - 0.27))


func _eave(a: Vector3, b: Vector3) -> void:
	var m := (a + b) * 0.5
	var lo := minf(g.ground(g.px(a.x), g.py(a.z)), minf(g.ground(g.px(b.x), g.py(b.z)), g.ground(g.px(m.x), g.py(m.z))))
	eaves.append([a, b, clampf(m.y - maxf(lo, 0.0), 0.5, 9.0)])


# ================================================================ what's in them
func draw(nm_: String, r: Dictionary) -> void:
	match nm_:
		"noodle_bar":                                              # a long hearth with three steaming pots
			ib(0, 0.05, 0, 3.0, 0.78, 0.80, CLAY)
			ib(-0.03, 0.02, 0.80, 3.03, 0.80, 0.87, shade(CLAY, 1.2), 0)
			for q in 3:
				ib(0.28 + q * 0.92, 0.775, 0.14, 0.78 + q * 0.92, 0.782, 0.50, Kit.C(Kit.PLAIN, 0.05, 0.04, 0.035))
				ib(0.34 + q * 0.92, 0.78, 0.16, 0.72 + q * 0.92, 0.787, 0.28, Kit.C(Kit.GLOW, 0.9, 0.30, 0.06))
				ic(0.53 + q * 0.92, 0.40, 0.87, 1.20, 0.25, 0.28, 13, Kit.C(Kit.METAL, 0.50, 0.50, 0.48) if q != 1 else Kit.C(Kit.METAL, 0.56, 0.32, 0.17))
				ic(0.53 + q * 0.92, 0.40, 1.15, 1.16, 0.26, 0.26, 13, Kit.C(Kit.PLAIN, 0.62, 0.46, 0.24))
			for q in 6:
				ic(0.12 + (q % 2) * 2.72, 0.18 + (q / 2) * 0.20, 0.87, 0.93, 0.05, 0.09, 9, Kit.CK(Kit.PLAIN, DYES[(q * 2 + 5) % 7]))
			isol(0, 0.02, 3.0, 0.80, 0.90, "stone", true)
		"tea_bar":
			ib(0, 0, 0, 2.4, 0.66, 0.92, shade(POST, 0.8))
			ib(-0.03, -0.0, 0.92, 2.43, 0.70, 0.97, BOARD, 0)
			for q in 4:
				ib(0.08 + q * 0.58, 0.66, 0.10, 0.56 + q * 0.58, 0.675, 0.82, shade(POST, 1.05), 0)
			for q in 3:                                            # tea pots
				var a := 0.35 + q * 0.75
				inn.dome(_at(a, 0.35, 1.08), Vector3(0.12, 0.10, 0.12), 10, 6, Kit.CK(Kit.PLAIN, [DYES[2], Color(0.86, 0.84, 0.76), Color(0.42, 0.24, 0.14)][q]), -PI * 0.5)
				inn.tube(_at(a + 0.10, 0.35, 1.08), _at(a + 0.22, 0.35, 1.16), 0.025, 0.014, 6, Kit.CK(Kit.PLAIN, [DYES[2], Color(0.86, 0.84, 0.76), Color(0.42, 0.24, 0.14)][q]), false, true)
				for e in 2:
					ic(a + 0.02 + e * 0.12, 0.56, 0.97, 1.03, 0.03, 0.042, 8, Kit.C(Kit.PLAIN, 0.88, 0.86, 0.78))
			isol(0, 0, 2.4, 0.70, 0.97, "wood", true)
		"low_table":                                               # you sit on cushions round it
			ib(0.40, 0.40, 0.30, 1.30, 1.30, 0.36, shade(BOARD, 0.85), 0)
			for q in 4:
				ib(0.45 + (q % 2) * 0.72, 0.45 + (q / 2) * 0.72, 0, 0.53 + (q % 2) * 0.72, 0.53 + (q / 2) * 0.72, 0.30, POST, 3)
				var e: Vector2 = [Vector2(0.85, 0.16), Vector2(0.85, 1.54), Vector2(0.16, 0.85), Vector2(1.54, 0.85)][q]
				ib(e.x - 0.21, e.y - 0.15, 0, e.x + 0.21, e.y + 0.15, 0.07, Kit.CK(Kit.CLOTH, DYES[(q + rng.randi()) % 7]))
				ic(lerpf(e.x, 0.85, 0.52), lerpf(e.y, 0.85, 0.52), 0.36, 0.42, 0.045, 0.085, 9, Kit.CK(Kit.PLAIN, DYES[(q * 3 + 5) % 7]))
			ic(0.85, 0.85, 0.36, 0.46, 0.10, 0.13, 10, Kit.C(Kit.METAL, 0.30, 0.30, 0.29))
			isol(0.38, 0.38, 1.32, 1.32, 0.40, "wood")
		"loom":                                                    # threads in two colours, a cloth half finished
			var c0: Color = DYES[rng.randi() % 7]
			var c1: Color = DYES[(rng.randi() % 3) + 3]
			for q in 4:
				ib(0.08 + (q % 2) * 1.66, 0.08 + (q / 2) * 1.66, 0, 0.17 + (q % 2) * 1.66, 0.17 + (q / 2) * 1.66, 1.75, POST, 1)
			for s: float in [0.08, 1.74]:
				ib(s, 0.08, 1.62, s + 0.09, 1.83, 1.70, POST, 0)
				ib(s, 0.08, 0.62, s + 0.09, 1.83, 0.70, POST, 0)
			ib(0.08, 0.10, 0.70, 1.83, 0.20, 0.80, shade(POST, 1.1), 0)
			ib(0.08, 1.70, 0.70, 1.83, 1.80, 0.80, shade(POST, 1.1), 0)
			ib(0.08, 0.90, 1.55, 1.83, 0.98, 1.62, POST, 0)
			for q in 22:
				var a := 0.24 + q * 0.068
				ib(a, 0.80, 0.765, a + 0.022, 1.72, 0.775, Kit.CK(Kit.PLAIN, c0 if q % 2 == 0 else c1), 0)
			for q in 8:                                            # stripes
				ib(0.22, 0.18 + q * 0.08, 0.77, 1.74, 0.26 + q * 0.08, 0.79, Kit.CK(Kit.CLOTH, [c0, c1, c0, DYES[5]][q % 4]), 0)
			ib(0.24, 0.84, 0.70, 1.70, 0.90, 1.05, shade(POST, 1.25), 0)
			isol(0.05, 0.05, 1.85, 1.85, 0.80, "wood", true)
		"cloth_rolls":
			ib(0, 0, 0, 1.5, 0.48, 0.42, shade(POST, 0.85))
			for q in 5:
				var a := _at(0.06, 0.12 + (q % 3) * 0.14, 0.50 + (q / 3) * 0.13)
				var b := _at(1.44, 0.12 + (q % 3) * 0.14, 0.50 + (q / 3) * 0.13)
				inn.tube(a, b, 0.07, 0.07, 9, Kit.CK(Kit.CLOTH, DYES[(q * 2 + id) % 7]), true, true)
			isol(0, 0, 1.5, 0.48, 0.70, "wood", true)
		"umb_open":
			var c: Color = DYES[rng.randi() % 7]
			var lean := Vector3(vis.randf_range(-0.5, 0.5), 1.0, vis.randf_range(-0.5, 0.5))
			_umbrella(inn, _at(0.75, 0.75, 1.08), 0.72, c, false, lean)
			ic(0.75, 0.75, 0.0, 0.05, 0.20, 0.20, 10, POST)
			isol(0.40, 0.40, 1.10, 1.10, 0.75, "sand")
		"umb_rack":
			ib(0, 0.02, 0, 1.1, 0.42, 0.36, STRAW_, 0)
			for q in 8:
				var a := 0.12 + q * 0.12
				inn.tube(_at(a, 0.22, 0.10), _at(a + 0.05, 0.10, 0.98), 0.05, 0.018, 7, Kit.CK(Kit.PLAIN, DYES[(q + id) % 7]), false, true)
			isol(0, 0, 1.1, 0.44, 0.75, "wood", true)
		"paint_pots":
			ib(0, 0, 0.50, 1.3, 0.46, 0.55, BOARD, 0)
			for q in 4:
				ib(0.03 + (q % 2) * 1.18, 0.03 + (q / 2) * 0.35, 0, 0.09 + (q % 2) * 1.18, 0.09 + (q / 2) * 0.35, 0.50, POST, 3)
			for q in 7:
				ic(0.13 + q * 0.17, 0.16 + (q % 2) * 0.16, 0.55, 0.66, 0.055, 0.065, 9, CLAY)
				ic(0.13 + q * 0.17, 0.16 + (q % 2) * 0.16, 0.655, 0.662, 0.052, 0.052, 9, Kit.CK(Kit.PLAIN, DYES[q]))
			isol(0, 0, 1.3, 0.46, 0.60, "wood")
		"lamp_shelf":
			for q in 2:
				ib(q * 1.55, 0, 0, q * 1.55 + 0.05, 0.36, 1.75, POST)
			for q in 3:
				ib(0, 0, 0.30 + q * 0.66, 1.6, 0.38, 0.34 + q * 0.66, POST, 0)
				for e in 4:
					var c: Color = PAPER[(q + e) % 4]
					var on := (q * 3 + e + id) % 3 != 0
					inn.dome(_at(0.25 + e * 0.37, 0.19, 0.50 + q * 0.66), Vector3(0.13, 0.145, 0.13), 9, 6, Kit.C(Kit.GLOW, c.r * 0.55, c.g * 0.55, c.b * 0.55) if on else Kit.CK(Kit.PLAIN, c * 1.2), -PI * 0.5)
			isol(0, 0, 1.6, 0.38, 1.75, "wood", true)
		"rice_bin":                                                # full to the brim, a scoop stuck in it
			ib(0, 0, 0, 1.9, 1.5, 0.95, shade(BOARD, 0.85))
			for s: float in [0.0, 0.92, 1.82]:
				ib(s, -0.0, 0, s + 0.08, 1.53, 1.0, POST, 1)
			ib(0.06, 0.06, 0.95, 1.84, 1.44, 0.96, Kit.C(Kit.PLAIN, 0.86, 0.80, 0.62), 1)
			inn.dome(_at(0.95, 0.75, 0.90), Vector3(0.75, 0.22, 0.55), 12, 4, Kit.C(Kit.PLAIN, 0.88, 0.82, 0.64))
			inn.tube(_at(0.7, 0.9, 1.05), _at(0.5, 1.2, 1.35), 0.02, 0.02, 5, POST, true, true)
			isol(0, 0, 1.9, 1.5, 1.0, "wood", true)
		_:
			super.draw(nm_, r)
