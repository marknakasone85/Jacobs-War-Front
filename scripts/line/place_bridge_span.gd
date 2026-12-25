extends RefCounted
## The bridge of level 10, as shapes: twelve pieces of deck with their beams, arches, rails and the walk that hangs under them, three
## stone pillars with a bay to hide in on either side of the deck, and a gate at each end. Every piece has its own mesh and its
## own solid boxes, because at the end they all fall into the river (place_bridge_fall.gd moves them).
##   plan "span": {"x0", "x1", "y0", "y1", "h", "walk", "decks": [[x, y, w, d, h], ...]}       (the decks are what ground() says)
##   make(props) fills `pieces`: {name, geo, sol, at (its middle, in the world), kind: "deck" "top" "base" "gate", i, lamps: [Vector3]}
## Its rails are edges people stop at and bullets don't (props._fence); everything else here falls.

const Kit := preload("res://scripts/line/town_kit.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const BHouse := preload("res://scripts/line/place_bridge_house.gd")
const N := 12
const TEAK := Color(0.37, 0.255, 0.165, 2 / 255.0)
const TEAK_L := Color(0.45, 0.33, 0.22, 22 / 255.0)
const WORN := Color(0.52, 0.41, 0.29, 22 / 255.0)
const STONE := Color(0.47, 0.45, 0.39, 21 / 255.0)
const DARKSTONE := Color(0.30, 0.31, 0.25, 21 / 255.0)
const ROPE := Color(0.66, 0.56, 0.36, 12 / 255.0)
const IRON := Color(0.16, 0.16, 0.16, 7 / 255.0)
const POST_H := 2.75                    # how high the posts at the pillars are, where the arches begin
const RISE := 2.7                       # and how much higher the arches go
const CUT := 3.0                        # below this height the pillars stay

var x0 := 119.0
var x1 := 181.0
var y0 := 97.5
var y1 := 104.5
var h := 8.0
var walk := 4.7
var pieces: Array = []
var pillars: Array = []                 # their x in the plan
var p                                   # the place's props (site_props.gd)
var g
var rng := RandomNumberGenerator.new()
var vis := RandomNumberGenerator.new()


static func sh(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


func make(props) -> void:
	p = props
	g = props.g
	rng.seed = 61
	vis.seed = 62
	var s: Dictionary = g.plan["span"]
	x0 = s["x0"]
	x1 = s["x1"]
	y0 = s["y0"]
	y1 = s["y1"]
	h = s["h"]
	walk = s["walk"]
	pillars = [lerpf(x0, x1, 0.25), lerpf(x0, x1, 0.5), lerpf(x0, x1, 0.75)]
	p.place = "the bridge"
	for i in N:
		_deck_piece(i)
	for k in 3:
		_pillar(k)
	_gate(0)
	_gate(1)


func _new(nm: String, kind: String, i: int, at: Vector3) -> Dictionary:
	var d := {"name": nm, "geo": Kit.Geo.new(), "sol": Kit.Sol.new(), "at": at, "kind": kind, "i": i, "lamps": []}
	pieces.append(d)
	return d


## A box from plan corner to plan corner.
func _bx(d: Dictionary, xa: float, ya: float, ha: float, xb: float, yb: float, hb: float, c: Color, surf := "", skip := 0) -> void:
	(d["geo"] as Kit.Geo).box(g.wx(xa), ha, g.wz(yb), g.wx(xb), hb, g.wz(ya), c, skip)
	if surf != "":
		(d["sol"] as Kit.Sol).box(g.wx(xa), ha, g.wz(yb), g.wx(xb), hb, g.wz(ya), surf)


func _beam(d: Dictionary, a: Vector3, b: Vector3, wide: float, high: float, c: Color) -> void:
	var f := (b - a).normalized()
	var side := f.cross(Vector3.UP).normalized() if absf(f.y) < 0.98 else Vector3.RIGHT
	(d["geo"] as Kit.Geo).obox(Transform3D(Basis(side, side.cross(f), -f), (a + b) * 0.5), Vector3(wide, high, a.distance_to(b)), c, 0)


## How high the arch is above the deck, `t` of the way from one pillar to the next.
static func arch(t: float) -> float:
	return POST_H + RISE * 4.0 * t * (1.0 - t)


# ================================================================ a piece of the deck
func _deck_piece(i: int) -> void:
	var ln := (x1 - x0) / N
	var xa := x0 + i * ln
	var xb := xa + ln
	var ym := (y0 + y1) * 0.5
	var d := _new("Deck%d" % i, "deck", i, g.W((xa + xb) * 0.5, ym, h))
	var geo: Kit.Geo = d["geo"]
	# beams along, beams across, boards, and two lanes of worn planks for the wheels
	for q in 5:
		var y := lerpf(y0 + 0.35, y1 - 0.35, q / 4.0)
		_bx(d, xa, y - 0.15, h - 0.52, xb, y + 0.15, h - 0.07, sh(TEAK, 0.72), "", 2)
	for q in 3:
		var x := xa + ln * (q + 0.5) / 3.0
		_bx(d, x - 0.15, y0 - 0.62, h - 0.84, x + 0.15, y1 + 0.62, h - 0.52, sh(TEAK, 0.82), "", 0)
	var nb := 19
	for q in nb:
		var a := xa + ln * q / nb + 0.007
		var b := xa + ln * (q + 1) / nb - 0.007
		var cut := lerpf(y0 + 2.2, y1 - 2.2, vis.randf())
		for e: Array in [[y0 - vis.randf_range(0.0, 0.10), cut - 0.004], [cut + 0.004, y1 + vis.randf_range(0.0, 0.10)]]:
			_bx(d, a, e[0], h - 0.075, b, e[1], h - vis.randf_range(0.0, 0.014), sh(TEAK_L, vis.randf_range(0.70, 1.08)), "", 1)
	for y: float in [ym - 1.05, ym + 1.05]:
		for q in 2:
			for e in 2:
				var a := xa + ln * e * 0.5 + 0.01
				_bx(d, a, y - 0.30 + q * 0.305, h - 0.01, a + ln * 0.5 - 0.02, y - 0.005 + q * 0.305, h + 0.024, sh(WORN, vis.randf_range(0.82, 1.1)), "", 1)
	geo.day = Vector2(0.45, 0.0)
	geo.face(g.W(xa, y0, h - 0.078), g.W(xb, y0, h - 0.078), g.W(xb, y1, h - 0.078), g.W(xa, y1, h - 0.078), sh(TEAK, 0.6), Vector3.DOWN)
	geo.day = Vector2(1.0, 0.0)
	(d["sol"] as Kit.Sol).box(g.wx(xa), h - 0.55, g.wz(y1), g.wx(xb), h, g.wz(y0), "wood")
	_sides(d, i, xa, xb)
	_hanging_walk(d, xa, xb)
	_struts(d, i, xa, xb)
	_cover(d, i, xa)


## Is this spot on the edge where a pillar's bay opens?
func _bay_at(x: float) -> bool:
	return pillars.any(func(c: float) -> bool: return absf(x - c) < 2.5)


## Arches, what hangs from them, and the rail.
func _sides(d: Dictionary, i: int, xa: float, xb: float) -> void:
	var span := (x1 - x0) / 4.0
	var s0 := x0 + (i / 3) * span
	var geo: Kit.Geo = d["geo"]
	for side in 2:
		var y := y0 - 0.12 if side == 0 else y1 + 0.12
		var n := 4
		for q in n:                                                # the arch: two timbers one above the other, with blocks between them
			var xp := lerpf(xa, xb, float(q) / n)
			var xq := lerpf(xa, xb, float(q + 1) / n)
			var a: Vector3 = g.W(xp, y, h + arch((xp - s0) / span))
			var b: Vector3 = g.W(xq, y, h + arch((xq - s0) / span))
			var over := (b - a).normalized() * 0.03
			_beam(d, a - over, b + over, 0.30, 0.26, sh(TEAK, vis.randf_range(0.92, 1.06)))
			_beam(d, a - over - Vector3(0, 0.44, 0), b + over - Vector3(0, 0.44, 0), 0.24, 0.18, sh(TEAK, vis.randf_range(0.82, 0.96)))
			var m := (a + b) * 0.5
			geo.box(m.x - 0.10, m.y - 0.36, m.z - 0.11, m.x + 0.10, m.y - 0.12, m.z + 0.11, sh(TEAK, 0.75), 3)
		for q in 2:                                                # timbers from the arch down to the deck
			var x := xa + (xb - xa) * (q + 0.5) / 2.0
			if _bay_at(x):                                          # (a bay is open to the deck)
				continue
			var top := h + arch((x - s0) / span) - 0.5
			_bx(d, x - 0.085, y - 0.085, h - 0.8, x + 0.085, y + 0.085, top, sh(TEAK, 0.94), "", 3)
			geo.box(g.wx(x) - 0.11, h - 0.62, g.wz(y) - 0.11, g.wx(x) + 0.11, h - 0.50, g.wz(y) + 0.11, IRON, 3)
			var to := x + (1.29 if i % 3 == 0 else -1.29)
			if i % 3 != 1 and to > xa - 0.7 and to < xb + 0.7 and not _bay_at(to):      # and a brace leaning to the middle
				_beam(d, g.W(x, y, h + 0.15), g.W(to, y, h + arch(clampf((to - s0) / span, 0.0, 1.0)) - 0.5), 0.09, 0.12, sh(TEAK, 0.84))
		for q in 4:                                                # the rail, open where a bay is
			var ra := lerpf(xa, xb, q / 4.0)
			var rb := lerpf(xa, xb, (q + 1) / 4.0)
			for c: float in pillars:                                # (a panel that reaches into a bay is shorter)
				if ra > c - 2.5 and ra < c + 2.5:
					ra = minf(c + 2.5, rb)
				if rb > c - 2.5 and rb < c + 2.5:
					rb = maxf(c - 2.5, ra)
			_rail(d, ra, rb, y, side, (q + i + side) % 3 == 0)
	if i % 3 == 1:                                                  # beams from arch to arch, and a string of paper lamps
		for q in 2:
			var x := lerpf(xa, xb, 0.14 + q * 0.72)
			var hh := h + arch((x - s0) / span) - 0.02
			_beam(d, g.W(x, y0 - 0.3, hh), g.W(x, y1 + 0.3, hh), 0.20, 0.22, sh(TEAK, 0.88))
			for e: float in [0.0, 1.0]:
				var ye := y0 - 0.1 if e == 0.0 else y1 + 0.1
				var yi := y0 + 1.1 if e == 0.0 else y1 - 1.1
				_beam(d, g.W(x, ye, hh - 1.1), g.W(x, yi, hh - 0.1), 0.12, 0.12, sh(TEAK, 0.8))
		var xm := (xa + xb) * 0.5
		var a: Vector3 = g.W(xm, y0 - 0.1, h + arch(0.5) - 0.6)
		var b: Vector3 = g.W(xm, y1 + 0.1, h + arch(0.5) - 0.6)
		var last := a
		for q in range(1, 9):
			var t := q / 8.0
			var c := a.lerp(b, t) - Vector3(0, 3.2 * t * (1.0 - t), 0)
			geo.tube(last, c, 0.010, 0.010, 4, IRON, false, false)
			if q < 8:
				BHouse._paper_lamp(geo, c, 0.05, 0.19 if q % 2 == 0 else 0.14, BHouse.PAPER[(q + i) % 4])
			last = c
		(d["lamps"] as Array).append((a + b) * 0.5 - Vector3(0, 1.5, 0))


func _rail(d: Dictionary, xa: float, xb: float, y: float, side: int, boarded: bool) -> void:
	if xb - xa < 0.15:
		return
	var yi := y + (0.16 if side == 0 else -0.16)
	for x: float in [xa, xb - 0.09]:
		_bx(d, x, yi - 0.045, h - 0.2, x + 0.09, yi + 0.045, h + 1.08, sh(TEAK, 0.9), "", 1)
	_bx(d, xa, yi - 0.055, h + 1.05, xb, yi + 0.055, h + 1.12, sh(WORN, vis.randf_range(0.84, 1.0)), "", 0)
	if boarded:                                                     # planks nailed across: you can hide behind them
		for q in 5:
			_bx(d, xa, yi - 0.02, h + 0.05 + q * 0.195, xb, yi + 0.02, h + 0.225 + q * 0.195, sh(TEAK_L, vis.randf_range(0.72, 1.02)), "", 0)
		(d["sol"] as Kit.Sol).box(g.wx(xa), h, g.wz(yi) - 0.05, g.wx(xb), h + 1.05, g.wz(yi) + 0.05, "wood")
		p.cover_boxes.append([g.W((xa + xb) * 0.5, yi, h), Vector3(xb - xa, 1.05, 0.1), 0.0, "the bridge"])
	else:
		_bx(d, xa, yi - 0.03, h + 0.55, xb, yi + 0.03, h + 0.62, sh(TEAK, 0.95), "", 0)
		_beam(d, g.W(xa, yi, h + 0.06), g.W(xb, yi, h + 1.02), 0.035, 0.06, sh(TEAK, 0.8))
		_beam(d, g.W(xa, yi, h + 1.02), g.W(xb, yi, h + 0.06), 0.035, 0.06, sh(TEAK, 0.8))
	p._fence(g.W(xa, yi, h), g.W(xb, yi, h), 1.2)


## The walk under the deck: boards on ropes, wide enough for one.
func _hanging_walk(d: Dictionary, xa: float, xb: float) -> void:
	var ym := (y0 + y1) * 0.5
	var from := maxf(xa, x0 + 4.6)
	var to := minf(xb, x1 - 4.6)
	if to - from < 0.2:
		return
	var geo: Kit.Geo = d["geo"]
	geo.day = Vector2(0.62, 0.0)
	var n := maxi(2, roundi((to - from) / 0.24))
	for q in n:
		var a := lerpf(from, to, float(q) / n) + 0.012
		var b := lerpf(from, to, float(q + 1) / n) - 0.012
		var o := vis.randf_range(-0.05, 0.05)
		_bx(d, a, ym - 0.76 + o, walk - 0.06, b, ym + 0.76 + o, walk - vis.randf_range(0.0, 0.012), sh(WORN, vis.randf_range(0.66, 1.0)), "", 0)
	for s: float in [-0.6, 0.6]:
		_bx(d, from, ym + s - 0.06, walk - 0.18, to, ym + s + 0.06, walk - 0.06, sh(TEAK, 0.75), "", 2)
	(d["sol"] as Kit.Sol).box(g.wx(from), walk - 0.16, g.wz(ym + 0.76), g.wx(to), walk, g.wz(ym - 0.76), "wood")
	for s: float in [-0.80, 0.80]:
		for q in 3:
			var x := xa + (xb - xa) * (q + 0.5) / 3.0
			if x > from and x < to:
				geo.tube(g.W(x, ym + s, walk - 0.12), g.W(x, ym + s, h - 0.6), 0.022, 0.022, 5, IRON, false, false)
		for hh: float in [0.52, 1.0]:
			geo.tube(g.W(from, ym + s, walk + hh), g.W(to, ym + s, walk + hh), 0.022, 0.022, 5, ROPE, false, false)
		var a := from
		for c: float in pillars:                                    # no rope where it goes through a pillar
			if c - 1.25 > a and c - 1.25 < to:
				p._fence(g.W(a, ym + s, walk), g.W(c - 1.25, ym + s, walk), 1.15)
			if c + 1.25 > a and c - 1.25 < to:
				a = c + 1.25
		if to > a + 0.1:
			p._fence(g.W(a, ym + s, walk), g.W(to, ym + s, walk), 1.15)
	geo.day = Vector2(1.0, 0.0)


## Timbers leaning out from the pillars, up under the deck.
func _struts(d: Dictionary, i: int, xa: float, xb: float) -> void:
	for y: float in [y0 + 0.35, y1 - 0.35]:
		if i % 3 == 0 and i > 0:                                    # east of a pillar
			_beam(d, g.W(xa + 1.2, y, walk + 0.5), g.W(xb - 0.6, y, h - 0.6), 0.22, 0.26, sh(TEAK, 0.78))
		if i % 3 == 2 and i < N - 1:                                # west of one
			_beam(d, g.W(xb - 1.2, y, walk + 0.5), g.W(xa + 0.6, y, h - 0.6), 0.22, 0.26, sh(TEAK, 0.78))


# ================================================================ places to hide on the deck
## Everything here leaves 4.2 m free in the middle: trucks, and an elephant.
func _cover(d: Dictionary, i: int, xa: float) -> void:
	var geo: Kit.Geo = d["geo"]
	var sol: Kit.Sol = d["sol"]
	var south := i % 2 == 0
	var y := y0 + 0.75 if south else y1 - 0.75
	var x := xa + 2.5
	if i % 3 == 0 and i > 0:                                        # (not in front of a bay)
		x = xa + 3.7
	elif i % 3 == 2 and i < N - 1:
		x = xa + 1.5
	var o: Vector3 = g.W(x, y, h)
	match i:
		0, 5, 11:                                                  # crates, one on top of the other
			for e: Array in [[-0.52, 0.0, 1.0], [0.50, 0.04, 0.96], [-0.1, 1.0, 0.8]]:
				p._crate(geo, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), o + Vector3(e[0], float(e[1]) + float(e[2]) * 0.5, 0)), e[2], sh(Rooms.PINE, vis.randf_range(0.8, 1.05)))
			sol.cbox(o + Vector3(0, 0.5, 0), Vector3(2.05, 1.0, 1.02), 0.0, "wood")
			sol.cbox(o + Vector3(-0.1, 1.4, 0), Vector3(0.82, 0.8, 0.82), 0.0, "wood")
			p.cover_boxes.append([o, Vector3(2.05, 1.0, 1.02), 0.0, "the bridge"])
		1, 4, 7, 10:                                               # sandbags across, on both sides
			for s in 2:
				var c: Vector3 = g.W(xa + 1.4 + s * 2.2, y0 + 0.78 if s == 0 else y1 - 0.78, h)
				Rooms.sandbags(geo, Transform3D(Basis(Vector3.UP, PI * 0.5), c), 1.26, vis)
				sol.cbox(c + Vector3(0, 0.53, 0), Vector3(1.26, 1.06, 0.62), PI * 0.5, "sand")
				p.cover_boxes.append([c, Vector3(1.26, 1.06, 0.62), PI * 0.5, "the bridge"])
		2, 8:                                                      # sacks of rice somebody left when the shooting began
			for q in 9:
				Rooms.bag(geo, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.14, 0.14)), o + Vector3(-0.45 + (q % 3) * 0.45, 0.15 + (q / 3) * 0.29, 0)), Vector3(0.52, 0.33, 0.95), Kit.C(Kit.BURLAP, 0.66, 0.58, 0.42))
			sol.cbox(o + Vector3(0, 0.45, 0), Vector3(1.45, 0.90, 0.95), 0.0, "sand")
			p.cover_boxes.append([o, Vector3(1.45, 0.90, 0.95), 0.0, "the bridge"])
		3, 9:                                                      # a handcart
			Rooms.cart(geo, Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.05), o), 1 + i % 2)
			sol.cbox(o + Vector3(0, 0.55, 0), Vector3(1.6, 1.1, 1.2), 0.0, "wood")
			p.cover_boxes.append([o, Vector3(1.6, 1.05, 1.2), 0.0, "the bridge"])
		6:                                                         # baskets of fruit
			for q in 5:
				p._basket(geo, o + Vector3(-0.6 + q * 0.6 if q < 3 else -0.3 + (q - 3) * 0.6, 0.0 if q < 3 else 0.42, vis.randf_range(-0.12, 0.12)), 0.27, q)
			sol.cbox(o + Vector3(0, 0.42, 0), Vector3(1.75, 0.84, 0.62), 0.0, "wood")
			p.cover_boxes.append([o, Vector3(1.75, 0.84, 0.62), 0.0, "the bridge"])


# ================================================================ pillars
func _pillar(k: int) -> void:
	var c: float = pillars[k]
	var ym := (y0 + y1) * 0.5
	var base := _new("Base%d" % k, "base", k, g.W(c, ym, 0.0))
	var top := _new("Top%d" % k, "top", k, g.W(c, ym, CUT))
	var hx := 1.3
	var lo := walk - 0.08
	# what stands in the river: a ship of stone with two bows
	for e: Array in [[base, -3.6, CUT, DARKSTONE], [top, CUT, lo, STONE]]:
		var col: Color = e[3]
		_bx(e[0], c - hx, y0 - 0.6, e[1], c + hx, y1 + 0.6, e[2], col, "stone", 1)
		for s: float in [-1.0, 1.0]:
			_bow(e[0], c, ym + s * (y1 - y0 + 1.2) * 0.5, s, hx, e[1], e[2], 2.3, col, e[0] == top)
	_bx(base, c - hx - 0.12, y0 - 0.7, 0.55, c + hx + 0.12, y1 + 0.7, 0.95, sh(DARKSTONE, 1.15), "", 0)      # a course that sticks out, dark from the water
	for q in 16:                                                    # what's left on it when the rest has gone (hidden in the stone until then)
		var r := vis.randf_range(0.25, 0.62)
		(base["geo"] as Kit.Geo).obox(Transform3D(Basis(Vector3(vis.randf(), 1.0, vis.randf()).normalized(), vis.randf() * TAU), g.W(c + vis.randf_range(-0.8, 0.8), ym + vis.randf_range(-3.6, 3.6), CUT + r * 0.25)), Vector3(r * 1.5, r, r), sh(STONE, vis.randf_range(0.8, 1.15)), 0)
	# two shafts with a doorway for the walk between them, joined on top
	for e: Array in [[y0 - 0.6, ym - 1.0], [ym + 1.0, y1 + 0.6]]:
		_bx(top, c - hx, e[0], lo, c + hx, e[1], h - 0.88, STONE, "stone", 1)
	_bx(top, c - hx, ym - 1.0, lo, c + hx, ym + 1.0, walk, sh(STONE, 1.05), "stone", 1)
	(top["geo"] as Kit.Geo).day = Vector2(0.5, 0.0)
	_bx(top, c - hx, ym - 1.0, h - 1.22, c + hx, ym + 1.0, h - 0.88, sh(STONE, 0.95), "stone", 0)
	(top["geo"] as Kit.Geo).day = Vector2(1.0, 0.0)
	_bx(top, c - hx - 0.14, y0 - 0.74, h - 1.10, c + hx + 0.14, ym - 1.0, h - 0.86, sh(STONE, 1.1), "", 0)
	_bx(top, c - hx - 0.14, ym + 1.0, h - 1.10, c + hx + 0.14, y1 + 0.74, h - 0.86, sh(STONE, 1.1), "", 0)
	BHouse._paper_lamp(top["geo"], g.W(c, ym + 0.55, h - 1.24), 0.06, 0.13, BHouse.PAPER[1])      # a lamp in the doorway
	for side in 2:
		_bay(top, c, side)
		var y := y0 - 0.12 if side == 0 else y1 + 0.12             # the post the arches stand on
		_bx(top, c - 0.20, y - 0.20, h - 0.86, c + 0.20, y + 0.20, h + POST_H + 0.30, TEAK, "wood", 1)
		(top["geo"] as Kit.Geo).tube(g.W(c, y, h + POST_H + 0.30), g.W(c, y, h + POST_H + 0.62), 0.26, 0.02, 4, sh(TEAK, 0.7), true, true)
	_beam(top, g.W(c, y0 - 0.2, h + POST_H + 0.62), g.W(c, y1 + 0.2, h + POST_H + 0.62), 0.24, 0.28, sh(TEAK, 0.9))
	(top["lamps"] as Array).append(g.W(c, y0 - 1.3, h + 1.95))


## The pointed end of a pillar, up- or downstream.
func _bow(d: Dictionary, c: float, y: float, s: float, hx: float, lo: float, hi: float, out: float, col: Color, cap: bool) -> void:
	var geo: Kit.Geo = d["geo"]
	var a: Vector3 = g.W(c - hx, y, 0)
	var b: Vector3 = g.W(c + hx, y, 0)
	var t: Vector3 = g.W(c, y + s * out, 0)
	for e: Array in [[a, t, Vector3(-1, 0, -s * 0.6)], [t, b, Vector3(1, 0, -s * 0.6)]]:
		var p0: Vector3 = e[0]
		var p1: Vector3 = e[1]
		geo.face(p0 + Vector3(0, hi, 0), p1 + Vector3(0, hi, 0), p1 + Vector3(0, lo, 0), p0 + Vector3(0, lo, 0), col, e[2])
	var m: Vector3 = g.W(c, y, hi + (0.9 if cap else 0.0))
	geo.tri(a + Vector3(0, hi, 0), t + Vector3(0, hi, 0), m, (Vector3.UP + Vector3(-1, 0, -s) * 0.4).normalized(), sh(col, 1.08))
	geo.tri(b + Vector3(0, hi, 0), t + Vector3(0, hi, 0), m, (Vector3.UP + Vector3(1, 0, -s) * 0.4).normalized(), sh(col, 1.08))
	var pts := PackedVector3Array()
	for v: Vector3 in [a, b, t]:
		pts.append(v + Vector3(0, lo, 0))
		pts.append(v + Vector3(0, hi, 0))
	if cap:
		pts.append(m)
	(d["sol"] as Kit.Sol).hull(pts, "stone")


## A bay on top of a pillar's bow, beside the deck: a bench under a little roof, boards all round. Somewhere to sit out the rain,
## or a bullet.
func _bay(d: Dictionary, c: float, side: int) -> void:
	var s := -1.0 if side == 0 else 1.0
	var ye := y0 if side == 0 else y1                               # the deck's edge
	var geo: Kit.Geo = d["geo"]
	var sol: Kit.Sol = d["sol"]
	var out := 2.5
	var ya := minf(ye, ye + s * out)
	var yb := maxf(ye, ye + s * out)
	var hx := 2.5
	for q in 9:                                                     # its floor
		var a := ya + (yb - ya) * q / 9.0 + 0.006
		var b := ya + (yb - ya) * (q + 1) / 9.0 - 0.006
		_bx(d, c - hx, a, h - 0.09, c + hx, b, h - vis.randf_range(0.0, 0.012), sh(TEAK_L, vis.randf_range(0.76, 1.05)), "", 0)
	sol.box(g.wx(c - hx), h - 0.30, g.wz(yb), g.wx(c + hx), h, g.wz(ya), "wood")
	for x: float in [c - hx + 0.15, c - 0.9, c + 0.9, c + hx - 0.15]:      # brackets from the stone
		_beam(d, g.W(x, ye + s * (out - 0.15), h - 0.14), g.W(clampf(x, c - 1.1, c + 1.1), ye + s * 0.55, h - 1.6), 0.14, 0.16, sh(TEAK, 0.8))
		_bx(d, x - 0.07, ya, h - 0.26, x + 0.07, yb, h - 0.09, sh(TEAK, 0.8), "", 2)
	# boards round it, chest high
	for e: Array in [[c - hx, ye + s * out - 0.05, c + hx, ye + s * out + 0.05], [c - hx - 0.05, ya, c - hx + 0.05, yb], [c + hx - 0.05, ya, c + hx + 0.05, yb]]:
		for q in 5:
			_bx(d, e[0], e[1], h + q * 0.2, e[2], e[3], h + 0.185 + q * 0.2, sh(TEAK_L, vis.randf_range(0.74, 1.06)), "", 0)
		_bx(d, float(e[0]) - 0.03, float(e[1]) - 0.03, h + 1.0, float(e[2]) + 0.03, float(e[3]) + 0.03, h + 1.07, sh(WORN, 0.95), "", 0)
		sol.box(g.wx(e[0]), h - 0.05, g.wz(e[3]), g.wx(e[2]), h + 1.05, g.wz(e[1]), "wood")
	p.cover_boxes.append([g.W(c, ye + s * out, h), Vector3(hx * 2.0, 1.05, 0.1), 0.0, "the bridge"])
	for x: float in [c - hx, c + hx]:
		p.cover_boxes.append([g.W(x, ye + s * out * 0.5, h), Vector3(0.1, 1.05, out), 0.0, "the bridge"])
	# a bench along the outside
	var yo := ye + s * (out - 0.33)
	_bx(d, c - 1.7, yo - 0.21, h + 0.42, c + 1.7, yo + 0.21, h + 0.48, sh(WORN, 0.9), "", 0)
	for x: float in [c - 1.5, c, c + 1.5]:
		_bx(d, x - 0.05, yo - 0.17, h, x + 0.05, yo + 0.17, h + 0.42, sh(TEAK, 0.85), "", 1)
	sol.box(g.wx(c - 1.7), h, g.wz(yo + 0.21), g.wx(c + 1.7), h + 0.48, g.wz(yo - 0.21), "wood")
	# posts and a roof of tin, highest on the deck's side
	var r0 := h + 2.95
	var r1 := h + 2.35
	for x: float in [c - hx + 0.06, c + hx - 0.06]:
		_bx(d, x - 0.06, ye + s * out - 0.06, h, x + 0.06, ye + s * out + 0.06, r1, sh(TEAK, 0.95), "", 1)
		_bx(d, x - 0.06, ye + s * 0.12 - 0.06, h, x + 0.06, ye + s * 0.12 + 0.06, r0, sh(TEAK, 0.95), "wood", 1)
	var a: Vector3 = g.W(c - hx - 0.35, ye - s * 0.25, r0 + 0.05)
	var b: Vector3 = g.W(c + hx + 0.35, ye - s * 0.25, r0 + 0.05)
	var e2: Vector3 = g.W(c + hx + 0.35, ye + s * (out + 0.45), r1 - 0.06)
	var f: Vector3 = g.W(c - hx - 0.35, ye + s * (out + 0.45), r1 - 0.06)
	var col := Kit.C(Kit.METAL, 0.40, 0.20, 0.13)
	var nr := 26
	for q in nr:                                                    # tin in waves
		var t0 := float(q) / nr
		var t1 := float(q + 1) / nr
		var u0 := Vector3(0, 0.035 if q % 2 else 0.0, 0)
		var u1 := Vector3(0, 0.0 if q % 2 else 0.035, 0)
		geo.face(a.lerp(b, t0) + u0, a.lerp(b, t1) + u1, f.lerp(e2, t1) + u1, f.lerp(e2, t0) + u0, sh(col, 0.9 + 0.2 * absf(sin(q * 2.1))), Vector3.UP)
	geo.day = Vector2(0.5, 0.0)
	geo.face(a, b, e2, f, sh(TEAK, 0.85), Vector3.DOWN)
	geo.day = Vector2(1.0, 0.0)
	var up := Vector3(0, 0.08, 0)
	sol.hull(PackedVector3Array([a, b, e2, f, a + up, b + up, e2 + up, f + up]), "metal")
	BHouse._paper_lamp(geo, g.W(c, ye + s * 1.3, h + 2.62), 0.12, 0.20, BHouse.PAPER[(roundi(c) + side) % 4])
	if side == 1:                                                   # a shirt somebody hung up to dry. In this
		geo.hanging(g.W(c - 1.9, ye + s * 0.5, h + 2.2), g.W(c - 1.2, ye + s * 0.5, h + 2.2), Vector3(0, -0.75, 0), Kit.CK(Kit.CLOTH, BHouse.DYES[roundi(c) % 7]))


# ================================================================ the gates
## Two big posts and a beam with a wooden fish on it, a roof of planks against the rain. k: 0 = west, 1 = east.
func _gate(k: int) -> void:
	var x := x0 + 0.05 if k == 0 else x1 - 0.05
	var ym := (y0 + y1) * 0.5
	var d := _new("Gate%d" % k, "gate", k, g.W(x, ym, h))
	var geo: Kit.Geo = d["geo"]
	var ht := 5.0
	for s: float in [-1.0, 1.0]:
		var y := ym + s * 3.78                                      # (4.2 m and more between them, and no truck touches them)
		_bx(d, x - 0.26, y - 0.26, h - 1.4, x + 0.26, y + 0.26, h + ht, sh(TEAK, 0.95), "wood", 1)
		_bx(d, x - 0.36, y - 0.36, h - 1.4, x + 0.36, y + 0.36, h + 0.55, STONE, "stone", 1)
		for q in 3:
			_bx(d, x - 0.275, y - 0.275, h + 1.3 + q * 0.42, x + 0.275, y + 0.275, h + 1.42 + q * 0.42, Kit.CK(Kit.PAINT, BHouse.DYES[q]), "", 0)
		_beam(d, g.W(x, y, h + 3.5), g.W(x, y - s * 1.3, h + ht - 0.35), 0.18, 0.18, sh(TEAK, 0.85))
		BHouse._paper_lamp(geo, g.W(x, y - s * 0.95, h + ht - 0.42), 0.35, 0.26, BHouse.PAPER[0])
	_bx(d, x - 0.20, ym - 4.6, h + ht - 0.42, x + 0.20, ym + 4.6, h + ht - 0.08, sh(TEAK, 0.9), "", 0)
	_bx(d, x - 0.16, ym - 3.9, h + ht - 1.02, x + 0.16, ym + 3.9, h + ht - 0.82, sh(TEAK, 0.82), "", 0)
	for s: float in [-1.0, 1.0]:                                    # the roof
		var a: Vector3 = g.W(x + s * 1.35, ym - 5.0, h + ht + 0.10)
		var b: Vector3 = g.W(x + s * 1.35, ym + 5.0, h + ht + 0.10)
		var t0: Vector3 = g.W(x, ym - 5.2, h + ht + 1.0)
		var t1: Vector3 = g.W(x, ym + 5.2, h + ht + 1.0)
		var nb := 26
		for q in nb:
			var c0 := a.lerp(b, float(q) / nb)
			var c1 := a.lerp(b, float(q + 1) / nb - 0.004)
			var e0 := t0.lerp(t1, float(q) / nb)
			var e1 := t0.lerp(t1, float(q + 1) / nb - 0.004)
			var c := sh(Color(0.40, 0.24, 0.16, 22 / 255.0), vis.randf_range(0.76, 1.14))
			geo.face(c0, c1, e1, e0, c, Vector3(s, 1.4, 0))
			geo.face(c0, c1, c1 - Vector3(0, 0.05, 0), c0 - Vector3(0, 0.05, 0), sh(c, 0.7), Vector3(s, 0, 0))
		var dn := Vector3(0, 0.05, 0)
		geo.day = Vector2(0.5, 0.0)
		geo.face(a - dn, b - dn, t1 - dn, t0 - dn, sh(TEAK, 0.7), Vector3(-s, -1.4, 0))
		geo.day = Vector2(1.0, 0.0)
	geo.tube(g.W(x, ym - 5.3, h + ht + 1.04), g.W(x, ym + 5.3, h + ht + 1.04), 0.10, 0.10, 7, sh(TEAK, 0.75), true, true)
	for s: float in [-1.0, 1.0]:                                    # a fish on both faces: this is its river
		_fish(geo, g.W(x + s * 0.25, ym, h + ht - 0.62), s)
	(d["lamps"] as Array).append(g.W(x, ym, h + ht - 1.5))


func _fish(m: Kit.Geo, o: Vector3, s: float) -> void:
	var gold := Kit.C(Kit.PAINT, 0.86, 0.58, 0.14)
	var red := Kit.C(Kit.PAINT, 0.74, 0.20, 0.10)
	var pt := func(a: float, b: float) -> Vector3: return o + Vector3(0, b, a)
	var n := 12
	for q in n:                                                     # its body, in scales of two colours
		var t0 := float(q) / n
		var t1 := float(q + 1) / n
		var w0 := 0.36 * pow(sin(PI * (0.04 + 0.90 * t0)), 0.7)
		var w1 := 0.36 * pow(sin(PI * (0.04 + 0.90 * t1)), 0.7)
		var a0 := lerpf(-1.0, 0.85, t0)
		var a1 := lerpf(-1.0, 0.85, t1)
		m.face(pt.call(a0, w0), pt.call(a1, w1), pt.call(a1, -w1), pt.call(a0, -w0), gold if q % 2 else red, Vector3(s, 0, 0))
	m.tri(pt.call(0.78, 0.0), pt.call(1.32, 0.42), pt.call(1.12, 0.0), Vector3(s, 0, 0), red)
	m.tri(pt.call(0.78, 0.0), pt.call(1.32, -0.42), pt.call(1.12, 0.0), Vector3(s, 0, 0), red)
	m.tri(pt.call(-0.35, 0.33), pt.call(0.35, 0.32), pt.call(0.15, 0.62), Vector3(s, 0, 0), red)
	m.tube(o + Vector3(s * 0.005, 0.08, -0.72), o + Vector3(s * 0.03, 0.08, -0.72), 0.07, 0.07, 10, Kit.C(Kit.PLAIN, 0.95, 0.93, 0.84), false, true)
	m.tube(o + Vector3(s * 0.03, 0.08, -0.73), o + Vector3(s * 0.04, 0.08, -0.73), 0.035, 0.035, 8, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.05), false, true)
