extends "res://scripts/line/place_airfield_house.gd"
## The port's buildings and what stands in them. A plan row's "make" says which:
##   shed     corrugated iron with a tin roof (place_airfield_house.gd draws the skin)
##   office   a white harbour building with a flat roof you can stand on
##   box      an office, kitchen or bedroom made of shipping containers: "colours": [names], "big": letters over the roof's edge
##   ship     the deckhouse; bosun: the store under the ship's forecastle. "rooms": [m2 per floor] = the biggest a room gets there
## Roles of its own: see OURS.

const Paint := preload("res://scripts/line/place_port_look.gd")

const OURS := {
	"pilots": [["chart_table", 1], ["sofa", 1], ["shelf", 1], ["files", 1]],
	"radio_room2": [["radio", 2], ["switchboard", 1], ["desk", 1], ["files", 1], ["shelf", 1]],
	"front_desk": [["counter", 1], ["files", 2], ["bench", 1], ["plant", 1], ["cooler", 1]],
	"mail": [["rack", 2], ["sacks", 2], ["worktable", 1]],
	"charts": [["chart_table", 1], ["bookcase", 1], ["files", 1], ["globe", 1], ["desk", 1]],
	"canteen2": [["longtable", 3], ["table", 2], ["vending", 1], ["cooler", 1], ["plant", 1], ["cabinet", 1]],
	"boxkitchen": [["stove", 1], ["fridge", 2], ["worktable", 1], ["rack", 1], ["table", 1]],
	"mess2": [["longtable", 1], ["vending", 1], ["table", 1], ["bench", 1], ["cooler", 1], ["shelf", 1]],
	"boxworks": [["toolbench", 2], ["toolboard", 1], ["toolbox", 2], ["parts", 2], ["engine", 1], ["pallet", 1], ["trolley", 1]],
	"boatshed2": [["skiff", 2], ["oars", 2], ["rack", 2], ["worktable", 1], ["coil", 3], ["barrels", 1], ["lifebelts", 2]],
	"paints": [["paintpots", 3], ["worktable", 1], ["rack", 1], ["paintpots", 1]],
	"fire_garage": [["fire_engine", 1], ["hoses", 2], ["locker", 2], ["toolbox", 1], ["bench", 1]],
	"ropes": [["coil", 9], ["netrack", 2], ["buoys", 3], ["rack", 2], ["worktable", 1]],
	"tyres2": [["tyrepile", 6], ["toolbench", 1], ["toolbox", 1], ["parts", 1], ["tyres", 2]],
	"truckworks": [["yard_truck", 2], ["gantry", 1], ["toolbench", 2], ["parts", 4], ["tyrepile", 2], ["toolbox", 2], ["drums", 1], ["locker", 1], ["engine", 1]],
	"customs2": [["crates", 12], ["pallet", 16], ["rack", 3], ["scales", 1], ["desk", 2], ["files", 3], ["sacks", 3], ["statue", 1], ["trolley", 2], ["barrels", 2]],
	"club": [["bar", 1], ["table", 4], ["jukebox", 1], ["sofa", 2], ["plant", 1]],
	"games": [["foosball", 1], ["sofa", 1], ["shelf", 1], ["table", 1], ["plant", 1]],
	"cabin": [["bed", 1], ["bed", 1], ["wardrobe", 1], ["desk", 1], ["chest", 1]],
	"laundry": [["washer", 3], ["bench", 1], ["rack", 1], ["washer", 1]],
	"engine_control": [["engine_panel", 2], ["switchboard", 2], ["desk", 1], ["parts", 1], ["toolbox", 1]],
	"admiral": [["safe", 1], ["big_desk", 1], ["sofa", 1], ["bookcase", 2], ["globe", 1], ["shipmodel", 1], ["cabinet", 1], ["plant", 1], ["wardrobe", 1]],
	"bridge": [["helm", 1], ["bridge_desk", 2], ["chart_table", 1], ["files", 1]],
	"bosun": [["coil", 3], ["paintpots", 2], ["rack", 2], ["toolboard", 1], ["buoys", 1], ["crates", 1]],
}
const OUR_SIZE := {
	"chart_table": [2.0, 1.3, "mid"], "plant": [0.6, 0.6, "wall"], "cooler": [0.42, 0.42, "wall"], "globe": [0.7, 0.7, "wall"], "vending": [1.0, 0.75, "wall"], "fridge": [0.8, 0.7, "wall"],
	"skiff": [1.7, 4.4, "mid"], "oars": [1.8, 0.3, "wall"], "coil": [1.0, 1.0, "wall"], "lifebelts": [1.6, 0.18, "wall"], "paintpots": [1.6, 0.5, "wall"], "fire_engine": [2.4, 6.4, "mid"], "hoses": [1.6, 0.4, "wall"],
	"buoys": [1.2, 1.0, "wall"], "tyrepile": [1.1, 1.1, "mid"], "yard_truck": [2.5, 5.4, "mid"], "scales": [1.4, 1.2, "mid"], "statue": [1.3, 1.3, "mid"], "jukebox": [0.95, 0.6, "wall"], "foosball": [1.5, 1.5, "mid"],
	"washer": [0.75, 0.7, "wall"], "engine_panel": [2.4, 0.7, "wall"], "big_desk": [2.4, 1.9, "mid"], "shipmodel": [1.6, 0.5, "wall"], "helm": [1.5, 1.5, "mid"], "bridge_desk": [2.8, 0.8, "mid"],
}
const PAINTS := {
	"red": Color(0.66, 0.10, 0.07), "orange": Color(0.88, 0.36, 0.05), "yellow": Color(0.90, 0.66, 0.08), "green": Color(0.10, 0.42, 0.22), "blue": Color(0.05, 0.24, 0.55), "sky": Color(0.20, 0.55, 0.76),
	"white": Color(0.86, 0.86, 0.82), "pink": Color(0.85, 0.32, 0.46), "teal": Color(0.05, 0.46, 0.46), "grey": Color(0.44, 0.47, 0.49),
}
const WOODEN := Color(0.44, 0.31, 0.20, 2 / 255.0)
const BRASS := Color(0.70, 0.54, 0.20, 7 / 255.0)
const PALE := Color(0.84, 0.84, 0.80, 16 / 255.0)

var make_ := ""


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	make_ = str(cfg.get("make", ""))


func _plan_rooms(k: int) -> Array:
	if cfg.has("rooms"):
		cfg["room"] = float((cfg["rooms"] as Array)[mini(k, (cfg["rooms"] as Array).size() - 1)])
		if k == 0:
			cfg["room0"] = cfg["room"]
	return super._plan_rooms(k)


## The Admiral has a carpet.
func _floor_col(k: int, r: Dictionary) -> Color:
	if nm == "Deckhouse" and k == floors - 1 and int(r["i"]) == 1:
		return Kit.C(Kit.PLAIN, 0.46, 0.10, 0.09)
	return super._floor_col(k, r)


func make() -> void:
	super.make()
	if cfg.has("big"):
		_big_letters(str(cfg["big"]))


func _own_furniture() -> void:
	super._own_furniture()
	var rooms_mesh := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			var role := str(r.get("role", ""))
			if role == "fire_garage":                                  # it stands in front of the gate, nose out
				if place_at(0, w * 0.5 - 1.2, d - T - 7.6, 2.4, 6.4, 0):
					_mine("fire_engine", r)
			elif role == "bridge":
				if place_at(k, float(r["u0"]) + (float(r["u1"]) - float(r["u0"])) * 0.5 - 0.75, d - T - 3.4, 1.5, 1.5, 0):
					_mine("helm", r)
				for u: float in [0.18, 0.82]:
					if place_at(k, lerpf(r["u0"], r["u1"], u) - 1.4, d - T - 2.6, 2.8, 0.8, 0):
						_mine("bridge_desk", r)
			for e: Array in OURS.get(role, []):
				if role == "bridge" and str(e[0]) in ["helm", "bridge_desk"] or role == "fire_garage" and str(e[0]) == "fire_engine":
					continue
				put(r, str(e[0]), int(e[1]))
			inn.lit = null
	inn = rooms_mesh


func put(r: Dictionary, piece: String, n: int) -> int:
	if not OUR_SIZE.has(piece):
		if OWN_SIZE.has(piece) or Rooms.SIZE.has(piece):
			if OWN_SIZE.has(piece):
				return super.put(r, piece, n)
			var got := 0
			for q in n:
				var z: Array = Rooms.SIZE[piece]
				if place(r, z[0], z[1], z[2]):
					Rooms._draw(self, piece, r)
					got += 1
			return got
		return 0
	var s: Array = OUR_SIZE[piece]
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			_mine(piece, r)
			done += 1
	return done


# ================================================================ container walls
func _panel(k: int, f: Dictionary, a0: float, a1: float, op: Dictionary, th: float, col: Color, ra: Dictionary, rb: Dictionary, side: String) -> void:
	super._panel(k, f, a0, a1, op, th, col, ra, rb, side)
	if side == "" or make_ != "box":
		return
	var p: Dictionary = panels[-1]
	var hole := []
	if not op.is_empty():
		var top := float(p["h0"]) + minf(float(OPEN[op["kind"]][2]), fh - 0.4)
		hole = [float(op["at"]) - float(op["w"]) * 0.5, float(op["at"]) + float(op["w"]) * 0.5, float(p["h0"]) + float(OPEN[op["kind"]][1]), top]
	var ln := w if side in ["S", "N"] else d
	var n := 1 if side in ["S", "N"] else roundi(d / 2.44)
	for q in n:
		var m0 := maxf(ln * q / n, 0.0 if a0 < 0.4 else a0)
		var m1 := minf(ln * (q + 1) / n, ln if a1 > ln - 0.4 else a1)
		if m1 - m0 > 0.05:
			var j := q if n > 1 else (0 if side == "S" else roundi(d / 2.44) - 1)
			_ribs(shell, f, m0, m1, p["h0"], p["top"], hole, _box_col(k, j))
	p["ranges"][0][2] = shell.i.size() - int(p["ranges"][0][1])


## The colour of the box that lies `j`th from the south on floor k.
func _box_col(k: int, j: int) -> Color:
	var list: Array = cfg.get("colours", ["blue"])
	return Kit.CK(Kit.PLAIN, PAINTS[list[(k * 2 + j) % list.size()]])


## Pressed ribs: flat, in, flat, out.
func _ribs(m: Kit.Geo, f: Dictionary, a0: float, a1: float, h0: float, h1: float, hole: Array, col: Color) -> void:
	var xs := [a0, a1]
	var x := floorf(a0 / 0.28) * 0.28
	while x < a1:
		for o_: float in [0.0, 0.10, 0.14, 0.24]:
			if x + o_ > a0 and x + o_ < a1:
				xs.append(x + o_)
		x += 0.28
	if hole:
		xs.append_array([hole[0], hole[1]])
	var xl := Ground._lines(xs, a0, a1)
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	var deep := func(a: float) -> float:
		var t := fposmod(a + 0.0005, 0.28)
		if t < 0.10:
			return 0.040
		if t < 0.14:
			return lerpf(0.040, 0.010, (t - 0.10) / 0.04)
		return 0.010 if t < 0.24 else lerpf(0.010, 0.040, (t - 0.24) / 0.04)
	var flip := Vector3.UP.cross(N).dot(A) < 0.0
	for k in xl.size() - 1:
		var p := xl[k]
		var q := xl[k + 1]
		var dp: float = deep.call(p)
		var dq: float = deep.call(q - 0.001)
		var n := (N - A * signf(roundf((dq - dp) * 100.0)) * 0.75).normalized()
		var spans := [[h0, h1]]
		if hole and (p + q) * 0.5 > float(hole[0]) and (p + q) * 0.5 < float(hole[1]):
			spans = [[h0, hole[2]], [hole[3], h1]]
		for s: Array in spans:
			if float(s[1]) - float(s[0]) < 0.02:
				continue
			var tl := fp(f, p, s[1], -dp)
			var tr := fp(f, q, s[1], -dq)
			var br := fp(f, q, s[0], -dq)
			var bl := fp(f, p, s[0], -dp)
			if flip:
				m.quad(tr, tl, bl, br, n, col)
			else:
				m.quad(tl, tr, br, bl, n, col)


## The boxes' frames: posts, rails and cast corners.
func _frames() -> void:
	var nb := roundi(d / 2.44)
	for k in floors:
		var h0 := k * fh
		var h1 := h0 + fh
		for side: String in ["S", "N", "W", "E"]:
			var f := _frame(side)
			var ln := w if side in ["S", "N"] else d
			var n := 1 if side in ["S", "N"] else nb
			var holes := []
			for e: Dictionary in openings[k]:
				if e["side"] == side and float(OPEN[e["kind"]][1]) < 0.1:
					holes.append([float(e["at"]) - float(e["w"]) * 0.5, float(e["at"]) + float(e["w"]) * 0.5])
			for q in n:
				var c := _box_col(k, q if n > 1 else (0 if side == "S" else nb - 1))
				var a0 := ln * q / n
				var a1 := ln * (q + 1) / n
				for a: float in [a0, a1 - 0.13]:
					if not holes.any(func(z: Array) -> bool: return a + 0.13 > float(z[0]) and a < float(z[1])):
						fbox(shell, f, a, a + 0.13, h0, h1, -0.062, 0.0, c, 3)
						for hh: float in [h0, h1 - 0.14]:
							fbox(det, f, a - 0.01, a + 0.16, hh, hh + 0.14, -0.078, 0.0, Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, c.a))
				fbox(shell, f, a0, a1, h1 - 0.12, h1, -0.062, 0.0, c)
				var cuts := [a0]
				for z: Array in holes:
					cuts.append_array([clampf(z[0], a0, a1), clampf(z[1], a0, a1)])
				cuts.append(a1)
				for z in range(0, cuts.size(), 2):
					if float(cuts[z + 1]) - float(cuts[z]) > 0.05:
						fbox(shell, f, cuts[z], cuts[z + 1], h0, h0 + 0.15, -0.062, 0.0, c)


func _front() -> void:
	super._front()
	if make_ == "box":
		_frames()


## Letters over the roof's edge, on the street side and the back: you can read them from the cranes.
func _big_letters(txt: String) -> void:
	var h := floors * fh + (1.0 if roof else 0.0)
	var size := 0.95
	var wd := Paint.width(txt, size, 1.15) + 0.5
	for side: String in ["S", "N"]:
		var f := _frame(side)
		var c := w * 0.5
		fbox(shell, f, c - wd * 0.5, c + wd * 0.5, h + 0.02, h + size + 0.34, 0.02, 0.10, Kit.C(Kit.PLAIN, 0.93, 0.92, 0.88))
		for s: float in [-0.42, 0.42]:
			fbox(det, f, c + wd * s - 0.04, c + wd * s + 0.04, h - 0.4, h + 0.1, 0.05, 0.12, DARK)
		Paint.text(shell, Paint.on_wall(fp(f, c, h + size * 0.5 + 0.18, 0.005), f["N"]), txt, size, Kit.CK(Kit.PLAIN, PAINTS[(cfg["colours"] as Array)[0]] * (0.9 if str(cfg["colours"][0]) != "white" else 0.2)), 1.15)


## Two doors to the stairs on every floor.
func _hall_doors(k: int, col: int, hl: int) -> Array:
	return range(nv) if make_ == "box" else super._hall_doors(k, col, hl)


# ================================================================ roofs, stairs
## A box is only 2.75 m high: the hole over its stairs begins sooner, or people bump their heads.
func _hole(k: int) -> Rect2:
	var r := super._hole(k)
	if make_ != "box" or r.size.x <= 0.0:
		return r
	return Rect2(r.position.x, VS + 0.42, SW, run - 0.42)


func _stairs(k: int) -> void:
	super._stairs(k)
	if make_ == "box" and k + 1 < floors:                             # the railing upstairs goes as far as the hole does
		var b0 := su1 if stairs_west else su0 - 0.09
		var h := (k + 1) * fh
		inn.lit = rooms[k + 1][0]["light"]
		_ibox(b0, VS + 0.42, h, b0 + 0.09, VS + 0.9, h + 0.92, Kit.C(Kit.PLAIN, 0.72, 0.69, 0.63), 1)
		inn.lit = null
		sol.box(o.x + b0, z0 + h, o.z - VS - 0.9, o.x + b0 + 0.09, z0 + h + 0.95, o.z - VS - 0.42, "concrete")
		if k + 1 < flights:                                              # the way on goes through the rooms (a ring of stairs muddles the walking map)
			var r: Dictionary = rooms[k + 1][0]
			var u0 := float(r["u0"]) if not stairs_west else b0
			var u1 := b0 + 0.05 if not stairs_west else float(r["u1"])
			inn.lit = r["light"]
			_ibox(u0, VS + 2.2, h, u1, VS + 2.32, h + fh - SLAB, _room_wall(r), 3)
			inn.lit = null
			sol.box(o.x + u0, z0 + h, o.z - VS - 2.32, o.x + u1, z0 + h + fh - SLAB, o.z - VS - 2.2, "metal")


## The hut on the roof where the stairs come out: a yellow steel one, over the whole hole.
func _stair_hut(h: float) -> void:
	if make_ != "box":
		super._stair_hut(h)
		return
	var col := Kit.CK(Kit.PLAIN, PAINTS["yellow"])
	var v0 := VS + 0.30
	var v1 := VS + run + 0.06
	var hh := h + 2.36
	var th := 0.12
	var a0 := su0 - th if hall > 0 or not stairs_west else 0.0
	var a1 := su1 + th if stairs_west or hall < nu - 1 else w
	if not stairs_west:
		a1 = w
	for e: Array in [[a0, v0 - th, su0, v1], [su1, v0 - th, a1, v1], [su0, v0 - th, su1, v0]]:
		shell.box(o.x + e[0], z0 + h, o.z - float(e[3]), o.x + e[2], z0 + hh, o.z - float(e[1]), col, 3)
		sol.box(o.x + e[0], z0 + h, o.z - float(e[3]), o.x + e[2], z0 + hh, o.z - float(e[1]), "metal")
	shell.box(o.x + a0 - 0.08, z0 + hh, o.z - v1 - 0.12, o.x + a1 + 0.08, z0 + hh + 0.12, o.z - v0 + th + 0.08, Kit.C(Kit.PLAIN, 0.86, 0.85, 0.80))
	sol.box(o.x + a0 - 0.08, z0 + hh, o.z - v1 - 0.12, o.x + a1 + 0.08, z0 + hh + 0.12, o.z - v0 + th + 0.08, "metal")
	inn.day = Vector2(0.5, 0.0)
	inn.quad(P(su0, v0, hh), P(su1, v0, hh), P(su1, v1, hh), P(su0, v1, hh), Vector3.DOWN, Kit.C(Kit.PLAIN, 0.68, 0.65, 0.59))
	inn.day = Vector2(1.0, 0.0)
	keep[floors].append(Rect2(a0 - 0.1, v0 - 0.3, a1 - a0 + 0.2, v1 - v0 + 2.2))


func _gable_roof() -> void:
	if make_ != "box":
		super._gable_roof()
		return
	_slab(floors)
	var c := _box_col(floors - 1, 0)
	_sheet(shell, 0.0, 0.0, w, d, floors * fh + 0.004, true, Rect2(), Color(c.r, c.g, c.b, Kit.METAL / 255.0), 40.0)
	for q in 10:                                                     # low ribs across the roof
		_flatbox(shell, w * (q + 0.5) / 10.0 - 0.05, 0.1, w * (q + 0.5) / 10.0 + 0.05, d - 0.1, floors * fh, floors * fh + 0.03, c)
	for e: Array in [[2.2, 1.4], [8.8, 3.1]]:                         # air conditioners
		_flatbox(shell, e[0], e[1], e[0] + 1.1, e[1] + 0.9, floors * fh, floors * fh + 0.75, Kit.C(Kit.PLAIN, 0.78, 0.78, 0.74))
		shell.tube(P(e[0] + 0.55, e[1] + 0.45, floors * fh + 0.75), P(e[0] + 0.55, e[1] + 0.45, floors * fh + 0.80), 0.34, 0.34, 14, DARK)
	sol.box(o.x, z0 + floors * fh - 0.05, o.z - d, o.x + w, z0 + floors * fh, o.z, "metal")


func _flatbox(m: Kit.Geo, u0: float, v0: float, u1: float, v1: float, h0: float, h1: float, col: Color) -> void:
	m.box(o.x + u0, z0 + h0, o.z - v1, o.x + u1, z0 + h1, o.z - v0, col, 1)


## The deckhouse's top deck: a mast with radars, lamps and flags. (Its funnel stands behind it: place_port_ship.gd.)
func _flat_roof() -> void:
	super._flat_roof()
	var h := floors * fh
	if nm == "Deckhouse":
		var m := P(9.6, 8.6, h)
		var c := Kit.C(Kit.PLAIN, 0.88, 0.52, 0.08)
		shell.tube(m, m + Vector3(0, 7.5, 0), 0.26, 0.15, 10, c)
		for e: Array in [[3.0, 2.2], [5.0, 1.6], [6.6, 1.1]]:
			shell.tube(m + Vector3(-float(e[1]), e[0], 0), m + Vector3(e[1], e[0], 0), 0.06, 0.06, 6, c, true, true)
		for e: Array in [[3.35, 2.6], [5.3, 1.7]]:
			shell.obox(Transform3D(Basis(Vector3.UP, 0.7 * float(e[1])), m + Vector3(0, e[0], 0.55)), Vector3(e[1], 0.22, 0.24), PALE, 0)
			shell.tube(m + Vector3(0, float(e[0]) - 0.3, 0.55), m + Vector3(0, float(e[0]) - 0.1, 0.55), 0.16, 0.16, 8, DARK)
		sol.box(m.x - 0.26, m.y, m.z - 0.26, m.x + 0.26, m.y + 7.0, m.z + 0.26, "metal")
		for q in 3:
			shell.dome(P(13.2, 3.0 + q * 3.2, h + 0.55), Vector3(0.62, 0.7, 0.62), 12, 6, PALE, -0.9)
			sol.box(o.x + 12.8, z0 + h, o.z - 3.4 - q * 3.2, o.x + 13.6, z0 + h + 1.1, o.z - 2.6 - q * 3.2, "metal")


# ================================================================ things indoors
func draw(piece: String, r: Dictionary) -> void:
	if OUR_SIZE.has(piece):
		_mine(piece, r)
	else:
		super.draw(piece, r)


func _wheel(p: Vector3, axis: Vector3, r: float, wd: float) -> void:
	inn.tube(p - axis * wd * 0.5, p + axis * wd * 0.5, r, r, 14, RUBBER, true, true)
	inn.tube(p - axis * (wd * 0.5 + 0.01), p + axis * (wd * 0.5 + 0.01), r * 0.5, r * 0.5, 10, PALE, true, true)


func _across() -> Vector3:                                               # along the piece's own a, in the world
	return (_at(1, 0, 0) - _at(0, 0, 0)).normalized()


func _mine(piece: String, _r: Dictionary) -> void:
	match piece:
		"chart_table":
			ib(0.05, 0.05, 0.78, 1.95, 1.25, 0.86, WOODEN, 0)
			ib(0.12, 0.12, 0, 1.88, 1.18, 0.78, Kit.C(Kit.WOOD, 0.34, 0.24, 0.15))
			ib(0.15, 0.14, 0.86, 1.60, 1.12, 0.866, Kit.C(Kit.PLAIN, 0.70, 0.80, 0.82))
			ib(0.55, 0.40, 0.866, 1.10, 0.86, 0.870, Kit.C(Kit.PLAIN, 0.86, 0.80, 0.58))
			ib(1.02, 0.18, 0.866, 1.40, 0.46, 0.871, Kit.C(Kit.PLAIN, 0.62, 0.74, 0.48))
			ib(1.66, 0.2, 0.86, 1.84, 0.7, 0.92, Kit.C(Kit.PLAIN, 0.72, 0.16, 0.10))
			isol(0.05, 0.05, 1.95, 1.25, 0.88, "wood", true)
		"plant":
			ic(0.3, 0.3, 0.0, 0.42, 0.19, 0.25, 10, Kit.C(Kit.PLAIN, 0.78, 0.38, 0.20))
			for q in 34:
				var a := vis.randf() * TAU
				var e := vis.randf() * 0.34
				leaf(inn, vis, _at(0.3 + cos(a) * e, 0.3 + sin(a) * e, 0.5 + vis.randf() * 0.75), vis.randf_range(0.09, 0.17), Color(0.10, 0.36, 0.12))
			isol(0.08, 0.08, 0.52, 0.52, 0.5)
		"cooler":
			ib(0.02, 0.02, 0, 0.40, 0.38, 0.92, PALE)
			ic(0.21, 0.2, 0.92, 1.30, 0.15, 0.15, 12, Kit.C(Kit.PLAIN, 0.34, 0.62, 0.80))
			isol(0, 0, 0.42, 0.4, 1.3)
		"globe":
			ic(0.35, 0.35, 0, 0.5, 0.20, 0.07, 10, WOODEN)
			inn.dome(_at(0.35, 0.35, 0.82), Vector3(0.31, 0.31, 0.31), 16, 9, Kit.C(Kit.PLAIN, 0.12, 0.40, 0.62), -PI * 0.5)
			for e: Array in [[0.4, 0.3, 0.17], [-0.5, 0.0, 0.14], [2.0, -0.2, 0.18], [3.2, 0.4, 0.13]]:
				inn.dome(_at(0.35, 0.35, 0.82) + Vector3(cos(e[0]) * 0.19, float(e[1]) * 0.3, sin(e[0]) * 0.19), Vector3(e[2], e[2], e[2]), 8, 5, Kit.C(Kit.PLAIN, 0.36, 0.56, 0.22), -PI * 0.5)
			isol(0.1, 0.1, 0.6, 0.6, 1.1)
		"vending":
			var c: Color = [Color(0.72, 0.10, 0.08), Color(0.08, 0.30, 0.62), Color(0.10, 0.44, 0.30)][rng.randi() % 3]
			ib(0, 0, 0, 1.0, 0.70, 1.86, Kit.CK(Kit.PLAIN, c))
			ib(0.08, 0.70, 0.62, 0.70, 0.71, 1.70, Kit.C(Kit.PLAIN, 0.10, 0.12, 0.14), 0)
			for q in 4:
				for e in 4:
					ib(0.12 + e * 0.14, 0.71, 0.70 + q * 0.25, 0.22 + e * 0.14, 0.72, 0.88 + q * 0.25, Kit.CK(Kit.PLAIN, [Color(0.95, 0.66, 0.10), Color(0.90, 0.24, 0.16), Color(0.30, 0.70, 0.36), Color(0.90, 0.88, 0.80)][(q + e) % 4]), 0)
			ib(0.76, 0.70, 1.0, 0.92, 0.72, 1.36, Kit.C(Kit.GLOW, 0.5, 0.8, 0.9), 0)
			isol(0, 0, 1.0, 0.72, 1.86, "metal", true)
		"fridge":
			ib(0, 0, 0, 0.78, 0.66, 1.80, PALE)
			ib(0.02, 0.66, 1.16, 0.76, 0.68, 1.17, DARK, 0)
			for hh: float in [0.75, 1.30]:
				ib(0.08, 0.66, hh, 0.12, 0.70, hh + 0.3, STEEL, 0)
			for q in 4:
				ib(0.25 + q * 0.12, 0.66, 1.3 + (q % 2) * 0.16, 0.33 + q * 0.12, 0.668, 1.39 + (q % 2) * 0.16, Kit.CK(Kit.PLAIN, [Color(0.9, 0.7, 0.1), Color(0.8, 0.2, 0.2), Color(0.2, 0.5, 0.8), Color(0.3, 0.7, 0.3)][q]), 0)
			isol(0, 0, 0.8, 0.68, 1.8, "metal", true)
		"skiff":
			var a := _at(0.85, 2.2, 0.62)
			var fwd := (_at(0.85, 4.4, 0) - _at(0.85, 0, 0)).normalized()
			var hc: Color = [Color(0.80, 0.22, 0.12), Color(0.12, 0.44, 0.62), Color(0.90, 0.66, 0.12)][rng.randi() % 3]
			Rooms.hull(inn, Transform3D(Basis(Vector3.UP.cross(-fwd), Vector3.UP, -fwd), a), 4.2, 1.55, 0.72, Kit.CK(Kit.PAINT, hc), Kit.C(Kit.BOARDS, 0.56, 0.42, 0.26), Kit.C(Kit.PAINT, 0.86, 0.84, 0.76))
			for b: float in [1.1, 3.2]:
				ib(0.2, b - 0.06, 0, 1.5, b + 0.06, 0.66, WOODEN)
			isol(0.1, 0.1, 1.6, 4.3, 1.30, "wood", true)
		"oars":
			for q in 6:
				var p := _at(0.15 + q * 0.29, 0.22, 0.0)
				var t := _at(0.15 + q * 0.29, 0.05, 2.1)
				inn.tube(p, t, 0.03, 0.03, 6, WOODEN)
				ib(0.08 + q * 0.29, 0.02, 1.75, 0.22 + q * 0.29, 0.06, 2.3, Kit.CK(Kit.PAINT, [Color(0.8, 0.2, 0.1), Color(0.9, 0.88, 0.8), Color(0.1, 0.4, 0.6)][q % 3]), 0)
			isol(0, 0, 1.8, 0.28, 2.1)
		"coil":
			var rc: Color = [Color(0.72, 0.60, 0.38), Color(0.20, 0.46, 0.62), Color(0.80, 0.36, 0.12), Color(0.80, 0.78, 0.70)][rng.randi() % 4]
			for q in 5:
				var rr := 0.45 - (q % 2) * 0.03
				inn.tube(_at(0.5, 0.5, q * 0.11), _at(0.5, 0.5, q * 0.11 + 0.10), rr, rr, 14, Kit.CK(Kit.BURLAP, rc * (0.9 + 0.1 * (q % 2))), false, true)
			inn.tube(_at(0.5, 0.5, 0.551), _at(0.5, 0.5, 0.556), 0.2, 0.2, 12, DARK)
			isol(0.08, 0.08, 0.92, 0.92, 0.56, "sand")
		"lifebelts":
			for q in 3:
				var c := _at(0.28 + q * 0.52, 0.06, 1.5)
				var al := _across()
				for e in 10:
					var g0 := e * TAU / 10.0
					var g1 := (e + 1) * TAU / 10.0
					inn.tube(c + (al * cos(g0) + Vector3.UP * sin(g0)) * 0.2, c + (al * cos(g1) + Vector3.UP * sin(g1)) * 0.2, 0.05, 0.05, 6, Kit.C(Kit.PLAIN, 0.92, 0.36, 0.08) if e % 5 < 3 else PALE, false, false)
		"paintpots":
			for s in 3:
				ib(0, 0, 0.1 + s * 0.6, 1.6, 0.46, 0.14 + s * 0.6, STEEL, 0)
				for q in 6:
					if rng.randf() < 0.86:
						var c: Color = (PAINTS.values() as Array)[rng.randi() % PAINTS.size()]
						ic(0.16 + q * 0.255, 0.24, 0.14 + s * 0.6, 0.36 + s * 0.6, 0.10, 0.10, 10, PALE)
						ic(0.16 + q * 0.255, 0.24, 0.36 + s * 0.6, 0.38 + s * 0.6, 0.105, 0.105, 10, Kit.CK(Kit.PLAIN, c))
						ib(0.08 + q * 0.255, 0.335, 0.18 + s * 0.6, 0.24 + q * 0.255, 0.342, 0.31 + s * 0.6, Kit.CK(Kit.PLAIN, c), 0)
			for q in 2:
				ib(q * 1.56, 0, 0, q * 1.56 + 0.04, 0.46, 1.9, STEEL, 3)
			isol(0, 0, 1.6, 0.48, 1.85, "metal", true)
		"hoses":
			for q in 3:
				var c := _at(0.28 + q * 0.52, 0.14, 1.35)
				var ax := (_at(0, 1, 0) - _at(0, 0, 0)).normalized()
				inn.tube(c - ax * 0.10, c + ax * 0.10, 0.24, 0.24, 14, Kit.C(Kit.BURLAP, 0.80, 0.24, 0.10), true, true)
				inn.tube(c - ax * 0.12, c + ax * 0.12, 0.08, 0.08, 8, BRASS, true, true)
			ib(0, 0, 0.95, 1.6, 0.05, 1.75, Kit.C(Kit.PLAIN, 0.72, 0.10, 0.07), 0)
		"buoys":
			for q in 4:
				inn.dome(_at(0.3 + (q % 2) * 0.58, 0.28 + (q / 2) * 0.46, 0.26), Vector3(0.26, 0.28, 0.26), 12, 7, Kit.CK(Kit.PLAIN, [Color(0.92, 0.36, 0.06), Color(0.94, 0.74, 0.08), Color(0.86, 0.14, 0.12), Color(0.90, 0.88, 0.82)][q]), -PI * 0.5)
			isol(0.05, 0.05, 1.15, 0.95, 0.52)
		"tyrepile":
			for q in 4:
				inn.tube(_at(0.55, 0.55, q * 0.27), _at(0.55, 0.55, q * 0.27 + 0.25), 0.50, 0.50, 16, RUBBER, false, true)
				inn.tube(_at(0.55, 0.55, q * 0.27 + 0.251), _at(0.55, 0.55, q * 0.27 + 0.255), 0.27, 0.27, 12, DARK)
			isol(0.1, 0.1, 1.0, 1.0, 1.08, "metal", true)
		"yard_truck":
			var c := Kit.CK(Kit.PLAIN, [Color(0.92, 0.62, 0.06), Color(0.10, 0.44, 0.62)][rng.randi() % 2])
			ib(0.3, 0.2, 0.55, 2.2, 5.2, 0.85, DARK, 0)
			ib(0.25, 3.5, 0.75, 1.45, 5.1, 2.75, c, 0)
			ib(0.24, 4.0, 1.75, 1.46, 5.11, 2.50, Kit.C(Kit.PLAIN, 0.08, 0.12, 0.15), 0)
			ib(1.55, 3.7, 0.75, 2.25, 5.1, 1.5, c, 0)
			for a: float in [0.30, 2.20]:
				for b: float in [1.1, 4.4]:
					_wheel(_at(a, b, 0.5), _across(), 0.5, 0.34)
			isol(0.1, 0.1, 2.4, 5.3, 1.5, "metal", true)
			isol(0.25, 3.5, 1.45, 5.1, 2.75, "metal")
		"fire_engine":
			var red := Kit.C(Kit.PLAIN, 0.80, 0.07, 0.04)
			ib(0.05, 0.1, 0.45, 2.35, 6.3, 0.75, DARK, 0)
			ib(0.05, 0.1, 0.75, 2.35, 4.4, 2.35, red, 0)
			ib(0.05, 4.5, 0.75, 2.35, 6.3, 2.55, red, 0)
			ib(0.03, 0.09, 1.30, 2.37, 4.41, 1.44, PALE, 0)
			ib(0.15, 6.30, 1.55, 2.25, 6.31, 2.30, Kit.C(Kit.PLAIN, 0.10, 0.15, 0.18), 0)
			for a: float in [0.04, 2.355]:
				ib(a, 5.0, 1.60, a + 0.01, 6.0, 2.30, Kit.C(Kit.PLAIN, 0.10, 0.15, 0.18), 0)
				for q in 3:
					ib(a, 0.4 + q * 1.3, 0.85, a + 0.01, 1.5 + q * 1.3, 1.26, STEEL, 0)
			for a: float in [0.55, 1.45]:                                 # the ladder and the blue lamps
				ib(a, 0.2, 2.45, a + 0.07, 5.8, 2.53, PALE, 0)
			for q in 12:
				ib(0.6, 0.4 + q * 0.45, 2.46, 1.46, 0.45 + q * 0.45, 2.51, PALE, 0)
			for a: float in [0.4, 1.7]:
				ib(a, 5.9, 2.55, a + 0.35, 6.1, 2.72, Kit.C(Kit.GLOW, 0.10, 0.30, 0.95), 0)
				ib(a - 0.1, 6.3, 0.85, a + 0.3, 6.32, 1.05, Kit.C(Kit.PLAIN, 0.95, 0.92, 0.80), 0)
			for a: float in [0.22, 2.18]:
				for b: float in [1.2, 5.2]:
					_wheel(_at(a, b, 0.48), _across(), 0.48, 0.32)
			isol(0.05, 0.1, 2.35, 6.3, 2.5, "metal", true)
		"scales":
			ib(0, 0, 0, 1.4, 1.2, 0.10, STEEL)
			ib(0.6, 0.02, 0.1, 0.8, 0.12, 1.4, STEEL)
			ic(0.7, 0.1, 1.4, 1.42, 0.2, 0.2, 12, DARK)
			ib(0.3, 0.35, 0.10, 1.1, 1.05, 0.75, PINE_)
			isol(0, 0, 1.4, 1.2, 0.8, "metal", true)
		"statue":                                                       # somebody ordered a two-metre golden duck
			ib(0.1, 0.1, 0, 1.2, 1.2, 0.35, PINE_)
			var g := Kit.C(Kit.PLAIN, 0.94, 0.70, 0.08)
			inn.dome(_at(0.65, 0.60, 0.85), Vector3(0.52, 0.48, 0.52), 14, 8, g, -PI * 0.5)
			inn.dome(_at(0.65, 0.82, 1.55), Vector3(0.33, 0.33, 0.33), 14, 8, g, -PI * 0.5)
			inn.dome(_at(0.65, 1.17, 1.48), Vector3(0.15, 0.07, 0.17), 10, 5, Kit.C(Kit.PLAIN, 0.92, 0.36, 0.06), -PI * 0.5)
			for a: float in [0.50, 0.80]:
				inn.dome(_at(a, 1.09, 1.66), Vector3(0.05, 0.06, 0.05), 8, 5, DARK, -PI * 0.5)
			isol(0.1, 0.1, 1.2, 1.2, 1.8, "metal", true)
		"jukebox":
			ib(0, 0, 0, 0.95, 0.52, 1.0, WOODEN)
			ib(0.05, 0.02, 1.0, 0.90, 0.48, 1.45, Kit.C(Kit.PLAIN, 0.72, 0.12, 0.22))
			ib(0.12, 0.52, 0.15, 0.83, 0.54, 0.72, Kit.C(Kit.STRIPES, 0.80, 0.52, 0.10), 0)
			ib(0.14, 0.48, 1.06, 0.80, 0.50, 1.36, Kit.C(Kit.GLOW, 0.95, 0.60, 0.20), 0)
			for a: float in [0.02, 0.87]:
				ib(a, 0.5, 0.1, a + 0.06, 0.55, 1.4, Kit.C(Kit.GLOW, 0.15, 0.55, 0.80), 0)
			isol(0, 0, 0.95, 0.55, 1.45, "wood", true)
		"foosball":
			ib(0.05, 0.35, 0.62, 1.45, 1.15, 0.92, WOODEN, 0)
			ib(0.12, 0.42, 0.921, 1.38, 1.08, 0.925, Kit.C(Kit.PLAIN, 0.14, 0.48, 0.20), 0)
			for q in 6:
				var a := 0.22 + q * 0.21
				inn.tube(_at(a, 0.05, 0.98), _at(a, 1.45, 0.98), 0.013, 0.013, 5, PALE, true, true)
				for e in 3:
					ib(a - 0.03, 0.50 + e * 0.22, 0.92, a + 0.03, 0.56 + e * 0.22, 1.05, Kit.C(Kit.PLAIN, 0.78, 0.12, 0.10) if q % 2 else Kit.C(Kit.PLAIN, 0.10, 0.28, 0.66), 0)
			for q in 4:
				ib(0.08 + (q % 2) * 1.26, 0.38 + (q / 2) * 0.66, 0, 0.16 + (q % 2) * 1.26, 0.46 + (q / 2) * 0.66, 0.62, WOODEN)
			isol(0.05, 0.35, 1.45, 1.15, 1.0, "wood", true)
		"washer":
			ib(0.02, 0, 0, 0.73, 0.64, 0.92, PALE)
			var c := _at(0.375, 0.64, 0.45)
			var ax := (_at(0, 1, 0) - _at(0, 0, 0)).normalized()
			inn.tube(c, c + ax * 0.03, 0.22, 0.22, 14, STEEL)
			inn.tube(c + ax * 0.03, c + ax * 0.034, 0.17, 0.17, 14, Kit.C(Kit.PLAIN, 0.16, 0.28, 0.36))
			ib(0.1, 0.64, 0.76, 0.6, 0.65, 0.86, Kit.C(Kit.PLAIN, 0.2, 0.5, 0.7), 0)
			isol(0, 0, 0.75, 0.66, 0.92, "metal", true)
		"engine_panel":
			ib(0, 0, 0, 2.4, 0.42, 1.95, Kit.C(Kit.METAL, 0.42, 0.52, 0.50))
			ib(0, 0.42, 0.72, 2.4, 0.68, 0.86, Kit.C(Kit.METAL, 0.30, 0.38, 0.38), 0)
			for q in 6:
				var c := _at(0.25 + q * 0.38, 0.42, 1.45)
				var ax := (_at(0, 1, 0) - _at(0, 0, 0)).normalized()
				inn.tube(c, c + ax * 0.03, 0.15, 0.15, 14, PALE)
				ib(0.24 + q * 0.38, 0.45, 1.45, 0.26 + q * 0.38, 0.456, 1.57, Kit.C(Kit.PLAIN, 0.8, 0.1, 0.1), 0)
				ib(0.18 + q * 0.38, 0.50, 0.86, 0.24 + q * 0.38, 0.56, 0.98, [RED, YELLOW, Kit.C(Kit.PLAIN, 0.1, 0.5, 0.2)][q % 3], 0)
				ib(0.18 + q * 0.38, 0.42, 1.08, 0.24 + q * 0.38, 0.43, 1.14, Kit.C(Kit.GLOW, 0.2, 0.8, 0.3) if q % 2 else Kit.C(Kit.GLOW, 0.95, 0.4, 0.1), 0)
			isol(0, 0, 2.4, 0.68, 1.9, "metal", true)
		"big_desk":
			ib(0, 0.8, 0.74, 2.4, 1.85, 0.82, Kit.C(Kit.WOOD, 0.36, 0.17, 0.09), 0)
			ib(0.1, 0.9, 0, 0.75, 1.75, 0.74, Kit.C(Kit.WOOD, 0.30, 0.14, 0.08))
			ib(1.65, 0.9, 0, 2.3, 1.75, 0.74, Kit.C(Kit.WOOD, 0.30, 0.14, 0.08))
			ib(0.7, 1.0, 0.82, 1.7, 1.6, 0.826, Kit.C(Kit.PLAIN, 0.12, 0.30, 0.20))
			ib(0.9, 1.1, 0.826, 1.3, 1.4, 0.84, PALE)
			ib(0.8, 0.02, 0.42, 1.6, 0.62, 0.52, Kit.C(Kit.PLAIN, 0.46, 0.09, 0.07), 0)
			ib(0.8, 0.0, 0.42, 1.6, 0.14, 1.35, Kit.C(Kit.PLAIN, 0.46, 0.09, 0.07), 0)
			ib(1.15, 0.25, 0, 1.25, 0.35, 0.42, DARK)
			ic(2.05, 1.2, 0.82, 1.15, 0.05, 0.03, 8, BRASS)
			inn.tube(_at(2.05, 1.2, 1.13), _at(2.05, 1.2, 1.30), 0.17, 0.09, 12, Kit.C(Kit.GLOW, 0.20, 0.55, 0.30), false, false)
			isol(0, 0.8, 2.4, 1.85, 0.82, "wood", true)
			isol(0.8, 0.0, 1.6, 0.5, 1.2)
		"shipmodel":
			ib(0, 0, 0, 1.6, 0.46, 0.80, WOODEN)
			ib(0.1, 0.17, 0.90, 1.35, 0.33, 1.04, Kit.C(Kit.PLAIN, 0.05, 0.14, 0.34), 0)
			ib(0.12, 0.18, 1.04, 0.36, 0.32, 1.28, PALE, 0)
			for q in 4:
				ib(0.42 + q * 0.22, 0.18, 1.04, 0.60 + q * 0.22, 0.32, 1.12 + (q % 2) * 0.05, Kit.CK(Kit.PLAIN, PAINTS[["red", "yellow", "sky", "orange"][q]]), 0)
			for a: float in [0.4, 1.1]:
				ib(a, 0.2, 0.80, a + 0.05, 0.3, 0.90, BRASS)
			isol(0, 0, 1.6, 0.48, 1.0, "wood", true)
		"helm":
			ib(0.35, 0.75, 0, 1.15, 1.35, 1.0, Kit.C(Kit.METAL, 0.40, 0.47, 0.47))
			ib(0.30, 0.70, 1.0, 1.20, 1.40, 1.06, DARK, 0)
			ic(0.75, 1.1, 1.06, 1.24, 0.14, 0.14, 12, BRASS)
			var c := _at(0.75, 0.62, 1.0)
			var al := _across()
			for e in 12:                                                  # a proper ship's wheel
				var g0 := e * TAU / 12.0
				var g1 := (e + 1) * TAU / 12.0
				var p0 := c + (al * cos(g0) + Vector3.UP * sin(g0)) * 0.42
				inn.tube(p0, c + (al * cos(g1) + Vector3.UP * sin(g1)) * 0.42, 0.028, 0.028, 6, WOODEN, false, false)
				if e % 2 == 0:
					inn.tube(c, c + (al * cos(g0) + Vector3.UP * sin(g0)) * 0.58, 0.020, 0.024, 6, WOODEN, false, true)
			inn.tube(_at(0.75, 0.55, 1.0), _at(0.75, 0.76, 1.0), 0.07, 0.07, 10, BRASS, true, true)
			isol(0.3, 0.55, 1.2, 1.4, 1.06, "metal", true)
		"bridge_desk":
			ib(0, 0.05, 0, 2.8, 0.75, 0.92, Kit.C(Kit.METAL, 0.40, 0.47, 0.47))
			ib(-0.02, 0.0, 0.92, 2.82, 0.8, 0.98, DARK, 0)
			for q in 3:
				var c := _at(0.45 + q * 0.95, 0.40, 1.0)
				inn.tube(c, c + Vector3(0, 0.10, 0), 0.30, 0.27, 16, STEEL)
				inn.tube(c + Vector3(0, 0.10, 0), c + Vector3(0, 0.105, 0), 0.22, 0.22, 16, Kit.C(Kit.GLOW, 0.04, 0.26, 0.14) if q != 1 else Kit.C(Kit.GLOW, 0.05, 0.20, 0.34))
				for e in 3:
					ib(0.80 + q * 0.95, 0.2 + e * 0.17, 0.98, 0.86 + q * 0.95, 0.26 + e * 0.17, 1.02, Kit.C(Kit.GLOW, 0.9, 0.3, 0.1) if e == 1 else Kit.C(Kit.GLOW, 0.2, 0.7, 0.3), 0)
			isol(0, 0, 2.8, 0.8, 1.0, "metal", true)
