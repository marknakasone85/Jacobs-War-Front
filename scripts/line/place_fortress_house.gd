extends "res://scripts/line/place_bigdig_house.gd"
## The fortress's buildings: houses of the general builder (town_house.gd) with the furniture of the airfield and the mine, in four
## skins, one for each ring. A plan row (or style) says "skin":
##   "stone"    ring 1: black stone, rusty tin, wood            "cast"   ring 2: concrete in panels, green steel
##   "plate"    ring 3: riveted steel round machines            "slab"   Scorn's own: polished stone and brass (place_fortress_keep.gd)
## More keys: "wall_lamps": [[side, along, height], ...] lamps on the walls (looks; their light: the plan's "lamps")
##   "pipes_up": [[side, along], ...]  pipes up a wall and over the roof's edge      "number": "7"  painted big on the wall ("number_on": side)
## and roles of its own: OURS.

const Black := preload("res://scripts/line/place_fortress_look.gd")
const Gates := preload("res://scripts/line/place_fortress_walls.gd")

const SKINS := {
	"stone": {"wall": Color(0.275, 0.268, 0.270, 1 / 255.0), "trim": Color(0.225, 0.175, 0.130, 2 / 255.0), "inside": [Color(0.34, 0.33, 0.32, 1 / 255.0), Color(0.38, 0.35, 0.31, 0.0)], "floor0": Color(0.35, 0.34, 0.33, 5 / 255.0), "floor1": Color(0.36, 0.29, 0.22, 22 / 255.0),
		"roof_col": Color(0.30, 0.20, 0.15, 7 / 255.0), "gable": Color(0.25, 0.20, 0.15, 2 / 255.0), "terrace": Color(0.36, 0.36, 0.37, 46 / 255.0), "feel": "stone", "stone": true},
	"cast": {"wall": Color(0.36, 0.365, 0.36, 46 / 255.0), "trim": Color(0.185, 0.220, 0.180, 7 / 255.0), "inside": [Color(0.50, 0.53, 0.47, 0.0), Color(0.58, 0.55, 0.47, 0.0), Color(0.44, 0.49, 0.50, 0.0)], "floor0": Color(0.37, 0.36, 0.35, 5 / 255.0), "floor1": Color(0.40, 0.39, 0.37, 14 / 255.0),
		"roof_col": Color(0.27, 0.30, 0.27, 7 / 255.0), "gable": Color(0.27, 0.30, 0.27, 7 / 255.0), "terrace": Color(0.35, 0.35, 0.355, 46 / 255.0), "feel": "concrete"},
	"plate": {"wall": Color(0.30, 0.325, 0.345, 47 / 255.0), "trim": Color(0.52, 0.31, 0.07, 7 / 255.0), "inside": [Color(0.40, 0.43, 0.44, 47 / 255.0), Color(0.36, 0.41, 0.40, 0.0)], "floor0": Color(0.31, 0.32, 0.33, 49 / 255.0), "floor1": Color(0.31, 0.32, 0.33, 49 / 255.0),
		"roof_col": Color(0.25, 0.27, 0.29, 7 / 255.0), "gable": Color(0.28, 0.30, 0.32, 47 / 255.0), "terrace": Color(0.30, 0.31, 0.32, 49 / 255.0), "feel": "metal"},
	"slab": {"wall": Color(0.21, 0.205, 0.215, 48 / 255.0), "trim": Color(0.58, 0.40, 0.13, 7 / 255.0), "inside": [Color(0.38, 0.365, 0.36, 48 / 255.0), Color(0.36, 0.20, 0.125, 22 / 255.0), Color(0.42, 0.41, 0.40, 46 / 255.0)], "floor0": Color(0.22, 0.21, 0.215, 48 / 255.0), "floor1": Color(0.27, 0.20, 0.15, 22 / 255.0),
		"terrace": Color(0.36, 0.36, 0.37, 46 / 255.0), "feel": "stone"},
}

## role -> what goes in: [piece, how many]
const OURS := {
	"watch": [["desk", 1], ["cot", 1], ["locker", 2], ["ammo", 1], ["table", 1]],
	"crew": [["bunk", 5], ["locker", 3], ["table", 2], ["chest", 2], ["bench", 1]],
	"landing_store": [["crates", 3], ["netrack", 1], ["barrels", 2], ["rack", 2], ["worktable", 1], ["planks", 1]],
	"shells_room": [["ammo", 7], ["shells", 4], ["pallet", 4], ["crates", 3], ["rack", 1]],
	"armoury": [["gunrack", 5], ["ammo", 5], ["shells", 3], ["worktable", 1], ["pallet", 3], ["crates", 2]],
	"motor_pool": [["bigtyre", 1], ["toolbench", 2], ["toolboard", 2], ["parts", 3], ["pallet", 3], ["engine", 1], ["toolbox", 2], ["trolley", 2], ["drums", 2], ["tyres", 2]],
	"signals": [["servers", 3], ["radio", 3], ["longtable", 1], ["switchboard", 2], ["files", 2], ["desk", 2]],
	"signals_up": [["radio", 2], ["mapboard", 2], ["desk", 2], ["servers", 1], ["files", 2], ["locker", 1]],
	"turbines": [["switchboard", 4], ["parts", 2], ["toolbox", 2], ["trolley", 1], ["pallet", 2]],
	"steam_room": [["pump", 3], ["switchboard", 2], ["parts", 1], ["toolbench", 1], ["drums", 1]],
	"officers": [["bossdesk", 1], ["bookcase", 2], ["sofa", 1], ["globe", 1], ["files", 1], ["plant", 1]],
	"trophies": [["model_case", 3], ["bookcase", 2], ["sofa", 2], ["globe", 1], ["plant", 2]],
	"server_hall": [["servers", 7], ["mill_desk", 1], ["desk", 1], ["switchboard", 2]],
	"war_room": [["island", 1], ["mapboard", 3], ["longtable", 1], ["files", 2], ["radio", 1], ["plant", 1]],
	"guards_hall": [["bunk", 6], ["locker", 4], ["gunrack", 2], ["table", 2], ["bench", 1]],
	"dining_room": [["longtable", 2], ["cabinet", 2], ["plant", 2], ["sofa", 1]],
	"bedroom": [["bed", 1], ["wardrobe", 2], ["sofa", 1], ["chest", 1], ["cabinet", 1], ["plant", 1]],
	"wine": [["barrels", 3], ["rack", 2], ["cabinet", 1], ["table", 1]],
	"files_room": [["files", 4], ["desk", 1], ["bookcase", 2], ["table", 1], ["locker", 1]],
	"boats_in": [["netrack", 1], ["barrels", 2], ["rack", 2], ["worktable", 1], ["planks", 1], ["crates", 1]],
}
const OUR_SIZE := {"gunrack": [2.0, 0.42, "wall"], "servers": [1.8, 0.8, "wall"], "model_case": [1.5, 1.0, "mid"], "island": [2.6, 2.2, "mid"]}


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	super.setup(ground, line, index, in_fort)
	var skin: Dictionary = SKINS.get(str(cfg.get("skin", "cast")), SKINS["cast"])
	var row: Dictionary = line[7] if line.size() > 7 and line[7] is Dictionary else {}
	for k: String in skin:
		if not row.has(k):
			cfg[k] = skin[k]
	for k: String in ["shutters", "pots", "beams"]:
		if not cfg.has(k):
			cfg[k] = false
	if flights > 0 and not stairs_west:                               # stairs on the east wall: nobody puts a cot at their foot
		for k in floors:
			keep[k].append(Rect2(su0 - 1.3, 0.0, w - su0 + 1.3, VS + run + 1.8))


func _own_furniture() -> void:
	super._own_furniture()
	var rooms_mesh := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			var role := str(r.get("role", ""))
			if role == "turbines":
				_turbines(k, r)
			elif role == "boats_in":
				_boats_in(k)
			for e: Array in OURS.get(role, []):
				put(r, str(e[0]), int(e[1]))
			inn.lit = null
	inn = rooms_mesh


## One lamp in the middle is too little for a hall: big lit rooms get one at each end as well.
func _plan_rooms(k: int) -> Array:
	var walls := super._plan_rooms(k)
	for r: Dictionary in rooms[k]:
		var u := float(r["u1"]) - float(r["u0"])
		var v := float(r["v1"]) - float(r["v0"])
		if not bool(r["lit"]) or u * v < 70.0:
			continue
		var c: Vector2 = r["lamp"]
		var l: Light = r["light"]
		var nu_ := maxi(1, roundi(u / 6.5))
		var nv_ := maxi(1, roundi(v / 6.5))
		for q in nu_ * nv_:
			var at := Vector2(float(r["u0"]) + u * (q % nu_ + 0.5) / nu_, float(r["v0"]) + v * (floorf(float(q) / nu_) + 0.5) / nv_)
			if at.distance_to(c) < 2.5:
				continue
			var top := P(at.x, at.y, (k + 1) * fh - SLAB - 0.45)
			l.lamps.append(top)
			l.warm.append(0.90)
			if k == 0 and q % 2 == 0:
				lamps_real.append([top, 1.1, 8.0, Color(1.0, 0.72, 0.44)])
	return walls


func put(r: Dictionary, piece: String, n: int) -> int:
	if not OUR_SIZE.has(piece):
		return super.put(r, piece, n)
	var s: Array = OUR_SIZE[piece]
	var done := 0
	for q in n:
		if place(r, float(s[0]), float(s[1]), str(s[2])):
			_our_piece(piece)
			done += 1
	return done


func make() -> void:
	super.make()
	_plain_edges()
	_outfit()
	_more_outside()
	lamp_light()


func _more_outside() -> void:
	pass


## Where the lamps on its walls hang (place_fortress.gd gives them their light).
func lamp_spots() -> Array:
	var out := []
	for e: Array in cfg.get("wall_lamps", []):
		out.append(fp(_frame(str(e[0])), float(e[1]), float(e[2]), -0.45))
	return out


## The lamps out of doors shine on its walls. (Call it last.)
func lamp_light() -> void:
	var lamps: Object = g.get("lamps")
	if lamps == null:
		return
	for m: Kit.Geo in [shell, det]:
		for k in m.t.size():
			var t := m.t[k]
			if t.x > 0.6 and t.y < 0.001:
				m.t[k] = Vector2(t.x, float(lamps.call("on", m.v[k] + m.n[k] * 0.05, m.n[k])))


## The general builder likes white sills, door frames and caps on its parapets. Not here.
func _plain_edges() -> void:
	var edge: Color = Black.CAST if str(cfg.get("skin", "")) != "slab" else Color(0.26, 0.25, 0.255, 48 / 255.0)
	for m: Kit.Geo in [shell, det]:
		for k in m.c.size():
			var c := m.c[k]
			if c.r > 0.58 and c.g > 0.52 and c.b > 0.44 and (c.a < 0.5 / 255.0 or absf(c.a - 16.0 / 255.0) < 0.001 or absf(c.a - 6.0 / 255.0) < 0.001):
				m.c[k] = edge
			elif c.r > 0.50 and c.b > 0.38 and absf(c.a - 5.0 / 255.0) < 0.001:      # plinths of pale concrete
				m.c[k] = edge


## Lamps, pipes, numbers and a strip along the roof: what makes it a building of this ring.
func _outfit() -> void:
	var skin := str(cfg.get("skin", "cast"))
	var top := floors * fh
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		match skin:
			"cast":
				fbox(shell, f, -0.04, ln + 0.04, top - 0.34, top - 0.10, -0.10, 0.0, Black.CAST_DARK, 0)
				for a: float in [0.0, ln - 0.5]:                    # thick corners, wider at the foot
					for lv: Array in [[-0.3, 1.1, 0.34], [1.1, 2.2, 0.20], [2.2, top - 0.34, 0.10]]:
						if float(lv[1]) > float(lv[0]):
							fbox(shell, f, a, a + 0.5, lv[0], lv[1], -float(lv[2]), 0.0, Black.CAST, 1)
			"plate":
				fbox(shell, f, -0.05, ln + 0.05, top - 0.30, top - 0.05, -0.12, 0.0, Black.HAZARD, 0)
				var n := maxi(1, roundi(ln / (bw * 2.0)))
				for q in n + 1:
					var a := clampf(ln * q / n, 0.12, ln - 0.12)
					if _free_wall(side, a, 0.2):
						fbox(shell, f, a - 0.12, a + 0.12, -0.2, top - 0.3, -0.16, 0.0, STEEL, 1)
			"stone":
				if roof:
					fbox(shell, f, -0.06, ln + 0.06, top - 0.24, top - 0.02, -0.12, 0.0, Black.CAST, 0)
	for e: Array in cfg.get("wall_lamps", []):
		_wall_lamp(str(e[0]), float(e[1]), float(e[2]))
	for e: Array in cfg.get("pipes_up", []):
		var f := _frame(str(e[0]))
		for q in 3:
			var a := float(e[1]) + (q - 1) * 0.34
			var p := fp(f, a, -0.1, -0.20)
			var t := fp(f, a, top + 1.25, -0.20)
			var col: Color = [Gates.STEEL, Gates.RUSTY, Gates.STEEL][q]
			det.tube(p, t, 0.10, 0.10, 8, col, false, false)
			det.tube(t, fp(f, a, top + 1.25, 0.9), 0.10, 0.10, 8, col, true, true)
			det.dome(t, Vector3(0.12, 0.12, 0.12), 8, 5, col, -PI * 0.5)
			for hh: float in [1.0, top * 0.55, top - 0.6]:
				fbox(det, f, a - 0.16, a + 0.16, hh, hh + 0.09, -0.32, 0.0, Gates.STEEL, 0)
	if cfg.has("number"):
		var side := str(cfg.get("number_on", "S"))
		var f := _frame(side)
		var a := float(cfg.get("number_at", 1.6))
		labels.append([str(cfg["number"]), fp(f, a, minf(top - 1.2, 3.9 if floors > 1 else top - 0.9), -0.13), f["N"], 1.2])


## No door or window there?
func _free_wall(side: String, a: float, half: float) -> bool:
	for k in floors:
		for e: Dictionary in openings[k]:
			if e["side"] == side and absf(float(e["at"]) - a) < float(e["w"]) * 0.5 + half:
				return false
	return true


func _wall_lamp(side: String, a: float, h: float) -> void:
	var f := _frame(side)
	fbox(det, f, a - 0.03, a + 0.03, h + 0.20, h + 0.26, -0.42, 0.0, Gates.STEEL, 0)
	var p := fp(f, a, h, -0.42)
	det.tube(p + Vector3(0, 0.06, 0), p + Vector3(0, 0.26, 0), 0.24, 0.07, 12, Gates.PLATE_DARK, true, true)
	det.dome(p + Vector3(0, 0.05, 0), Vector3(0.12, 0.10, 0.12), 10, 5, Gates.LIT, -PI * 0.5)


# ================================================================ pieces
## A boat on blocks, half painted, and another one keel up.
func _boats_in(k: int) -> void:
	var h := k * fh
	if place_at(k, w - 4.6, 3.6, 2.2, 5.2, 0):
		Rooms.hull(inn, Transform3D(Basis(), P(w - 3.5, 6.2, h + 0.55)), 4.8, 1.8, 0.85, Kit.C(Kit.PAINT, 0.16, 0.20, 0.22), Rooms.LYING, Kit.C(Kit.PAINT, 0.55, 0.52, 0.44))
		for q in 3:
			_ibox(w - 4.4, 4.2 + q * 1.7, h, w - 2.6, 4.4 + q * 1.7, h + 0.62, Rooms.OAK, 1)
		sol.box(o.x + w - 4.45, z0 + h, o.z - 8.6, o.x + w - 2.55, z0 + h + 1.4, o.z - 3.8, "wood")
		cover_boxes.append([P(w - 3.5, 6.2, h), Vector3(1.9, 1.4, 4.8), 0.0, nm])


## Two great turbines side by side with a walk between them, humming (nobody hears them from here: that's the mission's).
func _turbines(k: int, r: Dictionary) -> void:
	var v0 := float(r["v0"])
	var dv := float(r["v1"]) - v0
	var ln := minf(float(r["u1"]) - float(r["u0"]) - 5.0, 13.0)
	var u0 := (float(r["u0"]) + float(r["u1"])) * 0.5 - ln * 0.5
	for q in 2:
		var v := v0 + dv * (0.30 if q == 0 else 0.70)
		if not place_at(k, u0, v - 1.5, ln, 3.0, 0):
			continue
		var h := k * fh
		var a := P(u0 + 0.6, v, h + 1.55)
		var x_ := Vector3(1, 0, 0)
		_ibox(u0, v - 1.35, h, u0 + ln, v + 1.35, h + 0.42, Black.CAST, 1)
		_ibox(u0, v - 1.36, h + 0.24, u0 + ln, v + 1.36, h + 0.42, Black.HAZARD, 1)
		var s := 0.0
		for e: Array in [[1.1, 0.95, 1.22, Gates.PLATE_DARK], [3.4, 1.22, 1.22, Color(0.12, 0.36, 0.34, 47 / 255.0)], [0.5, 1.32, 1.32, Gates.BRASS], [2.6, 1.05, 0.80, Color(0.12, 0.36, 0.34, 47 / 255.0)], [0.4, 0.86, 0.86, Gates.BRASS], [ln - 9.4, 0.70, 0.70, Gates.PLATE]]:
			var l := maxf(float(e[0]), 0.4)
			inn.tube(a + x_ * s, a + x_ * (s + l), float(e[1]), float(e[2]), 24, e[3], true, true)
			s += l
		for e: float in [1.3, 2.4, 3.5, 5.6, 6.7]:                     # ribs and bolts
			inn.tube(a + x_ * e, a + x_ * (e + 0.10), 1.30, 1.30, 24, Gates.STEEL, true, true)
		for e: float in [1.6, 4.4, 7.6]:                               # feet
			_ibox(u0 + 0.6 + e, v - 0.9, h + 0.42, u0 + 0.95 + e, v + 0.9, h + 1.0, Gates.PLATE_DARK, 1)
		inn.tube(P(u0 + 4.0, v, h + 2.6), P(u0 + 4.0, v, h + fh - SLAB), 0.42, 0.42, 16, Gates.RUSTY, false, false)      # steam comes from above
		inn.tube(P(u0 + 4.0, v, h + 3.1), P(u0 + 4.0, v, h + 3.3), 0.54, 0.54, 16, Gates.STEEL, true, true)
		_ibox(u0 + 6.0, v + 1.1, h + 1.0, u0 + 7.2, v + 1.42, h + 1.9, Gates.PLATE_DARK, 0)
		for g_ in 4:
			_ibox(u0 + 6.12 + g_ * 0.27, v + 1.42, h + 1.5, u0 + 6.30 + g_ * 0.27, v + 1.435, h + 1.7, Gates.GREEN if g_ % 3 else Gates.RED, 0)
		sol.box(o.x + u0, z0 + h, o.z - v - 1.35, o.x + u0 + ln, z0 + h + 2.75, o.z - v + 1.35, "metal")
		cover_boxes.append([P(u0 + ln * 0.5, v, h), Vector3(ln, 2.75, 2.7), 0.0, nm])


func _our_piece(piece: String) -> void:
	match piece:
		"gunrack":                                                     # rifles in a row, standing up
			ib(0, 0, 0.0, 2.0, 0.06, 1.95, Gates.PLATE_DARK, 0)
			ib(0, 0, 0.0, 2.0, 0.38, 0.22, Gates.PLATE, 1)
			ib(0, 0.06, 1.02, 2.0, 0.14, 1.10, Gates.STEEL, 0)
			for q in 8:
				var a := 0.14 + q * 0.245
				ib(a, 0.12, 0.22, a + 0.07, 0.24, 0.62, Rooms.DARKOAK if q % 2 else DARK, 0)
				ib(a + 0.01, 0.12, 0.62, a + 0.06, 0.20, 1.02, DARK, 0)
				ib(a + 0.022, 0.13, 1.02, a + 0.047, 0.155, 1.50, STEEL, 0)
			for q in 5:
				ib(0.16 + q * 0.37, 0.06, 1.62, 0.40 + q * 0.37, 0.30, 1.84, OLIVE if q % 2 else Gates.PLATE_DARK, 0)
			isol(0, 0, 2.0, 0.40, 1.95, "metal", true)
		"servers":                                                     # black cabinets full of small lights
			for c in 2:
				ib(c * 0.9 + 0.01, 0.02, 0.0, c * 0.9 + 0.89, 0.78, 2.10, Kit.C(Kit.PLAIN, 0.030, 0.032, 0.036))
				ib(c * 0.9 + 0.06, 0.78, 0.12, c * 0.9 + 0.84, 0.785, 2.02, Kit.C(Kit.PLAIN, 0.012, 0.013, 0.015), 0)
				for q in 9:
					var hh := 0.20 + q * 0.20
					ib(c * 0.9 + 0.09, 0.785, hh, c * 0.9 + 0.81, 0.792, hh + 0.15, Kit.C(Kit.METAL, 0.085, 0.090, 0.098), 0)
					for e in 4:
						if rng.randf() < 0.75:
							ib(c * 0.9 + 0.14 + e * 0.055, 0.792, hh + 0.05, c * 0.9 + 0.165 + e * 0.055, 0.797, hh + 0.075, [Gates.GREEN, Gates.LIT, Gates.GREEN, Gates.RED][rng.randi() % 4], 0)
			isol(0, 0, 1.8, 0.80, 2.10, "metal", true)
		"model_case":                                                  # one of his machines, small, under glass
			ib(0, 0, 0, 1.5, 1.0, 0.82, Black.SLAB, 1)
			ib(-0.03, -0.03, 0.82, 1.53, 1.03, 0.88, Gates.BRASS, 0)
			for e: Array in [[0, 0], [1.46, 0], [0, 0.96], [1.46, 0.96]]:
				ib(e[0], e[1], 0.88, float(e[0]) + 0.04, float(e[1]) + 0.04, 1.62, Gates.BRASS, 3)
			ib(-0.01, -0.01, 1.62, 1.51, 1.01, 1.66, Gates.BRASS, 0)
			var kind := rng.randi() % 3
			if kind == 0:                                              # a tank
				ib(0.30, 0.28, 0.93, 1.20, 0.72, 1.06, OLIVE)
				ib(0.26, 0.24, 0.89, 1.24, 0.34, 1.01, DARK)
				ib(0.26, 0.66, 0.89, 1.24, 0.76, 1.01, DARK)
				ib(0.52, 0.36, 1.06, 0.94, 0.64, 1.18, OLIVE)
				inn.tube(_at(0.94, 0.5, 1.12), _at(1.38, 0.5, 1.14), 0.018, 0.015, 7, OLIVE, true, true)
			elif kind == 1:                                            # a rocket
				ic(0.75, 0.5, 0.90, 1.42, 0.075, 0.07, 14, Kit.C(Kit.PLAIN, 0.62, 0.62, 0.60))
				ic(0.75, 0.5, 1.42, 1.58, 0.07, 0.005, 14, RED)
				for q in 2:
					ib(0.75 - (0.17 if q == 0 else 0.008), 0.5 - (0.008 if q == 0 else 0.17), 0.90, 0.75 + (0.17 if q == 0 else 0.008), 0.5 + (0.008 if q == 0 else 0.17), 1.08, RED, 0)
			else:                                                      # a submarine
				inn.tube(_at(0.22, 0.5, 1.10), _at(1.22, 0.5, 1.10), 0.115, 0.115, 14, DARK, false, false)
				inn.dome(_at(0.22, 0.5, 1.10), Vector3(0.115, 0.115, 0.115), 12, 8, DARK, -PI * 0.5)
				inn.dome(_at(1.22, 0.5, 1.10), Vector3(0.115, 0.115, 0.115), 12, 8, DARK, -PI * 0.5)
				ib(0.60, 0.46, 1.20, 0.84, 0.54, 1.34, DARK)
				ib(0.45, 0.44, 0.88, 0.50, 0.56, 1.02, Gates.BRASS, 0)
				ib(0.95, 0.44, 0.88, 1.00, 0.56, 1.02, Gates.BRASS, 0)
			isol(0, 0, 1.5, 1.0, 1.64, "wood", true)
		"island":                                                      # the whole island in plaster, with a little red lamp in the crater
			ib(0, 0, 0, 2.6, 2.2, 0.74, Black.SLAB, 1)
			ib(-0.04, -0.04, 0.74, 2.64, 2.24, 0.80, Gates.BRASS, 0)
			ib(0.06, 0.06, 0.80, 2.54, 2.14, 0.815, Kit.C(Kit.PLAIN, 0.05, 0.14, 0.20), 0)
			for q in 9:
				var r0 := 0.98 - q * 0.095
				var c := Kit.C(Kit.PLAIN, 0.13 + 0.012 * q, 0.125 + 0.011 * q, 0.125 + 0.010 * q)
				ic(1.25 - q * 0.035, 1.20 + q * 0.03, 0.80 + q * 0.055, 0.86 + q * 0.062, r0, r0 * 0.93, 18, c)
			ic(0.95, 1.46, 1.35, 1.375, 0.10, 0.08, 12, Gates.RED)
			for q in 4:
				ib(1.55 + q * 0.09, 0.56 + q * 0.10, 0.88 + q * 0.05, 1.95 + q * 0.02, 0.92, 0.95 + q * 0.055, Kit.C(Kit.PLAIN, 0.42, 0.41, 0.40), 1)
			ib(1.80, 0.90, 1.12, 1.98, 1.02, 1.16, Gates.LIT, 0)
			isol(0, 0, 2.6, 2.2, 1.0, "wood", true)
