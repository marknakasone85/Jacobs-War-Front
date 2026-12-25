extends "res://scripts/line/place_airfield_house.gd"
## The village of Canyon Road: thick walls of plaster and red stone, flat roofs you can sit on, rugs, cushions round a tray of
## tea. The general builder (town_house.gd) with the airfield's doors and furniture; here are a flat roof for houses nobody
## walks on ("flat": true), rooms of its own (OWN) and what stands on the roofs (carpets, cushions, jars_roof).

const Gear := preload("res://scripts/line/place_canyon_gear.gd")

const OWN := {
	"majlis": [["chest", 1], ["cabinet", 1], ["jars", 1]],
	"village_kitchen": [["tannur", 1], ["worktable", 1], ["sacks", 1], ["shelf", 1], ["jars", 1]],
	"teahouse": [["bar", 1], ["shelf", 1], ["teacorner", 4], ["table", 1], ["bench", 1]],
	"weaver": [["loom", 1], ["rolls", 2], ["chest", 1], ["bench", 1]],
	"spices": [["counter", 1], ["spices", 4], ["shelf", 2]],
	"carpets_shop": [["counter", 1], ["rolls", 4], ["pile", 3], ["bench", 1]],
	"post": [["desk", 1], ["cot", 1], ["locker", 1], ["crates", 1]],
}
const OWN_PIECES := {"tannur": [1.2, 1.2, "wall"], "teacorner": [2.6, 2.2, "wall"], "loom": [2.4, 1.3, "wall"], "rolls": [1.8, 0.7, "wall"], "pile": [2.0, 1.5, "mid"], "spices": [2.2, 0.75, "wall"], "jars": [1.5, 0.6, "wall"]}


func put(r: Dictionary, piece: String, n: int) -> int:
	if not OWN_PIECES.has(piece):
		return super.put(r, piece, n)
	var s: Array = OWN_PIECES[piece]
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			draw(piece, r)
			done += 1
	return done


func _first(k: int, r: Dictionary, role: String) -> void:
	super._first(k, r, role)
	if role == "majlis":
		_cushions_round(k, r)
	for e: Array in OWN.get(role, []):
		put(r, str(e[0]), int(e[1]))
	if role in ["majlis", "teahouse", "carpets_shop", "weaver", "bed", "hotel", "living"]:
		_rugs(k, r)
	if role in ["majlis", "carpets_shop", "weaver"]:
		_hangings(k, r)


func make() -> void:
	super.make()
	if roof:
		_roof_things()
	var white := Kit.C(Kit.PLAIN, 0.74, 0.71, 0.65)                  # frames, sills and caps: sandstone, not whitewash
	var sill := Kit.C(Kit.CONCRETE, 0.68, 0.51, 0.38)
	for m: Kit.Geo in [shell, det]:
		for k in m.c.size():
			var c := m.c[k]
			if (absf(c.a - white.a) < 0.001 and absf(c.r - white.r) < 0.004 and absf(c.g - white.g) < 0.004) or (c.a < 0.001 and c.r > 0.755 and absf(c.r - 0.76) < 0.004) or (absf(c.a - 6 / 255.0) < 0.001 and absf(c.r - 0.66) < 0.004 and absf(c.g - 0.62) < 0.004):
				m.c[k] = sill


## A flat mud roof on round beams whose ends stick out of the front. Nobody walks up there.
func _gable_roof() -> void:
	if not cfg.get("flat", false):
		super._gable_roof()
		return
	var h := floors * fh
	var wall: Color = cfg["wall"]
	var pt := 0.28
	var mud := Kit.C(Kit.CONCRETE, 0.60, 0.44, 0.32)
	for r: Dictionary in rooms[floors - 1]:
		inn.lit = r["light"]
		_sheet(inn, r["u0"], r["v0"], r["u1"], r["v1"], h - 0.02, false, Rect2(), Kit.C(Kit.BOARDS, 0.44, 0.35, 0.25), 2.4)
		var v := float(r["v0"]) + 0.4
		while v < float(r["v1"]) - 0.2:
			inn.tube(P(r["u0"], v, h - 0.10), P(r["u1"], v, h - 0.10), 0.085, 0.085, 6, Gear.POLE, false, false)
			v += 0.85
	inn.lit = null
	shell.box(o.x, z0 + h, o.z - d, o.x + w, z0 + h + 0.22, o.z, mud, 1)
	for e: Array in [[0.0, 0.0, w, pt], [0.0, d - pt, w, d], [0.0, pt, pt, d - pt], [w - pt, pt, w, d - pt]]:
		shell.box(o.x + float(e[0]), z0 + h, o.z - float(e[3]), o.x + float(e[2]), z0 + h + 0.62, o.z - float(e[1]), wall, 1)
	sol.box(o.x, z0 + h, o.z - d, o.x + w, z0 + h + 0.5, o.z, "stone")
	var n := int(w / 0.9)
	for q in n:
		var u := w * (q + 0.5) / n
		det.tube(P(u, 0.1, h - 0.12), P(u, -0.34, h - 0.12), 0.075, 0.07, 6, Gear.POLE, false, true)


# ================================================================ rooms
## Long cushions on the floor along two walls with bolsters behind them, a tray of tea in the middle.
func _cushions_round(k: int, r: Dictionary) -> void:
	var col := vis.randi() % 5
	var done := 0
	for rot in [2, 1, 3, 0]:
		var ln: float = float(r["u1"]) - float(r["u0"]) if rot % 2 == 0 else float(r["v1"]) - float(r["v0"])
		var a := minf(ln - 0.5, 3.6)
		if a < 1.8 or done == 2:
			continue
		var s := (ln - a) * 0.5
		var u: float = [float(r["u0"]) + s, float(r["u0"]) + 0.02, float(r["u0"]) + s, float(r["u1"]) - 0.80][rot]
		var v: float = [float(r["v0"]) + 0.02, float(r["v0"]) + s, float(r["v1"]) - 0.80, float(r["v0"]) + s][rot]
		if not place_at(k, u, v, a, 0.78, rot, 0.35):
			continue
		done += 1
		var c: Array = Gear.RUGS[col]
		ib(0.0, 0.0, 0.0, a, 0.72, 0.17, Color(c[0].r, c[0].g, c[0].b, 16 / 255.0))
		ib(0.0, 0.30, 0.17, a, 0.42, 0.175, Color(c[1].r, c[1].g, c[1].b, 16 / 255.0))
		var n := maxi(2, roundi(a / 0.85))
		for q in n:
			var p := _uv((q + 0.5) / n * a, 0.13)
			var bs := Basis(Vector3.UP, 0.0 if rot % 2 == 0 else PI * 0.5) * Basis(Vector3.RIGHT, 0.0)
			Gear.cushion(inn, Transform3D(bs, P(p.x, p.y, it_h + 0.36)), Vector3(a / n - 0.06, 0.38, 0.22), col + q % 2 * 2)
	var c2 := Vector2((float(r["u0"]) + float(r["u1"])) * 0.5, (float(r["v0"]) + float(r["v1"])) * 0.5)
	if place_at(k, c2.x - 0.4, c2.y - 0.4, 0.8, 0.8, 0, 0.5):
		Gear.tea(inn, P(c2.x, c2.y, it_h))
		isol(0.05, 0.05, 0.75, 0.75, 0.42, "wood")


func _rugs(k: int, r: Dictionary) -> void:
	var c := Vector2((float(r["u0"]) + float(r["u1"])) * 0.5, (float(r["v0"]) + float(r["v1"])) * 0.5)
	var du := float(r["u1"]) - float(r["u0"])
	var dv := float(r["v1"]) - float(r["v0"])
	var n := 1 if du * dv < 34.0 else 3
	for q in n:
		var off := Vector2((q - (n - 1) * 0.5) * du * 0.28, vis.randf_range(-0.3, 0.3))
		var wd := minf(2.0, minf(du, dv) - 1.4)
		if wd < 1.0:
			continue
		Gear.rug(inn, Transform3D(Basis(Vector3.UP, (PI * 0.5 if du > dv and n == 1 else 0.0) + vis.randf_range(-0.05, 0.05)), P(c.x + off.x, c.y + off.y, k * fh)), wd, minf(maxf(du, dv) - 1.4 if n == 1 else dv - 1.4, 3.4), id + q)


## Rugs hung on the walls where there's no window.
func _hangings(k: int, r: Dictionary) -> void:
	for q in 6:
		var side: String = ["N", "W", "E", "S"][vis.randi() % 4]
		var at := vis.randf_range(1.2, (w if side in ["S", "N"] else d) - 1.2)
		var u := _inner(side, at, T + 0.02)
		if u.x < float(r["u0"]) - 0.05 or u.x > float(r["u1"]) + 0.05 or u.y < float(r["v0"]) - 0.05 or u.y > float(r["v1"]) + 0.05:
			continue
		var free := true
		for e: Dictionary in openings[k]:
			free = free and (e["side"] != side or absf(float(e["at"]) - at) > float(e["w"]) * 0.5 + 0.85)
		if not free or hall >= 0 and flights > 0 and side in ["W", "E"] and at < VS + run + 1.0 and (u.x < su1 + 0.3 and u.x > su0 - 0.3):
			continue
		var f := _frame(side)
		var into := -(f["N"] as Vector3)
		Gear.rug(inn, Transform3D(Basis(Vector3.UP.cross(into).normalized(), into, -Vector3.UP), fp(f, at, k * fh + 1.62, T + 0.03)), 1.25, 1.7, id * 3 + q)


func draw(nm_: String, r: Dictionary) -> void:
	match nm_:
		"tannur":                                                       # a clay oven with bread on a board beside it
			var c := _at(0.6, 0.6, 0.0)
			Gear.lathe(inn, Transform3D(Basis(), c), [[0.52, 0.0], [0.56, 0.3], [0.48, 0.72], [0.30, 0.92], [0.24, 0.90]], 14, Kit.C(Kit.PLASTER, 0.60, 0.38, 0.25))
			inn.tube(c + Vector3(0, 0.80, 0), c + Vector3(0, 0.82, 0), 0.24, 0.24, 10, Kit.C(Kit.GLOW, 0.75, 0.20, 0.03), false, true)
			isol(0.08, 0.08, 1.12, 1.12, 0.95, "stone", true)
		"teacorner":                                                    # two bolsters and a tray on a rug
			var c := _at(1.3, 1.25, 0.0)
			Gear.rug(inn, Transform3D(Basis(Vector3.UP, 0.0 if it_rot % 2 == 0 else PI * 0.5), c), 2.4, 1.7, vis.randi())
			ib(0.1, 0.02, 0.0, 2.5, 0.62, 0.20, Kit.C(Kit.PLAIN, 0.34, 0.07, 0.06))
			for q in 3:
				Gear.cushion(inn, Transform3D(Basis(Vector3.UP, 0.0 if it_rot % 2 == 0 else PI * 0.5), _at(0.5 + q * 0.8, 0.12, 0.40)), Vector3(0.72, 0.38, 0.22), q + id)
			Gear.tea(inn, _at(1.3, 1.45, 0.0))
			isol(0.98, 1.12, 1.62, 1.78, 0.42, "wood")
		"loom":                                                         # an upright loom with half a rug on it
			for q in 2:
				ib(0.05 + q * 2.2, 0.35, 0.0, 0.17 + q * 2.2, 0.50, 2.05, POLE, 0)
				ib(0.05 + q * 2.2, 0.1, 0.0, 0.17 + q * 2.2, 0.9, 0.10, POLE, 0)
			for hh: float in [0.42, 1.95]:
				var a := _at(0.0, 0.42, hh)
				var b := _at(2.4, 0.42, hh)
				inn.tube(a, b, 0.055, 0.055, 7, OAK_, true, true)
			for q in 34:
				ib(0.30 + q * 0.054, 0.41, 0.45, 0.306 + q * 0.054, 0.416, 1.93, Kit.C(Kit.PLAIN, 0.72, 0.66, 0.54), 3)
			var m := _at(1.2, 0.42, 0.80)
			var n := (_at(1.2, 1.0, 0.8) - m).normalized()
			Gear.rug(inn, Transform3D(Basis(Vector3.UP.cross(n).normalized(), n, -Vector3.UP), m), 1.8, 0.75, id, true)
			ib(0.6, 0.95, 0.40, 1.8, 1.22, 0.45, OAK_, 0)
			for q in 2:
				ib(0.65 + q * 1.0, 0.98, 0.0, 0.75 + q * 1.0, 1.19, 0.40, OAK_)
			for q in 5:
				var c := _at(0.25 + q * 0.12, 0.75, 0.05)
				inn.dome(c, Vector3(0.07, 0.07, 0.07), 7, 4, Gear._p(Gear.RUGS[q % 5][q % 3]), -PI * 0.5)
			isol(0.0, 0.1, 2.4, 0.9, 1.95, "wood", true)
		"rolls":                                                        # rolled rugs standing and lying against the wall
			for q in 6:
				var c: Color = Gear._p(Gear.RUGS[(q + id) % 5][q % 2])
				if q < 4:
					var a := _at(0.18 + q * 0.42, 0.22, 0.0)
					inn.tube(a, a + Vector3(0.03 * (q - 2), 1.55 + 0.12 * (q % 3), 0), 0.13, 0.13, 9, c, false, true)
				else:
					inn.tube(_at(0.05, 0.52, 0.13 + (q - 4) * 0.23), _at(1.75, 0.52, 0.13 + (q - 4) * 0.23), 0.12, 0.12, 9, c, true, true)
			isol(0.0, 0.0, 1.8, 0.66, 1.35, "wood", true)
		"pile":                                                         # rugs one on top of another, the finest unrolled on top
			for q in 7:
				ib(0.02 * (q % 3), 0.02 * (q % 2), q * 0.085, 1.98 - 0.02 * (q % 2), 1.48, q * 0.085 + 0.08, Gear._p(Gear.RUGS[(q + id) % 5][q % 2]), 1)
			Gear.rug(inn, Transform3D(Basis(Vector3.UP, 0.0 if it_rot % 2 == 0 else PI * 0.5), _at(1.0, 0.75, 0.60)), 1.9 if it_rot % 2 == 0 else 1.9, 1.4, id + 1)
			isol(0.0, 0.0, 2.0, 1.5, 0.60, "wood", true)
		"spices":
			for q in 3:
				Gear.spice(inn, _at(0.36 + q * 0.74, 0.38, 0.0), rng.randi(), vis)
			isol(0.05, 0.05, 2.15, 0.70, 0.62, "sand")
		"jars":
			for q in 3:
				Gear.jar(inn, _at(0.28 + q * 0.48, 0.30, 0.0), vis.randf_range(0.8, 1.05), [3, 0, 1][q], Gear.jar_col(vis))
			isol(0.02, 0.05, 1.45, 0.58, 0.85, "stone")
		_:
			super.draw(nm_, r)


# ================================================================ up on the roof
func _roof_things() -> void:
	var k := floors
	it_h = k * fh
	var r := {"floor": k, "u0": 1.4, "v0": 1.4, "u1": w - 1.4, "v1": d - 1.4, "i": 0, "hall": false}
	inn.day = Vector2(1, 0)
	var keep_inn := inn
	inn = det
	for s: String in cfg.get("roof_things", []):
		match s:
			"carpets":                                                  # spread in the sun to air
				if place(r, 2.0, 2.6, "mid"):
					Gear.rug(det, Transform3D(Basis(Vector3.UP, (0.0 if it_rot % 2 == 0 else PI * 0.5) + vis.randf_range(-0.1, 0.1)), _at(1.0, 1.3, 0.0)), 1.6, 2.4, vis.randi())
			"cushions":
				if place(r, 2.4, 2.0, "mid"):
					Gear.rug(det, Transform3D(Basis(Vector3.UP, 0.0 if it_rot % 2 == 0 else PI * 0.5), _at(1.2, 1.0, 0.0)), 2.3, 1.9, vis.randi())
					for q in 4:
						Gear.cushion(det, Transform3D(Basis(Vector3.UP, (0.0 if it_rot % 2 == 0 else PI * 0.5)), _at(0.55 + (q % 2) * 1.3, 0.16 + (q / 2) * 1.66, 0.14)), Vector3(0.75, 0.24, 0.40), q + id)
					Gear.tea(det, _at(1.2, 1.0, 0.0))
					isol(0.9, 0.7, 1.5, 1.3, 0.42, "wood")
			"jars_roof":
				if place(r, 1.7, 0.8, "mid"):
					for q in 4:
						Gear.jar(det, _at(0.28 + q * 0.40, 0.26 + (q % 2) * 0.28, 0.0), vis.randf_range(0.8, 1.05), [0, 3, 1, 0][q], Gear.jar_col(vis))
					isol(0.04, 0.05, 1.66, 0.76, 0.88, "stone", true)
	inn = keep_inn
