extends "res://scripts/line/place_airfield_house.gd"
## The houses of level 7: bright painted plank houses on stilts with roofs of palm leaves, the camp's huts, and the two cellars
## that lead to the tunnels, all on the airfield's builder (its tin, verandas and furniture). More keys for a row or a style:
##   "stilts": true          it stands on posts down to the ground or the river's bed; nothing but air under it
##   "window": "hatch"       what a window is here: an open hatch with a shutter propped up on a stick (or "window": glass)
##   "thatch": true          a thick roof of palm leaves over the tin one; "tin_only": no leaves whatever the style says
## (mats, table cloths and hammocks are Kit.PLAIN: the wind moves whatever is Kit.CLOTH, on the floor too)
## and roles of its own: OWN; what the village keeps at home is drawn in draw() below.

const OWN := {
	"home": [["round_table", 1], ["hammock_in", 1], ["clay_stove", 1], ["dresser", 1], ["basket_row", 1], ["chest", 1], ["shelf", 1], ["stool_pair", 1]],
	"sleep": [["quilt_bed", 2], ["dresser", 1], ["chest", 1], ["basket_row", 1]],
	"books_home": [["bookcase", 3], ["hammock_in", 1], ["round_table", 1], ["quilt_bed", 1], ["desk", 1], ["basket_row", 1], ["stool_pair", 1]],
	"music_home": [["drums3", 1], ["hammock_in", 1], ["guitars", 2], ["round_table", 1], ["bench", 2], ["quilt_bed", 1], ["dresser", 1]],
	"fish": [["netrack", 2], ["hammock_in", 1], ["worktable", 1], ["basket_row", 2], ["rods", 1], ["quilt_bed", 1], ["chest", 1]],
	"cook": [["longtable", 1], ["clay_stove", 2], ["worktable", 1], ["fruit_bowls", 2], ["shelf", 2], ["sacks", 1], ["basket_row", 2], ["jars", 1]],
	"school": [["bookcase", 1], ["desk", 1], ["chest", 1], ["shelf", 1], ["basket_row", 1], ["stool_pair", 1]],
	"boats": [["rack", 1], ["worktable", 1], ["planks", 1], ["paddles", 2], ["basket_row", 1], ["barrels", 1]],
	"roots": [["rack", 2], ["sacks", 2], ["jars", 2], ["basket_row", 2], ["shelf", 1], ["barrels", 1], ["fruit_bowls", 1]],
	"roots_top": [["basket_row", 1], ["fruit_bowls", 1], ["barrels", 1]],
	"bunks": [["bunk", 6], ["locker", 3], ["table", 2], ["chest", 1]],
	"colonel": [["desk", 1], ["bed", 1], ["wardrobe", 1], ["bookcase", 1], ["sofa", 1], ["cabinet", 1]],
	"store_all": [["pallet", 3], ["rack", 2], ["sacks", 2], ["barrels", 1], ["crates", 2]],
	"machines": [["engine", 1], ["pallet", 3], ["toolbench", 1], ["parts", 3], ["toolbox", 2], ["tyres", 2], ["trolley", 1], ["crates", 1]],
	"dockhut": [["cot", 1], ["table", 1], ["rack", 1], ["crates", 1], ["rods", 1]],
	"saloon": [["round_table", 2], ["sofa", 1], ["cabinet", 1], ["shelf", 1], ["bench", 1]],
}
const J_SIZE := {
	"round_table": [1.9, 1.9, "mid"], "clay_stove": [1.5, 0.8, "wall"], "dresser": [1.1, 0.45, "wall"], "basket_row": [1.5, 0.5, "wall"], "stool_pair": [1.1, 0.5, "wall"],
	"quilt_bed": [1.3, 2.0, "wall"], "drums3": [1.6, 0.8, "mid"], "hammock_in": [2.6, 0.9, "mid"], "rods": [1.2, 0.3, "wall"], "fruit_bowls": [1.7, 0.7, "wall"], "paddles": [1.4, 0.25, "wall"],
}
const LEAVES := Color(0.60, 0.50, 0.26, 12 / 255.0)
const POST := Color(0.47, 0.37, 0.26, 2 / 255.0)
const BOARD := Color(0.55, 0.44, 0.31, 22 / 255.0)
const CLAY := Color(0.62, 0.36, 0.22, 16 / 255.0)
const STRAW_ := Color(0.72, 0.56, 0.30, 12 / 255.0)
const BRIGHT := [Color(0.92, 0.36, 0.22), Color(0.98, 0.76, 0.20), Color(0.18, 0.56, 0.66), Color(0.90, 0.46, 0.60), Color(0.36, 0.66, 0.34), Color(0.94, 0.92, 0.84), Color(0.46, 0.34, 0.66)]

var stilts := false


static func shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	stilts = cfg.get("stilts", false)


# ================================================================ openings
func plan_openings() -> void:
	super.plan_openings()
	if flights > 0 and not stairs_west and cfg.get("open_hall", false):      # nothing stands before the stairs, or where they come up
		for k in floors:
			keep[k].append(Rect2(su0 - 1.0, T, SW + 1.0, d - T * 2.0))
	var kind := str(cfg.get("window", "window"))
	if kind == "window":
		return
	for k in floors:
		for e: Dictionary in openings[k]:
			if e["kind"] == "window":
				var bl := bw if e["side"] in ["S", "N"] else bh
				e["kind"] = kind
				e["w"] = minf(1.6, bl - 0.8)


func _dress(k: int, f: Dictionary, a0: float, a1: float, c: float, ow: float, b0: float, b1: float, kind: String, side: String, rm: Dictionary, pid: int) -> void:
	if kind != "hatch":
		super._dress(k, f, a0, a1, c, ow, b0, b1, kind, side, rm, pid)
		return
	var inner := _inner(side, c, 0.0)
	var hw := ow + 0.15
	match side:
		"S": keep[k].append(Rect2(inner.x - hw, T, hw * 2.0, 1.05))
		"N": keep[k].append(Rect2(inner.x - hw, d - T - 1.05, hw * 2.0, 1.05))
		"W": keep[k].append(Rect2(T, inner.y - hw, 1.05, hw * 2.0))
		"E": keep[k].append(Rect2(w - T - 1.05, inner.y - hw, 1.05, hw * 2.0))
	posts.append({"pos": fp(f, c, k * fh, T + 0.47), "look": f["N"], "place": nm, "floor": k, "kind": "window"})
	var trim: Color = cfg["trim"]
	for s: float in [-1.0, 1.0]:
		fbox(det, f, minf(c + s * ow, c + s * (ow + 0.10)), maxf(c + s * ow, c + s * (ow + 0.10)), b0 - 0.08, b1 + 0.10, -0.05, 0.02, trim)
	fbox(det, f, c - ow, c + ow, b1, b1 + 0.10, -0.05, 0.02, trim)
	fbox(det, f, c - ow - 0.14, c + ow + 0.14, b0 - 0.09, b0, -0.14, T + 0.02, trim, 0)
	# the shutter, propped up on a stick
	var N: Vector3 = f["N"]
	var up := (N * 0.86 + Vector3.UP * -0.10).normalized()
	var ln := (b1 - b0) * 0.92
	var h0 := fp(f, c - ow, b1 + 0.04, -0.06)
	var h1 := fp(f, c + ow, b1 + 0.04, -0.06)
	var e0 := h0 + up * ln
	var e1 := h1 + up * ln
	det.face(h0, h1, e1, e0, trim, Vector3.UP)
	det.day = Vector2(0.62, 0.0)
	det.face(h0, h1, e1, e0, trim, Vector3.DOWN)
	det.day = Vector2(1.0, 0.0)
	det.face(e0, e1, e1 - Vector3(0, 0.035, 0), e0 - Vector3(0, 0.035, 0), trim, N)
	det.tube(fp(f, c + ow * 0.7, b0, -0.05), h1.lerp(h0, 0.15) + up * ln * 0.93, 0.016, 0.016, 5, POST, false, false)
	if rng.randf() < 0.45 and side != str(cfg.get("no_flowers", "")):   # a box of flowers on the sill
		fbox(det, f, c - ow * 0.8, c + ow * 0.8, b0 - 0.24, b0 - 0.02, -0.36, -0.14, shade(POST, 0.9), 0)
		for q in 30:
			var p := fp(f, c + vis.randf_range(-0.78, 0.78) * ow, b0 - 0.05 + vis.randf() * 0.17, -0.25 - vis.randf_range(-0.1, 0.1))
			leaf(det, vis, p, vis.randf_range(0.04, 0.08), BRIGHT[[0, 1, 3][vis.randi() % 3]] if q % 3 == 0 else Color(0.18, 0.36, 0.09))


# ================================================================ on stilts
func _slab(k: int) -> void:
	if not stilts or k > 0:
		super._slab(k)
		return
	sol.box(o.x, z0 - 0.24, o.z - d, o.x + w, z0, o.z, "wood")
	for r: Dictionary in rooms[0]:
		inn.lit = r["light"]
		_sheet(inn, T if int(r["i0"]) == 0 else int(r["i0"]) * bw, T if int(r["j0"]) == 0 else int(r["j0"]) * bh, w - T if int(r["i1"]) == nu else int(r["i1"]) * bw, d - T if int(r["j1"]) == nv else int(r["j1"]) * bh, 0.0, true, Rect2(), _floor_col(0, r))
	inn.lit = null
	shell.day = Vector2(0.55, 0.0)                                  # its underside
	shell.quad(P(0, 0, -0.10), P(w, 0, -0.10), P(w, d, -0.10), P(0, d, -0.10), Vector3.DOWN, shade(BOARD, 0.72))
	shell.day = Vector2(1.0, 0.0)


func _plinth() -> void:
	if not stilts:
		super._plinth()
		return
	for side: String in ["S", "N", "W", "E"]:                      # the edge of the floor
		var f := _frame(side)
		fbox(shell, f, 0.0, w if side in ["S", "N"] else d, -0.24, 0.0, -0.03, 0.06, shade(POST, 0.95))
	posts_under(self, w, d)


## Posts down to the ground, beams and braces under a floor `w_` by `d_`.
static func posts_under(h, w_: float, d_: float) -> void:
	var nx := maxi(1, ceili((w_ - 0.5) / 3.1))
	var ny := maxi(1, ceili((d_ - 0.5) / 3.1))
	for j in ny + 1:
		var v := lerpf(0.22, d_ - 0.22, float(j) / ny)
		h.shell.box(h.o.x, h.z0 - 0.34, h.o.z - v - 0.07, h.o.x + w_, h.z0 - 0.10, h.o.z - v + 0.07, shade(POST, 0.8), 2)
		for i in nx + 1:
			var u := lerpf(0.22, w_ - 0.22, float(i) / nx)
			var p: Vector3 = h.P(u, v, 0.0)
			var gr: float = h.g.nature(h.g.px(p.x), h.g.py(p.z))
			var foot := Vector3(p.x, minf(gr, h.z0 - 1.0) - 0.4, p.z)
			var top := p - Vector3(0, 0.3, 0)
			var r: float = 0.13 + h.vis.randf_range(0.0, 0.03)
			h.shell.tube(foot, top, r * 1.1, r, 7, shade(POST, h.vis.randf_range(0.78, 1.0)), false, false)
			h.sol.box(foot.x - 0.13, foot.y, foot.z - 0.13, foot.x + 0.13, top.y, foot.z + 0.13, "wood")
			if i < nx and (i + j) % 2 == 0:
				var q: Vector3 = h.P(lerpf(0.22, w_ - 0.22, float(i + 1) / nx), v, -0.45)
				h.shell.tube(Vector3(p.x, maxf(gr, 0.1) + 0.35, p.z), q, 0.045, 0.045, 5, shade(POST, 0.85), false, false)


# ================================================================ all of it
func make() -> void:
	super.make()
	if cfg.get("thatch", false) and not cfg.get("tin_only", false):
		_leaf_roof()
	for k in inn.c.size():                                          # no white plaster out here: the stairs' sides are boards
		if inn.c[k].a < 0.001:
			inn.c[k] = Color(0.50, 0.41, 0.30, Kit.WOOD / 255.0)
	var keep_mesh := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			_on_the_walls(k, r)
	inn.lit = null
	inn = keep_mesh
	_keep_dry(inn)
	_keep_dry(things)
	if stilts:
		_hang_out()
	if cfg.get("sandbagged", false):
		for e: Array in [["W", 0.6, d - 0.6], ["E", 0.6, d - 0.6]]:
			var f := _frame(e[0])
			var m := fp(f, d * 0.5, float(cfg["fh"]), -0.36)
			Rooms.sandbags(shell, Transform3D(Basis(Vector3.UP, PI * 0.5), m), d - 1.0, vis)
			_sbox(f, 0.5, d - 0.5, cfg["fh"], float(cfg["fh"]) + 1.06, -0.67, 0.0, "sand", -1)


## Where a surface sees more than 0.72 of the sky, town_kit.gd takes it for outdoors and puts puddles on it when the plan is "wet".
## These rooms are that bright: their floors and table tops stay just below it, in a paler colour instead.
func _keep_dry(m: Kit.Geo) -> void:
	for k in m.v.size():
		if m.n[k].y > 0.5 and m.t[k].x > 0.70:
			var f := pow(m.t[k].x / 0.70, 1.0 / 2.2)
			var c := m.c[k]
			m.c[k] = Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0), c.a)
			m.t[k] = Vector2(0.70, m.t[k].y)


func put(r: Dictionary, piece: String, n: int) -> int:
	if not J_SIZE.has(piece):
		return super.put(r, piece, n)
	var s: Array = J_SIZE[piece]
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			draw(piece, r)
			done += 1
	return done


func _first(k: int, r: Dictionary, role: String) -> void:
	super._first(k, r, role)
	if role == "boats":
		if place_at(k, w * 0.5 - 3.1, d * 0.5 - 1.2, 6.2, 1.5, 0):
			_canoe_on_trestles()
		if place_at(k, T + 0.4, T + 0.6, 4.6, 1.2, 0):
			_canoe_on_trestles(4.4, true)
	if role == "council":
		if place_at(k, (float(r["u0"]) + float(r["u1"])) * 0.5 - 1.5, d * 0.5 - 0.95, 3.0, 1.9, 0):
			draw("longtable", r)
		for e: Array in [["files", 2], ["radio", 1], ["cabinet", 1], ["sofa", 1], ["crates", 1]]:
			put(r, e[0], e[1])
	for e: Array in OWN.get(role, []):
		put(r, str(e[0]), int(e[1]))
	if stilts and role in ["home", "sleep", "music_home", "books_home"]:      # a bright mat
		var cu := (float(r["u0"]) + float(r["u1"])) * 0.5
		var cv := (float(r["v0"]) + float(r["v1"])) * 0.5
		var c0: Color = BRIGHT[rng.randi() % BRIGHT.size()]
		var c1: Color = BRIGHT[rng.randi() % BRIGHT.size()]
		for q in 7:
			_ibox(cu - 0.98 + q * 0.28, cv - 0.75, k * fh, cu - 0.70 + q * 0.28, cv + 0.75, k * fh + 0.012, Kit.CK(Kit.PLAIN, c0 if q % 2 == 0 else c1), 1)


## What hangs on the walls between the windows: children's pictures, pans, a hat, a string of peppers.
func _on_the_walls(k: int, r: Dictionary) -> void:
	if not stilts and not str(r.get("role", "")) in ["saloon"]:
		return
	var role := str(r.get("role", ""))
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side in ["S", "N"] else nv
		var bl := bw if side in ["S", "N"] else bh
		for i in range(1, n):
			var a := i * bl
			var p := fp(f, a, k * fh + 1.6, T + 0.25)
			var u := p.x - o.x
			var v := o.z - p.z
			if u < float(r["u0"]) or u > float(r["u1"]) or v < float(r["v0"]) or v > float(r["v1"]):
				continue
			if absf(u - float(r["u0"])) < 0.4 and side in ["S", "N"] or absf(u - float(r["u1"])) < 0.4 and side in ["S", "N"]:
				continue
			_picture(f, a, k * fh + vis.randf_range(1.35, 1.55), role)


func _picture(f: Dictionary, a: float, h: float, role: String) -> void:
	var t := T + 0.004
	var pick := vis.randi() % 5 if role != "cook" else 3
	if role == "school":
		pick = vis.randi() % 3
	match pick:
		3:                                                         # pans or peppers on hooks
			fbox(inn, f, a - 0.34, a + 0.34, h + 0.40, h + 0.44, t, t + 0.03, POST, 0)
			for q in 4:
				var u := a - 0.27 + q * 0.18
				var c: Color = [Kit.C(Kit.METAL, 0.52, 0.30, 0.16), Kit.C(Kit.PLAIN, 0.82, 0.14, 0.08), Kit.C(Kit.METAL, 0.44, 0.45, 0.44), Kit.C(Kit.PLAIN, 0.92, 0.62, 0.12)][q]
				if q % 2 == 0:
					inn.tube(fp(f, u, h + 0.18, t + 0.02), fp(f, u, h + 0.18, t + 0.05), 0.09, 0.09, 10, c, true, true)
					fbox(inn, f, u - 0.012, u + 0.012, h + 0.25, h + 0.41, t + 0.02, t + 0.035, c)
				else:
					for e in 5:
						leaf(inn, vis, fp(f, u + vis.randf_range(-0.03, 0.03), h + 0.05 + e * 0.07, t + 0.05), 0.045, Color(c.r, c.g, c.b))
		4:                                                         # a straw hat
			inn.tube(fp(f, a, h + 0.15, t), fp(f, a, h + 0.15, t + 0.02), 0.21, 0.20, 14, STRAW_, true, true)
			inn.tube(fp(f, a, h + 0.15, t + 0.02), fp(f, a, h + 0.15, t + 0.13), 0.11, 0.09, 12, STRAW_, false, true)
			inn.tube(fp(f, a, h + 0.15, t + 0.02), fp(f, a, h + 0.15, t + 0.05), 0.113, 0.113, 12, Kit.CK(Kit.PLAIN, BRIGHT[vis.randi() % 5]), false, false)
		_:                                                         # a drawing: a house, a boat, a fish, a sun
			var wd := 0.27
			fbox(inn, f, a - wd, a + wd, h - 0.05, h + 0.36, t, t + 0.006, Kit.C(Kit.PLAIN, 0.93, 0.91, 0.84), 0)
			var ink := func(a0: float, h0: float, a1: float, h1: float, c: Color) -> void:
				fbox(inn, f, a + a0, a + a1, h + h0, h + h1, t + 0.006, t + 0.009, Kit.CK(Kit.PLAIN, c), 0)
			var tt := t + 0.0095
			ink.call(-0.23, -0.03, 0.23, 0.05, BRIGHT[4] if pick == 0 else BRIGHT[2])
			inn.tube(fp(f, a + 0.15, h + 0.27, t + 0.005), fp(f, a + 0.15, h + 0.27, tt), 0.045, 0.045, 10, Kit.CK(Kit.PLAIN, BRIGHT[1]), false, true)
			match pick:
				0:
					ink.call(-0.17, 0.05, 0.02, 0.17, BRIGHT[0])
					inn.tri(fp(f, a - 0.20, h + 0.17, tt), fp(f, a + 0.05, h + 0.17, tt), fp(f, a - 0.075, h + 0.27, tt), -(f["N"] as Vector3), Kit.CK(Kit.PLAIN, BRIGHT[6]))
				1:
					inn.face(fp(f, a - 0.16, h + 0.10, tt), fp(f, a + 0.10, h + 0.10, tt), fp(f, a + 0.05, h + 0.04, tt), fp(f, a - 0.11, h + 0.04, tt), Kit.CK(Kit.PLAIN, BRIGHT[0]), -(f["N"] as Vector3))
					inn.tri(fp(f, a - 0.04, h + 0.11, tt), fp(f, a + 0.08, h + 0.11, tt), fp(f, a - 0.04, h + 0.27, tt), -(f["N"] as Vector3), Kit.CK(Kit.PLAIN, BRIGHT[5] * 0.8))
				_:
					inn.face(fp(f, a - 0.12, h + 0.15, tt), fp(f, a - 0.02, h + 0.21, tt), fp(f, a + 0.08, h + 0.15, tt), fp(f, a - 0.02, h + 0.09, tt), Kit.CK(Kit.PLAIN, BRIGHT[3]), -(f["N"] as Vector3))
					inn.tri(fp(f, a + 0.07, h + 0.15, tt), fp(f, a + 0.14, h + 0.20, tt), fp(f, a + 0.14, h + 0.10, tt), -(f["N"] as Vector3), Kit.CK(Kit.PLAIN, BRIGHT[3]))


## Lanterns and hanging plants under the eaves.
func _hang_out() -> void:
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side in ["S", "N"] else nv
		var bl := bw if side in ["S", "N"] else bh
		for i in range(0, n + 1):
			if vis.randf() > 0.42:
				continue
			var a := clampf(i * bl, 0.2, n * bl - 0.2)
			var p := fp(f, a, fh - 0.42, -0.30)
			det.tube(p, p + Vector3(0, 0.34, 0), 0.006, 0.006, 3, DARK, false, false)
			if vis.randf() < 0.5:
				det.tube(p - Vector3(0, 0.20, 0), p, 0.09, 0.12, 8, CLAY, true, true)
				for q in 26:
					var g_ := vis.randf() * TAU
					var e := vis.randf()
					leaf(det, vis, p + Vector3(cos(g_) * 0.16 * e, 0.06 - e * vis.randf_range(0.0, 0.42), sin(g_) * 0.16 * e), vis.randf_range(0.035, 0.07), BRIGHT[[0, 1, 3, 5][vis.randi() % 4]] if q % 4 == 0 else Color(0.18, 0.38, 0.09))
			else:
				var c: Color = BRIGHT[vis.randi() % 5]
				det.dome(p - Vector3(0, 0.10, 0), Vector3(0.11, 0.13, 0.11), 9, 6, Kit.CK(Kit.PLAIN, c), -PI * 0.5)
				det.tube(p - Vector3(0, 0.24, 0), p - Vector3(0, 0.22, 0), 0.05, 0.05, 8, DARK, true, true)


# ================================================================ roofs
## The village's roofs are light inside: pale boards, sun through the gaps.
func _gable_roof() -> void:
	var from := inn.v.size()
	super._gable_roof()
	if not str(cfg.get("window", "window")) == "hatch" and not cfg.get("bright_roof", false):
		return
	for k in range(from, inn.v.size()):
		inn.t[k] = Vector2(maxf(inn.t[k].x, 0.52), inn.t[k].y)
		var c := inn.c[k]
		if c.r < 0.45:
			inn.c[k] = Color(c.r * 1.55, c.g * 1.55, c.b * 1.45, c.a)


## Courses of palm leaves over the tin roof, hanging ragged over the edges.
func _leaf_roof() -> void:
	var h := floors * fh
	var along_u := w >= d
	var span := d if along_u else w
	var ln := w if along_u else d
	var rise := span * 0.5 * float(cfg.get("pitch", 0.46))
	var pt := func(a: float, b: float, hh: float) -> Vector3:
		return P(a, b, hh) if along_u else P(b, a, hh)
	var over := 0.80
	var slope := rise / (span * 0.5)
	var rows := 6
	for s in 2:
		var out := (pt.call(0, -1.0 if s == 0 else 1.0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)
		for q in rows:
			var t0 := lerpf(-over, span * 0.5, float(q) / rows)
			var t1 := lerpf(-over, span * 0.5, float(q + 1) / rows) + 0.20
			var n := roundi((ln + over * 2.0) / 0.36)
			for k in n:
				var a0 := lerpf(-over, ln + over, float(k) / n)
				var a1 := lerpf(-over, ln + over, float(k + 1) / n) + 0.06
				var g_ := vis.randf_range(0.74, 1.18)
				var c := Color(LEAVES.r * g_ * vis.randf_range(0.92, 1.0), LEAVES.g * g_, LEAVES.b * g_, LEAVES.a)
				if vis.randf() < 0.10:
					c = Color(0.42 * g_, 0.46 * g_, 0.20 * g_, LEAVES.a)      # a green one
				var low := t0 - vis.randf_range(0.0, 0.22)
				var b0 := low if s == 0 else span - low
				var b1 := t1 if s == 0 else span - t1
				var lift := 0.17 + vis.randf_range(0.0, 0.05)
				var p0 := pt.call(a0, b0, h + low * slope + lift + 0.05) as Vector3
				var p1 := pt.call(a1, b0, h + low * slope + lift + 0.05) as Vector3
				var top := h + minf(t1, span * 0.5) * slope + lift - 0.02
				shell.face(p0, p1, pt.call(a1, b1, top), pt.call(a0, b1, top), c, Vector3.UP)
				var dn := Vector3(0, -0.11, 0)
				shell.face(p0, p1, p1 + dn, p0 + dn, shade(c, 0.62), out)
				if q == 0:                                          # tips hanging down
					var m := (p0 + p1) * 0.5
					shell.tri(p0 + dn, p1 + dn, m + Vector3(0, -vis.randf_range(0.24, 0.44), 0), out, shade(c, 0.8))
	var ridge := shade(LEAVES, 0.72)
	shell.tube(pt.call(-over, span * 0.5, h + rise + 0.20), pt.call(ln + over, span * 0.5, h + rise + 0.20), 0.15, 0.15, 7, ridge, true, true)
	for q in 5:
		var a := lerpf(0.0, ln, q / 4.0)
		for s: float in [-1.0, 1.0]:
			shell.tube(pt.call(a, span * 0.5 + s * 0.12, h + rise + 0.44), pt.call(a, span * 0.5 - s * 0.80, h + rise - 0.80 * slope + 0.24), 0.04, 0.035, 5, POST, true, true)


# ================================================================ what the village keeps
func draw(nm_: String, r: Dictionary) -> void:
	match nm_:
		"round_table":                                             # a table with a cloth, stools round it, fruit on it
			var c: Color = BRIGHT[rng.randi() % 5]
			ic(0.95, 0.95, 0.0, 0.70, 0.07, 0.06, 8, POST)
			ic(0.95, 0.95, 0.70, 0.75, 0.62, 0.62, 18, POST)
			ic(0.95, 0.95, 0.58, 0.757, 0.645, 0.635, 18, Kit.CK(Kit.PLAIN, c))
			for q in 4:
				var a := q * PI * 0.5 + 0.6
				ic(0.95 + cos(a) * 0.86, 0.95 + sin(a) * 0.86, 0.0, 0.44, 0.13, 0.17, 9, shade(POST, 0.9))
				ic(0.95 + cos(a) * 0.86, 0.95 + sin(a) * 0.86, 0.44, 0.475, 0.18, 0.18, 9, Kit.CK(Kit.PLAIN, BRIGHT[(q + rng.randi()) % 5]))
			_fruit(0.95, 0.95, 0.757)
			ic(0.62, 0.80, 0.757, 0.85, 0.04, 0.045, 8, Kit.C(Kit.PLAIN, 0.86, 0.84, 0.76))
			ic(1.20, 1.18, 0.757, 0.85, 0.04, 0.045, 8, Kit.C(Kit.PLAIN, 0.86, 0.84, 0.76))
			isol(0.36, 0.36, 1.54, 1.54, 0.77, "wood", true)
			isol(0.02, 0.62, 0.36, 1.30, 0.46, "wood")
		"clay_stove":                                              # a clay hearth, two pots, wood under it
			ib(0, 0.05, 0, 1.5, 0.80, 0.72, CLAY)
			ib(-0.03, 0.02, 0.72, 1.53, 0.83, 0.79, shade(CLAY, 1.15), 0)
			for q in 2:
				ib(0.16 + q * 0.72, 0.795, 0.18, 0.60 + q * 0.72, 0.802, 0.50, Kit.C(Kit.PLAIN, 0.05, 0.04, 0.035))
				ib(0.22 + q * 0.72, 0.80, 0.20, 0.54 + q * 0.72, 0.806, 0.30, Kit.C(Kit.GLOW, 1.0, 0.36, 0.08))
				ic(0.38 + q * 0.72, 0.42, 0.79, 1.02, 0.17, 0.19, 12, Kit.C(Kit.METAL, 0.16, 0.16, 0.17) if q == 0 else Kit.C(Kit.METAL, 0.54, 0.30, 0.16))
				ic(0.38 + q * 0.72, 0.42, 1.02, 1.04, 0.20, 0.20, 12, Kit.C(Kit.METAL, 0.30, 0.30, 0.30))
			for q in 5:
				ib(0.2 + q * 0.2, 0.82, 0.0, 0.34 + q * 0.2, 1.02, 0.09, shade(POST, 0.75))
			isol(0, 0.02, 1.5, 0.83, 0.80, "stone", true)
		"dresser":                                                 # painted, with a row of plates
			var c := Kit.CK(Kit.PAINT, BRIGHT[rng.randi() % 7])
			ib(0, 0, 0, 1.1, 0.43, 0.88, c)
			ib(-0.02, 0, 0.88, 1.12, 0.46, 0.92, POST, 0)
			for q in 2:
				ib(0.05 + q * 0.52, 0.43, 0.10, 0.52 + q * 0.52, 0.44, 0.80, shade(c, 1.2), 0)
			ib(0.04, 0.0, 1.20, 1.06, 0.20, 1.23, POST, 0)
			ib(0.04, 0.0, 0.92, 0.07, 0.20, 1.52, POST)
			ib(1.03, 0.0, 0.92, 1.06, 0.20, 1.52, POST)
			for q in 4:
				var p := _at(0.20 + q * 0.235, 0.05, 1.34)
				var n := (_at(0.2, 1.0, 1.34) - _at(0.2, 0.0, 1.34)).normalized()
				inn.tube(p, p + n * 0.02, 0.10, 0.10, 12, Kit.CK(Kit.PLAIN, BRIGHT[(q * 2 + 5) % 7]), true, true)
			_fruit(0.55, 0.24, 0.92)
			isol(0, 0, 1.1, 0.46, 0.92, "wood", true)
		"basket_row":
			for q in 3:
				var b := 0.25 + q * 0.50
				ic(b, 0.26, 0.0, 0.30 + 0.06 * (q % 2), 0.17, 0.23, 11, STRAW_)
				ic(b, 0.26, 0.30 + 0.06 * (q % 2), 0.33 + 0.06 * (q % 2), 0.245, 0.245, 11, shade(STRAW_, 0.75))
				var fc: Color = [Color(0.96, 0.66, 0.12), Color(0.42, 0.62, 0.16), Color(0.86, 0.26, 0.12), Color(0.60, 0.40, 0.22)][(q + rng.randi()) % 4]
				for e in 8:
					inn.dome(_at(b + vis.randf_range(-0.13, 0.13), 0.26 + vis.randf_range(-0.13, 0.13), 0.33 + vis.randf_range(0.0, 0.07)), Vector3(0.055, 0.05, 0.055), 7, 4, Kit.CK(Kit.PLAIN, fc * vis.randf_range(0.8, 1.1)), -0.6)
			isol(0.02, 0.03, 1.48, 0.49, 0.36, "wood")
		"stool_pair":
			for q in 2:
				ic(0.27 + q * 0.55, 0.26, 0.0, 0.42, 0.15, 0.19, 9, shade(POST, 0.95))
				ic(0.27 + q * 0.55, 0.26, 0.42, 0.46, 0.20, 0.20, 9, Kit.CK(Kit.PAINT, BRIGHT[rng.randi() % 7]))
			isol(0.08, 0.06, 1.02, 0.46, 0.46, "wood")
		"quilt_bed":                                               # a low wooden bed with a patchwork quilt
			ib(0, 0, 0, 1.3, 0.05, 0.85, POST)
			ib(0, 0.05, 0.16, 1.3, 2.0, 0.32, shade(POST, 0.9))
			ib(0.04, 0.05, 0.32, 1.26, 1.96, 0.48, Kit.C(Kit.PLAIN, 0.88, 0.85, 0.76))
			for i in 5:
				for j in 5:
					ib(i * 0.26, 0.55 + j * 0.29, 0.34, i * 0.26 + 0.26, 0.55 + j * 0.29 + 0.29, 0.505, Kit.CK(Kit.PLAIN, BRIGHT[(i * 3 + j * 5 + id) % 7]))
			ib(0.25, 0.10, 0.48, 1.05, 0.44, 0.60, Kit.C(Kit.PLAIN, 0.94, 0.92, 0.86))
			isol(0, 0, 1.3, 2.0, 0.52)
		"hammock_in":                                              # between two posts, in bright stripes
			var c0: Color = BRIGHT[rng.randi() % 5]
			var c1: Color = BRIGHT[(rng.randi() % 4) + 3]
			for a: float in [0.10, 2.50]:
				ic(a, 0.45, 0.0, 1.55, 0.055, 0.045, 7, POST)
				ib(a - 0.22, 0.38, 0.0, a + 0.22, 0.52, 0.05, POST)
				var e := 1.30 + (a - 1.30) * 0.80
				inn.tube(_at(a, 0.45, 1.38), _at(e, 0.45, 0.96), 0.010, 0.010, 4, STRAW_, false, false)
			for q in 12:
				var t0 := q / 6.0 - 1.0
				var t1 := (q + 1) / 6.0 - 1.0
				var w0 := 0.34 * (1.0 - 0.45 * t0 * t0)
				var w1 := 0.34 * (1.0 - 0.45 * t1 * t1)
				var h0 := 0.48 + 0.48 * t0 * t0
				var h1 := 0.48 + 0.48 * t1 * t1
				for s: Vector3 in [Vector3.UP, Vector3.DOWN]:                # one sagging sheet, seen from both sides
					inn.face(_at(1.30 + t0 * 0.96, 0.45 - w0, h0), _at(1.30 + t1 * 0.96, 0.45 - w1, h1), _at(1.30 + t1 * 0.96, 0.45 + w1, h1), _at(1.30 + t0 * 0.96, 0.45 + w0, h0), Kit.CK(Kit.PLAIN, c0 if q % 2 == 0 else c1), s)
			isol(0.03, 0.12, 2.57, 0.78, 0.62, "sand")
		"drums3":
			for q in 3:
				var a: float = [0.32, 0.86, 1.30][q]
				var h: float = [0.92, 0.70, 0.55][q]
				var c := Kit.CK(Kit.PAINT, BRIGHT[(q * 2 + 1) % 7])
				ic(a, 0.42, 0.0, h * 0.55, 0.16, 0.21, 12, c)
				ic(a, 0.42, h * 0.55, h, 0.21, 0.24, 12, c)
				ic(a, 0.42, h, h + 0.015, 0.235, 0.235, 12, Kit.C(Kit.PLAIN, 0.86, 0.80, 0.66))
				ic(a, 0.42, h - 0.10, h - 0.06, 0.245, 0.245, 12, STRAW_)
			isol(0.08, 0.18, 1.52, 0.66, 0.72, "wood", true)
		"rods":
			for q in 6:
				var a := 0.12 + q * 0.19
				inn.tube(_at(a, 0.22, 0.0), _at(a + 0.05, 0.04, 2.2), 0.014, 0.006, 5, STRAW_, false, true)
			ib(0.0, 0.0, 1.25, 1.2, 0.07, 1.31, POST, 0)
			isol(0.0, 0.0, 1.2, 0.24, 1.3, "wood")
		"paddles":
			ib(0.0, 0.0, 1.45, 1.4, 0.06, 1.51, POST, 0)
			for q in 5:
				var a := 0.15 + q * 0.27
				ib(a - 0.018, 0.07, 0.55, a + 0.018, 0.105, 1.85, POST, 0)
				ib(a - 0.075, 0.07, 0.08, a + 0.075, 0.10, 0.62, Kit.CK(Kit.PAINT, BRIGHT[q % 7]), 0)
			isol(0.0, 0.0, 1.4, 0.14, 1.6, "wood")
		"fruit_bowls":                                             # a stand with everything that grows here
			ib(0, 0, 0.62, 1.7, 0.68, 0.68, BOARD, 0)
			for q in 4:
				ib(0.04 + (q % 2) * 1.54, 0.04 + (q / 2) * 0.52, 0, 0.12 + (q % 2) * 1.54, 0.12 + (q / 2) * 0.52, 0.62, POST, 3)
			for q in 3:
				_fruit(0.30 + q * 0.55, 0.34, 0.68, q)
			isol(0, 0, 1.7, 0.70, 0.70, "wood", true)
		_:
			super.draw(nm_, r)


func _fruit(a: float, b: float, h: float, what: int = -1) -> void:
	ic(a, b, h, h + 0.07, 0.10, 0.19, 12, CLAY)
	var k := what if what >= 0 else rng.randi() % 3
	for q in 9:
		var e := q * 2.4
		var rr := 0.10 * sqrt(q / 9.0)
		var p := _at(a + cos(e) * rr, b + sin(e) * rr, h + 0.10 + 0.05 * (1.0 - q / 9.0))
		match k:
			0: inn.dome(p, Vector3(0.05, 0.05, 0.05), 7, 5, Kit.C(Kit.PLAIN, 0.96, 0.60, 0.10), -1.2)
			1: inn.dome(p, Vector3(0.045, 0.06, 0.045), 7, 5, Kit.C(Kit.PLAIN, 0.86, 0.30, 0.16) if q % 2 else Kit.C(Kit.PLAIN, 0.92, 0.72, 0.18), -1.2)
			_: inn.tube(p - Vector3(0.07, 0, 0), p + Vector3(0.07, 0.02, 0), 0.022, 0.018, 6, Kit.C(Kit.PLAIN, 0.94, 0.80, 0.16), true, true)


## A canoe the way it's made here: out of one trunk, on trestles, half finished. Shavings on the floor.
func _canoe_on_trestles(ln: float = 6.0, rough: bool = false) -> void:
	var y0_ := 0.62
	for q in 2:
		var a := ln * (0.24 + q * 0.52)
		ib(a - 0.06, 0.15, y0_ - 0.08, a + 0.06, 1.30, y0_, POST, 0)
		for e in 2:
			ib(a - 0.05, 0.20 + e * 0.95, 0, a + 0.05, 0.30 + e * 0.95, y0_ - 0.08, POST, 3)
	var m := (_at(0.0, 0.72, y0_) + _at(ln, 0.72, y0_)) * 0.5
	var along := (_at(ln, 0.72, y0_) - _at(0.0, 0.72, y0_)).normalized()
	var wood := Kit.C(Kit.WOOD, 0.66, 0.46, 0.27)
	Rooms.hull(inn, Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.z)), m), ln, 0.95, 0.50, wood, shade(wood, 1.15) if not rough else shade(wood, 0.8), shade(wood, 1.2))
	for q in 60:
		var p := _at(vis.randf() * ln, vis.randf_range(-0.2, 1.7), 0.008)
		inn.obox(Transform3D(Basis(Vector3.UP, vis.randf() * TAU), p), Vector3(0.10, 0.006, 0.03), Kit.C(Kit.PLAIN, 0.80, 0.62, 0.40), 1)
	isol(0.15, 0.25, ln - 0.15, 1.20, y0_ + 0.45, "wood", true)
