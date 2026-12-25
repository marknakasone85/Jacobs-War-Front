extends RefCounted
## One house of any place, inside and out, made from its line in the plan (town_rooms.gd config() says how it looks).
## Local coordinates: u = metres east of the south-west corner, v = metres north of it, h = metres above the ground floor.
## Outer walls stand on a grid of bays (about 3.2 m); inner walls run along the same lines, so no wall ever meets a window.
## Every wall bay is a PANEL that a big explosion can knock a hole through.
## Safe on a worker thread: make() touches nothing outside this object (commit() makes the nodes, on the main thread).

const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/place_ground.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")

const T := 0.30               # outer walls
const PT := 0.16              # inner walls
const SLAB := 0.22
const SW := 1.30              # stairs: width, length on the floor, where they start
const RUN := 4.2
const VS := 1.6
const PARAPET := 1.0
const OPEN := {               # width, bottom, top
	"window": [1.15, 0.95, 2.20], "shop": [1.95, 0.80, 2.35], "door": [1.30, 0.0, 2.25], "wide": [2.10, 0.0, 2.45],
	"gate": [2.90, 0.0, 2.62], "slit": [0.36, 1.55, 2.40], "balcony": [1.25, 0.0, 2.25], "hatch": [1.6, 1.0, 2.2]}

class Light:                  # how bright a spot indoors is: sky light from the room's windows, warm light from its lamps
	var win := PackedVector3Array()
	var pow := PackedFloat32Array()
	var lamps := PackedVector3Array()
	var warm := PackedFloat32Array()
	var base := 0.30

	func light_at(p: Vector3) -> Vector2:
		var a := base
		for k in win.size():
			a += pow[k] / (1.0 + p.distance_squared_to(win[k]) * 0.42)
		var w := 0.0
		for k in lamps.size():
			w += warm[k] / (1.0 + p.distance_squared_to(lamps[k]) * 0.55)
		return Vector2(minf(a, 1.0), minf(w, 1.6))

var g: Ground
var nm := ""
var id := 0
var x := 0.0
var y := 0.0
var w := 0.0
var d := 0.0
var floors := 1
var roof := false
var z0 := 0.0
var fh := 3.0
var cfg := {}
var fort := false
var nu := 3
var nv := 3
var bw := 3.0
var bh := 3.0
var hall := -1                # the bay with the stairs
var su0 := 0.0                # the stairs' west and east side
var su1 := 0.0
var stairs_west := true       # they lean on the wall to their west
var flights := 0
var run := RUN                # how long the stairs are on the floor
var own := false              # its plan row says how it looks (an eighth field): the doors come by themselves, see _own_doors()
var rng := RandomNumberGenerator.new()          # where things go
var vis := RandomNumberGenerator.new()          # leaves and flowers: looks only
var o := Vector3.ZERO         # the south-west corner of the ground floor, in the world

var shell := Kit.Geo.new()    # walls and roof
var inn := Kit.Geo.new()      # floors, inner walls, furniture
var things := Kit.Geo.new()   # furniture
var det := Kit.Geo.new()      # shutters, pots, awnings
var glass := Kit.Geo.new()
var sol := Kit.Sol.new()
var panels: Array = []
var panes: Array = []
var posts: Array = []
var cover_boxes: Array = []   # [centre at the floor, size, yaw]
var labels: Array = []        # [text, position, normal, size]
var lamps_real: Array = []    # [position, energy, range]
var rooms: Array = []         # per floor: Array of rooms
var room_at: Array = []       # per floor: PackedInt32Array nu * nv
var keep: Array = []          # per floor: rects nobody may put furniture in
var items: Array = []         # per floor: placed furniture [rect, rot]
var openings: Array = []      # per floor: {side, at, kind}
var gaps: Array = []          # ways onto the roof through the parapet: [side, at, width]
var cfg_safe_set := false
var safe_look := Vector3.FORWARD
var safe_at := Vector3.ZERO      # in front of the headquarters' safe
var cur_floor := 0
var it_rect := Rect2()
var it_rot := 0
var it_h := 0.0


func setup(ground: Ground, line: Array, index: int, in_fort: bool) -> void:
	g = ground
	nm = line[0]
	id = index
	x = float(line[1])
	y = float(line[2])
	w = float(line[3])
	d = float(line[4])
	floors = int(line[5])
	roof = int(line[6]) == 1
	fort = in_fort
	rng.seed = hash(nm) & 0x7fffffff
	vis.seed = rng.seed + 1
	cfg = Rooms.config(line, g.plan)
	fh = float(cfg.get("fh", 3.0))
	run = float(cfg.get("run", RUN))
	own = line.size() > 7
	nu = maxi(2, roundi(w / 3.25))
	nv = maxi(2, roundi(d / 3.25))
	bw = w / nu
	bh = d / nv
	flights = floors - 1 + (1 if roof and floors >= 2 else 0)
	if flights > 0:
		hall = int(cfg.get("hall", 0))
		if hall < 0:
			hall += nu
		stairs_west = hall != nu - 1
		if stairs_west:
			su0 = T if hall == 0 else hall * bw + PT * 0.5
			su1 = su0 + SW
		else:
			su1 = w - T
			su0 = su1 - SW
	z0 = g.floor_height(nm, x, y, w, d, cfg, fort)
	o = Vector3(g.wx(x), z0, g.wz(y))
	for k in floors + 1:
		rooms.append([])
		keep.append([])
		items.append([])
		openings.append([])


# ================================================================ where things go
func P(u: float, v: float, h: float) -> Vector3:
	return Vector3(o.x + u, o.y + h, o.z - v)


## The plan position `out` metres outside a wall.
func _outside(side: String, a: float, out: float) -> Vector2:
	match side:
		"S": return Vector2(x + a, y - out)
		"N": return Vector2(x + a, y + d + out)
		"W": return Vector2(x - out, y + a)
	return Vector2(x + w + out, y + a)


func _blocked(side: String, a: float, lv: float = 0.0) -> bool:
	for k in g.houses.size():
		var r: Array = g.houses[k]
		var q := _outside(side, a, 1.0)
		if q.x > r[0] and q.x < r[2] and q.y > r[1] and q.y < r[3]:
			return g.tops.is_empty() or float(g.tops[k]) > lv + 0.4
	return false


func _outer_ground(side: String, a: float, half: float) -> float:
	var m := -1000.0
	for s: float in [-half, 0.0, half]:
		var q := _outside(side, a + s, 0.35)
		m = maxf(m, g.ground(q.x, q.y))
	return m


## Doors and windows: once every house has its place (they look out for each other).
func plan_openings() -> void:
	var fixed := {}            # "floor side bay" -> kind
	for e: Array in cfg.get("open", []):                   # [floor, side, bay, kind]
		var n := nu if e[1] in ["S", "N"] else nv
		fixed["%d%s%d" % [e[0], e[1], (int(e[2]) + n) % n]] = e[3]
	if own:
		_own_doors(fixed)
	elif floors >= 2 and not cfg.has("open_only") and not fort:
		var kk := "%dN%d" % [1, hall]
		if not fixed.has(kk) and cfg.get("back_door", true):
			fixed[kk] = "door"
	for k in floors:
		var lv := z0 + k * fh
		for side: String in ["S", "N", "W", "E"]:
			var n := nu if side in ["S", "N"] else nv
			var bl := bw if side in ["S", "N"] else bh
			for i in n:
				var at := (i + 0.5) * bl
				var kind := "window"
				var key := "%d%s%d" % [k, side, i]
				var gr := _outer_ground(side, at, 0.7)
				var stair_wall := flights > 0 and ((side == "W" and hall == 0) or (side == "E" and hall == nu - 1)) \
					and i * bh < VS + run + 0.2 and (i + 1) * bh > VS - 0.2
				if fixed.has(key):
					kind = fixed[key]
				elif stair_wall:
					kind = "slit" if (i + k) % 2 == 0 and gr < lv + 1.2 else ""
				elif gr > lv + 0.55 or _blocked(side, at, lv):
					kind = ""
				elif cfg.get("sealed", false):
					kind = "slit" if i % 2 == 0 else ""
				elif rng.randf() < float(cfg.get("blank", 0.16)):
					kind = ""
				elif k > 0 and side == "S" and cfg.get("balcony", -1) == i:
					kind = "balcony"
				if kind == "balcony" and k == 0:
					kind = "window"
				if kind == "":
					continue
				var width := minf(float(OPEN[kind][0]), bl - 0.5)
				openings[k].append({"side": side, "bay": i, "at": at, "kind": kind, "w": width})
				if kind in ["door", "wide", "gate"] and (not own or absf(lv - gr) < 1.6):
					_porch(side, at, lv, width)
	for gp: Array in cfg.get("roof_gaps", []):             # [side, metres along it, width]
		gaps.append([gp[0], float(gp[1]), float(gp[2])])
	if roof and floors == 1:                               # low roofs are reached from the terrace behind
		var at := (int(cfg.get("roof_way", nu - 2)) + 0.5) * bw
		gaps.append(["N", at, 1.7])
		_porch("N", at, z0 + fh, 1.7)


## A house described in the plan gets its doors by itself: one beside the stairs on the street ("face" S or N, on floor
## "front_floor"), another one or a shop front next to it ("shop": true), and one on the other side ("back_floor").
## "open" can still say anything else: [floor, side, bay, kind], "" = a blank wall.
func _own_doors(fixed: Dictionary) -> void:
	var put := func(k: int, side: String, i: int, kind: String) -> void:
		var key := "%d%s%d" % [k, side, posmod(i, nu)]
		if not fixed.has(key):
			fixed[key] = kind
	var face: String = cfg.get("face", "S")
	var ff := int(cfg.get("front_floor", 0))
	var way := maxi(hall, 0)
	if cfg.get("doors", true):
		put.call(ff, face, way, "door")
		if cfg.get("shop", false):
			for i in range(1, nu):
				put.call(ff, face, way + i, "wide" if i == (nu + 1) / 2 else "shop")
		elif nu >= 3:
			put.call(ff, face, way + 2, "door")
	var bf := int(cfg.get("back_floor", 1 if ff == 0 else 0))
	if bf >= 0 and bf < floors:
		put.call(bf, "N" if face == "S" else "S", way, "door")


## A landing and a flight of steps when the ground outside a door isn't level with the floor.
func _porch(side: String, at: float, lv: float, width: float) -> void:
	var q := _outside(side, at, 0.5)
	var gr := g.ground(q.x, q.y)
	var df := lv - gr
	if absf(df) < 0.04 or side in ["W", "E"]:
		return
	var half := width * 0.5 + 0.3
	var deep := 1.35
	var y0 := y + d if side == "N" else y - deep
	g.porches.append({"r": [x + at - half, y0, x + at + half, y0 + deep], "h0": lv, "h1": lv, "ax": 0})
	var ln := absf(df) / 0.60
	var to_east := at + half + ln < w + 0.8
	if to_east:
		g.porches.append({"r": [x + at + half, y0, x + at + half + ln, y0 + deep], "h0": lv, "h1": gr, "ax": 1})
	else:
		g.porches.append({"r": [x + at - half - ln, y0, x + at - half, y0 + deep], "h0": gr, "h1": lv, "ax": 1})


func _opening(k: int, side: String, i: int) -> Dictionary:
	for e: Dictionary in openings[k]:
		if e["side"] == side and int(e["bay"]) == i:
			return e
	return {}


# ================================================================ rooms
## Is this floor one room, with the stairs standing in it? ("open_hall": all of them, "open_floors": [0, 1])
func open_floor(k: int) -> bool:
	if cfg.get("open_hall", false):
		return true
	for e: float in cfg.get("open_floors", []):
		if int(e) == k:
			return true
	return false


func _plan_rooms(k: int) -> Array:
	var map := PackedInt32Array()
	map.resize(nu * nv)
	room_at.append(map)
	var blocks := []
	if hall >= 0 and open_floor(k):                        # a tower: one room round the stairs
		_add_room(k, 0, 0, nu, nv, true)
	elif hall >= 0:
		_add_room(k, hall, 0, hall + 1, nv, true)
		if hall > 0:
			blocks.append([0, 0, hall, nv])
		if hall < nu - 1:
			blocks.append([hall + 1, 0, nu, nv])
	else:
		blocks.append([0, 0, nu, nv])
	var walls := []            # [axis ("u" = the wall runs north at u), line, from bay, to bay, door bays]
	var most: float = float(cfg.get("room", 46.0))
	if k == 0 and cfg.has("room0"):
		most = float(cfg["room0"])
	for b: Array in blocks:
		_split(k, b, most, walls)
	if hall >= 0 and not open_floor(k):
		if hall > 0:
			walls.append(["u", hall, 0, nv, _hall_doors(k, hall - 1, hall)])
		if hall < nu - 1:
			walls.append(["u", hall + 1, 0, nv, _hall_doors(k, hall + 1, hall)])
	for wl: Array in walls:
		_inner_wall(k, wl)
	# lamps and light
	for r: Dictionary in rooms[k]:
		var c := Vector2((float(r["u0"]) + float(r["u1"])) * 0.5, (float(r["v0"]) + float(r["v1"])) * 0.5)
		if r["hall"]:
			c = Vector2((su1 + float(r["u1"])) * 0.5 if stairs_west else (su0 + float(r["u0"])) * 0.5, minf(c.y + 2.5, float(r["v1"]) - 0.9))
		var lit := rng.randf() < float(cfg.get("lit", 0.5))
		r["lamp"] = c
		r["lit"] = lit
		var l := Light.new()
		for e: Dictionary in openings[k]:
			var ij := _bay_cell(e["side"], e["bay"])
			if map[ij.y * nu + ij.x] == int(r["i"]) and e["kind"] != "slit":
				var q := _inner(e["side"], e["at"], 0.35)
				l.win.append(P(q.x, q.y, k * fh + 1.5))
				l.pow.append(0.62 * float(e["w"]) / 1.15)
		if cfg.has("daylight"):                         # how bright it is indoors away from the windows (0.30 at sunrise)
			l.base = float(cfg["daylight"])
			for q in l.pow.size():
				l.pow[q] *= 1.25
		if r["hall"] and flights > 0:
			l.base = maxf(0.34, l.base)
			if k == floors - 1 and roof:
				l.win.append(P(su0 + 0.6, VS + run, k * fh + 2.9))
				l.pow.append(0.8)
		if lit:
			l.lamps.append(P(c.x, c.y, (k + 1) * fh - SLAB - 0.45))
			l.warm.append(0.95)
		r["light"] = l
	return walls


func _add_room(k: int, i0: int, j0: int, i1: int, j1: int, is_hall: bool = false) -> void:
	var r := {"i": (rooms[k] as Array).size(), "i0": i0, "j0": j0, "i1": i1, "j1": j1, "hall": is_hall,
		"u0": T if i0 == 0 else i0 * bw + PT * 0.5, "u1": w - T if i1 == nu else i1 * bw - PT * 0.5,
		"v0": T if j0 == 0 else j0 * bh + PT * 0.5, "v1": d - T if j1 == nv else j1 * bh - PT * 0.5, "floor": k}
	rooms[k].append(r)
	for j in range(j0, j1):
		for i in range(i0, i1):
			room_at[k][j * nu + i] = r["i"]


func _split(k: int, b: Array, most: float, walls: Array) -> void:
	var cu := int(b[2]) - int(b[0])
	var cv := int(b[3]) - int(b[1])
	var area := cu * bw * cv * bh
	if area <= most or (cu < 2 and cv < 2):
		_add_room(k, b[0], b[1], b[2], b[3])
		return
	if cv * bh >= cu * bw * 0.95 and cv >= 2 or cu < 2:
		var m := int(b[1]) + cv / 2
		if cv % 2 == 1 and (k + id) % 2 == 0:
			m += 1
		_split(k, [b[0], b[1], b[2], m], most, walls)
		_split(k, [b[0], m, b[2], b[3]], most, walls)
		walls.append(["v", m, b[0], b[2], [int(b[0]) + rng.randi() % cu]])
	else:
		var m := int(b[0]) + cu / 2
		if cu % 2 == 1 and (k + id) % 2 == 1:
			m += 1
		_split(k, [b[0], b[1], m, b[3]], most, walls)
		_split(k, [m, b[1], b[2], b[3]], most, walls)
		walls.append(["u", m, b[1], b[3], [int(b[1]) + rng.randi() % cv]])


## Which bays of the wall between the hall and the rooms in column `col` get a door: one for every room, where the stairs allow.
func _hall_doors(k: int, col: int, hl: int) -> Array:
	var out := []
	var seen := {}
	var stairs_here := (stairs_west and col < hl) or (not stairs_west and col > hl)
	var order := range(nv)
	if k % 2 == 1:
		order.reverse()
	for j: int in order:
		var c := (j + 0.5) * bh
		if stairs_here and c + 0.85 > VS - 0.15 and c - 0.85 < VS + run + 0.15:
			continue
		var r: int = room_at[k][j * nu + col]
		if seen.has(r):
			continue
		seen[r] = true
		out.append(j)
	return out


func _bay_cell(side: String, i: int) -> Vector2i:
	match side:
		"S": return Vector2i(i, 0)
		"N": return Vector2i(i, nv - 1)
		"W": return Vector2i(0, i)
	return Vector2i(nu - 1, i)


## Local position `t` metres in from the outer face of a wall.
func _inner(side: String, a: float, t: float) -> Vector2:
	match side:
		"S": return Vector2(a, t)
		"N": return Vector2(a, d - t)
		"W": return Vector2(t, a)
	return Vector2(w - t, a)


# ================================================================ walls
## A wall's frame: o = the start of its outer face at the ground floor, A = along it, N = outwards.
func _frame(side: String) -> Dictionary:
	match side:
		"S": return {"o": o, "A": Vector3(1, 0, 0), "N": Vector3(0, 0, 1)}
		"N": return {"o": o + Vector3(0, 0, -d), "A": Vector3(1, 0, 0), "N": Vector3(0, 0, -1)}
		"W": return {"o": o, "A": Vector3(0, 0, -1), "N": Vector3(-1, 0, 0)}
	return {"o": o + Vector3(w, 0, 0), "A": Vector3(0, 0, -1), "N": Vector3(1, 0, 0)}


static func fp(f: Dictionary, a: float, h: float, t: float) -> Vector3:
	return (f["o"] as Vector3) + (f["A"] as Vector3) * a + Vector3(0, h, 0) - (f["N"] as Vector3) * t


## A flat piece of a wall face at depth t: s = 1 looks outwards, -1 inwards.
static func fq(m: Kit.Geo, f: Dictionary, a0: float, a1: float, h0: float, h1: float, t: float, s: float, col: Color) -> void:
	if a1 - a0 < 0.004 or h1 - h0 < 0.004:
		return
	var n: Vector3 = (f["N"] as Vector3) * s
	var right := Vector3.UP.cross(n)
	if right.dot(f["A"]) > 0.0:
		m.quad(fp(f, a0, h1, t), fp(f, a1, h1, t), fp(f, a1, h0, t), fp(f, a0, h0, t), n, col)
	else:
		m.quad(fp(f, a1, h1, t), fp(f, a0, h1, t), fp(f, a0, h0, t), fp(f, a1, h0, t), n, col)


## A box standing on a wall frame.
static func fbox(m: Kit.Geo, f: Dictionary, a0: float, a1: float, h0: float, h1: float, t0: float, t1: float, col: Color, skip: int = 0) -> void:
	var p := fp(f, a0, h0, t0)
	var q := fp(f, a1, h1, t1)
	m.box(minf(p.x, q.x), minf(p.y, q.y), minf(p.z, q.z), maxf(p.x, q.x), maxf(p.y, q.y), maxf(p.z, q.z), col, skip)


func _sbox(f: Dictionary, a0: float, a1: float, h0: float, h1: float, t0: float, t1: float, surf: String, tag: int) -> void:
	if a1 - a0 < 0.02 or h1 - h0 < 0.02:
		return
	var p := fp(f, a0, h0, t0)
	var q := fp(f, a1, h1, t1)
	sol.box(minf(p.x, q.x), minf(p.y, q.y), minf(p.z, q.z), maxf(p.x, q.x), maxf(p.y, q.y), maxf(p.z, q.z), surf, tag)


func _wall_surface() -> String:
	return "stone" if fort or cfg.get("stone", false) else "concrete"


## The sides with the "front" colour, stone frames and little balconies.
func fronts() -> Array:
	return cfg.get("fronts", ["S", "N"])


func _outer_walls(k: int) -> void:
	var col_out: Color = cfg["wall"]
	if k > 0 and cfg.has("wall2"):
		col_out = cfg["wall2"]
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side in ["S", "N"] else nv
		var bl := bw if side in ["S", "N"] else bh
		var col_side: Color = cfg["front"] if cfg.has("front") and side in fronts() else col_out
		for i in n:
			var a0 := i * bl
			var a1 := (i + 1) * bl
			if side in ["W", "E"]:                     # the long walls run between the front and the back
				a0 = maxf(a0, T)
				a1 = minf(a1, d - T)
			var ij := _bay_cell(side, i)
			var r: Dictionary = rooms[k][room_at[k][ij.y * nu + ij.x]]
			_panel(k, f, a0, a1, _opening(k, side, i), T, col_side, r, r, side)


func _inner_wall(k: int, wl: Array) -> void:
	var line := int(wl[1])
	var along_v: bool = wl[0] == "u"
	var f := {}
	if along_v:
		f = {"o": P(line * bw + PT * 0.5, 0, 0), "A": Vector3(0, 0, -1), "N": Vector3(1, 0, 0)}
	else:
		f = {"o": P(0, line * bh + PT * 0.5, 0), "A": Vector3(1, 0, 0), "N": Vector3(0, 0, -1)}
	var bl := bh if along_v else bw
	var full := d if along_v else w
	for i in range(int(wl[2]), int(wl[3])):
		var a0 := maxf(i * bl, T) if i == 0 else i * bl
		var a1 := minf((i + 1) * bl, full - T)
		var op := {}
		if i in (wl[4] as Array):
			op = {"side": "", "bay": i, "at": (i + 0.5) * bl, "kind": "door", "w": 1.30}
			for s: float in [-1.0, 1.0]:                # keep both sides of the doorway clear
				var m := line * (bw if along_v else bh)
				var c := float(op["at"])
				if along_v:
					keep[k].append(Rect2(m if s > 0 else m - 1.25, c - 0.85, 1.25, 1.7))
				else:
					keep[k].append(Rect2(c - 0.85, m if s > 0 else m - 1.25, 1.7, 1.25))
		wl.append([a0, a1, op, f, i])


func _draw_inner_walls(k: int, walls: Array) -> void:
	for wl: Array in walls:
		var along_v: bool = wl[0] == "u"
		var line := int(wl[1])
		for q in range(5, wl.size()):
			var e: Array = wl[q]
			var i := int(e[4])
			var ra: Dictionary                     # the room the outer face looks into, and the one behind
			var rb: Dictionary
			if along_v:
				ra = rooms[k][room_at[k][i * nu + line]]
				rb = rooms[k][room_at[k][i * nu + line - 1]]
			else:
				ra = rooms[k][room_at[k][line * nu + i]]
				rb = rooms[k][room_at[k][(line - 1) * nu + i]]
			_panel(k, e[3], e[0], e[1], e[2], PT, cfg["wall"], ra, rb, "")


## One bay of wall. Outer walls (side != "") have daylight outside; inner walls look into two rooms.
func _panel(k: int, f: Dictionary, a0: float, a1: float, op: Dictionary, th: float, col: Color, ra: Dictionary, rb: Dictionary, side: String) -> void:
	var pid := panels.size()
	var m := shell if side != "" else inn
	var start := m.i.size()
	var dstart := det.i.size()
	var h0 := k * fh
	var top := h0 + fh                                  # outside: up to the next floor
	var ceil := h0 + fh - (SLAB if roof or k < floors - 1 else 0.0)
	var out_top := top if side != "" else ceil
	var col_a := col if side != "" else _room_wall(ra)
	var col_b := _room_wall(rb)
	var tag := id * 1000 + pid
	var surf := _wall_surface() if side != "" else "concrete"
	var band := side != "" and k == 0 and cfg.has("band") or (own and cfg.has("band") and k == int(cfg.get("front_floor", 0)) and side == str(cfg.get("face", "S")))
	var l0 = null if side != "" else ra["light"]
	if op.is_empty():
		m.lit = l0
		if side != "":
			fq(m, f, a0, a1, h0, out_top, 0.0, 1.0, col_a)
		else:
			_lit_wall(m, f, a0, a1, h0, out_top, 0.0, 1.0, col_a)
		m.lit = rb["light"]
		_lit_wall(m, f, a0, a1, h0, ceil, th, -1.0, col_b)
		_sbox(f, a0, a1, h0, top, 0.0, th, surf, tag)
	else:
		var kind: String = op["kind"]
		var c := float(op["at"])
		var ow := float(op["w"]) * 0.5
		var b0 := h0 + float(OPEN[kind][1])
		var b1 := h0 + minf(float(OPEN[kind][2]) * float(cfg.get("tall", 1.0)), fh - 0.4)
		if kind == "gate" and fh > 3.5:
			b1 = h0 + 3.3
		for pass_ in 2:
			var s := 1.0 if pass_ == 0 else -1.0
			var t := 0.0 if pass_ == 0 else th
			var cc := col_a if pass_ == 0 else col_b
			var tp := out_top if pass_ == 0 else ceil
			m.lit = l0 if pass_ == 0 else rb["light"]
			fq(m, f, a0, c - ow, h0, b1, t, s, cc)
			fq(m, f, c + ow, a1, h0, b1, t, s, cc)
			fq(m, f, a0, c - ow, b1, tp, t, s, cc)
			fq(m, f, c - ow, c + ow, b1, tp, t, s, cc)
			fq(m, f, c + ow, a1, b1, tp, t, s, cc)
			fq(m, f, c - ow, c + ow, h0, b0, t, s, cc)
		# the depth of the opening
		m.lit = rb["light"] if side == "" else null
		m.day = Vector2(0.75, 0.0)
		var up := Vector3.UP
		var A: Vector3 = f["A"]
		m.face(fp(f, c - ow, b0, 0), fp(f, c - ow, b1, 0), fp(f, c - ow, b1, th), fp(f, c - ow, b0, th), col_a, A)
		m.face(fp(f, c + ow, b0, 0), fp(f, c + ow, b1, 0), fp(f, c + ow, b1, th), fp(f, c + ow, b0, th), col_a, -A)
		m.face(fp(f, c - ow, b1, 0), fp(f, c + ow, b1, 0), fp(f, c + ow, b1, th), fp(f, c - ow, b1, th), col_a, -up)
		m.face(fp(f, c - ow, b0, 0), fp(f, c + ow, b0, 0), fp(f, c + ow, b0, th), fp(f, c - ow, b0, th), col_a if b0 > h0 + 0.1 else Kit.C(Kit.PLAIN, 0.36, 0.33, 0.29), up)
		m.day = Vector2(1.0, 0.0)
		_sbox(f, a0, c - ow, h0, top, 0.0, th, surf, tag)
		_sbox(f, c + ow, a1, h0, top, 0.0, th, surf, tag)
		_sbox(f, c - ow, c + ow, b1, top, 0.0, th, surf, tag)
		_sbox(f, c - ow, c + ow, h0, b0, 0.0, th, surf, tag)
		m.lit = null
		if side != "":
			_dress(k, f, a0, a1, c, ow, b0, b1, kind, side, rb, pid)
	m.lit = null
	if side in ["S", "N"]:                              # the ends of the front and back walls show at the corners
		var A2: Vector3 = f["A"]
		if a0 < 0.01:
			m.face(fp(f, 0.0, h0, 0), fp(f, 0.0, out_top, 0), fp(f, 0.0, out_top, th), fp(f, 0.0, h0, th), col_a, -A2)
		if a1 > w - 0.01:
			m.face(fp(f, w, h0, 0), fp(f, w, out_top, 0), fp(f, w, out_top, th), fp(f, w, h0, th), col_a, A2)
	if band:
		var bc: Color = cfg["band"]
		var bt := h0 + 0.42
		if op.is_empty() or float(OPEN[op["kind"]][1]) > 0.42:
			fq(m, f, a0, a1, h0 - 0.4, bt, -0.012, 1.0, bc)
		else:
			fq(m, f, a0, float(op["at"]) - float(op["w"]) * 0.5, h0 - 0.4, bt, -0.012, 1.0, bc)
			fq(m, f, float(op["at"]) + float(op["w"]) * 0.5, a1, h0 - 0.4, bt, -0.012, 1.0, bc)
	var p := fp(f, a0, h0, 0.0)
	var q := fp(f, a1, ceil, th)
	panels.append({"tag": tag, "floor": k, "f": f, "a0": a0, "a1": a1, "h0": h0, "top": out_top, "ceil": ceil, "th": th, "side": side,
		"col_a": col_a, "col_b": col_b, "c": (p + q) * 0.5, "half": ((q - p) * 0.5).abs(), "ranges": [[0 if side != "" else 1, start, m.i.size() - start], [2, dstart, det.i.size() - dstart]],
		"broken": false, "la": ra["light"] if side == "" else null, "lb": rb["light"], "op": op})


## An indoor wall face in a few pieces, so the light can fall off along it.
func _lit_wall(m: Kit.Geo, f: Dictionary, a0: float, a1: float, h0: float, h1: float, t: float, s: float, col: Color) -> void:
	var am := (a0 + a1) * 0.5
	var hm := h0 + 1.4
	fq(m, f, a0, am, h0, hm, t, s, col)
	fq(m, f, am, a1, h0, hm, t, s, col)
	fq(m, f, a0, am, hm, h1, t, s, col)
	fq(m, f, am, a1, hm, h1, t, s, col)


func _room_wall(r: Dictionary) -> Color:
	if r.has("paint"):
		return r["paint"]
	var list: Array = cfg.get("inside", Rooms.INSIDE)
	r["paint"] = list[(int(r["i"]) + int(r["floor"]) * 3 + id) % list.size()]
	return r["paint"]


## Frames, glass, shutters, doors, awnings, balconies.
func _dress(k: int, f: Dictionary, a0: float, a1: float, c: float, ow: float, b0: float, b1: float, kind: String, side: String, rm: Dictionary, pid: int) -> void:
	var trim: Color = cfg["trim"]
	var white := Kit.C(Kit.PLAIN, 0.74, 0.71, 0.65)
	var h0 := k * fh
	var stone := Kit.C(Kit.CONCRETE, 0.62, 0.58, 0.51)
	var inner := _inner(side, c, 0.0)
	var lk: Vector3 = f["N"]
	var is_door := kind in ["door", "wide", "gate", "balcony"]
	# nobody puts a wardrobe in front of a window or a door
	var deep := 1.45 if is_door else 1.05
	var hw := ow + (0.25 if is_door else 0.15)
	match side:
		"S": keep[k].append(Rect2(inner.x - hw, T, hw * 2.0, deep))
		"N": keep[k].append(Rect2(inner.x - hw, d - T - deep, hw * 2.0, deep))
		"W": keep[k].append(Rect2(T, inner.y - hw, deep, hw * 2.0))
		"E": keep[k].append(Rect2(w - T - deep, inner.y - hw, deep, hw * 2.0))
	if kind == "slit":
		fbox(det, f, c - 0.02, c + 0.02, b0, b1, 0.12, 0.16, Kit.C(Kit.METAL, 0.16, 0.15, 0.14), 3)
		return
	var feet := fp(f, c, h0, T + (0.95 if is_door else 0.47))
	posts.append({"pos": feet, "look": lk, "place": nm, "floor": k, "kind": "door" if is_door and kind != "balcony" else "window"})
	var framed := own and cfg.has("surround") and side in fronts()
	if framed:                                                  # a stone frame round every opening
		var sc: Color = cfg["surround"]
		var fw := 0.15
		det.day = Vector2(1.0, 0.0)
		fbox(det, f, c - ow - fw, c - ow, maxf(b0 - 0.02, h0), b1, -0.05, 0.02, sc, 3)
		fbox(det, f, c + ow, c + ow + fw, maxf(b0 - 0.02, h0), b1, -0.05, 0.02, sc, 3)
		fbox(det, f, c - ow - fw, c + ow + fw, b1, b1 + fw + 0.03, -0.07, 0.02, sc)
		if kind == "window" and _little_balcony(k, side):
			_iron_balcony(f, maxf(a0 + 0.08, c - ow - 0.32), minf(a1 - 0.08, c + ow + 0.32), h0)
			fbox(det, f, c - ow, c + ow, h0 + 0.02, b0 - 0.05, -0.02, 0.0, trim)          # so it looks like a glass door
			fbox(det, f, c - 0.015, c + 0.015, h0 + 0.04, b0 - 0.05, -0.03, -0.02, Kit.C(Kit.PLAIN, 0.16, 0.15, 0.14), 3)
	if not is_door:
		# the frame, set back in the wall
		var t0 := 0.10
		var t1 := 0.16
		var fr := 0.055
		det.day = Vector2(0.9, 0.0)
		fbox(det, f, c - ow, c - ow + fr, b0, b1, t0, t1, trim, 3)
		fbox(det, f, c + ow - fr, c + ow, b0, b1, t0, t1, trim, 3)
		fbox(det, f, c - ow, c + ow, b1 - fr, b1, t0, t1, trim)
		fbox(det, f, c - ow, c + ow, b0, b0 + fr, t0, t1, trim)
		if kind != "hatch":
			var bars := 1 if ow < 0.7 else 2
			for q in bars:
				var bx := c - ow + ow * 2.0 * (q + 1) / (bars + 1)
				fbox(det, f, bx - 0.02, bx + 0.02, b0, b1, t0 + 0.01, t1 - 0.01, trim, 3)
			fbox(det, f, c - ow, c + ow, b0 + (b1 - b0) * 0.62, b0 + (b1 - b0) * 0.62 + 0.035, t0 + 0.01, t1 - 0.01, trim)
			var gs := glass.i.size()
			fq(glass, f, c - ow, c + ow, b0, b1, 0.13, 1.0, Color.WHITE)
			var gp := fp(f, c, (b0 + b1) * 0.5, 0.13)
			var along: Vector3 = (f["A"] as Vector3).abs()
			panes.append({"c": gp, "size": along * ow * 2.0 + Vector3(0, b1 - b0, 0) + lk.abs() * 0.05, "range": [gs, glass.i.size() - gs], "n": lk, "broken": false, "panel": pid, "owner": -1})
		det.day = Vector2(1.0, 0.0)
		fbox(det, f, c - ow - 0.08, c + ow + 0.08, b0 - 0.07, b0, -0.09, 0.10, white if not fort else stone, 0)
		if kind == "window" and cfg.get("shutters", true) and rng.randf() < 0.86:
			for s: float in [-1.0, 1.0]:
				var sa := c + s * (ow + 0.03)
				var sb := c + s * (ow * 2.0 + 0.0)
				if minf(sa, sb) > a0 + 0.05 and maxf(sa, sb) < a1 - 0.05:
					fbox(det, f, minf(sa, sb), maxf(sa, sb), b0 + 0.01, b1 - 0.01, -0.055, -0.015, trim)
		if kind == "window" and cfg.get("pots", true) and rng.randf() < 0.26:
			for q in 2 + rng.randi() % 2:
				_flowers(fp(f, c - ow + 0.25 + q * 0.33, b0, -0.02), 0.09, 0.13)
		return
	# doors: a painted surround, a worn step, and the leaf standing open inside
	if kind != "balcony" and not framed:
		var sw := 0.10
		var tc := white if not fort else stone
		fbox(det, f, c - ow - sw, c - ow, h0, b1 + sw, -0.03, 0.02, tc, 1)
		fbox(det, f, c + ow, c + ow + sw, h0, b1 + sw, -0.03, 0.02, tc, 1)
		fbox(det, f, c - ow, c + ow, b1, b1 + sw, -0.03, 0.02, tc)
	if kind == "door":
		var in_hall: bool = side in ["S", "N"] and hall >= 0 and flights > 0 and c > hall * bw and c < (hall + 1) * bw
		var hs := -1.0 if c > (w if side in ["S", "N"] else d) * 0.5 else 1.0
		if in_hall:                                             # two narrow leaves folded back outside: the stairs need the room
			for s: float in [-1.0, 1.0]:
				var sa := c + s * (ow + 0.10)
				var sb := c + s * (ow + 0.10 + ow * 0.98)
				fbox(det, f, minf(sa, sb), maxf(sa, sb), h0 + 0.03, b1, -0.07, -0.03, trim)
		else:
			var e0 := c + hs * (ow + 0.005)
			var e1 := e0 + hs * 0.05
			fbox(det, f, minf(e0, e1), maxf(e0, e1), h0 + 0.02, b1 - 0.03, T, T + 1.18, trim)
			_sbox(f, minf(e0, e1), maxf(e0, e1), h0, b1, T, T + 1.18, "wood", id * 1000 + pid)
		if side in ["S", "W"] or fort or k > 0:                 # a lamp beside the door
			var lc := c if in_hall else c - hs * (ow + 0.32)
			var lh := 0.52 if in_hall else 0.0
			var lp := fp(f, lc, h0 + 2.12 + lh, -0.12)
			fbox(det, f, lc - 0.02, lc + 0.02, h0 + 2.2 + lh, h0 + 2.24 + lh, -0.14, 0.0, Kit.C(Kit.METAL, 0.12, 0.11, 0.10))
			det.box(lp.x - 0.06, lp.y - 0.09, lp.z - 0.06, lp.x + 0.06, lp.y + 0.07, lp.z + 0.06, Kit.C(Kit.GLOW, 1.0, 0.62, 0.30) if not own else Kit.C(Kit.PLAIN, 0.72, 0.69, 0.58))
		if k == 0 and rng.randf() < 0.55 and not fort:
			_flowers(fp(f, c + hs * (ow + 0.45), h0, -0.35), 0.19, 0.36)
	elif kind == "wide":
		for s: float in [-1.0, 1.0]:                            # double doors folded back against the wall outside
			var sa := c + s * (ow + 0.10)
			var sb := c + s * (ow + 0.10 + ow * 0.62)
			fbox(det, f, minf(sa, sb), maxf(sa, sb), h0 + 0.03, b1, -0.075, -0.03, trim)
	elif kind == "balcony":
		var ba0 := maxf(a0 + 0.15, c - 1.45)
		var ba1 := minf(a1 - 0.15, c + 1.45)
		fbox(shell, f, ba0, ba1, h0 - 0.16, h0, -1.15, 0.0, Kit.C(Kit.PLASTER, 0.72, 0.69, 0.63))
		_sbox(f, ba0, ba1, h0 - 0.16, h0, -1.15, 0.0, "stone", -1)
		var iron := Kit.C(Kit.METAL, 0.10, 0.16, 0.24)
		fbox(det, f, ba0, ba1, h0 + 0.93, h0 + 0.98, -1.14, -1.09, iron)
		var nb := 14
		for q in nb + 1:
			var bx := lerpf(ba0 + 0.02, ba1 - 0.02, float(q) / nb)
			fbox(det, f, bx - 0.012, bx + 0.012, h0, h0 + 0.95, -1.125, -1.10, iron, 3)
		for s in 2:
			var bx: float = ba0 if s == 0 else ba1 - 0.05
			fbox(det, f, bx, bx + 0.05, h0 + 0.93, h0 + 0.98, -1.14, 0.0, iron)
			for q in 5:
				var tt := -1.1 + q * 0.24
				fbox(det, f, bx + 0.012, bx + 0.036, h0, h0 + 0.95, tt, tt + 0.024, iron, 3)
			_sbox(f, bx, bx + 0.05, h0, h0 + 0.98, -1.15, 0.0, "metal", -1)
		_sbox(f, ba0, ba1, h0, h0 + 0.98, -1.15, -1.09, "metal", -1)
		_flowers(fp(f, ba0 + 0.3, h0, -0.9), 0.15, 0.28)
		posts[-1]["pos"] = fp(f, c, h0, -0.5)


## "balconies": the floors (above the street) whose windows on the fronts get one.
func _little_balcony(k: int, side: String) -> bool:
	if cfg.has("sign") and side == str(cfg.get("face", "S")) and k == int(cfg.get("front_floor", 0)) + 1:
		return false                                            # it would hang in front of the sign
	for e: float in cfg.get("balconies", []):
		if int(e) == k:
			var f := _frame(side)
			var m := fp(f, (w if side in ["S", "N"] else d) * 0.5, k * fh, -0.6)
			return m.y - g.ground(g.px(m.x), g.py(m.z)) > 2.6
	return false


## A shallow iron balcony: a stone slab, a rail and thin bars. Looks only.
func _iron_balcony(f: Dictionary, a0: float, a1: float, h0: float) -> void:
	var iron := Kit.C(Kit.METAL, 0.07, 0.085, 0.08)
	var deep := -0.40
	fbox(det, f, a0, a1, h0 - 0.10, h0 + 0.01, deep, 0.0, Kit.C(Kit.CONCRETE, 0.66, 0.63, 0.56))
	for hh: float in [0.10, 0.92]:
		fbox(det, f, a0 + 0.02, a1 - 0.02, h0 + hh, h0 + hh + 0.035, deep + 0.02, deep + 0.055, iron)
	var n := maxi(4, roundi((a1 - a0) / 0.19))
	for q in n + 1:
		var b := lerpf(a0 + 0.03, a1 - 0.045, float(q) / n)
		fbox(det, f, b, b + 0.016, h0 + 0.01, h0 + 0.92, deep + 0.028, deep + 0.044, iron, 3)
	for b: float in [a0 + 0.02, a1 - 0.05]:
		fbox(det, f, b, b + 0.03, h0 + 0.92, h0 + 0.955, deep + 0.05, 0.0, iron)
		for t: float in [-0.13, -0.26]:
			fbox(det, f, b + 0.007, b + 0.023, h0 + 0.01, h0 + 0.92, t, t + 0.016, iron, 3)


func _flowers(p: Vector3, r: float, h: float) -> void:
	det.tube(p, p + Vector3(0, h, 0), r * 0.72, r, 8, Kit.C(Kit.PLAIN, 0.50, 0.23, 0.13), false, true)
	var cols := [Color(0.62, 0.05, 0.10), Color(0.70, 0.12, 0.34), Color(0.75, 0.70, 0.62), Color(0.72, 0.30, 0.06)]
	var fc: Color = cols[vis.randi() % cols.size()]
	for q in 28:
		var a := vis.randf() * TAU
		var e := sqrt(vis.randf()) * r * 1.5
		var c := p + Vector3(cos(a) * e, h + (0.15 + vis.randf() * 1.5) * r * (1.25 - 0.5 * e / r), sin(a) * e)
		leaf(det, vis, c, r * vis.randf_range(0.36, 0.60), fc if q % 3 == 0 else Color(0.13, 0.22, 0.07))


## One small two-sided leaf or petal, turned any way.
static func leaf(m: Kit.Geo, g_: RandomNumberGenerator, c: Vector3, s: float, col: Color) -> void:
	var n := Vector3(g_.randf() - 0.5, g_.randf() * 0.9 + 0.1, g_.randf() - 0.5).normalized()
	var a := n.cross(Vector3(g_.randf() - 0.5, 0.1, g_.randf() - 0.5)).normalized() * s
	var b := n.cross(a.normalized()) * s * 0.55
	var k := Kit.CK(Kit.LEAF, col * g_.randf_range(0.75, 1.2))
	m.quad(c - a, c + b, c + a, c - b, n if (c + a - (c - a)).cross(b + a).dot(n) > 0.0 else -n, k)
	m.quad(c - b, c + a, c + b, c - a, -n if (c + a - (c - a)).cross(b + a).dot(n) > 0.0 else n, k)


# ================================================================ floors, ceilings, stairs, roofs
func _hole(k: int) -> Rect2:                       # the stairwell in the slab under floor k
	if flights <= 0 or k < 1 or k > flights:
		return Rect2()
	return Rect2(su0, VS + 0.9, SW, run - 0.9)


## A floor or a ceiling, in squares small enough for the light to vary, with the stairwell left out.
func _sheet(m: Kit.Geo, u0: float, v0: float, u1: float, v1: float, h: float, up: bool, hole: Rect2, col: Color, step: float = 1.7, well: Rect2 = Rect2()) -> void:
	var us := [u0, u1]
	var vs := [v0, v1]
	var cu := maxi(1, roundi((u1 - u0) / step))
	var cv := maxi(1, roundi((v1 - v0) / step))
	for i in range(1, cu):
		us.append(lerpf(u0, u1, float(i) / cu))
	for i in range(1, cv):
		vs.append(lerpf(v0, v1, float(i) / cv))
	var has := hole.size.x > 0.0 and hole.position.x < u1 and hole.end.x > u0
	if has:
		us.append_array([hole.position.x, hole.end.x])
		vs.append_array([hole.position.y, hole.end.y])
	var has2 := well.size.x > 0.0 and well.position.x < u1 and well.end.x > u0
	if has2:
		us.append_array([well.position.x, well.end.x])
		vs.append_array([well.position.y, well.end.y])
	var ul := Ground._lines(us, u0, u1)
	var vl := Ground._lines(vs, v0, v1)
	var n := Vector3.UP if up else Vector3.DOWN
	for j in vl.size() - 1:
		for i in ul.size() - 1:
			if has and hole.has_point(Vector2((ul[i] + ul[i + 1]) * 0.5, (vl[j] + vl[j + 1]) * 0.5)):
				continue
			if has2 and well.has_point(Vector2((ul[i] + ul[i + 1]) * 0.5, (vl[j] + vl[j + 1]) * 0.5)):
				continue
			var a := P(ul[i], vl[j + 1], h)
			var b := P(ul[i + 1], vl[j + 1], h)
			var c := P(ul[i + 1], vl[j], h)
			var e := P(ul[i], vl[j], h)
			if up:
				m.quad(a, b, c, e, n, col)
			else:
				m.quad(e, c, b, a, n, col)


## The open middle of a hall with a gallery round it: "well": [u, v, width, depth, up to floor k]. (Rooms draws the railing.)
func _well(k: int) -> Rect2:
	var e: Array = cfg.get("well", [])
	if e.is_empty() or k < 1 or k > int(e[4]):
		return Rect2()
	return Rect2(e[0], e[1], e[2], e[3])


func _holed(k: int, holes: Array, surf: String) -> void:
	var us := [T * 0.5, w - T * 0.5]
	var vs := [T * 0.5, d - T * 0.5]
	for r: Rect2 in holes:
		if r.size.x > 0.0:
			us.append_array([r.position.x, r.end.x])
			vs.append_array([r.position.y, r.end.y])
	var ul := Ground._lines(us, T * 0.5, w - T * 0.5)
	var vl := Ground._lines(vs, T * 0.5, d - T * 0.5)
	for j in vl.size() - 1:
		var i := 0
		while i < ul.size() - 1:
			var open := func(q: int) -> bool:
				return holes.any(func(r: Rect2) -> bool: return r.has_point(Vector2((ul[q] + ul[q + 1]) * 0.5, (vl[j] + vl[j + 1]) * 0.5)))
			if open.call(i):
				i += 1
				continue
			var n := i + 1
			while n < ul.size() - 1 and not open.call(n):
				n += 1
			sol.box(o.x + ul[i], z0 + k * fh - SLAB, o.z - vl[j + 1], o.x + ul[n], z0 + k * fh, o.z - vl[j], surf)
			i = n


func _well_edges(k: int, r: Rect2) -> void:
	var h := k * fh
	var e := Kit.C(Kit.PLASTER, 0.72, 0.69, 0.63)
	var dn := Vector3(0, -SLAB - 0.12, 0)
	var c := [P(r.position.x, r.position.y, h), P(r.end.x, r.position.y, h), P(r.end.x, r.end.y, h), P(r.position.x, r.end.y, h)]
	var n := [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)]
	inn.lit = rooms[k - 1][0]["light"]
	for q in 4:
		var a: Vector3 = c[q]
		var b: Vector3 = c[(q + 1) % 4]
		inn.face(a, b, b + dn, a + dn, e, n[q])
	inn.lit = null


func _slab(k: int) -> void:                        # what floor k stands on (k = floors: the roof)
	var h := k * fh
	var hole := _hole(k)
	var well := _well(k)
	var surf := "stone" if k == 0 or k == floors or fort else String(cfg.get("floor_surface", "wood"))
	if k == 0:
		sol.box(o.x, z0 - 1.0, o.z - d, o.x + w, z0, o.z, surf)
	else:
		var lo := h - SLAB
		if well.size.x > 0.0:
			_holed(k, [hole, well], surf)
		elif hole.size.x <= 0.0:
			sol.box(o.x + T * 0.5, z0 + lo, o.z - d + T * 0.5, o.x + w - T * 0.5, z0 + h, o.z - T * 0.5, surf)
		else:
			for r: Rect2 in [Rect2(T * 0.5, T * 0.5, w - T, hole.position.y - T * 0.5), Rect2(T * 0.5, hole.end.y, w - T, d - T * 0.5 - hole.end.y),
					Rect2(T * 0.5, hole.position.y, hole.position.x - T * 0.5, hole.size.y), Rect2(hole.end.x, hole.position.y, w - T * 0.5 - hole.end.x, hole.size.y)]:
				if r.size.x > 0.02 and r.size.y > 0.02:
					sol.box(o.x + r.position.x, z0 + lo, o.z - r.end.y, o.x + r.end.x, z0 + h, o.z - r.position.y, surf)
	# the finish, room by room, and the ceiling of the rooms below
	if k < floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			var fu0 := T if int(r["i0"]) == 0 else int(r["i0"]) * bw
			var fu1 := w - T if int(r["i1"]) == nu else int(r["i1"]) * bw
			var fv0 := T if int(r["j0"]) == 0 else int(r["j0"]) * bh
			var fv1 := d - T if int(r["j1"]) == nv else int(r["j1"]) * bh
			_sheet(inn, fu0, fv0, fu1, fv1, h, true, hole, _floor_col(k, r), 1.7, well)
		inn.lit = null
	if k > 0:
		var below: Array = rooms[k - 1]
		var cc := Kit.C(Kit.PLASTER, 0.70, 0.67, 0.61) if not cfg.get("beams", true) else Kit.C(Kit.BOARDS, 0.50, 0.43, 0.34)
		for r: Dictionary in below:
			inn.lit = r["light"]
			_sheet(inn, r["u0"], r["v0"], r["u1"], r["v1"], h - SLAB, false, hole, cc, 2.4, well)
			if cfg.get("beams", true):
				var nb := maxi(1, roundi((float(r["v1"]) - float(r["v0"])) / 1.25))
				for q in nb:
					var bv := lerpf(r["v0"], r["v1"], (q + 0.5) / nb)
					if r["hall"] and hole.size.x > 0.0 and bv > hole.position.y - 0.1 and bv < hole.end.y + 0.1:
						continue
					_ibox(r["u0"], bv - 0.06, h - SLAB - 0.13, r["u1"], bv + 0.06, h - SLAB, Kit.C(Kit.BOARDS, 0.32, 0.26, 0.20), Kit.SKIP_TOP | Kit.SKIP_PX | Kit.SKIP_NX)
		inn.lit = null
		if well.size.x > 0.0:
			_well_edges(k, well)
		if hole.size.x > 0.0:                       # the stairwell's edges
			inn.lit = rooms[mini(k, floors) - 1][0]["light"]
			var e := Kit.C(Kit.PLASTER, 0.72, 0.69, 0.63)
			var a := P(hole.position.x, hole.position.y, h)
			var b := P(hole.end.x, hole.position.y, h)
			var c := P(hole.end.x, hole.end.y, h)
			var dd := P(hole.position.x, hole.end.y, h)
			var dn := Vector3(0, -SLAB, 0)
			inn.face(a, b, b + dn, a + dn, e, Vector3(0, 0, -1))
			inn.face(b, c, c + dn, b + dn, e, Vector3(-1, 0, 0))
			inn.face(dd, a, a + dn, dd + dn, e, Vector3(1, 0, 0))
			inn.lit = null


func _floor_col(k: int, r: Dictionary) -> Color:
	if r.has("floor_col"):
		return r["floor_col"]
	if k == 0:
		return cfg.get("floor0", Rooms.TILE_RED)
	return cfg.get("floor1", Kit.C(Kit.BOARDS, 0.44, 0.37, 0.28))


## A box in local coordinates into the interior mesh.
func _ibox(u0: float, v0: float, h0: float, u1: float, v1: float, h1: float, col: Color, skip: int = 0) -> void:
	inn.box(o.x + u0, z0 + h0, o.z - v1, o.x + u1, z0 + h1, o.z - v0, col, skip)


func _stairs(k: int) -> void:                      # the flight from floor k up to floor k + 1
	var h := k * fh
	inn.lit = rooms[k][0]["light"]
	var n := 16 if fh < 3.6 else roundi(fh / 0.19)
	var treads := Kit.C(Kit.BOARDS, 0.44, 0.36, 0.27) if not (cfg.get("stone_stairs", false) or fort) else Kit.C(Kit.CONCRETE, 0.58, 0.54, 0.47)
	var sides := Kit.C(Kit.PLASTER, 0.72, 0.69, 0.63)
	for q in n:
		var v0 := VS + run * q / n
		var v1 := VS + run * (q + 1) / n
		var hh := h + fh * (q + 0.5) / n
		var lo := h + fh * q / n
		inn.quad(P(su0, v1, hh), P(su1, v1, hh), P(su1, v0 - 0.02, hh), P(su0, v0 - 0.02, hh), Vector3.UP, treads)
		inn.quad(P(su0, v0, hh), P(su1, v0, hh), P(su1, v0, lo - 0.1), P(su0, v0, lo - 0.1), Vector3(0, 0, 1), sides)
		# the open side
		var fu := su1 if stairs_west else su0
		var nn := Vector3(1, 0, 0) if stairs_west else Vector3(-1, 0, 0)
		var under := maxf(h, h + fh * float(q) / n - 0.30) if k > 0 else h
		inn.face(P(fu, v0, hh), P(fu, v1, hh), P(fu, v1, under), P(fu, v0, under), sides, nn)
	if k > 0:
		inn.face(P(su0, VS + 0.42, h), P(su1, VS + 0.42, h), P(su1, VS + run, h + fh - 0.30), P(su0, VS + run, h + fh - 0.30), sides, Vector3(0, -1, -0.5))
	else:
		inn.face(P(su0, VS + run, h + fh), P(su1, VS + run, h + fh), P(su1, VS + run, h), P(su0, VS + run, h), sides, Vector3(0, 0, -1))
	# a handrail up the open side
	var ru := su1 + 0.03 if stairs_west else su0 - 0.03
	var ang := atan2(fh, run)
	var len2 := sqrt(fh * fh + run * run)
	inn.obox(Transform3D(Basis(Vector3.RIGHT, ang), P(ru, VS + run * 0.5, h + fh * 0.5 + 0.88)), Vector3(0.05, 0.05, len2), Kit.C(Kit.WOOD, 0.24, 0.16, 0.10))
	for q in 6:
		var vv := VS + run * (q + 0.3) / 6.0
		var hb := h + fh * (vv - VS) / run
		_ibox(ru - 0.018, vv - 0.018, hb, ru + 0.018, vv + 0.018, hb + 0.88, Kit.C(Kit.METAL, 0.12, 0.11, 0.10), 3)
	inn.lit = null
	# you walk on a smooth ramp
	var pts := PackedVector3Array()
	for u: float in [su0, su1]:
		pts.append(P(u, VS, h))
		pts.append(P(u, VS + run, h + fh))
		if k == 0:
			pts.append(P(u, VS + run, h - 0.05))
			pts.append(P(u, VS, h - 0.05))
		else:
			pts.append(P(u, VS + run, h + fh - 0.26))
			pts.append(P(u, VS + 0.36, h))
	sol.hull(pts, "wood" if not (cfg.get("stone_stairs", false) or fort) else "stone")
	keep[k].append(Rect2(su0 - 0.1, T, SW + 0.2, VS + run - T))
	# the balustrade round the hole upstairs
	if k + 1 < floors:
		inn.lit = rooms[k + 1][0]["light"]
		var h2 := (k + 1) * fh
		var b0 := su1 if stairs_west else su0 - 0.09
		_ibox(b0, VS + 0.9, h2, b0 + 0.09, VS + run, h2 + 0.92, sides, 1)
		_ibox(b0 - 0.02, VS + 0.88, h2 + 0.92, b0 + 0.11, VS + run + 0.02, h2 + 0.97, Kit.C(Kit.WOOD, 0.24, 0.16, 0.10))
		sol.box(o.x + b0, z0 + h2, o.z - VS - run, o.x + b0 + 0.09, z0 + h2 + 0.95, o.z - VS - 0.9, "concrete")
		if k + 1 >= flights:                        # nothing goes up from here: close the low end too
			_ibox(su0, VS + 0.81, h2, su1, VS + 0.9, h2 + 0.95, sides, 1)
			sol.box(o.x + su0, z0 + h2, o.z - VS - 0.9, o.x + su1, z0 + h2 + 0.95, o.z - VS - 0.81, "concrete")
		inn.lit = null


func _flat_roof() -> void:
	var h := floors * fh
	var col: Color = cfg["wall2"] if cfg.has("wall2") and floors > 1 else cfg["wall"]
	var top := Kit.C(Kit.CONCRETE, 0.66, 0.61, 0.53) if not fort else Kit.C(Kit.CONCRETE, 0.50, 0.46, 0.39)
	top = cfg.get("terrace", top)
	var hole := _hole(floors)
	_sheet(shell, 0.0, 0.0, w, d, h, true, hole, top, 40.0)
	var pt := 0.24
	var cap := Kit.C(Kit.PLASTER, 0.76, 0.74, 0.69) if not fort else Kit.C(Kit.ASHLAR, 0.50, 0.44, 0.35)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		var cuts := [[0.0, ln]] if side in ["S", "N"] else [[pt, ln - pt]]
		for gp: Array in gaps:
			if gp[0] == side:
				var g0 := float(gp[1]) - float(gp[2]) * 0.5
				var g1 := float(gp[1]) + float(gp[2]) * 0.5
				var left := []
				for c: Array in cuts:
					if float(c[0]) < g0 and float(c[1]) > g1:
						left.append_array([[c[0], g0], [g1, c[1]]])
					else:
						left.append(c)
				cuts = left
				shell.face(fp(f, float(gp[1]) - 1, h, 0), fp(f, float(gp[1]) + 1, h, 0), fp(f, float(gp[1]) + 1, h - 0.3, 0), fp(f, float(gp[1]) - 1, h - 0.3, 0), col, f["N"])
		for c: Array in cuts:
			if float(c[1]) - float(c[0]) < 0.1:
				continue
			fbox(shell, f, c[0], c[1], h, h + PARAPET - 0.07, 0.0, pt, col, 1)
			fbox(shell, f, float(c[0]) - (0.03 if side in ["S", "N"] else 0.0), float(c[1]) + (0.03 if side in ["S", "N"] else 0.0), h + PARAPET - 0.07, h + PARAPET, -0.03, pt + 0.03, cap)
			_sbox(f, c[0], c[1], h, h + PARAPET, 0.0, pt, _wall_surface(), -1)
			var np := int((float(c[1]) - float(c[0]) - 1.0) / 2.6)
			for q in np:
				var a := lerpf(float(c[0]) + 0.9, float(c[1]) - 0.9, (q + 0.5) / np)
				if flights == floors and floors >= 2 and ((side == "W" and hall == 0) or (side == "E" and hall == nu - 1)) and a > VS - 0.2 and a < VS + run + 0.6:
					continue
				posts.append({"pos": fp(f, a, h, pt + 0.48), "look": f["N"], "place": nm, "floor": floors, "kind": "roof"})
			if fort:                                # battlements
				var nm2 := int((float(c[1]) - float(c[0])) / 1.5)
				for q in nm2:
					var a := lerpf(float(c[0]), float(c[1]), (q + 0.5) / nm2)
					fbox(shell, f, a - 0.4, a + 0.4, h + PARAPET, h + PARAPET + 0.5, 0.0, pt, col, 1)
	# drain spouts
	for q in 2:
		var f := _frame("E" if q == 0 else "W")
		fbox(det, f, d * 0.3, d * 0.3 + 0.1, h + 0.02, h + 0.12, -0.35, 0.0, Kit.C(Kit.PLAIN, 0.45, 0.25, 0.16))
	if flights == floors and floors >= 2:
		_stair_hut(h)


## The little house on the roof where the stairs come out.
func _stair_hut(h: float) -> void:
	var col: Color = cfg["wall2"] if cfg.has("wall2") else cfg["wall"]
	var v0 := VS + 0.76
	var v1 := VS + run + 0.06
	var hh := h + 2.32
	var ins := Kit.C(Kit.PLASTER, 0.68, 0.65, 0.59)
	var th := 0.14
	var a0 := su0 - th if hall > 0 or not stairs_west else 0.0
	var a1 := su1 + th if stairs_west or hall < nu - 1 else w
	if not stairs_west:
		a1 = w
	shell.day = Vector2(0.9, 0)
	for e: Array in [[a0, v0 - th, su0, v1], [su1, v0 - th, a1, v1], [su0, v0 - th, su1, v0]]:
		shell.box(o.x + e[0], z0 + h, o.z - float(e[3]), o.x + e[2], z0 + hh, o.z - float(e[1]), col, 1 | 2)
		sol.box(o.x + e[0], z0 + h, o.z - float(e[3]), o.x + e[2], z0 + hh, o.z - float(e[1]), _wall_surface())
	shell.day = Vector2(1.0, 0)
	shell.box(o.x + a0 - 0.08, z0 + hh, o.z - v1 - 0.12, o.x + a1 + 0.08, z0 + hh + 0.14, o.z - v0 + th + 0.08, Kit.C(Kit.PLASTER, 0.76, 0.74, 0.69) if not fort else col)
	sol.box(o.x + a0 - 0.08, z0 + hh, o.z - v1 - 0.12, o.x + a1 + 0.08, z0 + hh + 0.14, o.z - v0 + th + 0.08, "stone")
	inn.day = Vector2(0.5, 0.0)
	inn.quad(P(su0, v0, hh), P(su1, v0, hh), P(su1, v1, hh), P(su0, v1, hh), Vector3.DOWN, ins)
	inn.day = Vector2(1.0, 0.0)
	keep[floors].append(Rect2(a0 - 0.1, v0 - 0.3, a1 - a0 + 0.2, v1 - v0 + 2.2))


## A pitched roof (tiles or tin) on open rafters; nobody walks up there.
func _gable_roof() -> void:
	var h := floors * fh
	var along_u := w >= d
	var span := d if along_u else w
	var ln := w if along_u else d
	var rise := span * 0.5 * 0.46
	var over := 0.45
	var tile: Color = cfg.get("roof_col", Kit.C(Kit.TILE, 0.62, 0.38, 0.28))
	var th := 0.14
	var under := Kit.C(Kit.BOARDS, 0.36, 0.27, 0.18)
	var pt := func(a: float, b: float, hh: float) -> Vector3:          # a along the ridge, b across
		return P(a, b, hh) if along_u else P(b, a, hh)
	var li := Light.new()
	li.base = 0.32
	for s in 2:
		var eave := -over if s == 0 else span + over
		var eh := h - over * 0.46
		var a := pt.call(-over, eave, eh) as Vector3
		var b := pt.call(ln + over, eave, eh) as Vector3
		var c := pt.call(ln + over, span * 0.5, h + rise) as Vector3
		var e := pt.call(-over, span * 0.5, h + rise) as Vector3
		var up := Vector3(0, th, 0)
		shell.face(a + up, b + up, c + up, e + up, tile, Vector3.UP)
		shell.face(a, b, b + up, a + up, under, (pt.call(0, eave, 0) as Vector3) - (pt.call(0, span * 0.5, 0) as Vector3))
		for q: Array in [[a, e, -1.0], [b, c, 1.0]]:
			shell.face(q[0], q[1], (q[1] as Vector3) + up, (q[0] as Vector3) + up, under, ((pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)) * float(q[2]))
		inn.lit = li
		inn.face(a, b, c, e, under, Vector3.DOWN)
		inn.lit = null
		shell.day = Vector2(0.6, 0)
		var ov := (pt.call(0, over, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)
		shell.day = Vector2(1.0, 0)
		sol.hull(PackedVector3Array([a, b, c, e, a + up, b + up, c + up, e + up]), "stone")
	var col: Color = cfg["wall2"] if cfg.has("wall2") and floors > 1 else cfg["wall"]
	for s in 2:
		var aa := 0.0 if s == 0 else ln
		var ai := T if s == 0 else ln - T
		var out := ((pt.call(1, 0, 0) as Vector3) - (pt.call(0, 0, 0) as Vector3)) * (-1.0 if s == 0 else 1.0)
		shell.tri(pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), out, col)
		inn.lit = li
		inn.tri(pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise), -out, Kit.C(Kit.PLASTER, 0.68, 0.64, 0.57))
		inn.lit = null
		sol.hull(PackedVector3Array([pt.call(aa, 0, h), pt.call(aa, span, h), pt.call(aa, span * 0.5, h + rise), pt.call(ai, 0, h), pt.call(ai, span, h), pt.call(ai, span * 0.5, h + rise)]), _wall_surface())
	# trusses
	inn.lit = li
	var nt := maxi(2, roundi(ln / 3.2))
	var beam := Kit.C(Kit.WOOD, 0.30, 0.21, 0.13)
	for q in nt:
		var a := ln * (q + 0.5) / nt
		var b0 := pt.call(a - 0.08, 0.0, h - 0.02) as Vector3
		var b1 := pt.call(a + 0.08, span, h + 0.18) as Vector3
		inn.box(minf(b0.x, b1.x), b0.y, minf(b0.z, b1.z), maxf(b0.x, b1.x), b1.y, maxf(b0.z, b1.z), beam)
		var c0 := pt.call(a - 0.07, span * 0.5 - 0.07, h + 0.18) as Vector3
		var c1 := pt.call(a + 0.07, span * 0.5 + 0.07, h + rise - 0.05) as Vector3
		inn.box(minf(c0.x, c1.x), c0.y, minf(c0.z, c1.z), maxf(c0.x, c1.x), c1.y, maxf(c0.z, c1.z), beam, 3)
	inn.lit = null


# ================================================================ furniture (town_rooms.gd says what goes where)
## Try to stand something `a` wide and `b` deep in a room. where: "wall" (its back to a wall) or "mid".
func place(r: Dictionary, a: float, b: float, where: String, tall: bool = false) -> bool:
	var k := int(r["floor"])
	var u0 := float(r["u0"])
	var u1 := float(r["u1"])
	var v0 := float(r["v0"])
	var v1 := float(r["v1"])
	var tries := []
	if where == "wall":
		for rot in 4:
			var ln := u1 - u0 if rot % 2 == 0 else v1 - v0
			var dp := v1 - v0 if rot % 2 == 0 else u1 - u0
			if ln < a or dp < b + 1.15:
				continue
			var s := 0.0
			while s <= ln - a + 0.001:
				match rot:
					0: tries.append([Rect2(u0 + s, v0, a, b), 0])
					1: tries.append([Rect2(u0, v0 + s, b, a), 1])
					2: tries.append([Rect2(u0 + s, v1 - b, a, b), 2])
					3: tries.append([Rect2(u1 - b, v0 + s, b, a), 3])
				s += 0.35
	else:
		for rot in 2:
			var ru := a if rot == 0 else b
			var rv := b if rot == 0 else a
			var su := u0 + 1.12
			while su + ru <= u1 - 1.12:
				var sv := v0 + 1.12
				while sv + rv <= v1 - 1.12:
					tries.append([Rect2(su, sv, ru, rv), rot * 1])
					sv += 0.4
				su += 0.4
	var n := tries.size()
	for q in mini(n, 90):
		var j := q + rng.randi() % (n - q)
		var e: Array = tries[j]
		tries[j] = tries[q]
		if fits(k, e[0], e[1], where == "wall"):
			_take(k, e[0], e[1])
			return true
	return false


func fits(k: int, rc: Rect2, rot: int, wall: bool) -> bool:
	for q: Rect2 in keep[k]:
		if q.intersects(rc):
			return false
	for e: Array in items[k]:
		var other: Rect2 = e[0]
		var grow := 0.02 if wall and int(e[1]) == rot and e[2] else 1.15
		if other.grow(grow).intersects(rc):
			return false
	return true


func _take(k: int, rc: Rect2, rot: int, wall: bool = true) -> void:
	items[k].append([rc, rot, wall])
	cur_floor = k
	it_rect = rc
	it_rot = rot
	it_h = k * fh


## Put something exactly there if it fits (rows of desks, beds, crates).
func place_at(k: int, u: float, v: float, a: float, b: float, rot: int, gap: float = 0.0) -> bool:
	var rc := Rect2(u, v, a if rot % 2 == 0 else b, b if rot % 2 == 0 else a)
	if own and k < floors and not Rect2(T, T, w - T * 2.0, d - T * 2.0).encloses(rc):
		return false
	for q: Rect2 in keep[k]:
		if q.intersects(rc):
			return false
	for e: Array in items[k]:
		if (e[0] as Rect2).grow(gap).intersects(rc):
			return false
	_take(k, rc, rot, false)
	return true


func _uv(a: float, b: float) -> Vector2:
	match it_rot:
		0: return Vector2(it_rect.position.x + a, it_rect.position.y + b)
		1: return Vector2(it_rect.position.x + b, it_rect.position.y + a)
		2: return Vector2(it_rect.position.x + a, it_rect.end.y - b)
	return Vector2(it_rect.end.x - b, it_rect.position.y + a)


## Draw a box of the current piece of furniture: a along the wall, b out from it, h up.
func ib(a0: float, b0: float, h0: float, a1: float, b1: float, h1: float, col: Color, skip: int = 1) -> void:
	var p := _uv(a0, b0)
	var q := _uv(a1, b1)
	_ibox(minf(p.x, q.x), minf(p.y, q.y), it_h + h0, maxf(p.x, q.x), maxf(p.y, q.y), it_h + h1, col, skip)


func ic(a: float, b: float, h0: float, h1: float, r0: float, r1: float, sides: int, col: Color) -> void:
	var p := _uv(a, b)
	inn.tube(P(p.x, p.y, it_h + h0), P(p.x, p.y, it_h + h1), r0, r1, sides, col, false, true)


## Its solid shape; cover = people can fight from behind it.
func isol(a0: float, b0: float, a1: float, b1: float, h: float, surf: String = "wood", cover: bool = false, h0: float = 0.0) -> void:
	var p := _uv(a0, b0)
	var q := _uv(a1, b1)
	sol.box(o.x + minf(p.x, q.x), z0 + it_h + h0, o.z - maxf(p.y, q.y), o.x + maxf(p.x, q.x), z0 + it_h + h, o.z - minf(p.y, q.y), surf)
	if cover:
		cover_boxes.append([P((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, it_h), Vector3(absf(p.x - q.x), h, absf(p.y - q.y)), 0.0, nm])


func set_light(r: Dictionary) -> void:
	inn.lit = r["light"]


# ================================================================ all of it
func make() -> void:
	var walls_by_floor := []
	for k in floors:
		walls_by_floor.append(_plan_rooms(k))
	for k in floors:
		_outer_walls(k)
		_draw_inner_walls(k, walls_by_floor[k])
		_slab(k)
		if k < flights:
			_stairs(k)
	if hall >= 0:
		for k in floors:                             # the hall stays clear
			var r: Dictionary = rooms[k][0]
			var hw := float(r["u1"]) - float(r["u0"]) if not open_floor(k) else SW + 1.3
			keep[k].append(Rect2(float(r["u0"]), T, hw, minf(VS + run + 1.8, d - T * 2.0)))
	if roof:
		_slab(floors)
		_flat_roof()
	else:
		_gable_roof()
	_front()
	if g.plinths:
		_plinth()
	if own and roof and cfg.has("surround"):
		_cornice()
	var rooms_mesh := inn
	inn = things                                         # (the furniture code draws into `inn`)
	for k in floors:
		for r: Dictionary in rooms[k]:
			inn.lit = r["light"]
			_lamp(k, r)
			Rooms.furnish(self, k, r)
			inn.lit = null
	inn = rooms_mesh
	if roof:
		Rooms.rooftop(self)


func _lamp(k: int, r: Dictionary) -> void:
	var c: Vector2 = r["lamp"]
	var top := (k + 1) * fh - SLAB
	var bulb := Kit.C(Kit.GLOW, 1.0, 0.66, 0.34) if r["lit"] else Kit.C(Kit.PLAIN, 0.6, 0.58, 0.52)
	_ibox(c.x - 0.008, c.y - 0.008, top - 0.34, c.x + 0.008, c.y + 0.008, top, Kit.C(Kit.METAL, 0.08, 0.08, 0.08), 3)
	inn.tube(P(c.x, c.y, top - 0.46), P(c.x, c.y, top - 0.32), 0.20, 0.05, 10, Kit.C(Kit.METAL, 0.13, 0.20, 0.22), false, false)
	inn.dome(P(c.x, c.y, top - 0.45), Vector3(0.055, 0.055, 0.055), 8, 4, bulb, -PI * 0.5)


## Where the ground outside is lower than the floor, the walls go on down to it.
func _plinth() -> void:
	var col: Color = cfg["band"] if cfg.has("band") else Kit.C(Kit.CONCRETE, 0.60, 0.57, 0.51)
	for side: String in ["S", "N", "W", "E"]:
		var f := _frame(side)
		var n := nu if side in ["S", "N"] else nv
		var bl := bw if side in ["S", "N"] else bh
		for i in n:
			var lo := 1.0e9
			for t: float in [0.02, 0.5, 0.98]:
				var q := _outside(side, (i + t) * bl, 0.05)
				lo = minf(lo, g.ground(q.x, q.y))
			if lo < z0 - 0.03:
				fbox(shell, f, i * bl, (i + 1) * bl, lo - z0 - 0.3, 0.0, 0.0, 0.3, col, 3)
				_sbox(f, i * bl, (i + 1) * bl, lo - z0 - 0.3, -0.01, 0.0, 0.3, "stone", -1)


## A stone moulding under the parapet on the fronts; "grand": bands between the floors and dressed stones up the corners too.
func _cornice() -> void:
	var sc: Color = cfg["surround"]
	var top := floors * fh
	var grand: bool = cfg.get("grand", false)
	for side: String in (["S", "N", "W", "E"] if grand else fronts()):
		var f := _frame(side)
		var ln := w if side in ["S", "N"] else d
		fbox(det, f, -0.02, ln + 0.02, top - 0.16, top - 0.02, -0.13, 0.0, sc)
		fbox(det, f, 0.0, ln, top - 0.30, top - 0.16, -0.06, 0.0, sc)
		if not grand:
			continue
		fbox(shell, f, -0.06, ln + 0.06, top - 0.02, top + 0.10, -0.34, 0.0, sc)
		for k in range(1, floors):
			fbox(shell, f, 0.0, ln, k * fh - 0.16, k * fh + 0.06, -0.09, 0.0, sc)
		for c: float in [0.0, ln - 0.7]:
			var h := 0.0
			var q := 0
			while h < top - 0.5:
				var wide := 0.7 if q % 2 == 0 else 0.46
				fbox(det, f, c if c < 0.1 else ln - wide, wide if c < 0.1 else ln, h + 0.01, h + 0.43, -0.05, 0.0, Kit.C(Kit.CONCRETE, 0.66 + 0.04 * sin(q * 2.3), 0.62, 0.54))
				h += 0.45
				q += 1


## Signs and awnings on the street side.
func _front() -> void:
	var side: String = cfg.get("face", "S")
	var ff := int(cfg.get("front_floor", 0))
	var up := ff * fh
	var f := _frame(side)
	var n := nu if side in ["S", "N"] else nv
	var bl := bw if side in ["S", "N"] else bh
	if cfg.has("awning"):
		var ac: Color = cfg["awning"]
		for i in n:
			var e := _opening(ff, side, i)
			if e.is_empty() or not (e["kind"] in ["shop", "wide"]):
				continue
			var a0 := i * bl + 0.12
			var a1 := (i + 1) * bl - 0.12
			var p0 := fp(f, a0, up + 2.86, 0.0)
			var p1 := fp(f, a1, up + 2.86, 0.0)
			var q0 := fp(f, a0, up + 2.40, -1.35)
			var q1 := fp(f, a1, up + 2.40, -1.35)
			var c := Kit.CK(Kit.STRIPES, ac)
			det.face(p0, p1, q1, q0, c, Vector3.UP)
			det.day = Vector2(0.55, 0.0)
			det.face(p0, p1, q1, q0, c, Vector3.DOWN)
			det.day = Vector2(1, 0)
			var dn := Vector3(0, -0.20, 0)
			det.face(q0, q1, q1 + dn, q0 + dn, c, f["N"])
			det.face(q0, q1, q1 + dn, q0 + dn, c, -(f["N"] as Vector3))
			det.tri(p0, q0, q0 + dn, -(f["A"] as Vector3), c)
			det.tri(p1, q1, q1 + dn, f["A"], c)
	if cfg.get("vine", false) or (cfg.get("pots", true) and not fort and not own and cfg["wall"].a < 0.001 and rng.randf() < 0.45):
		_vine(f, (0.0 if rng.randf() < 0.5 else n * bl), 1.0 if n * bl > 10.0 else 0.8)
	if cfg.has("sign"):
		var mid := float(cfg.get("sign_at", 0.5)) * n * bl
		var txt: String = cfg["sign"]
		var half := 0.115 * txt.length() + 0.25
		var hs := up + fh + 0.08 if floors > 1 or fh > 3.5 else up + fh + 0.18
		if fh > 3.5:
			hs = up + 3.55
		fbox(det, f, mid - half, mid + half, hs, hs + 0.48, -0.06, 0.0, Kit.CK(Kit.PAINT, cfg.get("sign_col", Color(0.12, 0.24, 0.36))))
		labels.append([txt, fp(f, mid, hs + 0.24, -0.075), f["N"], 0.34])


## Bougainvillea climbing a corner of the house: a dark leafy mass with flowers all over it.
func _vine(f: Dictionary, at: float, size: float) -> void:
	var dir := 1.0 if at < 1.0 else -1.0
	var ln := w if absf((f["A"] as Vector3).x) > 0.5 else d
	var pinks := [Color(0.62, 0.06, 0.32), Color(0.70, 0.13, 0.42), Color(0.55, 0.05, 0.22)]
	var top := minf(floors * fh - 0.5, 4.6) * size
	det.tube(fp(f, at + dir * 0.3, 0.0, -0.08), fp(f, at + dir * 0.5, top * 0.6, -0.06), 0.045, 0.03, 6, Kit.C(Kit.WOOD, 0.26, 0.20, 0.13), false, false)
	var N: Vector3 = f["N"]
	var A: Vector3 = f["A"]
	for q in 11:
		var t := (q + 0.5) / 11.0
		var h := lerpf(0.9, top, t)
		var r := (0.20 + 0.42 * sin(PI * minf(t * 0.95 + 0.05, 1.0)) + vis.randf() * 0.16) * size
		var a := at + dir * (0.40 + (vis.randf() - 0.15) * 0.9 * t * size + r * 0.4)
		a = clampf(a, r + 0.02, ln - r - 0.02)
		var c := fp(f, a, h, -0.04)
		var flat := N.abs() * 0.24 * size + A.abs() * r + Vector3.UP * r * 0.95
		det.dome(c, flat, 9, 6, Kit.CK(Kit.LEAF, Color(0.12, 0.17, 0.07) if q % 3 else Color(0.42, 0.06, 0.22)), -PI * 0.5)
		for e in int(26 * size):
			var g1 := vis.randf() * TAU
			var g2 := vis.randf_range(-0.2, 1.3)
			var p := c + A * cos(g1) * cos(g2 * 0.6) * r + Vector3.UP * sin(g1) * cos(g2 * 0.6) * r + N * (0.05 + 0.24 * size * maxf(sin(g2), 0.0))
			leaf(det, vis, p, vis.randf_range(0.05, 0.095), pinks[e % 3] if vis.randf() < 0.68 else Color(0.14, 0.24, 0.08))
