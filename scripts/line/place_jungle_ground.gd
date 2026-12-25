extends "res://scripts/line/site_ground.gd"
## The ground of level 7, Sloth Border: one smooth skin for the whole map, worked out once on a net of 2 m, so what you see,
## what you stand on and ground() are the same. Forest floor, a wide river, a creek, a low plain under the stilt village.
##   plan "river": {"side", "pts": [[x, y, height of its bed, how wide the bed is], ...]}
##   plan "creek": {"w", "side", "pts": [[x, y, bed], ...]}        its water stands WET above the bed
##   plan "roads": [[width, name, [x, y, h], ...], ...]            earth roads for trucks, cut into the land
##   plan "trails": [[width, name, [x, y], ...], ...]              paths of trodden leaves (they follow the ground)
##   plan "clear": [[name, x, y, r], ...]                          where no tree stands
##   plan "yards": [[x, y, w, d, bare, churned], ...]              the camp, the stump field: open, trodden, ploughed up
##   plan "flats": [[x, y, w, d, h, soft], ...]                    level ground, `soft` metres to the land around
##   plan "holes": [[x0, y0, x1, y1], ...]                         even numbers: no ground here (a cellar's stairs)
##   plan "decks": [[x, y, w, d, h], ...], "bridges": [[x0, y0, x1, y1, w, h, sag], ...]     boardwalks and rope bridges
## The mask (one dot a metre) tells the shader and the plants what is where: r = bare earth, g = trodden leaves,
## b = churned mud, a = open (light, grass, flowers).

const Crew := preload("res://scripts/crew.gd")
const STEP := 2.0
const OX := -44.0                       # the net's corner in plan metres
const OY := -44.0
const NX := 175                         # its corners: x to 304, y to 284
const NY := 165
const TILE := 32                        # net squares in one piece of the drawn ground
const LIFT := 0.06                      # floors lie this much above the ground, so the two never flicker
const WET := 0.26

var grid := PackedFloat32Array()
var river: Dictionary
var creek: Dictionary
var roads: Array = []
var trails: Array = []
var level_: Array = []                  # [x0, y0, x1, y1, h, soft] flat pieces
var holes: Array = []
var mask: Image
var tiles := {}                         # Vector2i -> Geo
var _deck_at := {}                      # square of 8 m -> [[x0, y0, x1, y1, h], ...]
var _bridges: Array = []
var _m := PackedByteArray()
var _mw := int((NX - 1) * STEP)
var _mh := int((NY - 1) * STEP)


# ================================================================ reading the plan
func setup(p: Dictionary) -> void:
	super.setup(p)
	river = _bed(p["river"])
	creek = _bed(p["creek"])
	for e: Array in p.get("roads", []):
		roads.append(_track({"name": e[1], "w": e[0], "pts": e.slice(2)}))
	for e: Array in p.get("trails", []):
		trails.append(_track({"name": e[1], "w": e[0], "pts": e.slice(2)}))
	for d: Array in p.get("decks", []):
		var r := [float(d[0]), float(d[1]), float(d[0]) + float(d[2]), float(d[1]) + float(d[3]), float(d[4])]
		for i in range(floori(float(r[0]) / CELL), floori(float(r[2]) / CELL) + 1):
			for j in range(floori(float(r[1]) / CELL), floori(float(r[3]) / CELL) + 1):
				var key := Vector2i(i, j)
				if not _deck_at.has(key):
					_deck_at[key] = []
				_deck_at[key].append(r)
	for e: Array in p.get("bridges", []):
		_bridges.append({"a": Vector2(e[0], e[1]), "b": Vector2(e[2], e[3]), "w": float(e[4]) * 0.5, "h": float(e[5]), "sag": float(e[6])})
	for e: Array in p.get("flats", []):
		level_.append([float(e[0]), float(e[1]), float(e[0]) + float(e[2]), float(e[1]) + float(e[3]), float(e[4]), float(e[5]) if e.size() > 5 else 4.0])
	for e: Array in p.get("holes", []):
		holes.append([float(e[0]), float(e[1]), float(e[2]), float(e[3])])
	var styles: Dictionary = p.get("styles", {})
	for b: Array in p["buildings"]:                                 # every house that stands on the ground gets level ground
		var own_: Dictionary = b[7] if b.size() > 7 and b[7] is Dictionary else {}
		var st: Dictionary = styles.get(str(own_.get("style", "")), {})
		var x := float(b[1])
		var y := float(b[2])
		var r := [x, y, x + float(b[3]), y + float(b[4]), 0.0, 4.0]
		if own_.get("make", st.get("make", "")) == "cellar":
			r[4] = float(own_.get("z0", st.get("z0", 0.0))) + float(own_.get("fh", st.get("fh", 3.0))) - LIFT
		elif own_.has("z0") or st.has("z0"):
			continue
		else:
			r[4] = snappedf(_open(x + float(b[3]) * 0.5, y + float(b[4]) * 0.5), 0.01)
			for f: Array in level_:                                  # inside a yard: its height
				if x + float(b[3]) * 0.5 > f[0] and x + float(b[3]) * 0.5 < f[2] and y + float(b[4]) * 0.5 > f[1] and y + float(b[4]) * 0.5 < f[3]:
					r[4] = f[4]
		if own_.has("stairs"):                                       # a tower's steps need level ground at their foot too
			r[0 if own_["stairs"][0] == "W" else 2] += -1.5 if own_["stairs"][0] == "W" else 1.5
			r[1 if own_["stairs"][1] == "n" else 3] += -5.0 if own_["stairs"][1] == "n" else 5.0
		level_.append(r)
	grid.resize(NX * NY)
	var paint := WorkerThreadPool.add_task(_paint_mask, true, "the mask")
	var job := Crew.start(_row, NY, "the ground")
	WorkerThreadPool.wait_for_group_task_completion(job)
	WorkerThreadPool.wait_for_task_completion(paint)


func _bed(s: Dictionary) -> Dictionary:
	var e := s.duplicate()
	if not e.has("w"):
		e["w"] = 12.0
	var t := _track(e)
	t["side"] = float(s["side"])
	var ws := PackedFloat32Array()
	for q: Array in s["pts"]:
		ws.append(float(q[3]) if q.size() > 3 else float(e["w"]))
	t["ws"] = ws
	var q0: PackedVector2Array = t["pts"]                            # boxes round its pieces, so far spots are quick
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
	for i in NX:
		grid[j * NX + i] = _shape(OX + i * STEP, OY + j * STEP)


# ================================================================ heights
## The land before anything has been levelled for houses and roads.
func _open(x: float, y: float) -> float:
	var h := float(_land.get("h", 2.4)) + noise.get_noise_2d(x, y) * _rough
	for e: Array in _land.get("hills", []):
		var d := Vector2(x - float(e[0]), y - float(e[1])).length() / float(e[2])
		if d < 1.0:
			h += (1.0 - d * d) * (1.0 - d * d) * float(e[3])
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	if out > 0.0:
		h += out * 0.03
	return maxf(h, 1.35)


func _shape(x: float, y: float) -> float:
	var q := Vector2(x, y)
	var h := _open(x, y)
	var c := at_bed(creek, x, y)
	if c.x < 16.0:
		h = minf(h, c.y + maxf(0.0, c.x - c.z) * float(creek["side"]))
	for e: Array in level_:
		var soft: float = e[5]
		var near := minf(2.2, soft * 0.4)
		var d := Vector2(maxf(maxf(float(e[0]) - x, x - float(e[2])), 0.0), maxf(maxf(float(e[1]) - y, y - float(e[3])), 0.0)).length()
		if d < near + soft:
			h = lerpf(e[4], h, smooth(near, near + soft, d))
	for p: Dictionary in roads:
		var o := on_path(p, q)
		var hw := float(p["w"]) * 0.5
		if o.x < hw + 5.5:
			h = lerpf(o.y, h, smooth(hw + 0.9, hw + 5.5, o.x))
	var r := at_bed(river, x, y)
	if r.x < 44.0:
		var bank := r.y + maxf(0.0, r.x - r.z) * float(river["side"])
		h = minf(h, bank) - pow(maxf(1.2 - absf(h - bank), 0.0), 2.0) / 4.8      # (with a soft lip)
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


## The boardwalk or rope bridge over a spot: its height, or -99.
func deck(x: float, y: float) -> float:
	for r: Array in _deck_at.get(Vector2i(floori(x / CELL), floori(y / CELL)), []):
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return r[4]
	for b: Dictionary in _bridges:
		var a: Vector2 = b["a"]
		var ab: Vector2 = (b["b"] as Vector2) - a
		var q := Vector2(x, y) - a
		var t := q.dot(ab) / ab.length_squared()
		if t >= 0.0 and t <= 1.0 and absf(q.cross(ab.normalized())) <= float(b["w"]):
			return bridge_h(b, t)
	return -99.0


static func bridge_h(b: Dictionary, t: float) -> float:
	return float(b["h"]) - float(b["sag"]) * 4.0 * t * (1.0 - t)


func ground(x: float, y: float) -> float:
	var h := deck(x, y)
	return h if h > -90.0 else nature(x, y)


func region(_x: float, _y: float) -> int:
	return NATURE


func height_in(_rg: int, x: float, y: float) -> float:
	return nature(x, y)


func floor_height(_nm: String, x: float, y: float, w: float, d: float, cfg: Dictionary, _in_fort: bool) -> float:
	return float(cfg["z0"]) if cfg.has("z0") else nature(x + w * 0.5, y + d * 0.5) + LIFT


## Beyond the net: the forest from outside, hill behind hill. (What's drawn there is the top of the trees.)
func far_h(x: float, y: float) -> float:
	var out := maxf(maxf(-x, x - half.x * 2.0), maxf(-y, y - half.y * 2.0))
	var h := 3.0 + smooth(58.0, 120.0, out) * 22.0
	h += smooth(120.0, 800.0, out) * (24.0 + 60.0 * noise.get_noise_2d(x * 0.10 + 40.0, y * 0.10)) + noise.get_noise_2d(x * 1.3, y * 1.3) * 3.0 * smooth(80.0, 140.0, out)
	var c := at_bed(river, x, y)
	return minf(h, -2.0 + maxf(0.0, c.x - c.z - 3.0) * 0.9) if c.x < 90.0 else h


# ================================================================ names
func place_at(x: float, y: float) -> String:
	for e: Array in plan.get("clear", []):
		if e[0] != "" and Vector2(x - float(e[1]), y - float(e[2])).length() < float(e[3]) + 1.0:
			return e[0]
	if to_river(x, y) < 0.0 and not (x > 72.0 and x < 124.6 and y > 88.0 and y < 160.0):      # (part of the village stands in it)
		return "the river"
	for t: Dictionary in roads:
		if on_path(t, Vector2(x, y)).x < float(t["w"]) * 0.5 + 0.6:
			return t["name"]
	for z: Array in plan.get("zones", []):
		if str(z[0]) in ["the village", "the camp", "the stump field"] and x >= float(z[1]) and x <= float(z[1]) + float(z[3]) and y >= float(z[2]) and y <= float(z[2]) + float(z[4]):
			return z[0]
	for t: Dictionary in trails:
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


func in_hole(x: float, y: float) -> bool:
	for e: Array in holes:
		if x > e[0] and x < e[2] and y > e[1] and y < e[3]:
			return true
	return false


## The far land goes into `geo`; the map itself is drawn in tiles (place_jungle.gd adds them).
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
					var x := OX + (i0 + i + 0.5) * STEP
					var y := OY + (j0 + j + 0.5) * STEP
					if in_hole(x, y):
						continue
					var d := j * row + i
					var c := d + 1
					var a := d + row
					var b := a + 1
					g.i.append_array(PackedInt32Array([a, b, c, a, c, d]))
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
	if h < 0.2:
		return "mud"
	var c := at_mask(x, y)
	if c.b > 0.5:
		return "mud"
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
		_stroke(t, 1, float(t["w"]) * 0.5 - 0.1, 1.0, 0.9)
	for e: Array in plan.get("clear", []):
		_blob(e[1], e[2], e[3], 3, 0.95)
	for e: Array in plan.get("yards", []):
		var x1 := float(e[0]) + float(e[2])
		var y1 := float(e[1]) + float(e[3])
		for j in range(maxi(0, int(float(e[1]) - 8.0 - OY)), mini(_mh, int(y1 + 8.0 - OY))):
			for i in range(maxi(0, int(float(e[0]) - 8.0 - OX)), mini(_mw, int(x1 + 8.0 - OX))):
				var x := OX + i + 0.5
				var y := OY + j + 0.5
				var wob := noise.get_noise_2d(x * 2.1, y * 2.1) * 5.0
				var d := Vector2(maxf(maxf(float(e[0]) - x, x - x1), 0.0), maxf(maxf(float(e[1]) - y, y - y1), 0.0)).length() + wob
				var k := 1.0 - smooth(0.0, 4.5, d)
				if k <= 0.0:
					continue
				var q := (j * _mw + i) * 4
				var patch := clampf(0.62 + noise.get_noise_2d(x * 3.0 + 90.0, y * 3.0) * 1.5, 0.0, 1.0)
				_m[q] = maxi(_m[q], int(float(e[4]) * k * lerpf(patch, 1.0, 0.45) * 255.0))
				_m[q + 3] = maxi(_m[q + 3], int(k * 240.0))
				if e.size() > 5:
					_m[q + 2] = maxi(_m[q + 2], int(float(e[5]) * k * lerpf(patch, 1.0, 0.6) * 255.0))
	var v: Array = plan["flats"][0]                                 # the plain under the village: half in the light, damp
	for j in range(int(float(v[1]) - 3.0 - OY), int(float(v[1]) + float(v[3]) + 3.0 - OY)):
		for i in range(int(float(v[0]) - 3.0 - OX), int(float(v[0]) + float(v[2]) + 3.0 - OX)):
			var q := (j * _mw + i) * 4
			_m[q + 3] = maxi(_m[q + 3], 120)
			_m[q + 1] = maxi(_m[q + 1], int(clampf(0.35 + noise.get_noise_2d((OX + i) * 2.4, (OY + j) * 2.4) * 1.6, 0.0, 0.8) * 255.0))
	for e: Array in level_:                                        # bare earth round every house
		if e[5] != 4.0:
			continue
		var c := Vector2((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5)
		var hs := Vector2(float(e[2]) - float(e[0]), float(e[3]) - float(e[1])) * 0.5
		for j in range(int(c.y - hs.y - 4.0 - OY), int(c.y + hs.y + 4.0 - OY) + 1):
			for i in range(int(c.x - hs.x - 4.0 - OX), int(c.x + hs.x + 4.0 - OX) + 1):
				if i < 0 or j < 0 or i >= _mw or j >= _mh:
					continue
				var d := Vector2(maxf(absf(OX + i + 0.5 - c.x) - hs.x, 0.0), maxf(absf(OY + j + 0.5 - c.y) - hs.y, 0.0)).length()
				var k := (j * _mw + i) * 4
				_m[k] = maxi(_m[k], int(0.75 * (1.0 - smooth(0.4, 3.2, d)) * 255.0))
	for t: Dictionary in roads:
		_stroke(t, 0, float(t["w"]) * 0.5 - 0.4, 1.4, 1.0)
		_stroke(t, 2, float(t["w"]) * 0.5 - 0.6, 1.0, 0.75)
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


## What the mask says at a spot: r bare, g trodden leaves, b churned mud, a open.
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
	return clampf(1.0 - maxf(maxf(c.r * 1.3, c.g * 1.15), maxf(c.b * 1.3, c.a * 0.85)), 0.0, 1.0) * clampf((h - 0.1) / 0.5, 0.3, 1.0)


## Metres to the river's water (below 0 = in it).
func to_river(x: float, y: float) -> float:
	var c := at_bed(river, x, y)
	return c.x - c.z + c.y / float(river["side"])
