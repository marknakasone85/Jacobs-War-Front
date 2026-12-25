extends Control
## The wall at Home Plate after a level: a paper map, a pin where you were, red string towards an empty patch of sea, and the
## photo of whoever ruled there. `play(n)` shows what level n added; `play_all()` is the end of the story: every pin in
## order, every photo stamped, then the squad, the animals and the names. A key or a click skips. Signal `finished`.

signal finished

const World := preload("res://scripts/line/world_outline.gd")
const Levels := preload("res://scripts/line/levels.gd")

const INK := Color(0.16, 0.13, 0.10)
const PAPER := Color(0.86, 0.80, 0.67)
const RED := Color(0.78, 0.10, 0.08)
const GOLD := Color(1.0, 0.82, 0.38)
const MAP := Rect2(330, 120, 1240, 660)          # the paper map on the wall (in a 1600 x 900 picture)
const ISLAND := [-36.0, 74.0]                    # where all the strings end: nothing is drawn there
const PINS := {1: [37.0, 25.3], 2: [38.7, -9.1], 3: [46.6, 8.0], 4: [-1.6, 36.2], 5: [-0.8, 17.5], 6: [30.0, 35.4], 7: [-4.2, -69.9], 8: [-23.6, -68.6], 9: [-33.9, 151.2],
	10: [15.0, 100.6], 11: [36.6, 137.8], 12: [78.2, 16.5], 13: [-36.0, 74.0]}
const LAST := 13
## Who rules where, and after which level they're caught. All made up.
const FACES := [
	{"id": "regent", "name": "The Regent", "caught": 3, "of": [1, 2, 3], "note": "Europe"},
	{"id": "marshal", "name": "The Marshal", "caught": 5, "of": [4, 5], "note": "Africa"},
	{"id": "falconer", "name": "The Falconer", "caught": 6, "of": [6], "note": "Middle East"},
	{"id": "colonel", "name": "The Colonel", "caught": 8, "of": [7, 8], "note": "South America"},
	{"id": "admiral", "name": "The Admiral", "caught": 11, "of": [9, 10, 11], "note": "East Asia, Pacific"},
	{"id": "scorn", "name": "?", "caught": LAST, "of": [12, LAST], "note": "no address"},
]
## What each level pinned to the wall besides a string.
const CLUES := {1: "A stamp: a black circle, one line through it", 2: "The same stamp. Two armies that never met", 3: "A bill for one radar. Paid in advance", 4: "A map: a fortress in the rainforest",
	5: "Orders by radio, from very far south", 6: "Every drone: made in one factory", 7: "A contract: 'clear the forest, ask nothing'", 8: "Crates marked for an island on no map", 9: "The ship's owner: M. Scorn", 10: "His name again. And a photo",
	11: "All the lines meet in one place", 12: "The lab's landlord: Magnus Scorn", 13: "Taken alive"}

var _font: Font
var _t := 0.0
var _n := 1                      # the level this is about
var _all := false
var _from := 1
var _done := false
var _said := {}
var _pics := {}
var _lands: Array = []           # triangulated outlines in map units
var bank: Node = null            # for the thud of a pin (the game's)
var _rolled := false             # the last line has gone off the top
var credits: Array = []          # lines for the very end


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	for l in World.LANDS:
		var p := PackedVector2Array()
		for i in range(0, l.size() - 1, 2):
			p.append(_geo(float(l[i + 1]), float(l[i])))
		_lands.append(p)
	for i in range(1, 13):
		var f := "res://art/level_%d.jpg" % i
		if ResourceLoader.exists(f):
			_pics[i] = load(f)


func play(n: int) -> void:
	_n = n
	_all = false
	_from = n
	_t = 0.0
	_done = false


func play_all() -> void:
	_all = true
	_from = 1
	_n = 1
	_t = 0.0
	_done = false


func skip() -> void:
	if _done:
		return
	if _all and _n < LAST:
		_next()
		return
	_t = maxf(_t, 60.0)
	_finish()


func _finish() -> void:
	if not _done:
		_done = true
		finished.emit()


func _next() -> void:
	_n += 1
	_t = 1.4
	_said.clear()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		skip()
		accept_event()


func _input(e: InputEvent) -> void:
	if not visible or _done:
		return
	if e.is_action_pressed("up") or e.is_action_pressed("menu") or e.is_action_pressed("ui_accept"):
		skip()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	_t += dt
	if _all:
		if _t > (6.2 if _n < LAST else 9.0) and _n < LAST:
			_next()
		elif _n == LAST and (_rolled or _t > 9.0 + 2.2 * credits.size() + 6.0):
			_finish()
	elif _t > 11.0:
		_finish()
	queue_redraw()


# ---------------------------------------------------------------- places on the paper
static func _geo(lat: float, lon: float) -> Vector2:
	return Vector2(MAP.position.x + (lon + 180.0) / 360.0 * MAP.size.x, MAP.position.y + (84.0 - lat) / 144.0 * MAP.size.y)


func _pin(n: int) -> Vector2:
	var p: Array = PINS[n]
	return _geo(p[0], p[1])


func _face_of(n: int) -> int:
	for i in FACES.size():
		if n in FACES[i]["of"]:
			return i
	return 0


func _photo_at(i: int) -> Vector2:
	return Vector2(168, 150 + i * 124.0)


# ---------------------------------------------------------------- drawing
func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.04, 0.03))
	var k := minf(sz.x / 1600.0, sz.y / 900.0)
	draw_set_transform_matrix(_view())
	_wall()
	_paper()
	for i in FACES.size():
		_photo(i)
	for i in range(1, _n + 1):
		_string(i, 1.0 if i < _n else smoothstep(3.0, 4.6, _t))
	for i in range(1, _n + 1):
		_pinhead(i)
	draw_set_transform(Vector2.ZERO)
	# a lamp over the wall: bright in the middle, dark at the edges
	var dark := Color(0, 0, 0, 0.72)
	var none := Color(0, 0, 0, 0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x * 0.3, 0), Vector2(sz.x * 0.3, sz.y), Vector2(0, sz.y)]), PackedColorArray([dark, none, none, dark]))
	draw_polygon(PackedVector2Array([Vector2(sz.x * 0.7, 0), Vector2(sz.x, 0), sz, Vector2(sz.x * 0.7, sz.y)]), PackedColorArray([none, dark, dark, none]))
	draw_polygon(PackedVector2Array([Vector2(0, sz.y * 0.68), Vector2(sz.x, sz.y * 0.68), sz, Vector2(0, sz.y)]), PackedColorArray([none, none, Color(0, 0, 0, 0.92), Color(0, 0, 0, 0.92)]))
	_words(sz, k)
	if _t < 0.8 and not (_all and _n > 1):
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 1.0 - _t / 0.8))


static func ISLAND_AT() -> Vector2:
	return _geo(ISLAND[0], ISLAND[1])


func _wall() -> void:
	draw_rect(Rect2(-900, -500, 3400, 1900), Color(0.33, 0.24, 0.16))
	# cork: specks that are always the same
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 900:
		var p := Vector2(rng.randf_range(-300, 1900), rng.randf_range(-200, 1100))
		draw_rect(Rect2(p, Vector2(rng.randf_range(2, 7), rng.randf_range(1.5, 4))), Color(0.24, 0.16, 0.10, 0.55) if i % 2 == 0 else Color(0.47, 0.35, 0.23, 0.45))


func _paper() -> void:
	draw_rect(MAP.grow(16).grow_side(SIDE_BOTTOM, 6), Color(0, 0, 0, 0.35))
	draw_rect(MAP.grow(12), Color(0.80, 0.74, 0.60))
	draw_rect(MAP, Color(0.70, 0.74, 0.70))
	for i in range(1, 12):
		var x := MAP.position.x + MAP.size.x * i / 12.0
		draw_line(Vector2(x, MAP.position.y), Vector2(x, MAP.end.y), Color(0.45, 0.50, 0.48, 0.45), 1.0)
	for i in range(1, 6):
		var y := MAP.position.y + MAP.size.y * i / 6.0
		draw_line(Vector2(MAP.position.x, y), Vector2(MAP.end.x, y), Color(0.45, 0.50, 0.48, 0.45), 1.0)
	for p in _lands:
		var clip := Geometry2D.intersect_polygons(p, PackedVector2Array([MAP.position, Vector2(MAP.end.x, MAP.position.y), MAP.end, Vector2(MAP.position.x, MAP.end.y)]))
		for q in clip:
			if not Geometry2D.triangulate_polygon(q).is_empty():
				draw_colored_polygon(q, PAPER)
			q.append(q[0])
			draw_polyline(q, Color(0.42, 0.34, 0.24), 1.6, true)
	# folds in the paper
	for x in [0.25, 0.5, 0.75]:
		var fx: float = MAP.position.x + MAP.size.x * x
		draw_line(Vector2(fx, MAP.position.y), Vector2(fx, MAP.end.y), Color(1, 1, 1, 0.22), 2.0)
		draw_line(Vector2(fx + 2, MAP.position.y), Vector2(fx + 2, MAP.end.y), Color(0, 0, 0, 0.12), 2.0)
	draw_line(Vector2(MAP.position.x, MAP.get_center().y), Vector2(MAP.end.x, MAP.get_center().y), Color(1, 1, 1, 0.22), 2.0)


func _string(n: int, k: float) -> void:
	if n == LAST or k <= 0.0:
		return
	var a := _pin(n)
	var b := ISLAND_AT()
	# each one hangs a little; before level 11 they stop short: nobody knows where they lead
	var far := k * (1.0 if _n >= 11 else 0.62)
	var pts := PackedVector2Array()
	for i in 25:
		var u := i / 24.0 * far
		pts.append(a.lerp(b, u) + Vector2(0, sin(PI * u) * 14.0))
	for i in pts.size():
		pts[i] += Vector2(2, 4)
	draw_polyline(pts, Color(0, 0, 0, 0.28), 2.4, true)
	for i in pts.size():
		pts[i] -= Vector2(2, 4)
	draw_polyline(pts, RED, 2.2, true)


func _pinhead(n: int) -> void:
	var p := _pin(n)
	var drop := 0.0
	if n == _n:
		var k := clampf((_t - 2.0) / 0.35, 0.0, 1.0)
		if k <= 0.0:
			return
		drop = (1.0 - k * k) * 90.0
		if k >= 1.0 and not _said.has("pin"):
			_said["pin"] = true
			if bank:
				bank.play_flat("hit/wood", 2.0, 0.8)
	draw_circle(p + Vector2(4, 6 + drop * 0.3), 6.0, Color(0, 0, 0, 0.3))
	draw_line(p, p + Vector2(0, -8 - drop), Color(0.5, 0.5, 0.5), 2.0)
	draw_circle(p + Vector2(0, -12 - drop), 7.5, RED if n != LAST else Color(0.08, 0.08, 0.08))
	draw_circle(p + Vector2(-2, -14 - drop), 2.4, Color(1, 1, 1, 0.55))
	_small(p + Vector2(12, 4), str(Levels.row(n)["name"]), 12, INK)


func _photo(i: int) -> void:
	var f: Dictionary = FACES[i]
	var c := _photo_at(i)
	var known: bool = str(f["id"]) != "scorn" or _n > 9 or _n == 9 and _t > 4.6
	var tilt: float = [-0.05, 0.03, -0.02, 0.05, -0.04, 0.02][i]
	var r := Rect2(c - Vector2(62, 18), Vector2(124, 112))
	draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r, Color(0.93, 0.91, 0.86))
	var pic := Rect2(r.position + Vector2(7, 7), Vector2(110, 76))
	draw_rect(pic, Color(0.55, 0.54, 0.52) if known else Color(0.10, 0.10, 0.10))
	if known:
		_face(str(f["id"]), pic)
	else:
		_small(pic.get_center() + Vector2(-9, 14), "?", 38, Color(0.6, 0.6, 0.58))
	_small(r.position + Vector2(8, 100), "Magnus Scorn" if str(f["id"]) == "scorn" and known else str(f["name"]), 13, INK)
	draw_circle(c + Vector2(0, -20), 5.0, Color(0.15, 0.35, 0.6))
	draw_circle(c + Vector2(-1.5, -21.5), 1.6, Color(1, 1, 1, 0.6))
	var caught := int(f["caught"])
	if _n > caught or _n == caught and _t > 6.0:
		var k := clampf((_t - 6.0) / 0.18, 0.0, 1.0) if _n == caught else 1.0
		if _n == caught and k >= 1.0 and not _said.has("stamp"):
			_said["stamp"] = true
			if bank:
				bank.play_flat("door/wood_slam", 4.0, 0.9)
		var big := lerpf(2.4, 1.0, k)
		var base := _view()
		draw_set_transform_matrix(base * Transform2D(-0.24 + tilt, Vector2.ONE * big, 0.0, c + Vector2(0, 28)))
		draw_rect(Rect2(-56, -15, 112, 30), Color(RED, 0.9 * k), false, 3.0)
		_small(Vector2(-49, 7), "CAPTURED", 19, Color(RED, 0.95 * k))
		draw_set_transform_matrix(base)


## The camera: the whole wall, then close to the pin, then the photo, then the whole wall again.
func _view() -> Transform2D:
	var sz := size
	var k := minf(sz.x / 1600.0, sz.y / 900.0)
	var home := Vector2(800, 450)
	var a := smoothstep(0.8, 2.2, _t)
	var b := smoothstep(4.6, 5.6, _t)
	var c := smoothstep(8.2, 9.6, _t) if not _all else (smoothstep(8.4, 10.0, _t) if _n == LAST else 0.0)
	var at := home.lerp(_pin(_n).lerp(ISLAND_AT(), 0.12), a).lerp(_photo_at(_face_of(_n)) + Vector2(240, 30), b).lerp(home, c)
	var zoom := lerpf(lerpf(lerpf(1.0, 2.1, a), 2.0, b), 1.0, c)
	return Transform2D(0.0, Vector2.ONE * zoom * k, 0.0, sz * 0.5 - at * zoom * k)


## Six people nobody has ever met, as grey photos: a shape, a hat, one thing to remember.
func _face(id: String, r: Rect2) -> void:
	var c := r.get_center() + Vector2(0, 6)
	var skin := Color(0.72, 0.70, 0.67)
	var dark := Color(0.13, 0.13, 0.13)
	var mid := Color(0.32, 0.32, 0.31)
	var pale := Color(0.86, 0.85, 0.82)
	# shoulders and head
	var coat := PackedVector2Array([Vector2(r.position.x + 12, r.end.y), c + Vector2(-26, 20), c + Vector2(-10, 13), c + Vector2(10, 13), c + Vector2(26, 20), Vector2(r.end.x - 12, r.end.y)])
	draw_colored_polygon(coat, dark if id in ["scorn", "admiral"] else mid)
	draw_rect(Rect2(c + Vector2(-6, 8), Vector2(12, 9)), skin.darkened(0.15))
	var head := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		head.append(c + Vector2(cos(a) * (15.0 if id != "marshal" else 17.0), sin(a) * (19.0 if id != "colonel" else 18.0) - 7.0))
	draw_colored_polygon(head, skin)
	for s in [-1.0, 1.0]:
		draw_circle(c + Vector2(s * 6, -8), 1.7, dark)
	match id:
		"regent":           # a tall collar, a white parting, a very thin moustache
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 18), c + Vector2(-13, 2), c + Vector2(-5, 13)]), pale)
			draw_colored_polygon(PackedVector2Array([c + Vector2(15, 18), c + Vector2(13, 2), c + Vector2(5, 13)]), pale)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -11), c + Vector2(-12, -26), c + Vector2(4, -29), c + Vector2(15, -22), c + Vector2(16, -11), c + Vector2(8, -19), c + Vector2(-6, -20)]), pale)
			draw_line(c + Vector2(-8, 1), c + Vector2(8, 1), dark, 1.4)
		"marshal":          # a beret and dark glasses
			draw_colored_polygon(PackedVector2Array([c + Vector2(-19, -15), c + Vector2(-14, -27), c + Vector2(12, -31), c + Vector2(24, -20), c + Vector2(18, -15)]), dark)
			draw_rect(Rect2(c + Vector2(-12, -12), Vector2(10, 7)), dark)
			draw_rect(Rect2(c + Vector2(2, -12), Vector2(10, 7)), dark)
			draw_line(c + Vector2(-2, -9), c + Vector2(2, -9), dark, 1.5)
			draw_line(c + Vector2(-5, 3), c + Vector2(6, 2), dark, 1.6)
		"falconer":         # a flying helmet with goggles pushed up
			draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -4), c + Vector2(-16, -20), c + Vector2(-6, -28), c + Vector2(6, -28), c + Vector2(16, -20), c + Vector2(17, -4), c + Vector2(13, -14), c + Vector2(-13, -14)]), dark)
			for s in [-1.0, 1.0]:
				draw_circle(c + Vector2(s * 6.5, -20), 5.2, pale)
				draw_circle(c + Vector2(s * 6.5, -20), 3.4, mid)
			draw_line(c + Vector2(-4, 3), c + Vector2(4, 3), dark, 1.4)
		"colonel":          # a wide straw hat, a grey beard
			draw_colored_polygon(PackedVector2Array([c + Vector2(-31, -15), c + Vector2(31, -15), c + Vector2(26, -19), c + Vector2(-26, -19)]), pale)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -18), c + Vector2(-11, -31), c + Vector2(11, -31), c + Vector2(14, -18)]), pale)
			draw_line(c + Vector2(-14, -20), c + Vector2(14, -20), dark, 3.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -3), c + Vector2(14, -3), c + Vector2(9, 12), c + Vector2(0, 16), c + Vector2(-9, 12)]), mid.lightened(0.25))
		"admiral":          # a white cap with a black peak, big shoulders
			draw_colored_polygon(PackedVector2Array([c + Vector2(-20, -22), c + Vector2(-16, -32), c + Vector2(16, -32), c + Vector2(20, -22), c + Vector2(15, -16), c + Vector2(-15, -16)]), pale)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -17), c + Vector2(15, -17), c + Vector2(11, -11), c + Vector2(-11, -11)]), dark)
			for s in [-1.0, 1.0]:
				draw_rect(Rect2(c + Vector2(s * 24 - 8, 18), Vector2(16, 5)), pale)
			draw_line(c + Vector2(-5, 3), c + Vector2(5, 4), dark, 1.6)
		"scorn":            # bald, a black collar up to the chin, one white eyebrow
			draw_colored_polygon(PackedVector2Array([c + Vector2(-19, 22), c + Vector2(-16, 1), c + Vector2(0, 10), c + Vector2(16, 1), c + Vector2(19, 22)]), dark)
			draw_line(c + Vector2(-10, -13), c + Vector2(-3, -11), pale, 2.2)
			draw_line(c + Vector2(3, -11), c + Vector2(10, -13), dark, 2.2)
			draw_line(c + Vector2(-5, 2), c + Vector2(6, 1), dark, 1.5)
			draw_circle(c + Vector2(-5, -20), 4.0, skin.lightened(0.25))


func _small(p: Vector2, s: String, fs: int, c: Color) -> void:
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _mid(p: Vector2, s: String, fs: int, c: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(_font, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.8 * c.a))
	draw_string(_font, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _words(sz: Vector2, k: float) -> void:
	var lv: Dictionary = Levels.row(_n)
	var a := smoothstep(1.6, 2.4, _t)
	if _all and _n == LAST and _t > 9.0:
		_credits(sz, k)
		return
	_mid(Vector2(sz.x * 0.5, sz.y - 128 * k), str(lv["name"]).to_upper(), int(46 * k), Color(GOLD, a))
	var clue := smoothstep(4.8, 5.6, _t)
	_mid(Vector2(sz.x * 0.5, sz.y - 82 * k), str(lv["story"]).split("\n")[0] if clue < 0.5 else str(CLUES[_n]) + ".", int(24 * k), Color(1, 1, 1, a * absf(clue * 2.0 - 1.0)))
	if _all:
		_mid(Vector2(sz.x * 0.5, 64 * k), "HOW IT WAS WON", int(28 * k), Color(1, 1, 1, 0.8))
		if _pics.has(_n):
			var w := 420.0 * k
			var r := Rect2(sz.x - w - 40 * k, 90 * k, w, w * 0.5625)
			draw_rect(r.grow(8 * k), Color(0.93, 0.91, 0.86, a))
			draw_texture_rect(_pics[_n], r, false, Color(1, 1, 1, a))
	_mid(Vector2(sz.x * 0.5, sz.y - 30 * k), "Space: skip", int(16 * k), Color(1, 1, 1, 0.45))


func _credits(sz: Vector2, k: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.62 * smoothstep(9.0, 10.5, _t)))
	var pic = Engine.get_meta("line_photo", null)          # the picture with everybody in it (finale.gd)
	if pic is Texture2D:
		var w := minf(sz.x * 0.42, 760.0 * k)
		var r := Rect2(sz.x * 0.055, sz.y * 0.5 - w * 0.34, w, w * pic.get_height() / pic.get_width())
		var a := smoothstep(10.0, 11.5, _t)
		draw_rect(r.grow(12 * k), Color(0.96, 0.95, 0.91, a))
		draw_texture_rect(pic, r, false, Color(1, 1, 1, a))
	var mid := sz.x * (0.74 if pic is Texture2D else 0.5)
	var y := sz.y + 40.0 * k - (_t - 9.0) * 62.0 * k
	for l in credits:
		var big := str(l).begins_with("#")
		if y > -60.0 and y < sz.y + 60.0:
			_mid(Vector2(mid, y), str(l).trim_prefix("# "), int((44 if big else 26) * k), GOLD if big else Color(1, 1, 1, 0.94))
		y += (84.0 if big else 46.0) * k
	_rolled = y < -30.0
