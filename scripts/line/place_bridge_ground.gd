extends "res://scripts/line/site_ground.gd"
## The ground of level 10, Monsoon Bridge: one skin for the whole map, worked out once on a net of 1.5 m, so what you see, what you
## stand on and ground() are the same (rice fields are drawn 12 cm higher: that's the water you wade in). A river town on its bank,
## rice terraces that follow the hills, a brown river in flood with a ford, the ledges under the bridge.
##   plan "land": {"h", "rough", "hills": [[x, y, r, h], ...], "slopes": [[x0, y0, x1, y1, metres], ...]}     a slope climbs `metres`
##                                   from its first point to its second and stays up there, on its own side of the river
##   plan "river": {"side", "pts": [[x, y, height of its bed, how wide the bed is], ...]}
##   plan "paddies": [[x0, y0, x1, y1, step], ...]      rice terraces, `step` metres from one to the next
##   plan "ponds": [[x, y, r, h], ...]                  a round pond
##   plan "flats": [[x, y, w, d, h, soft], ...]         level ground, `soft` metres to the land around; later ones lie on top
##   plan "roads": [[width, name, [x, y, h], ...], ...] roads and paths, cut into the land; narrower than 4 m = a trodden path
##   plan "yards": [[x, y, w, d, bare], ...]            trodden earth;   "paved": [[x, y, w, d], ...]   stone underfoot
##   plan "woods": [[x0, y0, x1, y1], ...]              deep green (everything else is open grass)
##   plan "decks": [[x, y, w, d, h], ...]               boards on posts. A house's porches come by themselves: its row says
##                                   "porch": [[side, metres deep, from, to], ...], "steps": [[side, metres along, width], ...]
## The mask (one dot a metre) tells the shader and the plants what is where: r = bare earth, g = trodden, b = rice, a = open.

const Crew := preload("res://scripts/crew.gd")
const STEP := 1.5
const OX := -42.0                       # the net's corner in plan metres
const OY := -42.0
const NX := 230                         # its corners: x to 301.5, y to 241.5
const NY := 190
const TILE := 38                        # net squares in one piece of the drawn ground
const LIFT := 0.06                      # floors lie this much above the ground, so the two never flicker
const RICE := 0.12                      # how deep the water stands in the fields
const FLAT := 0.78                      # this much of every terrace is level, the rest is the bank up to the next

var grid := PackedFloat32Array()
var river: Dictionary
var roads: Array = []
var trails: Array = []                  # (the same as roads, for whoever asks: narrow ones)
var level_: Array = []                  # [x0, y0, x1, y1, h, soft]
var decks: Array = []                   # the plan's and the houses' porches: [x, y, w, d, h]
var stairs: Array = []                  # down from them: [x, y, "n" "s" "e" "w", width, h]
var mask: Image
var tiles := {}                         # Vector2i -> Geo
var bridge_up := true                   # false once it's in the river: then there's no deck to stand on
var _span: Array = []                   # the bridge's decks: [x0, y0, x1, y1, h]
var _deck_at := {}                      # square of 8 m -> [[x0, y0, x1, y1, h], ...]
var _rice := PackedFloat32Array()       # per corner of the net: which terrace, and how far across it
var _m := PackedByteArray()
var _mw := int((NX - 1) * STEP)
var _mh := int((NY - 1) * STEP)
var _solid := {}
var _river_x := Vector2(9999.0, -9999.0)


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	river = _bed(p["river"])
	for v: Vector2 in river["pts"]:                                # nothing of the river further west or east than this
		if v.y > -80.0 and v.y < 280.0:
			_river_x = Vector2(minf(_river_x.x, v.x - 54.0), maxf(_river_x.y, v.x + 54.0))
	for e: Array in p.get("roads", []):
		var t := _track({"name": e[1], "w": e[0], "pts": e.slice(2)})
		var bx := Rect2((t["pts"] as PackedVector2Array)[0], Vector2.ZERO)
		for v: Vector2 in t["pts"]:
			bx = bx.expand(v)
		t["box"] = bx.grow(float(e[0]) * 0.5 + 5.2)
		roads.append(t)
		if float(e[0]) < 4.0:
			trails.append(t)
	for e: Array in p.get("flats", []):
		level_.append([float(e[0]), float(e[1]), float(e[0]) + float(e[2]), float(e[1]) + float(e[3]), float(e[4]), float(e[5]) if e.size() > 5 else 4.0, true])
	decks = (p.get("decks", []) as Array).duplicate()
	stairs = (p.get("stairs", []) as Array).duplicate()
	var styles: Dictionary = p.get("styles", {})
	for b: Array in p["buildings"]:                                 # every house gets level ground, and its porches
		var own_: Dictionary = b[7]
		var st: Dictionary = styles.get(str(own_.get("style", "")), {})
		var x := float(b[1])
		var y := float(b[2])
		var w := float(b[3])
		var d := float(b[4])
		var gr := float(own_["ground"]) if own_.has("ground") else snappedf(_before_houses(x + w * 0.5, y + d * 0.5), 0.05)
		if not own_.get("wet", false):
			level_.append([x, y, x + w, y + d, gr, 3.5, false])
		var up := float(own_.get("up", st.get("up", LIFT)))
		own_["z0"] = gr + up
		var z0 := gr + up
		for e: Array in own_.get("porch", []):
			var deep := float(e[1])
			var a0 := float(e[2]) if e.size() > 2 else 0.0
			var a1 := float(e[3]) if e.size() > 3 else (w if e[0] in ["S", "N"] else d)
			match str(e[0]):
				"S": decks.append([x + a0, y - deep, a1 - a0, deep, z0])
				"N": decks.append([x + a0, y + d, a1 - a0, deep, z0])
				"W": decks.append([x - deep, y + a0, deep, a1 - a0, z0])
				"E": decks.append([x + w, y + a0, deep, a1 - a0, z0])
		for e: Array in own_.get("steps", []):                        # ["S", along, width]: from the front of the porch on that side
			var deep := 0.0                                            # ["SE", ...]: from the east end of the south porch
			for q: Array in own_["porch"]:
				if q[0] == str(e[0])[0]:
					deep = float(q[1])
			var a := float(e[1])
			var sw := float(e[2])
			match str(e[0]):
				"S": stairs.append([x + a, y - deep, "s", sw, z0])
				"N": stairs.append([x + a, y + d + deep, "n", sw, z0])
				"W": stairs.append([x - deep, y + a, "w", sw, z0])
				"E": stairs.append([x + w + deep, y + a, "e", sw, z0])
				"SE": stairs.append([x + a, y - deep * 0.5, "e", sw, z0])
				"SW": stairs.append([x + a, y - deep * 0.5, "w", sw, z0])
				"NE": stairs.append([x + a, y + d + deep * 0.5, "e", sw, z0])
				"NW": stairs.append([x + a, y + d + deep * 0.5, "w", sw, z0])
	for d: Array in decks:
		_note_deck([float(d[0]), float(d[1]), float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), float(d[4])])
	for d: Array in p.get("span", {}).get("decks", []):
		_span.append([float(d[0]), float(d[1]), float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), float(d[4])])
	grid.resize(NX * NY)
	_rice.resize(NX * NY)
	var job := Crew.start(_row, NY, "the ground")
	WorkerThreadPool.wait_for_group_task_completion(job)
	_paint_mask()


func _note_deck(r: Array) -> void:
	for i in range(floori(float(r[0]) / CELL), floori(float(r[2]) / CELL) + 1):
		for j in range(floori(float(r[1]) / CELL), floori(float(r[3]) / CELL) + 1):
			var key := Vector2i(i, j)
			if not _deck_at.has(key):
				_deck_at[key] = []
			_deck_at[key].append(r)


func _bed(s: Dictionary) -> Dictionary:
	var e := s.duplicate()
	e["w"] = 30.0
	var t := _track(e)
	t["side"] = float(s["side"])
	var ws := PackedFloat32Array()
	for q: Array in s["pts"]:
		ws.append(float(q[3]))
	t["ws"] = ws
	var q0: PackedVector2Array = t["pts"]
	var bx := []
	for k in range(1, q0.size()):
		bx.append(Rect2(q0[k - 1], Vector2.ZERO).expand(q0[k]))
	t["box"] = bx
	return t


## Distance from a bed's middle line, the height of its bed there, half its width there.
func at_bed(b: Dictionary, x: float, y: float) -> Vector3:
	var pts: PackedVector2Array = b["pts"]
	var hs: PackedFloat32Array = b["hs"]
	var ws: PackedFloat32Array = b["ws"]
	var q := Vector2(x, y)
	var best := 1.0e9
	var h := 0.0
	var w := 1.0
	for k in range(1, pts.size()):
		var bx: Rect2 = b["box"][k - 1]
		var far := Vector2(maxf(maxf(bx.position.x - x, x - bx.end.x), 0.0), maxf(maxf(bx.position.y - y, y - bx.end.y), 0.0)).length()
		if far > best:
			continue
		var a := pts[k - 1]
		var ab := pts[k] - a
		var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (q - a - ab * t).length()
		if d < best:
			best = d
			h = lerpf(hs[k - 1], hs[k], t)
			w = lerpf(ws[k - 1], ws[k], t)
	return Vector3(best, h, w * 0.5)


func _row(j: int) -> void:
	var y := OY + j * STEP
	var lv := _near_y(level_, y, 0.0)
	var rd := roads.filter(func(t: Dictionary) -> bool: return y > (t["box"] as Rect2).position.y and y < (t["box"] as Rect2).end.y)
	for i in NX:
		var r := _shape(OX + i * STEP, y, lv, rd)
		grid[j * NX + i] = r.x
		_rice[j * NX + i] = r.y


## Only what reaches this line across the map (most of it is somewhere else).
static func _near_y(list: Array, y: float, more: float) -> Array:
	return list.filter(func(e: Array) -> bool: return y > float(e[1]) - float(e[5]) - 2.4 - more and y < float(e[3]) + float(e[5]) + 2.4 + more)


# ================================================================ heights
## The land as it was before anybody built on it.
func _open(x: float, y: float) -> float:
	var h := float(_land.get("h", 8.0)) + noise.get_noise_2d(x, y) * _rough
	for e: Array in _land.get("slopes", []):
		if (float(e[0]) < 150.0) != (x < 150.0):                      # (each bank has its own)
			continue
		var a := Vector2(e[0], e[1])
		var ab := Vector2(float(e[2]), float(e[3])) - a
		h += float(e[4]) * clampf((Vector2(x, y) - a).dot(ab) / ab.length_squared(), 0.0, 1.35)
	for e: Array in _land.get("hills", []):
		var d := Vector2(x - float(e[0]), y - float(e[1])).length() / float(e[2])
		if d < 1.0:
			h += (1.0 - d * d) * (1.0 - d * d) * float(e[3])
	return maxf(h, 1.4)


## In which field is this spot (its step), or 0?
func _field(x: float, y: float) -> float:
	for e: Array in plan.get("paddies", []):
		if x > e[0] and x < e[2] and y > e[1] and y < e[3]:
			return e[4]
	return 0.0


func _before_houses(x: float, y: float) -> float:
	return _shape(x, y, level_.filter(func(e: Array) -> bool: return e[6]), roads).x


## [height, which terrace and how far across it (0 = no field)]
func _shape(x: float, y: float, lv: Array, rd: Array) -> Vector2:
	var q := Vector2(x, y)
	var h := _open(x, y)
	var rice := 0.0
	var st := _field(x, y)
	if st > 0.0:
		rice = (h + 40.0) / st
		var fl := floorf(rice)
		h = (fl + clampf((rice - fl - FLAT) / (1.0 - FLAT), 0.0, 1.0)) * st - 40.0      # (an even slope: people walk up it)
	if x > _river_x.x and x < _river_x.y:
		var c := at_bed(river, x, y)
		var bank := c.y + maxf(0.0, c.x - c.z) * float(river["side"])
		h = minf(h, bank) - pow(maxf(1.6 - absf(h - bank), 0.0), 2.0) / 6.4          # (with a soft lip)
	for e: Array in lv:
		var soft: float = e[5]
		var near := minf(2.2, soft * 0.4)
		if x < float(e[0]) - near - soft or x > float(e[2]) + near + soft:
			continue
		var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[3])), 0.0)).length()
		if d < near + soft:
			h = lerpf(e[4], h, smooth(near, near + soft, d))
	for e: Array in plan.get("ponds", []):
		var d := q.distance_to(Vector2(e[0], e[1]))
		var r := float(e[2])
		if d < r + 3.0:
			h = lerpf(e[3], h, smooth(r - 0.6, r + 2.6, d))
			rice = 0.3
	for p: Dictionary in rd:
		if not (p["box"] as Rect2).has_point(q):
			continue
		var hw := float(p["w"]) * 0.5
		var o := on_path(p, q)
		var more := 3.4 if hw < 2.0 else 5.0
		if o.x < hw + more:
			h = lerpf(o.y, h, smooth(hw + 0.7, hw + more, o.x))
	return Vector2(h, rice)


func nature(x: float, y: float) -> float:
	var u := (x - OX) / STEP
	var v := (y - OY) / STEP
	var i := int(u)
	var j := int(v)
	if u < 0.0 or v < 0.0 or i >= NX - 1 or j >= NY - 1:
		return far_h(x, y)
	u -= i
	v -= j
	var k := j * NX + i
	if u + v >= 1.0:                      # the same two triangles as the drawn ones
		var b := grid[k + NX + 1]
		return b + (grid[k + NX] - b) * (1.0 - u) + (grid[k + 1] - b) * (1.0 - v)
	var d := grid[k]
	return d + (grid[k + 1] - d) * u + (grid[k + NX] - d) * v


## The porch, jetty or bridge over a spot: its height, or -99.
func deck(x: float, y: float) -> float:
	if bridge_up:
		for r: Array in _span:
			if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
				return r[4]
	for r: Array in _deck_at.get(Vector2i(floori(x / CELL), floori(y / CELL)), []):
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return r[4]
	return -99.0


func ground(x: float, y: float) -> float:
	var h := deck(x, y)
	return h if h > -90.0 else nature(x, y)


func region(_x: float, _y: float) -> int:
	return NATURE


func height_in(_rg: int, x: float, y: float) -> float:
	return nature(x, y)


func floor_height(_nm: String, x: float, y: float, w: float, d: float, cfg: Dictionary, _in_fort: bool) -> float:
	return float(cfg["z0"]) if cfg.has("z0") else nature(x + w * 0.5, y + d * 0.5) + LIFT


## Beyond the net: green hills behind each other, higher and higher, and the river between them.
func far_h(x: float, y: float) -> float:
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var h := 10.0 + smooth(36.0, 130.0, out) * 34.0
	h += smooth(90.0, 520.0, out) * (26.0 + 70.0 * noise.get_noise_2d(x * 0.12 + 40.0, y * 0.12)) + noise.get_noise_2d(x * 0.6, y * 0.6) * 7.0 * smooth(40.0, 140.0, out)
	var c := at_bed(river, x, y)
	return minf(h, -2.5 + maxf(0.0, c.x - c.z - 6.0) * 0.45) if c.x < 170.0 else h


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for r: Array in _span:
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return "the bridge"
	for z: Array in plan.get("near_zones", []):
		if x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	if to_river(x, y) < 0.0:
		return "the river"
	for t: Dictionary in roads:
		if on_path(t, Vector2(x, y)).x < float(t["w"]) * 0.5 + 0.6:
			return t["name"]
	for z: Array in plan.get("zones", []):
		if x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	return "the valley"


# ================================================================ drawing it
func build_town(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


func build_paths(_geo: Kit.Geo) -> void:
	pass


## The far land goes into `geo`; the map itself is drawn in tiles (place_bridge.gd adds them).
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	for tj in ceili((NY - 1) / float(TILE)):
		for ti in ceili((NX - 1) / float(TILE)):
			_tile(ti, tj)
	for nm: String in _solid:
		sol.add_faces(nm, _solid[nm])
	_solid = {}
	_far(geo)


func _tile(ti: int, tj: int) -> void:
	var g := Kit.Geo.new()
	var i0 := ti * TILE
	var j0 := tj * TILE
	var i1 := mini(i0 + TILE, NX - 1)
	var j1 := mini(j0 + TILE, NY - 1)
	var row := i1 - i0 + 1
	var n := row * (j1 - j0 + 1)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var tt := PackedVector2Array()
	var ii := PackedInt32Array()
	vv.resize(n)
	nn.resize(n)
	cc.resize(n)
	tt.resize(n)
	var walk := PackedVector3Array()                               # what you stand on: the same without the fields' water
	walk.resize(n)
	var o := 0
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * NX + i
			var sx := (grid[k + (1 if i < NX - 1 else 0)] - grid[k - (1 if i > 0 else 0)]) / (STEP * (2.0 if i > 0 and i < NX - 1 else 1.0))
			var sy := (grid[k + (NX if j < NY - 1 else 0)] - grid[k - (NX if j > 0 else 0)]) / (STEP * (2.0 if j > 0 and j < NY - 1 else 1.0))
			var x := OX + i * STEP
			var y := OY + j * STEP
			var wet := at_mask(x, y).b
			var p := W(x, y, grid[k])
			walk[o] = p
			vv[o] = p + Vector3(0, RICE * smooth(0.45, 0.75, wet), 0)
			nn[o] = Vector3(-sx, 1.0, sy).normalized()
			cc[o] = Color(0.3, 0.28, 0.2, Kit.DIRT / 255.0)
			tt[o] = Vector2(_rice[k], 1.0)
			o += 1
	for j in j1 - j0:
		for i in i1 - i0:
			var x := OX + (i0 + i + 0.5) * STEP
			var y := OY + (j0 + j + 0.5) * STEP
			var d := j * row + i
			var c := d + 1
			var a := d + row
			var b := a + 1
			ii.append_array(PackedInt32Array([a, b, c, a, c, d]))
			if x > -8.0 and x < half.x * 2.0 + 8.0 and y > -8.0 and y < half.y * 2.0 + 8.0:
				var nm := _feel(x, y, walk[d].y)
				if not _solid.has(nm):
					_solid[nm] = PackedVector3Array()
				var f: PackedVector3Array = _solid[nm]
				f.append_array(PackedVector3Array([walk[a], walk[b], walk[c], walk[a], walk[c], walk[d]]))
				_solid[nm] = f
	g.v = vv
	g.n = nn
	g.c = cc
	g.t = tt
	g.i = ii
	tiles[Vector2i(ti, tj)] = g


## What it feels like underfoot.
func _feel(x: float, y: float, h: float) -> String:
	for e: Array in plan.get("paved", []):
		if x > float(e[0]) and x < float(e[0]) + float(e[2]) and y > float(e[1]) and y < float(e[1]) + float(e[3]):
			return "stone"
	if h < 0.4:
		return "mud"
	var c := at_mask(x, y)
	return "mud" if c.r > 0.5 or c.b > 0.5 or c.g > 0.6 else "grass"


func _far(geo: Kit.Geo) -> void:
	var lx := [OX + 2.0, OX + (NX - 1) * STEP - 2.0]
	var ly := [OY + 2.0, OY + (NY - 1) * STEP - 2.0]
	for k in range(1, 9):
		lx.append(lerpf(lx[0], lx[1], k / 9.0))
		ly.append(lerpf(ly[0], ly[1], k / 9.0))
	var o := 0.0
	var step := 11.0
	while o < float(_land.get("reach", 1100.0)):
		o += step
		step = minf(step * 1.2, 110.0)
		lx.append_array([OX - o, OX + (NX - 1) * STEP + o])
		ly.append_array([OY - o, OY + (NY - 1) * STEP + o])
	var xs := _lines(lx, -9999.0, 9999.0)
	var ys := _lines(ly, -9999.0, 9999.0)
	var nx := xs.size()
	for y in ys:
		for x in xs:
			var e := 8.0
			var n := Vector3(far_h(x - e, y) - far_h(x + e, y), e * 2.0, far_h(x, y + e) - far_h(x, y - e)).normalized()
			var hh := far_h(x, y)
			if x > OX - 3.0 and x < OX + (NX - 1) * STEP + 3.0 and y > OY - 3.0 and y < OY + (NY - 1) * STEP + 3.0:      # it meets the net's edge
				hh = nature(clampf(x, OX + 0.1, OX + (NX - 1) * STEP - 0.1), clampf(y, OY + 0.1, OY + (NY - 1) * STEP - 0.1)) - 0.3
			geo.v.append(W(x, y, hh))
			geo.n.append(n)
			geo.c.append(Color(0.3, 0.3, 0.2, Kit.DIRT / 255.0))
			geo.t.append(Vector2(1.0, 0.0))
	for j in ys.size() - 1:
		for i in nx - 1:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var cy := (ys[j] + ys[j + 1]) * 0.5
			if cx > OX and cx < OX + (NX - 1) * STEP and cy > OY and cy < OY + (NY - 1) * STEP:
				continue
			var d := j * nx + i
			geo.i.append_array(PackedInt32Array([d + nx, d + nx + 1, d + 1, d + nx, d + 1, d]))


# ================================================================ the mask
func _paint_mask() -> void:
	_m.resize(_mw * _mh * 4)
	var job := Crew.start(_mask_row, _mh, "the mask")
	WorkerThreadPool.wait_for_group_task_completion(job)
	mask = Image.create_from_data(_mw, _mh, false, Image.FORMAT_RGBA8, _mask_whole())


var _rows: Array = []

func _mask_whole() -> PackedByteArray:
	var all := PackedByteArray()
	for r: PackedByteArray in _rows:
		all.append_array(r)
	_m = all
	_rows = []
	return all


func _mask_row(j: int) -> void:
	if _rows.is_empty():                                            # (the first row runs alone: scripts/crew.gd)
		_rows.resize(_mh)
	var out := PackedByteArray()
	out.resize(_mw * 4)
	var y := OY + j + 0.5
	var lv := _near_y(level_, y, 2.0)
	var rd := roads.filter(func(t: Dictionary) -> bool: return y > (t["box"] as Rect2).position.y and y < (t["box"] as Rect2).end.y)
	var woods: Array = plan.get("woods", [])
	var ponds: Array = (plan.get("ponds", []) as Array).filter(func(e: Array) -> bool: return absf(y - float(e[1])) < float(e[2]) + 1.0)
	var yards: Array = (plan.get("yards", []) as Array).filter(func(e: Array) -> bool: return y > float(e[1]) - 9.0 and y < float(e[1]) + float(e[3]) + 9.0)
	for i in _mw:
		var x := OX + i + 0.5
		var q := Vector2(x, y)
		var wob := noise.get_noise_2d(x * 2.1, y * 2.1)
		var bare := 0.0
		var trod := 0.0
		var open := 1.0
		var rice := 1.0 if _field(x, y) > 0.0 else 0.0
		for e: Array in woods:
			var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[3])), 0.0)).length() + wob * 7.0
			open = minf(open, smooth(0.0, 5.0, d))
		if rice > 0.0:
			open = 1.0
		var pond := ponds.any(func(e: Array) -> bool: return q.distance_to(Vector2(e[0], e[1])) < float(e[2]) + 1.0)
		if rice > 0.0 and x > _river_x.x and x < _river_x.y:
			var c := at_bed(river, x, y)
			if c.y + maxf(0.0, c.x - c.z) * float(river["side"]) < _open(x, y) + 0.9:
				rice = 0.0
		for e: Array in lv:
			if x < float(e[0]) - float(e[5]) - 6.0 or x > float(e[2]) + float(e[5]) + 6.0:
				continue
			var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[3])), 0.0)).length()
			if d < minf(2.2, float(e[5]) * 0.4) + float(e[5]) * 0.75:
				rice = 0.0
			if not e[6]:                                             # bare earth round every house
				bare = maxf(bare, 0.70 * (1.0 - smooth(0.6, 3.6, d + wob * 2.0)))
		for e: Array in yards:
			var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[0]) - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[1]) - float(e[3])), 0.0)).length() + wob * 4.5
			var k := 1.0 - smooth(0.0, 4.0, d)
			bare = maxf(bare, float(e[4]) * k * lerpf(clampf(0.62 + noise.get_noise_2d(x * 3.0 + 90.0, y * 3.0) * 1.5, 0.0, 1.0), 1.0, 0.45))
		for t: Dictionary in rd:
			if not (t["box"] as Rect2).has_point(q):
				continue
			var hw := float(t["w"]) * 0.5
			var d := on_path(t, q).x
			if d < hw + 3.0:
				rice = 0.0
			if hw < 2.0:
				trod = maxf(trod, 0.95 * (1.0 - smooth(hw - 0.2, hw + 0.8, d)))
			else:
				bare = maxf(bare, 1.0 - smooth(hw - 0.5, hw + 0.9, d))
		if pond:
			rice = 1.0
			bare = 0.0
		var k4 := i * 4
		out[k4] = int(bare * 255.0)
		out[k4 + 1] = int(trod * 255.0)
		out[k4 + 2] = int(rice * 255.0)
		out[k4 + 3] = int(open * 255.0)
	_rows[j] = out


## What the mask says at a spot: r bare, g trodden, b rice, a open.
func at_mask(x: float, y: float) -> Color:
	var i := int(x - OX)
	var j := int(y - OY)
	if i < 0 or j < 0 or i >= _mw or j >= _mh or _m.is_empty():
		return Color(0, 0, 0, 0)
	var k := (j * _mw + i) * 4
	return Color(_m[k] / 255.0, _m[k + 1] / 255.0, _m[k + 2] / 255.0, _m[k + 3] / 255.0)


## How thickly it grows here: 0 = nothing (water, roads, yards, fields), 1 = deep green.
func green(x: float, y: float) -> float:
	var c := at_mask(x, y)
	var h := nature(x, y)
	if h < 0.12:
		return 0.0
	return clampf(1.0 - maxf(maxf(c.r * 1.3, c.g * 1.15), maxf(c.b * 1.3, c.a * 0.85)), 0.0, 1.0) * clampf((h - 0.1) / 0.5, 0.3, 1.0)


## Is this spot in the water of a field, not on the bank between two?
func in_rice(x: float, y: float) -> bool:
	if at_mask(x, y).b < 0.9 or _field(x, y) <= 0.0:
		return false
	for e: Array in plan.get("ponds", []):                          # (lotus grows there)
		if Vector2(x - float(e[0]), y - float(e[1])).length() < float(e[2]) + 3.0:
			return false
	var r := (_open(x, y) + 40.0) / _field(x, y)
	return r - floorf(r) < FLAT - 0.06 and r - floorf(r) > 0.07


## Metres to the river's water (below 0 = in it).
func to_river(x: float, y: float) -> float:
	var c := at_bed(river, x, y)
	return c.x - c.z + c.y / float(river["side"])


# (asked for by the jungle's props: no rope bridges here)
static func bridge_h(_b: Dictionary, _t: float) -> float:
	return 0.0
