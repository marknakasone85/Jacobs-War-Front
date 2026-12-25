extends "res://scripts/line/place_airfield_house.gd"
## The mine's buildings: houses of the general builder in tin and plaster (place_airfield_house.gd explains "corr", "tin", "veranda"),
## with what miners keep in them, and three kinds of their own. A plan row's "make":
##   "mine"      a plain one                       "crusher"   the tall mill: open middle, the great crusher in it, lit bands outside
##   "office"    hung on the wall of the pit: nothing under it but steel; a glass front
## More keys: "glow": [[side, from, to, height above the ground floor, how high], ...]  bands of lit panes, looks only
##   "drop": true     an invisible edge outside every window that's too high to jump out of (on by itself above 4 m)
## and roles: canteen, galley2, lamps, assay, winding, hauler_shop, mill, boss, planning, blasting, hut, power, tickets, washroom

const Steel := preload("res://scripts/line/place_bigdig_steel.gd")
const Stone := preload("res://scripts/line/place_bigdig_look.gd")

const COPPER := Color(0.62, 0.30, 0.14, 7 / 255.0)
const GOLD := Color(0.74, 0.44, 0.05, 7 / 255.0)
const ORE := Color(0.12, 0.42, 0.37, 15 / 255.0)
const PANE := Color(0.66, 0.38, 0.15, 13 / 255.0)
const SCREEN := Color(0.16, 0.42, 0.38, 13 / 255.0)
const PAPER := Color(0.78, 0.74, 0.64, 16 / 255.0)

const MINE := {
	"canteen": [["messcounter", 1], ["longtable", 3], ["table", 3], ["cabinet", 1], ["shelf", 1]],
	"galley2": [["stove", 1], ["worktable", 2], ["rack", 2], ["sacks", 1], ["barrels", 1]],
	"games": [["billiard", 1], ["table", 2], ["sofa", 2], ["shelf", 1], ["cabinet", 1]],
	"lamps": [["helmets", 5], ["bench", 2], ["counter", 1], ["locker", 2]],
	"assay": [["samples", 3], ["labbench", 3], ["cabinet", 2], ["files", 1], ["desk", 1]],
	"winding": [["drum", 1], ["switchboard", 2], ["toolbench", 1], ["parts", 2], ["bench", 1]],
	"winding_up": [["desk", 1], ["files", 2], ["table", 1], ["radio", 1], ["locker", 2], ["shelf", 1]],
	"hauler_shop": [["bigtyre", 3], ["toolbench", 2], ["toolboard", 2], ["parts", 4], ["pallet", 4], ["engine", 2], ["toolbox", 2], ["trolley", 2], ["gantry", 1]],
	"boss": [["safe", 1], ["bossdesk", 1], ["mapboard", 2], ["bookcase", 2], ["sofa", 1], ["globe", 1], ["plant", 1]],
	"planning": [["pitmodel", 1], ["mapboard", 2], ["files", 3], ["desk", 2], ["radio", 1]],
	"blasting": [["pallet", 5], ["ammo", 5], ["crates", 2], ["shells", 2]],
	"hut": [["hay", 2], ["wooltable", 1], ["chest", 1], ["bench", 1]],
	"power": [["genset", 2], ["switchboard", 4], ["toolbox", 1], ["parts", 1], ["trolley", 1]],
	"tickets": [["counter", 1], ["seats", 2], ["files", 1], ["luggage", 1], ["shelf", 1]],
	"washroom": [["troughs", 3], ["bench", 2], ["locker", 3]],
	"drill": [["drills", 3], ["toolbench", 1], ["parts", 2], ["pallet", 2], ["toolbox", 1]],
	"guardroom": [["desk", 1], ["locker", 1], ["files", 1], ["bench", 1], ["table", 1]],
	"mill": [["mill_desk", 1], ["switchboard", 2], ["parts", 3], ["pallet", 5], ["toolbox", 2], ["trolley", 2], ["crates", 2], ["toolbench", 1], ["engine", 1]],
	"mill_top": [["mill_desk", 1], ["switchboard", 1], ["parts", 2], ["pallet", 4], ["toolbox", 2], ["trolley", 1], ["sacks", 2], ["toolboard", 1]],
	"pay": [["counter", 1], ["safe2", 1], ["files", 2], ["bench", 1], ["desk", 1]],
}
const MINE_SIZE := {
	"messcounter": [3.4, 0.8, "wall"], "helmets": [1.8, 0.4, "wall"], "samples": [1.9, 0.45, "wall"], "labbench": [2.2, 0.8, "wall"], "drum": [3.0, 2.4, "mid"],
	"bigtyre": [3.3, 1.2, "wall"], "bossdesk": [2.4, 2.0, "mid"], "mapboard": [2.4, 0.12, "wall"], "globe": [0.7, 0.7, "wall"], "pitmodel": [2.6, 1.9, "mid"],
	"wooltable": [1.6, 0.8, "wall"], "drills": [1.6, 0.5, "wall"], "safe2": [1.0, 0.85, "wall"], "billiard": [2.4, 1.4, "mid"], "mill_desk": [2.6, 1.0, "mid"], "plant": [0.6, 0.6, "wall"],
}

var edges_out: Array = []              # invisible edges outside high windows: [centre, size, yaw]
var glows: Array = []


func _own_furniture() -> void:
	super._own_furniture()
	var rooms_mesh := inn
	inn = things
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			for e: Array in MINE.get(str(r.get("role", "")), []):
				put(r, str(e[0]), int(e[1]))
			inn.lit = null
	inn = rooms_mesh


## Nothing stands so close to its neighbour or to the corner that somebody who jumps in between is wedged there: a gap is so small that
## you stay on top of it, or wide enough to walk out of. (A person is 0.7 m wide.)
func fits(k: int, rc: Rect2, rot: int, wall: bool) -> bool:
	if not super.fits(k, rc, rot, wall):
		return false
	if not wall:
		return true
	var u := rot % 2 == 0                                            # it runs along u
	var a0 := rc.position.x if u else rc.position.y
	var a1 := rc.end.x if u else rc.end.y
	var ends := []
	for e: Array in items[k]:
		var o_: Rect2 = e[0]
		var across := o_.position.y < rc.end.y + 0.1 and o_.end.y > rc.position.y - 0.1 if u else o_.position.x < rc.end.x + 0.1 and o_.end.x > rc.position.x - 0.1
		if across:
			ends.append_array([(o_.position.x if u else o_.position.y) - a1, a0 - (o_.end.x if u else o_.end.y)])
	var c := rc.get_center()
	for r: Dictionary in rooms[k]:
		if c.x > float(r["u0"]) and c.x < float(r["u1"]) and c.y > float(r["v0"]) and c.y < float(r["v1"]):
			ends.append_array([a0 - float(r["u0"] if u else r["v0"]), float(r["u1"] if u else r["v1"]) - a1])
	return not ends.any(func(g_: float) -> bool: return g_ > 0.42 and g_ < 0.80)


func put(r: Dictionary, piece: String, n: int) -> int:
	if not MINE_SIZE.has(piece):
		return super.put(r, piece, n)
	var s: Array = MINE_SIZE[piece]
	var done := 0
	for q in n:
		if place(r, s[0], s[1], s[2]):
			_mine_piece(piece)
			done += 1
	return done


func make() -> void:
	super.make()
	_glow_bands()
	_high_windows()


func _glow_bands() -> void:
	for e: Array in cfg.get("glow", []):
		var f := _frame(e[0])
		var n := maxi(1, roundi((float(e[2]) - float(e[1])) / 1.1))
		for q in n:
			var a := lerpf(e[1], e[2], float(q) / n)
			var b := lerpf(e[1], e[2], float(q + 1) / n)
			var dim := 0.90 + 0.10 * sin(q * 2.7 + float(e[3]))
			fbox(shell, f, a + 0.035, b - 0.035, e[3], float(e[3]) + float(e[4]), -0.075, 0.0, Color(PANE.r * dim, PANE.g * dim, PANE.b * dim, PANE.a))
		fbox(shell, f, e[1], e[2], float(e[3]) - 0.10, e[3], -0.12, 0.0, DARK)
		fbox(shell, f, e[1], e[2], float(e[3]) + float(e[4]), float(e[3]) + float(e[4]) + 0.10, -0.12, 0.0, DARK)


## Children climb out of windows. From up here that would hurt.
func _high_windows() -> void:
	for k in floors:
		for e: Dictionary in openings[k]:
			if not e["kind"] in ["window", "shop", "hatch"]:
				continue
			var q := _outside(e["side"], e["at"], 0.9)
			var deep := z0 + k * fh - g.ground(q.x, q.y)
			if deep < 4.0:
				continue
			var f := _frame(e["side"])
			var c := fp(f, e["at"], k * fh + 1.6, -0.02)
			var along := (f["A"] as Vector3).abs()
			edges_out.append([c, along * (float(e["w"]) + 0.1) + Vector3(0, 1.9, 0) + (f["N"] as Vector3).abs() * 0.12, 0.0])


# ================================================================ pieces
func _mine_piece(nm_: String) -> void:
	match nm_:
		"messcounter":                                             # hot trays under lamps
			ib(0, 0.1, 0, 3.4, 0.75, 0.86, Kit.C(Kit.METAL, 0.46, 0.46, 0.44))
			ib(0, 0.05, 0.86, 3.4, 0.80, 0.92, STEEL, 0)
			for q in 4:
				ib(0.15 + q * 0.82, 0.2, 0.92, 0.80 + q * 0.82, 0.62, 0.94, Kit.C(Kit.PLAIN, [0.50, 0.42, 0.20, 0.44][q], [0.16, 0.34, 0.32, 0.27][q], [0.06, 0.10, 0.10, 0.12][q]), 0)
			for q in 2:
				ic(0.8 + q * 1.8, 0.4, 1.55, 1.70, 0.2, 0.06, 10, COPPER)
				ic(0.8 + q * 1.8, 0.4, 1.70, fh - 0.3, 0.012, 0.012, 4, DARK)
			isol(0, 0.05, 3.4, 0.8, 0.94, "metal", true)
		"helmets":                                                 # yellow helmets with lamps, in rows on hooks
			ib(0, 0, 0.1, 1.8, 0.05, 2.0, Kit.C(Kit.PAINT, 0.24, 0.34, 0.36), 0)
			for r in 3:
				ib(0, 0.05, 0.60 + r * 0.5, 1.8, 0.30, 0.63 + r * 0.5, OAK_, 0)
				for q in 5:
					if rng.randf() < 0.12:
						continue
					var p := _at(0.2 + q * 0.35, 0.18, 0.63 + r * 0.5)
					var c: Color = [Kit.C(Kit.PLAIN, 0.78, 0.55, 0.05), Kit.C(Kit.PLAIN, 0.74, 0.72, 0.66), Kit.C(Kit.PLAIN, 0.10, 0.28, 0.46)][(q + r * 2) % 3]
					inn.dome(p, Vector3(0.13, 0.13, 0.13), 10, 4, c, 0.0)
					inn.tube(p + Vector3(0, 0.002, 0), p + Vector3(0, 0.012, 0), 0.155, 0.155, 10, c, false, true)
			ib(0, 0.05, 0.10, 1.8, 0.36, 0.45, OAK_)
			for q in 5:
				ic(0.2 + q * 0.35, 0.2, 0.45, 0.56, 0.05, 0.05, 8, PANE if q % 2 else DARK)
			isol(0, 0, 1.8, 0.38, 1.9, "wood", true)
		"samples":                                                 # shelves of stones: turquoise, violet, gold
			for s: float in [0.0, 1.85]:
				ib(s, 0, 0, s + 0.05, 0.42, 1.9, OAK_)
			for r in 4:
				ib(0.0, 0, 0.25 + r * 0.45, 1.9, 0.42, 0.29 + r * 0.45, OAK_, 0)
				for q in 7:
					var s := rng.randf_range(0.10, 0.19)
					var c: Color = [ORE, Kit.C(Kit.ROCK, 0.46, 0.20, 0.34), Kit.C(Kit.ROCK, 0.82, 0.56, 0.18), Kit.C(Kit.ROCK, 0.62, 0.24, 0.10), Kit.C(Kit.ROCK, 0.7, 0.66, 0.6)][rng.randi() % 5]
					var p := _at(0.16 + q * 0.26, rng.randf_range(0.16, 0.28), 0.29 + r * 0.45 + s * 0.35)
					inn.obox(Transform3D(Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf() * TAU), p), Vector3(s, s * 0.8, s), Kit.CK(Kit.PLAIN, c), 0)
			isol(0, 0, 1.9, 0.43, 1.85, "wood", true)
		"labbench":
			ib(0, 0, 0, 2.2, 0.72, 0.84, Kit.C(Kit.PAINT, 0.62, 0.66, 0.62))
			ib(-0.03, 0, 0.84, 2.23, 0.78, 0.90, Kit.C(Kit.PLAIN, 0.12, 0.13, 0.13), 0)
			for q in 5:
				ic(0.3 + q * 0.16, 0.3, 0.90, 1.12 + 0.06 * (q % 3), 0.035, 0.025, 8, Kit.CK(Kit.PLAIN, [ORE, COPPER, GOLD, PAPER, Color(0.4, 0.12, 0.3)][q]))
			ib(1.3, 0.15, 0.90, 1.7, 0.5, 0.98, STEEL)
			ic(1.5, 0.32, 0.98, 1.30, 0.03, 0.03, 8, DARK)
			ib(1.38, 0.22, 1.24, 1.62, 0.42, 1.34, DARK)
			ib(1.8, 0.2, 0.90, 2.1, 0.55, 0.93, PAPER)
			isol(0, 0, 2.2, 0.78, 0.92, "wood", true)
		"drum":                                                    # the winch that carries the lift
			ib(0, 0.2, 0, 3.0, 2.2, 0.30, Kit.C(Kit.CONCRETE, 0.50, 0.44, 0.37))
			var a := _at(0.35, 1.2, 1.35)
			var b := _at(2.35, 1.2, 1.35)
			var x_ := (b - a).normalized()
			inn.tube(a, b, 0.88, 0.88, 28, DARK, false, false)
			for q in 11:
				inn.tube(a + x_ * (0.12 + q * 0.165), a + x_ * (0.20 + q * 0.165), 0.93, 0.93, 24, Kit.C(Kit.METAL, 0.26, 0.25, 0.24), true, true)
			for e: Vector3 in [a, b]:
				inn.tube(e - x_ * 0.06, e + x_ * 0.06, 1.12, 1.12, 32, GOLD, true, true)
			inn.tube(b, b + x_ * 0.55, 0.16, 0.16, 12, STEEL, false, true)
			ib(2.55, 0.65, 0.30, 3.0, 1.75, 1.75, Kit.C(Kit.METAL, 0.16, 0.27, 0.22))
			for s: float in [0.12, 2.42]:
				ib(s, 0.9, 0.30, s + 0.18, 1.5, 1.45, STEEL)
			isol(0, 0.1, 3.0, 2.3, 2.4, "metal", true)
		"bigtyre":                                                 # a haul truck's tyre, taller than you
			var c := _at(1.65, 0.6, 1.62)
			var side := (_at(1.65, 1.2, 1.62) - _at(1.65, 0.0, 1.62)).normalized()
			inn.tube(c - side * 0.5, c + side * 0.5, 1.6, 1.6, 28, RUBBER, true, true)
			inn.tube(c - side * 0.51, c + side * 0.51, 0.82, 0.82, 22, Kit.C(Kit.PLAIN, 0.012, 0.012, 0.012), true, true)
			inn.tube(c - side * 0.52, c + side * 0.52, 1.30, 1.30, 26, Kit.C(Kit.PLAIN, 0.06, 0.06, 0.06), false, false)
			isol(0.15, 0.1, 3.15, 1.1, 3.2, "sand", true)
		"bossdesk":                                                # the Colonel's: too big for the room
			ib(0.1, 0.9, 0, 2.3, 1.85, 0.74, Kit.C(Kit.WOOD, 0.24, 0.13, 0.07))
			ib(0.0, 0.8, 0.74, 2.4, 1.95, 0.81, Kit.C(Kit.WOOD, 0.30, 0.16, 0.08), 0)
			ib(0.7, 1.1, 0.81, 1.7, 1.6, 0.82, Kit.C(Kit.PLAIN, 0.10, 0.24, 0.16), 0)
			ib(0.95, 1.2, 0.82, 1.35, 1.5, 0.83, PAPER, 0)
			ic(0.3, 1.2, 0.81, 1.12, 0.03, 0.03, 8, COPPER)
			ic(0.3, 1.2, 1.12, 1.26, 0.14, 0.07, 10, PANE)
			ib(1.95, 1.1, 0.81, 2.2, 1.35, 0.92, DARK)
			ib(0.85, 0.05, 0, 1.55, 0.62, 0.46, Kit.C(Kit.PLAIN, 0.28, 0.06, 0.05))                 # and a chair like a throne
			ib(0.85, 0.0, 0.46, 1.55, 0.12, 1.45, Kit.C(Kit.PLAIN, 0.32, 0.07, 0.05))
			for s: float in [0.80, 1.52]:
				ib(s, 0.05, 0.46, s + 0.08, 0.6, 0.68, Kit.C(Kit.WOOD, 0.30, 0.16, 0.08))
			isol(0.0, 0.8, 2.4, 1.95, 0.82, "wood", true)
			isol(0.82, 0.0, 1.58, 0.62, 1.4, "wood")
		"mapboard":                                                # plans of the pit, ring in ring
			ib(0, 0, 0.75, 2.4, 0.03, 2.25, OAK_, 0)
			ib(0.06, 0.03, 0.81, 2.34, 0.035, 2.19, Kit.C(Kit.PLAIN, 0.60, 0.55, 0.42), 0)
			for q in 6:
				var a := 0.18 + q * 0.13
				var b := 1.62 - q * 0.10
				for e: Array in [[a, 0.93 + q * 0.09, b, 0.95 + q * 0.09], [a, 2.05 - q * 0.09, b, 2.07 - q * 0.09], [a, 0.93 + q * 0.09, a + 0.02, 2.07 - q * 0.09], [b - 0.02, 0.93 + q * 0.09, b, 2.07 - q * 0.09]]:
					ib(e[0], 0.035, e[1], e[2], 0.04, e[3], Kit.C(Kit.PLAIN, 0.36, 0.12, 0.05), 0)
			for q in 5:
				ib(1.8, 0.035, 1.0 + q * 0.2, 2.2, 0.04, 1.08 + q * 0.2, Kit.C(Kit.PLAIN, 0.22, 0.24, 0.26), 0)
		"globe":
			ic(0.35, 0.35, 0, 0.7, 0.18, 0.04, 10, OAK_)
			inn.dome(_at(0.35, 0.35, 0.95), Vector3(0.26, 0.26, 0.26), 16, 10, Kit.C(Kit.PLAIN, 0.10, 0.30, 0.40), -PI * 0.5)
			isol(0.1, 0.1, 0.6, 0.6, 1.1)
		"plant":
			ic(0.3, 0.3, 0, 0.42, 0.16, 0.22, 10, Kit.C(Kit.PLAIN, 0.46, 0.20, 0.10))
			ic(0.3, 0.3, 0.42, 1.25, 0.11, 0.10, 9, Color(0.20, 0.30, 0.15, 18 / 255.0))
			inn.dome(_at(0.3, 0.3, 1.25), Vector3(0.10, 0.10, 0.10), 9, 4, Color(0.20, 0.30, 0.15, 18 / 255.0), 0.0)
			isol(0.08, 0.08, 0.52, 0.52, 1.2)
		"pitmodel":                                                # the whole pit, in cardboard
			ib(0, 0, 0, 2.6, 1.9, 0.72, OAK_)
			var tones := [Color(0.60, 0.36, 0.20), Color(0.44, 0.16, 0.08), Color(0.66, 0.46, 0.18), Color(0.28, 0.13, 0.22), Color(0.50, 0.30, 0.20), Color(0.16, 0.42, 0.38)]
			for q in 6:
				var s := q * 0.17
				var hh := 0.78 + (5 - q) * 0.055
				if q == 5:
					ib(s, s * 0.72, 0.72, 2.6 - s, 1.9 - s * 0.72, hh, Kit.CK(Kit.PLAIN, tones[q]), 0)
				else:
					_ring(s, s * 0.72, 2.6 - s, 1.9 - s * 0.72, 0.17, 0.72, hh, tones[q])
			isol(0, 0, 2.6, 1.9, 1.05, "wood", true)
		"wooltable":                                               # balls of llama wool
			ib(0, 0, 0.68, 1.6, 0.76, 0.74, OAK_, 0)
			for q in 4:
				ib(0.05 + (q % 2) * 1.42, 0.05 + (q / 2) * 0.58, 0, 0.13 + (q % 2) * 1.42, 0.13 + (q / 2) * 0.58, 0.68, OAK_, 3)
			for q in 7:
				inn.dome(_at(0.2 + (q % 4) * 0.36, 0.2 + (q / 4) * 0.3, 0.82), Vector3(0.10, 0.09, 0.10), 9, 6, Kit.CK(Kit.PLAIN, [Color(0.72, 0.18, 0.08), Color(0.80, 0.70, 0.52), Color(0.12, 0.34, 0.40), Color(0.74, 0.48, 0.10)][q % 4]), -PI * 0.5)
			isol(0, 0, 1.6, 0.78, 0.76, "wood", true)
		"drills":                                                  # rock drills leaning in a rack
			ib(0, 0, 0.05, 1.6, 0.08, 1.75, STEEL, 0)
			for q in 4:
				var c := Kit.C(Kit.METAL, 0.60, 0.34, 0.06) if q % 2 else Kit.C(Kit.METAL, 0.18, 0.30, 0.34)
				ib(0.12 + q * 0.38, 0.1, 0.95, 0.34 + q * 0.38, 0.34, 1.55, c)
				ib(0.03 + q * 0.38, 0.17, 1.40, 0.43 + q * 0.38, 0.23, 1.46, DARK, 0)
				ic(0.23 + q * 0.38, 0.22, 0.05, 0.95, 0.018, 0.025, 6, STEEL)
			isol(0, 0, 1.6, 0.42, 1.7, "metal", true)
		"mill_desk":                                               # dials and levers that run the crusher
			ib(0, 0.2, 0, 2.6, 0.9, 0.85, Kit.C(Kit.METAL, 0.22, 0.32, 0.32))
			ib(0, 0.55, 0.85, 2.6, 0.95, 1.18, Kit.C(Kit.METAL, 0.26, 0.37, 0.37))
			for q in 6:
				ib(0.14 + q * 0.42, 0.53, 0.92, 0.42 + q * 0.42, 0.55, 1.10, SCREEN if q % 3 == 1 else (PANE if q % 3 == 0 else Kit.C(Kit.PLAIN, 0.78, 0.75, 0.66)), 0)
				ic(0.2 + q * 0.42, 0.36, 0.85, 1.02, 0.02, 0.02, 5, DARK)
				ic(0.2 + q * 0.42, 0.36, 1.02, 1.07, 0.045, 0.045, 7, [GOLD, COPPER, STEEL][q % 3])
			isol(0, 0.18, 2.6, 0.95, 1.12, "metal", true)
		"safe2":
			ib(0, 0, 0, 0.95, 0.8, 1.2, Kit.C(Kit.METAL, 0.20, 0.17, 0.13))
			ib(0.08, 0.8, 0.1, 0.87, 0.83, 1.1, Kit.C(Kit.METAL, 0.27, 0.23, 0.17))
			ib(0.62, 0.83, 0.55, 0.70, 0.88, 0.75, COPPER)
			isol(0, 0, 0.95, 0.85, 1.2, "metal", true)
		"billiard":
			ib(0, 0, 0.70, 2.4, 1.4, 0.80, Kit.C(Kit.WOOD, 0.34, 0.19, 0.10), 0)
			ib(0.12, 0.12, 0.80, 2.28, 1.28, 0.81, Kit.C(Kit.PLAIN, 0.06, 0.28, 0.16), 0)
			for e: Array in [[0, 0, 2.4, 0.12], [0, 1.28, 2.4, 1.4], [0, 0.12, 0.12, 1.28], [2.28, 0.12, 2.4, 1.28]]:
				ib(e[0], e[1], 0.80, e[2], e[3], 0.86, Kit.C(Kit.WOOD, 0.38, 0.22, 0.12))
			for q in 4:
				ib(0.08 + (q % 2) * 2.1, 0.08 + (q / 2) * 1.1, 0, 0.22 + (q % 2) * 2.1, 0.22 + (q / 2) * 1.1, 0.70, Kit.C(Kit.WOOD, 0.30, 0.17, 0.09), 3)
			for q in 6:
				inn.dome(_at(0.5 + rng.randf() * 1.4, 0.3 + rng.randf() * 0.8, 0.84), Vector3(0.03, 0.03, 0.03), 7, 5, Kit.CK(Kit.PLAIN, [Color(0.8, 0.75, 0.65), Color(0.65, 0.08, 0.05), Color(0.8, 0.55, 0.05)][q % 3]), -PI * 0.5)
			isol(0, 0, 2.4, 1.4, 0.86, "wood", true)


func _ring(a0: float, b0: float, a1: float, b1: float, t: float, h0: float, h1: float, c: Color) -> void:
	for e: Array in [[a0, b0, a1, b0 + t * 0.72], [a0, b1 - t * 0.72, a1, b1], [a0, b0 + t * 0.72, a0 + t, b1 - t * 0.72], [a1 - t, b0 + t * 0.72, a1, b1 - t * 0.72]]:
		ib(e[0], e[1], h0, e[2], e[3], h1, Kit.CK(Kit.PLAIN, c))
