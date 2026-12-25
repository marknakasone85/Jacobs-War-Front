extends "res://scripts/line/site_ground.gd"
## The ground of level 5, Gorilla Country: one smooth skin for the whole map, worked out once on a net of 2 m, so what you
## see, what you stand on and ground() are the same. Low forest floor, a brown river, a brook, and the fortress's hill.
##   plan "river", "brook": {"pts": [[x, y, height of its bed], ...], "w": flat bed, "side": metres up a metre}
##   plan "fort": {"at": [x, y], "half": [62, 64], "corner": 30, "rings": [46.8, 31.6], "h": [4.6, 6.0, 7.4]}     the hill: outside
##                the outer wall it falls to the forest, inside it climbs in two gentle slopes to the old fort
##   plan "roads": [[width, name, [x, y, h], ...], ...]      earth roads for trucks, cut into the land
##   plan "trails": [[width, name, [x, y], ...], ...]        paths of flattened leaves (they follow the ground)
##   plan "clear": [[name, x, y, r], ...]                    where no tree stands: the clearing, camps, landings
##   plan "flats": [[x, y, w, d, h], ...]                    level ground; every house gets its own by itself
## The mask (one dot a metre) tells the shader and the plants what grows where: r = bare earth, g = trodden leaves,
## b = old paving, a = open (light, grass).

const Crew := preload("res://scripts/crew.gd")
const STEP := 2.0
const OX := -44.0                       # the net's corner in plan metres
const OY := -44.0
const NX := 195                         # its corners: x to 344, y to 284
const NY := 165
const TILE := 32                        # net squares in one piece of the drawn ground
const LIFT := 0.06                      # floors lie this much above the ground, so the two never flicker

var grid := PackedFloat32Array()
var river: Dictionary
var brook: Dictionary
var roads: Array = []
var trails: Array = []
var mid := Vector2(222, 122)
var fhalf := Vector2(62, 64)
var fcorner := 30.0
var r2 := 46.8                          # outside the second wall
var r3 := 31.6                          # outside the old fort
var fh := [4.6, 6.0, 7.4]
var level_: Array = []                  # [x0, y0, x1, y1, h] flat pieces
var decks := PackedFloat64Array()
var mask: Image
var tiles := {}                         # Vector2i -> Geo
var _m := PackedByteArray()
var _mw := int((NX - 1) * STEP)
var _mh := int((NY - 1) * STEP)


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	river = _bed(p["river"])
	brook = _bed(p["brook"])
	var f: Dictionary = p["fort"]
	mid = Vector2(f["at"][0], f["at"][1])
	fhalf = Vector2(f["half"][0], f["half"][1])
	fcorner = float(f["corner"])
	r2 = float(f["rings"][0])
	r3 = float(f["rings"][1])
	fh = f["h"]
	for e: Array in p.get("roads", []):
		var t := _track({"name": e[1], "w": e[0], "pts": e.slice(2)})
		roads.append(t)
	for e: Array in p.get("trails", []):
		var t := _track({"name": e[1], "w": e[0], "pts": e.slice(2)})
		trails.append(t)
	for d: Array in p.get("decks", []):
		decks.append_array(PackedFloat64Array([float(d[0]), float(d[1]), float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), float(d[4])]))
	for e: Array in p.get("flats", []):
		level_.append([float(e[0]), float(e[1]), float(e[0]) + float(e[2]), float(e[1]) + float(e[3]), float(e[4])])
	for b: Array in p["buildings"]:
		var own: Dictionary = b[7] if b.size() > 7 and b[7] is Dictionary else {}
		if own.has("z0"):
			continue
		var x := float(b[1])
		var y := float(b[2])
		var h := float(own["ground"]) if own.has("ground") else _open(x + float(b[3]) * 0.5, y + float(b[4]) * 0.5)
		var r := [x, y, x + float(b[3]), y + float(b[4]), snappedf(h, 0.01)]
		if own.has("stairs"):                                       # a tower's steps need level ground at their foot too
			r[0 if own["stairs"][0] == "W" else 2] += -1.5 if own["stairs"][0] == "W" else 1.5
			r[1 if own["stairs"][1] == "n" else 3] += -5.0 if own["stairs"][1] == "n" else 5.0
		level_.append(r)
	grid.resize(NX * NY)
	var paint := WorkerThreadPool.add_task(_paint_mask, true, "the mask")      # (the trees ask it where they may stand)
	var job := Crew.start(_row, NY, "the ground")
	WorkerThreadPool.wait_for_group_task_completion(job)
	WorkerThreadPool.wait_for_task_completion(paint)


func _bed(s: Dictionary) -> Dictionary:
	var t := _track(s)
	t["side"] = float(s["side"])
	return t


func _row(j: int) -> void:
	for i in NX:
		grid[j * NX + i] = _shape(OX + i * STEP, OY + j * STEP)


# ================================================================ heights
## Metres to the outer wall's line: below 0 = inside it.
func to_wall(x: float, y: float) -> float:
	var q := Vector2(absf(x - mid.x), absf(y - mid.y)) - fhalf + Vector2(fcorner, fcorner)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - fcorner


## The land before anything has been levelled for houses and roads.
func _open(x: float, y: float) -> float:
	var h := float(_land.get("h", 2.2)) + noise.get_noise_2d(x, y) * _rough
	for e: Array in _land.get("hills", []):
		var d := Vector2(x - float(e[0]), y - float(e[1])).length() / float(e[2])
		if d < 1.0:
			h += (1.0 - d * d) * (1.0 - d * d) * float(e[3])
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	if out > 0.0:
		h += out * 0.02
	var wall := to_wall(x, y)
	if wall > 0.0:
		h = lerpf(h, fh[0], 1.0 - smooth(1.5, 17.0, wall))
	else:
		var r := Vector2(x, y).distance_to(mid)
		if r > r2:
			var a := -wall
			h = lerpf(fh[0], fh[1], smooth(0.12, 0.95, a / maxf(a + r - r2, 0.1)))
		else:
			h = lerpf(fh[1], fh[2], smooth(0.05, 0.95, (r2 - r) / (r2 - r3)))
	return h


func _shape(x: float, y: float) -> float:
	var q := Vector2(x, y)
	var h := _open(x, y)
	for e: Array in level_:
		var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[3])), 0.0)).length()
		if d < 6.2:
			h = lerpf(e[4], h, smooth(2.2, 6.2, d))
	for p: Dictionary in roads:
		var c := on_path(p, q)
		var hw := float(p["w"]) * 0.5
		if c.x < hw + 5.5:
			h = lerpf(c.y, h, smooth(hw + 0.9, hw + 5.5, c.x))
	for v: Dictionary in [river, brook]:
		var c := on_path(v, q)
		if c.x < 40.0:
			var bank := c.y + maxf(0.0, c.x - float(v["w"]) * 0.5) * float(v["side"])
			h = minf(h, bank) - pow(maxf(1.4 - absf(h - bank), 0.0), 2.0) / 5.6      # (with a soft lip)
	return h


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


func ground(x: float, y: float) -> float:
	var k := 0
	while k < decks.size():
		if x >= decks[k] and x <= decks[k + 2] and y >= decks[k + 1] and y <= decks[k + 3]:
			return decks[k + 4]
		k += 5
	return nature(x, y)


func region(_x: float, _y: float) -> int:
	return NATURE


func height_in(_rg: int, x: float, y: float) -> float:
	return nature(x, y)


func floor_height(_nm: String, x: float, y: float, w: float, d: float, cfg: Dictionary, _in_fort: bool) -> float:
	return float(cfg["z0"]) if cfg.has("z0") else nature(x + w * 0.5, y + d * 0.5) + LIFT


## Beyond the net: the forest seen from outside, hill behind hill. (What's drawn there is the top of the trees.)
func far_h(x: float, y: float) -> float:
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var h := 3.0 + smooth(60.0, 130.0, out) * 17.0
	h += smooth(110.0, 700.0, out) * (46.0 + 70.0 * noise.get_noise_2d(x * 0.11 + 90.0, y * 0.11)) + noise.get_noise_2d(x * 1.3, y * 1.3) * 2.4 * smooth(80.0, 140.0, out)
	var c := on_path(river, Vector2(x, y))
	return minf(h, -2.0 + maxf(0.0, c.x - 9.0) * 0.9) if c.x < 90.0 else h


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for e: Array in plan.get("clear", []):
		if e[0] != "" and Vector2(x - float(e[1]), y - float(e[2])).length() < float(e[3]) + 1.0:
			return e[0]
	if to_wall(x, y) < 0.5:
		var r := Vector2(x, y).distance_to(mid)
		return "the courtyard" if r < r3 else ("the middle ring" if r < r2 else "the outer ring")
	for t: Dictionary in roads + trails:
		if on_path(t, Vector2(x, y)).x < float(t["w"]) * 0.5 + 1.2:
			return t["name"]
	for z: Array in plan.get("zones", []):
		if x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	return "the forest"


# ================================================================ drawing it
func build_town(_geo: Kit.Geo, _sol: Kit.Sol) -> void:
	pass


func build_paths(_geo: Kit.Geo) -> void:
	pass


## The far land goes into `geo`; the map itself is drawn in tiles (place_gorilla.gd adds them).
func build_nature(geo: Kit.Geo, sol: Kit.Sol) -> void:
	var solid := {}
	for tj in ceili((NY - 1) / float(TILE)):
		for ti in ceili((NX - 1) / float(TILE)):
			var g := Kit.Geo.new()
			var i0 := ti * TILE
			var j0 := tj * TILE
			var i1 := mini(i0 + TILE, NX - 1)
			var j1 := mini(j0 + TILE, NY - 1)
			for j in range(j0, j1 + 1):
				for i in range(i0, i1 + 1):
					var k := j * NX + i
					var sx := (grid[k + (1 if i < NX - 1 else 0)] - grid[k - (1 if i > 0 else 0)]) / (STEP * (2.0 if i > 0 and i < NX - 1 else 1.0))
					var sy := (grid[k + (NX if j < NY - 1 else 0)] - grid[k - (NX if j > 0 else 0)]) / (STEP * (2.0 if j > 0 and j < NY - 1 else 1.0))
					g.v.append(W(OX + i * STEP, OY + j * STEP, grid[k]))
					g.n.append(Vector3(-sx, 1.0, sy).normalized())
					g.c.append(Color(0.3, 0.28, 0.2, Kit.DIRT / 255.0))
					g.t.append(Vector2(1.0, 0.0))
			var row := i1 - i0 + 1
			for j in j1 - j0:
				for i in i1 - i0:
					var d := j * row + i
					var c := d + 1
					var a := d + row
					var b := a + 1
					g.i.append_array(PackedInt32Array([a, b, c, a, c, d]))
					var x := OX + (i0 + i + 0.5) * STEP
					var y := OY + (j0 + j + 0.5) * STEP
					if x > -10.0 and x < half.x * 2.0 + 10.0 and y > -10.0 and y < half.y * 2.0 + 10.0:
						var nm := _feel(x, y, g.v[d].y)
						if not solid.has(nm):
							solid[nm] = []
						(solid[nm] as Array).append([g.v[a], g.v[b], g.v[c], g.v[d]])
			tiles[Vector2i(ti, tj)] = g
	for nm: String in solid:
		var f := PackedVector3Array()
		for q: Array in solid[nm]:
			f.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
		sol.add_faces(nm, f)
	_far(geo)


## What it feels like underfoot.
func _feel(x: float, y: float, h: float) -> String:
	if h < 0.15:
		return "sand"
	var c := at_mask(x, y)
	if c.b > 0.5:
		return "stone"
	return "gravel" if c.r > 0.5 else "grass"


func _far(geo: Kit.Geo) -> void:
	var lx := [OX + 2.0, OX + (NX - 1) * STEP - 2.0]
	var ly := [OY + 2.0, OY + (NY - 1) * STEP - 2.0]
	for k in range(1, 7):
		lx.append(lerpf(lx[0], lx[1], k / 7.0))
		ly.append(lerpf(ly[0], ly[1], k / 7.0))
	var o := 0.0
	var step := 14.0
	while o < float(_land.get("reach", 1300.0)):
		o += step
		step = minf(step * 1.22, 130.0)
		lx.append_array([OX - o, OX + (NX - 1) * STEP + o])
		ly.append_array([OY - o, OY + (NY - 1) * STEP + o])
	var xs := _lines(lx, -9999.0, 9999.0)
	var ys := _lines(ly, -9999.0, 9999.0)
	var nx := xs.size()
	for y in ys:
		for x in xs:
			var e := 9.0
			var n := Vector3(far_h(x - e, y) - far_h(x + e, y), e * 2.0, far_h(x, y + e) - far_h(x, y - e)).normalized()
			geo.v.append(W(x, y, far_h(x, y) - 0.4))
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
	_m.fill(0)
	for t: Dictionary in trails:
		_stroke(t, 1, float(t["w"]) * 0.5 - 0.1, 1.0, 0.85)
	for e: Array in plan.get("clear", []):
		var r := float(e[3])
		var bare: float = float(e[4]) if e.size() > 4 else 0.0
		_blob(e[1], e[2], r, 3, 0.9)
		if bare > 0.0:
			_blob(e[1], e[2], r * 0.92, 0, bare)
	for e: Array in plan.get("worn", []):
		_blob(e[0], e[1], e[2], 1 if e.size() > 3 else 0, 0.9)
	# the fortress: a belt where the trees have been felled, trodden earth between the walls, old paving in the middle
	for j in _mh:
		var y := OY + j + 0.5
		if absf(y - mid.y) > fhalf.y + 24.0:
			continue
		for i in range(maxi(0, int(mid.x - fhalf.x - 24.0 - OX)), mini(_mw, int(mid.x + fhalf.x + 24.0 - OX))):
			var x := OX + i + 0.5
			var wall := to_wall(x, y)
			if wall > 22.0:
				continue
			var k := (j * _mw + i) * 4
			_m[k + 3] = maxi(_m[k + 3], int((1.0 - smooth(11.0, 20.0, wall)) * 235.0))
			if wall < 2.0:
				var r := Vector2(x, y).distance_to(mid)
				var bare := 0.72 if r > r3 else 0.45
				var foot := 9.0                                       # weeds along the foot of every wall
				for e: float in [-wall - 0.4, r - r2, r2 - 0.85 - r, r - r3]:
					if e > -0.6:
						foot = minf(foot, absf(e))
				var weeds := (1.0 - smooth(0.7, 1.9, foot)) * clampf(0.75 + noise.get_noise_2d(x * 3.1, y * 3.1) * 2.2, 0.0, 1.0) if r > r3 - 0.5 else 0.0
				if r > r3 + 1.0:                                    # and patches of grass where nobody walks
					weeds = maxf(weeds, 0.9 * smooth(0.10, 0.30, noise.get_noise_2d(x * 1.5 + 60.0, y * 1.5)))
				_m[k + 3] = maxi(_m[k + 3], int(weeds * 225.0))
				_m[k] = maxi(_m[k], int(bare * (1.0 - weeds) * (1.0 - smooth(-2.5, 1.0, wall)) * 255.0))
				_m[k + 2] = int((1.0 - smooth(r3 - 2.6, r3 - 0.6, r)) * 255.0)
	for e: Array in level_:                                        # bare earth round every house
		var c := Vector2((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
		var hs := Vector2(float(e[2]) - float(e[0]), float(e[3]) - float(e[1])) * 0.5
		if c.distance_to(mid) < r3:
			continue
		for j in range(int(c.y - hs.y - 4.0 - OY), int(c.y + hs.y + 4.0 - OY) + 1):
			for i in range(int(c.x - hs.x - 4.0 - OX), int(c.x + hs.x + 4.0 - OX) + 1):
				if i < 0 or j < 0 or i >= _mw or j >= _mh:
					continue
				var d := Vector2(maxf(absf(OX + i + 0.5 - c.x) - hs.x, 0.0), maxf(absf(OY + j + 0.5 - c.y) - hs.y, 0.0)).length()
				var k := (j * _mw + i) * 4
				_m[k] = maxi(_m[k], int(0.8 * (1.0 - smooth(0.4, 3.6, d)) * 255.0))
	for t: Dictionary in roads:
		_stroke(t, 0, float(t["w"]) * 0.5 - 0.4, 1.4, 1.0)
	mask = Image.create_from_data(_mw, _mh, false, Image.FORMAT_RGBA8, _m)


func _stroke(t: Dictionary, ch: int, full: float, soft: float, strong: float) -> void:
	var pts: PackedVector2Array = t["pts"]
	var reach := full + soft
	for s in range(1, pts.size()):
		var a := pts[s - 1]
		var ab := pts[s] - a
		var ln2 := ab.length_squared()
		for j in range(maxi(0, int(minf(a.y, pts[s].y) - reach - OY)), mini(_mh, int(maxf(a.y, pts[s].y) + reach - OY) + 1)):
			for i in range(maxi(0, int(minf(a.x, pts[s].x) - reach - OX)), mini(_mw, int(maxf(a.x, pts[s].x) + reach - OX) + 1)):
				var q := Vector2(OX + i + 0.5, OY + j + 0.5) - a
				var d := (q - ab * clampf(q.dot(ab) / ln2, 0.0, 1.0)).length()
				if d < reach:
					var k := (j * _mw + i) * 4 + ch
					_m[k] = maxi(_m[k], int(strong * (1.0 - smooth(full, reach, d)) * 255.0))


func _blob(x: float, y: float, r: float, ch: int, strong: float) -> void:
	for j in range(maxi(0, int(y - r - OY)), mini(_mh, int(y + r - OY) + 1)):
		for i in range(maxi(0, int(x - r - OX)), mini(_mw, int(x + r - OX) + 1)):
			var d := Vector2(OX + i + 0.5 - x, OY + j + 0.5 - y).length() / r
			if d < 1.0:
				var k := (j * _mw + i) * 4 + ch
				_m[k] = maxi(_m[k], int(strong * (1.0 - smooth(0.72, 1.0, d)) * 255.0))


## What the mask says at a spot: r bare, g trodden leaves, b paving, a open.
func at_mask(x: float, y: float) -> Color:
	var i := int(x - OX)
	var j := int(y - OY)
	if i < 0 or j < 0 or i >= _mw or j >= _mh or _m.is_empty():
		return Color(0, 0, 0, 0)
	var k := (j * _mw + i) * 4
	return Color(_m[k] / 255.0, _m[k + 1] / 255.0, _m[k + 2] / 255.0, _m[k + 3] / 255.0)


## How thickly it grows here: 0 = nothing (water, roads, yards), 1 = deep forest.
func green(x: float, y: float) -> float:
	var c := at_mask(x, y)
	var h := nature(x, y)
	if h < 0.12:
		return 0.0
	return clampf(1.0 - maxf(maxf(c.r * 1.3, c.g * 1.15), maxf(c.b * 1.3, c.a * 0.8)), 0.0, 1.0) * clampf((h - 0.1) / 0.5, 0.3, 1.0)
