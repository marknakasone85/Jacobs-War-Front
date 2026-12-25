extends "res://scripts/line/place_airfield_house.gd"
## The houses of level 5: huts of planks, sheds of tin and old stone houses with tin roofs, on the airfield's builder (its tin,
## verandas and furniture). Here: roofs of leaves, the old fort's rooms, and the Marshal's own room with his big chair.
##   "thatch": true      a thick roof of palm leaves over the tin one
##   roles of its own: OWN; "marshal" is a whole room

const OWN := {
	"bunks": [["bunk", 7], ["locker", 3], ["table", 2], ["chest", 2]],
	"great_hall": [["longtable", 2], ["table", 3], ["bench", 2], ["barrels", 2], ["cabinet", 2], ["crates", 2], ["chest", 1]],
	"wireless": [["radio", 3], ["longtable", 1], ["switchboard", 1], ["files", 2], ["desk", 1], ["parts", 1]],
	"ammo_store": [["ammo", 6], ["shells", 3], ["pallet", 3], ["crates", 2], ["rack", 1]],
	"store_all": [["pallet", 3], ["rack", 2], ["sacks", 3], ["barrels", 2], ["crates", 2], ["drums", 1]],
	"snares": [["worktable", 1], ["rack", 2], ["cot", 1], ["crates", 1], ["sacks", 1], ["chest", 1], ["table", 1], ["barrels", 1], ["planks", 1]],
	"pontoon": [["cot", 1], ["crates", 1]],
	"garage": [["toolbench", 1], ["parts", 2], ["drums", 2], ["pallet", 2], ["toolbox", 1], ["toolboard", 1]],
	"stalls": [["barrels", 1], ["sacks", 1], ["chest", 1], ["hay", 1]],
}
const Walls := preload("res://scripts/line/place_gorilla_walls.gd")
const LEAVES := Color(0.40, 0.35, 0.19, 12 / 255.0)
const VELVET := Color(0.36, 0.05, 0.06, 19 / 255.0)
const GOLD := Color(0.62, 0.45, 0.14, 7 / 255.0)

var chair := Vector3.ZERO            # where the Marshal's chair stands (it faces the stairs), and which way it looks
var chair_look := Vector3.FORWARD
var cupboard := Transform3D()        # his cupboard: a node of its own (place_gorilla.gd), it opens towards +Z


func _first(k: int, r: Dictionary, role: String) -> void:
	super._first(k, r, role)
	if role == "marshal":
		_marshal(k, r)
	elif role == "stalls":
		_stalls(k)
	for e: Array in OWN.get(role, []):
		put(r, str(e[0]), int(e[1]))


func make() -> void:
	super.make()
	if cfg.get("thatch", false):
		_leaf_roof()
	if fort:
		_dress_keep()
	var white := Kit.C(Kit.PLAIN, 0.74, 0.71, 0.65)                 # no white paint out here: frames and sills are plain wood or stone
	var plain: Color = cfg["trim"] if not cfg.get("stone", false) else Kit.C(Kit.CONCRETE, 0.47, 0.43, 0.35)
	if cfg.get("stone", false):                                    # nor white caps on the parapets
		for m: Kit.Geo in [shell, det]:
			for k in m.c.size():
				var c := m.c[k]
				if c.a < 0.001 and c.r > 0.70:
					m.c[k] = Color(0.46, 0.44, 0.38, Kit.CONCRETE / 255.0)
	for k in det.c.size():
		var c := det.c[k]
		if absf(c.a - white.a) < 0.001 and absf(c.r - white.r) < 0.004 and absf(c.g - white.g) < 0.004:
			det.c[k] = plain


# ================================================================ the keep from outside
## Buttresses and little corner towers, a tin roof over the great door, banners, creepers: it has stood here for a long time.
func _dress_keep() -> void:
	var top := floors * fh
	var stone: Color = cfg["wall"]
	var pale := Color(stone.r * 1.08, stone.g * 1.07, stone.b * 1.03, stone.a)
	var tin := Color(0.40, 0.27, 0.19, 7 / 255.0)
	for c: Vector2 in [Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)]:
		var out := Vector2(-1.0 if c.x < 1.0 else 1.0, -1.0 if c.y < 1.0 else 1.0)
		for ax in 2:                                                # a sloping buttress on each side of the corner
			var n := Vector3(out.x, 0, 0) if ax == 0 else Vector3(0, 0, -out.y)
			var a := Vector3(0, 0, out.y) if ax == 0 else Vector3(-out.x, 0, 0)
			var p := P(c.x, c.y, -0.4)
			for lv: Array in [[0.0, 6.4, 1.05, 0.55], [6.4, 10.4, 0.55, 0.28]]:
				var lo := p + Vector3(0, float(lv[0]), 0)
				var hi := p + Vector3(0, float(lv[1]), 0)
				var wide := a * 1.45
				var o0 := n * float(lv[2])
				var o1 := n * float(lv[3])
				shell.face(hi + o1, hi + o1 + wide, lo + o0 + wide, lo + o0, stone, n)
				shell.face(hi + o1, hi, lo, lo + o0, stone, -a)
				shell.face(hi + o1 + wide, hi + wide, lo + wide, lo + o0 + wide, stone, a)
				shell.face(hi + o1, hi + o1 + wide, hi + wide, hi, pale, Vector3.UP)
			var m := p + a * 0.72 + n * 0.30
			var hs := (a.abs() * 1.45 + n.abs() * 0.62) * 0.5
			sol.box(m.x - hs.x, m.y, m.z - hs.z, m.x + hs.x, m.y + 10.4, m.z + hs.z, "stone")
		# a round watch post hanging on the corner of the roof
		var t := P(c.x + out.x * 0.35, c.y + out.y * 0.35, 0.0)
		Walls.drum(shell, t, top - 2.7, top - 0.9, 0.25, 1.22, 12, stone)
		Walls.drum(shell, t, top - 0.9, top + 1.75, 1.22, 1.18, 12, Color(stone.r, stone.g, stone.b, Kit.MASONRY / 255.0))
		shell.tube(t + Vector3(0, top + 1.75, 0), t + Vector3(0, top + 1.95, 0), 1.32, 1.32, 16, Color(pale.r, pale.g, pale.b, Kit.CONCRETE / 255.0), true, true)
		shell.tube(t + Vector3(0, top + 1.95, 0), t + Vector3(0, top + 3.55, 0), 1.48, 0.05, 16, tin, true, false)
		shell.tube(t + Vector3(0, top + 3.5, 0), t + Vector3(0, top + 4.1, 0), 0.04, 0.03, 5, POLE)
		for q in 3:
			var dr := Vector3(out.x, 0, -out.y).normalized().rotated(Vector3.UP, (q - 1) * 0.85)
			shell.obox(Transform3D(Basis(Vector3.UP, atan2(dr.x, dr.z)), t + dr * 1.17 + Vector3(0, top + 0.75, 0)), Vector3(0.16, 0.95, 0.10), Kit.C(Kit.PLAIN, 0.04, 0.035, 0.03), 0)
		for q in 2:
			sol.cbox(t + Vector3(0, top + 0.4, 0), Vector3(2.3, 2.9, 1.0), q * PI * 0.5 + PI * 0.25, "stone")
	var f := _frame("S")
	var mid := 2.5 * bw
	# the tin roof over the great door, on two posts
	var a := fp(f, mid - 2.6, 3.05, -2.3)
	var b := fp(f, mid + 2.6, 3.05, -2.3)
	var c := fp(f, mid + 2.6, 3.85, 0.0)
	var e := fp(f, mid - 2.6, 3.85, 0.0)
	_sheet_roof(shell, a, b, c, e, tin, 1)
	shell.day = Vector2(0.45, 0)
	shell.face(a - Vector3(0, 0.05, 0), b - Vector3(0, 0.05, 0), c - Vector3(0, 0.05, 0), e - Vector3(0, 0.05, 0), Kit.C(Kit.BOARDS, 0.38, 0.30, 0.21), Vector3.DOWN)
	shell.day = Vector2(1, 0)
	sol.hull(PackedVector3Array([a, b, c, e, a + Vector3(0, 0.1, 0), b + Vector3(0, 0.1, 0), c + Vector3(0, 0.1, 0), e + Vector3(0, 0.1, 0)]), "metal")
	for s: float in [-1.0, 1.0]:
		var p := fp(f, mid + s * 2.4, 0.0, -2.15)
		shell.tube(p - Vector3(0, 0.3, 0), p + Vector3(0, 3.08, 0), 0.13, 0.11, 8, POLE, false, true)
		shell.tube(p + Vector3(0, 2.2, 0), fp(f, mid + s * 1.6, 3.1, -2.15), 0.06, 0.06, 6, POLE, true, true)
		sol.box(p.x - 0.13, p.y - 0.3, p.z - 0.13, p.x + 0.13, p.y + 3.0, p.z + 0.13, "wood")
		# the enemy's banner: grey with a black circle
		var u := mid + s * bw
		fbox(det, f, u - 0.72, u + 0.72, 10.5, 10.62, -0.30, -0.20, POLE)
		var rows := 7
		for q in rows:
			var h1 := lerpf(10.52, 5.9, float(q) / rows)
			var h0 := lerpf(10.52, 5.9, float(q + 1) / rows)
			var z1 := -0.20 - 0.05 * sin(q * 1.3)
			var z0_ := -0.20 - 0.05 * sin((q + 1) * 1.3)
			for sd: float in [1.0, -1.0]:
				det.face(fp(f, u - 0.62, h1, z1 - 0.006 * sd), fp(f, u + 0.62, h1, z1 - 0.006 * sd), fp(f, u + 0.62, h0, z0_ - 0.006 * sd), fp(f, u - 0.62, h0, z0_ - 0.006 * sd), Color(0.30, 0.31, 0.31, 19 / 255.0), (f["N"] as Vector3) * sd)
		det.tube(fp(f, u, 8.7, -0.24), fp(f, u, 8.7, -0.275), 0.43, 0.43, 24, Color(0.05, 0.05, 0.05, 16 / 255.0), false, true)
	# creepers climbing the west and east sides, moss under the battlements
	for g_: Array in [["W", 0.72], ["S", 0.06], ["E", 0.30], ["N", 0.5]]:
		var fr := _frame(g_[0])
		var ln := w if g_[0] in ["S", "N"] else d
		var at_ := float(g_[1]) * ln
		for q in 210:
			var h := pow(vis.randf(), 1.4) * 10.5
			var u := at_ + vis.randf_range(-1.0, 1.0) * (1.7 - h * 0.11) + sin(h * 0.9) * 0.5
			if u < 0.2 or u > ln - 0.2:
				continue
			leaf(det, vis, fp(fr, u, h, -0.08 - vis.randf() * 0.10), vis.randf_range(0.14, 0.32), Color(0.17, 0.27, 0.08) * vis.randf_range(0.7, 1.45))


# ================================================================ the Marshal's room
## The top floor of the keep: his chair on a carpet with plenty of room round it, a map table, his desk, and the cupboard.
func _marshal(k: int, _r: Dictionary) -> void:
	var h := k * fh
	var cu := w * 0.60
	var cv := d - 2.9
	chair = P(cu, cv, h)
	chair_look = Vector3(0, 0, 1)
	keep[k].append(Rect2(cu - 2.7, cv - 2.9, 5.4, 5.6))
	_ibox(cu - 1.9, cv - 3.6, h, cu + 1.9, cv + 1.6, h + 0.014, VELVET, 1)
	_ibox(cu - 1.75, cv - 3.45, h, cu + 1.75, cv + 1.45, h + 0.018, Color(0.44, 0.10, 0.08, VELVET.a), 1)
	for s: float in [-1.0, 1.0]:
		_ibox(cu + s * 1.6 - 0.03, cv - 3.45, h, cu + s * 1.6 + 0.03, cv + 1.45, h + 0.022, GOLD, 1)
	# the chair: big enough for a gorilla
	var wood := Rooms.DARKOAK
	var b := func(a0: float, b0: float, h0: float, a1: float, b1: float, h1: float, c: Color) -> void:
		_ibox(cu + a0, cv + b0, h + h0, cu + a1, cv + b1, h + h1, c)
	b.call(-0.78, -0.62, 0.30, 0.78, 0.62, 0.42, wood)
	b.call(-0.70, -0.58, 0.42, 0.70, 0.44, 0.56, VELVET)
	b.call(-0.78, 0.44, 0.0, 0.78, 0.62, 1.95, wood)
	b.call(-0.62, 0.40, 0.62, 0.62, 0.46, 1.78, VELVET)
	b.call(-0.86, 0.42, 1.92, 0.86, 0.66, 2.10, wood)
	for s: float in [-1.0, 1.0]:
		var x0 := s * 0.70 - 0.10
		b.call(x0, -0.62, 0.0, x0 + 0.20, -0.44, 0.92, wood)
		b.call(x0 - 0.02, -0.66, 0.88, x0 + 0.22, 0.50, 0.99, wood)
		b.call(x0 + 0.03, -0.60, 0.99, x0 + 0.17, 0.40, 1.03, VELVET)
		inn.dome(P(cu + s * 0.76, cv + 0.54, h + 2.16), Vector3(0.09, 0.10, 0.09), 9, 5, GOLD, -1.2)
		inn.dome(P(cu + s * 0.70, cv - 0.66, h + 1.0), Vector3(0.08, 0.08, 0.08), 9, 5, GOLD, -1.2)
	inn.tube(P(cu, cv + 0.40, h + 1.98), P(cu, cv + 0.37, h + 1.98), 0.16, 0.16, 14, GOLD, true, true)
	sol.box(o.x + cu - 0.78, z0 + h, o.z - cv - 0.62, o.x + cu + 0.78, z0 + h + 0.56, o.z - cv + 0.62, "wood")
	sol.box(o.x + cu - 0.78, z0 + h + 0.56, o.z - cv - 0.62, o.x + cu + 0.78, z0 + h + 1.95, o.z - cv - 0.44, "wood")
	# banners behind it, a lamp each side
	for s: float in [-1.0, 1.0]:
		var u := cu + s * 1.75
		_ibox(u - 0.55, d - T - 0.05, h + 0.55, u + 0.55, d - T - 0.02, h + 2.75, Color(0.16, 0.17, 0.18, 19 / 255.0), 0)
		inn.tube(P(u, d - T - 0.055, h + 1.8), P(u, d - T - 0.07, h + 1.8), 0.34, 0.34, 22, Color(0.03, 0.03, 0.03, 16 / 255.0), false, true)
		_ibox(u - 0.62, d - T - 0.08, h + 2.72, u + 0.62, d - T - 0.01, h + 2.80, wood, 0)
	# the cupboard on the east wall: its frame here, its doors are nodes
	var v := 3.3
	var x1 := w - T - 0.02
	keep[k].append(Rect2(w - T - 2.6, v - 1.3, 2.6, 2.6))
	cupboard = Transform3D(Basis(Vector3.UP, -PI * 0.5), P(x1 - 0.42, v, h))
	for e: Array in [[x1 - 0.04, v - 1.0, 0.0, x1, v + 1.0, 2.35], [x1 - 0.82, v - 1.0, 0.0, x1, v - 0.94, 2.35], [x1 - 0.82, v + 0.94, 0.0, x1, v + 1.0, 2.35], [x1 - 0.88, v - 1.06, 2.35, x1, v + 1.06, 2.48], [x1 - 0.82, v - 1.0, 0.0, x1, v + 1.0, 0.07]]:
		_ibox(e[0], e[1], h + float(e[2]), e[3], e[4], h + float(e[5]), wood, 0)
	_ibox(x1 - 0.60, v - 0.9, h + 1.96, x1 - 0.56, v + 0.9, h + 2.0, GOLD, 0)
	for q in 6:                                                     # uniforms on the rail
		if absf(q - 2.5) > 1.0:
			_ibox(x1 - 0.70, v - 0.82 + q * 0.29, h + 0.9, x1 - 0.20, v - 0.70 + q * 0.29, h + 1.94, Color(0.20, 0.23, 0.17, 19 / 255.0), 0)
	sol.box(o.x + x1 - 0.06, z0 + h, o.z - v - 1.0, o.x + x1, z0 + h + 2.4, o.z - v + 1.0, "wood")
	for s: float in [-1.0, 1.0]:
		sol.box(o.x + x1 - 0.82, z0 + h, o.z - v + s * 0.97 - 0.04, o.x + x1, z0 + h + 2.4, o.z - v + s * 0.97 + 0.04, "wood")
	var r: Dictionary = rooms[k][0]
	for e: Array in [["longtable", 1], ["desk", 1], ["bookcase", 2], ["files", 1], ["sofa", 1], ["cabinet", 1]]:
		put(r, str(e[0]), int(e[1]))


## Empty stalls along the east wall: partitions, a manger in each, straw on the ground.
func _stalls(k: int) -> void:
	var n := 4
	var deep := 2.7
	for i in n + 1:
		var v := lerpf(1.1, d - 1.1, float(i) / n)
		if place_at(k, w - T - deep, v - 0.08, deep, 0.16, 0):
			ib(0, 0.02, 0, deep, 0.14, 1.30, Kit.C(Kit.BOARDS, 0.37, 0.28, 0.18), 0)
			ib(0, 0, 0, 0.16, 0.16, 1.75, Rooms.OAK)
			ib(0, -0.02, 1.28, deep, 0.18, 1.36, Rooms.OAK, 0)
			isol(0, 0, deep, 0.16, 1.32, "wood", true)
	for i in n:
		var v := lerpf(1.1, d - 1.1, (i + 0.5) / n)
		if place_at(k, w - T - 0.62, v - 0.85, 0.6, 1.7, 0):
			ib(0, 0, 0.35, 0.6, 1.7, 0.78, Rooms.OAK, 0)
			ib(0.06, 0.06, 0.72, 0.54, 1.64, 0.86, Rooms.STRAW, 1)
			isol(0, 0, 0.6, 1.7, 0.80, "wood")
		for q in 26:
			var u := w - T - 0.7 - vis.randf() * 1.9
			var bs := Basis(Vector3.UP, vis.randf() * TAU)
			inn.obox(Transform3D(bs, P(u, v + vis.randf_range(-1.1, 1.1), k * fh + 0.015 + vis.randf() * 0.02)), Vector3(0.05, 0.012, vis.randf_range(0.2, 0.5)), Rooms.STRAW, 1)


# ================================================================ leaves on the roof
## Courses of palm leaves over the tin roof, hanging ragged over the edges.
func _leaf_roof() -> void:
	var h := floors * fh
	var along_u := w >= d
	var span := d if along_u else w
	var ln := w if along_u else d
	var rise := span * 0.5 * float(cfg.get("pitch", 0.46))
	var pt := func(a: float, b: float, hh: float) -> Vector3:
		return P(a, b, hh) if along_u else P(b, a, hh)
	var over := 0.75
	var slope := rise / (span * 0.5)
	var rows := 5
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		for q in rows:
			var t0 := lerpf(-over, span * 0.5, float(q) / rows)
			var t1 := lerpf(-over, span * 0.5, float(q + 1) / rows) + 0.16
			var n := roundi((ln + over * 2.0) / 0.34)
			for k in n:
				var a0 := lerpf(-over, ln + over, float(k) / n)
				var a1 := lerpf(-over, ln + over, float(k + 1) / n) + 0.05
				var g_ := vis.randf_range(0.72, 1.2)
				var c := Color(LEAVES.r * g_, LEAVES.g * g_ * vis.randf_range(0.92, 1.08), LEAVES.b * g_, LEAVES.a)
				var low := t0 - vis.randf_range(0.02, 0.26)
				var b0 := low if s == 0 else span - low
				var b1 := t1 if s == 0 else span - t1
				var lift := 0.17 + vis.randf_range(0.0, 0.05)
				var p0 := pt.call(a0, b0, h + low * slope + lift + 0.05) as Vector3
				var p1 := pt.call(a1, b0, h + low * slope + lift + 0.05) as Vector3
				var p2 := pt.call(a1, b1, h + minf(t1, span * 0.5) * slope + lift - 0.02) as Vector3
				var p3 := pt.call(a0, b1, h + minf(t1, span * 0.5) * slope + lift - 0.02) as Vector3
				shell.face(p0, p1, p2, p3, c, Vector3(0, 1, 0))
				var dn := Vector3(0, -0.12, 0)
				var out := (pt.call(0, -1.0 * sg, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)
				shell.face(p0, p1, p1 + dn, p0 + dn, Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, c.a), out)
				if q == 0:                                          # tips hanging down
					var m := (p0 + p1) * 0.5
					shell.tri(p0 + dn, p1 + dn, m + Vector3(0, -vis.randf_range(0.25, 0.50), 0), out, Color(c.r * 0.8, c.g * 0.8, c.b * 0.7, c.a))
	shell.tube(pt.call(-over, span * 0.5, h + rise + 0.20), pt.call(ln + over, span * 0.5, h + rise + 0.20), 0.15, 0.15, 7, Color(LEAVES.r * 0.7, LEAVES.g * 0.7, LEAVES.b * 0.7, LEAVES.a), true, true)
	for q in 5:
		var a := lerpf(0.0, ln, q / 4.0)
		for s: float in [-1.0, 1.0]:
			shell.tube(pt.call(a, span * 0.5 + s * 0.1, h + rise + 0.42), pt.call(a, span * 0.5 - s * 0.75, h + rise - 0.75 * slope + 0.24), 0.035, 0.035, 5, POLE, true, true)
