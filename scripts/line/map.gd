extends Control
## The map: always small in the top right corner, big when you press M, small again when you press M once more. North is up,
## like on the compass. It shows the town, you, your squad, where to go and the way there, ammo, and only those enemies that
## you or your squad can see right now (or saw a few seconds ago: those fade).
##
## Being shot, shooting, or a shell on its way makes the big map small by itself: you need your eyes then.

const INK := Color(0.94, 0.95, 0.92)
const GOLD := Color(1.0, 0.82, 0.38)
const RED := Color(1.0, 0.3, 0.22)
const GREEN := Color(0.45, 0.9, 0.45)
const BLUE := Color(0.5, 0.78, 1.0)
const ORANGE := Color(1.0, 0.52, 0.12)
const DARK := Color(0.03, 0.035, 0.04)

const U := 4.0                       # the drawn base has this many units a metre; a node's scale does the rest
const SMALL := 226.0                 # the small map's size
const SMALL_M := 105.0               # and how many metres it shows
const LEFT := 514.0                  # the big one leaves the mission, the legend and the squad on the left
const KEEP := 6.0                    # seconds an enemy stays on the map after the last time somebody saw them

var BIG_C := Vector2(130, 130)       # the big one shows this part of the plan: its middle and its size in metres
var BIG_M := Vector2(262, 206)
var game: Node
var hud: CanvasLayer
var big := false
var seen := {}                       # enemy uid -> {pos, t, car}
var cursor := Vector2(130, 116)      # where you point while you send your team (X)
var k := 0.0                         # 0 small .. 1 big (it grows, it doesn't jump)

var _font: Font
var _clip: Control
var _base: Node2D                    # not a Control: Godot 4.7 leaves out a Control whose own corner is off the screen
var _over: Control
var _names: Array = []               # [plan position, lines, size, colour, turned]
var _doors: Array = []
var _shapes: Array = []              # what other places than the harbour look like from above (place_base.map_shapes)
var _route := PackedVector3Array()
var _route_t := 0.0
var _i := 0
var _ppm := 2.0
var _c := Vector2.ZERO
var _stay := false                   # --line-map: tests keep it open


func setup(g: Node, h: CanvasLayer) -> void:
	game = g
	hud = h
	_font = ThemeDB.fallback_font
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_clip)
	_base = Node2D.new()
	_base.draw.connect(_paint_base)
	_clip.add_child(_base)
	_over = Control.new()
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_paint_over)
	_clip.add_child(_over)
	for p in game.level.posts:
		if str(p["kind"]) == "door" and int(p["floor"]) == 0:
			_doors.append(p)
	if str(game.level_info["id"]) != "harbour":
		var z: Array = game.level_plan["size"]
		var show_: Array = game.level_plan.get("map", [0, 0, z[0], z[1]])          # [x0, y0, x1, y1]: the part worth showing
		BIG_C = Vector2(float(show_[0]) + float(show_[2]), float(show_[1]) + float(show_[3])) * 0.5
		BIG_M = Vector2(float(show_[2]) - float(show_[0]), float(show_[3]) - float(show_[1]))
		_shapes = game.level.map_shapes() if game.level.has_method("map_shapes") else []
	_find_names()
	_stay = Settings.has_arg("line-map")
	big = _stay
	k = 1.0 if big else 0.0
	visible = false


func toggle() -> void:
	big = not big


func move_cursor(d: Vector2) -> void:
	cursor += Vector2(d.x, -d.y)
	cursor = cursor.clamp(BIG_C - BIG_M * 0.5 + Vector2(3, 3), BIG_C + BIG_M * 0.5 - Vector2(3, 3))


func shrink() -> void:
	if not _stay:
		big = false


## The small map's bottom edge, for whatever comes under it.
func small_rect(sz: Vector2) -> Rect2:
	return Rect2(sz.x - SMALL - 24.0, 16.0, SMALL, SMALL)


func big_rect(sz: Vector2) -> Rect2:
	var room := Vector2(sz.x - LEFT - 20.0, sz.y - 36.0)
	var s := BIG_M * minf(room.x / BIG_M.x, room.y / BIG_M.y)
	return Rect2(Vector2(sz.x - 20.0 - s.x, (sz.y - s.y) * 0.5), s)


func plan(p: Vector3) -> Vector2:
	return game.plan_of(p)


## A place in the plan -> on the map.
func _at(q: Vector2) -> Vector2:
	return (q - _c) * Vector2(_ppm, -_ppm) + _clip.size * 0.5


func _process(dt: float) -> void:
	var m: Node = game.mission
	visible = game.me != null and m != null and m.step > 0 and not m.done and not m.film()
	if not visible:
		return
	_look_for_foes()
	_find_way(dt)
	k = move_toward(k, 1.0 if big else 0.0, dt * 6.0)
	var e := smoothstep(0.0, 1.0, k)
	var a := small_rect(size)
	var b := big_rect(size)
	_clip.position = a.position.lerp(b.position, e)
	_clip.size = a.size.lerp(b.size, e)
	_ppm = lerpf(SMALL / SMALL_M, b.size.x / BIG_M.x, e)
	_c = plan(game.me.global_position).lerp(BIG_C, e)
	_base.scale = Vector2.ONE * (_ppm / U)
	_base.position = _at(Vector2.ZERO)
	_over.size = _clip.size
	_over.queue_redraw()
	queue_redraw()


# ---------------------------------------------------------------- who can be seen
## One enemy a frame: does anybody of ours have a clear line to them?
func _look_for_foes() -> void:
	for id in seen.keys():
		if game.clock - float(seen[id]["t"]) > KEEP:
			seen.erase(id)
	var foes: Array = game.foes()
	if foes.is_empty():
		seen.clear()
		return
	_i = (_i + 1) % foes.size()
	var f: Node = foes[_i]
	if f.downed or not (game.is_marked(f) or _anybody_sees(f)):
		return
	seen[f.uid] = {"who": f, "pos": f.global_position, "t": game.clock, "car": f.kit_id in ["e_car", "e_truck", "e_heli", "beast"]}


func _anybody_sees(f: Node) -> bool:
	var me: Node = game.me
	for s in game.squad() + [me]:
		if not s.active():
			continue
		if s != me and s.brain and s.brain.sees and is_instance_valid(s.brain.target) and s.brain.target == f:
			return true
		var d: Vector3 = f.global_position - s.global_position
		var far := d.length()
		if far > (130.0 if s == me else 75.0):
			continue
		var yaw: float = game._yaw if s == me else float(s.ctl["yaw"])
		if far > 3.0 and Vector3(-sin(yaw), 0, -cos(yaw)).dot(d / far) < 0.55:       # behind their back
			continue
		if game.can_see(s, f):
			return true
	return false


## The way you can really walk, through the lanes and doors.
func _find_way(dt: float) -> void:
	_route_t -= dt
	if _route_t > 0.0:
		return
	var to: Vector3 = game.mission.aim
	if to == Vector3.INF or not game.me.active():
		_route = PackedVector3Array()
		_route_t = 0.5
		return
	var got = game.find_path(game.me.global_position, to)
	if got == null:
		return                          # the soldiers needed theirs first: next frame
	_route = got
	_route_t = 2.0


# ---------------------------------------------------------------- the town (drawn once)
func _v(a: Variant) -> Vector2:
	return Vector2(float(a[0]), -float(a[1])) * U


func _box(x: float, y: float, w: float, d: float) -> Rect2:
	return Rect2(x * U, -(y + d) * U, w * U, d * U)


func _paint_base() -> void:
	var t: Dictionary = game.level_plan
	var b := _base
	if str(game.level_info["id"]) != "harbour":
		_paint_place()
		_paint_doors()
		return
	b.draw_rect(_box(-300, -300, 860, 860), Color(0.075, 0.135, 0.185))
	var land := PackedVector2Array([_v([-300, 38])])
	for p in t["coast"]:
		land.append(_v(p))
	land.append_array([_v([560, 40]), _v([560, 560]), _v([-300, 560])])
	b.draw_colored_polygon(land, Color(0.175, 0.2, 0.165))
	var sand := PackedVector2Array()
	for p in t["beach"]:
		sand.append(_v(p))
	b.draw_colored_polygon(sand, Color(0.5, 0.45, 0.33))
	var stone := Color(0.4, 0.39, 0.36)
	var q: Array = t["quay"]
	b.draw_rect(_box(q[0], q[1], q[2], q[3]), stone.darkened(0.12))
	for p in t["piers"]:
		b.draw_rect(_box(p[0], p[1], p[2], p[3]), Color(0.42, 0.34, 0.25))
	_line(t["breakwater"], 5.0, stone.darkened(0.25))
	for st in t["streets"]:
		_line(st["pts"], float(st["w"]), stone)
	for st in t["streets"]:
		if st.get("steps", false):
			_steps(st["pts"], float(st["w"]))
	var s: Array = t["square"]["rect"]
	b.draw_rect(_box(s[0], s[1], s[2], s[3]), stone.lightened(0.08))
	var f: Array = t["square"]["fountain"]
	b.draw_circle(_v(f), 2.6 * U, Color(0.7, 0.68, 0.62))
	b.draw_circle(_v(f), 1.9 * U, Color(0.3, 0.55, 0.7))
	# the fort: its yard, and walls with gaps where the gates are
	var w: Array = t["fort"]["walls"]
	b.draw_rect(_box(w[0][0], w[0][1], float(w[2][0]) - float(w[0][0]), float(w[2][1]) - float(w[0][1])), stone.darkened(0.2))
	var wall := Color(0.78, 0.7, 0.55)
	var mg := float(t["fort"]["main_gate"][0])
	var bg := float(t["fort"]["back_gate"][1])
	for l in [[w[0], [mg - 3.5, w[0][1]]], [[mg + 3.5, w[0][1]], w[1]], [w[1], w[2]], [w[2], w[3]], [w[3], [w[3][0], bg + 2.5]], [[w[0][0], bg - 2.5], w[0]]]:
		b.draw_line(_v(l[0]), _v(l[1]), wall, 2.4 * U)
	for h in t["buildings"] + t["fort"]["buildings"]:
		var r := _box(h[1], h[2], h[3], h[4])
		var up := int(h[5])
		b.draw_rect(r, Color(0.36, 0.325, 0.28).lightened(0.055 * up))
		b.draw_rect(r, Color(0.09, 0.08, 0.07), false, 0.7 * U)
	_paint_doors()


func _paint_doors() -> void:
	for d in _doors:
		var look: Vector3 = d["look"]
		var c := plan((d["pos"] as Vector3) + look * 1.15) * Vector2(U, -U)
		var side := Vector2(-look.z, look.x) * 0.95 * U
		_base.draw_line(c - side, c + side, Color(1.0, 0.9, 0.62), 0.75 * U)


## Any other place: the shapes it gives, in order.
func _paint_place() -> void:
	for s in _shapes:
		var c: Color = s.get("color", Color(0.4, 0.39, 0.36))
		match str(s["kind"]):
			"poly":
				var p := PackedVector2Array()
				for q in s["pts"]:
					p.append(_v(q))
				if p.size() > 2 and not Geometry2D.triangulate_polygon(p).is_empty():
					_base.draw_colored_polygon(p, c)
			"line":
				_line(s["pts"], float(s["w"]), c)
				if s.get("steps", false):
					_steps(s["pts"], float(s["w"]))
			"circle":
				_base.draw_circle(_v(s["at"]), float(s["r"]) * U, c)
			"house":
				var h: Array = s["rect"]
				var r := _box(h[0], h[1], h[2], h[3])
				_base.draw_rect(r, s["color"] if s.has("color") else Color(0.36, 0.325, 0.28).lightened(0.055 * int(s.get("floors", 1))))
				_base.draw_rect(r, Color(0.09, 0.08, 0.07), false, 0.7 * U)


func _line(pts: Array, w: float, c: Color) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(_v(q))
	_base.draw_polyline(p, c, w * U)
	for q in p:
		_base.draw_circle(q, w * U * 0.5, c)


func _steps(pts: Array, w: float) -> void:
	for i in pts.size() - 1:
		var a := _v(pts[i])
		var d := _v(pts[i + 1]) - a
		var n := d.orthogonal().normalized() * w * U * 0.42
		var dir := d.normalized()
		var s := U
		while s < d.length():
			_base.draw_line(a + dir * s - n, a + dir * s + n, Color(0.17, 0.165, 0.15), 0.35 * U)
			s += 1.5 * U


# ---------------------------------------------------------------- names (the big map only)
func _find_names() -> void:
	var t: Dictionary = game.level_plan
	if str(game.level_info["id"]) != "harbour":
		for n in (game.level.map_names() if game.level.has_method("map_names") else []):
			var kind := str(n["size"])
			_names.append([Vector2(float(n["at"][0]), float(n["at"][1])), str(n["text"]).split(" ") if kind == "house" else PackedStringArray([str(n["text"]).to_upper() if kind == "big" else str(n["text"])]),
				float(n.get("room", 14.0)) if kind == "house" else (100.0 if kind == "big" else 99.0), INK if kind != "street" else Color(1.0, 0.88, 0.6), bool(n.get("turn", false))])
		return
	for h in t["buildings"] + t["fort"]["buildings"]:
		_names.append([Vector2(float(h[1]) + float(h[3]) * 0.5, float(h[2]) + float(h[4]) * 0.5), str(h[0]).split(" "), float(h[3]), INK, false])
	var gold := Color(1.0, 0.88, 0.6)
	for n in [["Fish Lane", 40, 84, 0], ["Fish Lane", 190, 88, 0], ["Baker Street", 40, 110, 0], ["Baker Street", 194, 114, 0], ["High Street", 66, 146, 0], ["High Street", 196, 146, 0], ["Fort Road", 105, 170, 0], ["Fort Road", 185, 170, 0],
			["Main Street", 131, 98, 1], ["Stair Street", 172, 86, 1], ["East Lane", 212, 98, 1], ["West Lane", 50, 132, 1], ["Bakery Lane", 87, 134, 1],
			["Donkey Steps", 38, 197, 0], ["Radar Path", 238, 187, 0], ["The quay", 170, 56, 0], ["The beach", 27, 50, 0]]:
		_names.append([Vector2(n[1], n[2]), PackedStringArray([n[0]]), 99.0, gold, n[3] == 1])
	_names.append([Vector2(119, 137), PackedStringArray(["THE SQUARE"]), 99.0, INK, false])
	_names.append([Vector2(150, 194), PackedStringArray(["THE FORT"]), 99.0, INK, false])


func _word(p: Vector2, s: String, fs: int, c: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	p -= Vector2(w * 0.5, -fs * 0.36)
	_over.draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(DARK, 0.85 * c.a))
	_over.draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _paint_names(a: float) -> void:
	for n in _names:
		var p := _at(n[0])
		var words: PackedStringArray = n[1]
		var c := Color(n[3], a)
		var fs := 13 if float(n[2]) > 90.0 else 12
		if words[0].begins_with("THE ") or float(n[2]) == 100.0:
			fs = 17
		if bool(n[4]):
			_over.draw_set_transform(p, -PI * 0.5)
			_word(Vector2.ZERO, words[0], fs, c)
			_over.draw_set_transform(Vector2.ZERO)
			continue
		var whole := " ".join(words)
		if words.size() > 1 and _font.get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > float(n[2]) * _ppm - 6.0:
			for i in words.size():
				_word(p + Vector2(0, (i - (words.size() - 1) * 0.5) * (fs + 1)), words[i], fs, c)
		else:
			_word(p, whole, fs, c)


# ---------------------------------------------------------------- what moves
func _dot(p: Vector2, r: float, c: Color) -> void:
	_over.draw_circle(p, r + 1.6, Color(DARK, c.a))
	_over.draw_circle(p, r, c)


func _gem(p: Vector2, r: float, c: Color) -> void:
	for q in [[r + 2.2, Color(DARK, c.a)], [r, c]]:
		var s: float = q[0]
		_over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), q[1])


func _cross(p: Vector2, r: float, _c: Color) -> void:          # somebody needs a hand: a heart
	hud._heart(_over, p, r, GREEN)


func _ammo(p: Vector2, r: float) -> void:
	_over.draw_rect(Rect2(p - Vector2(r + 1.5, r * 0.7 + 1.5), Vector2(r * 2 + 3, r * 1.4 + 3)), DARK)
	_over.draw_rect(Rect2(p - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), GREEN)


func _letter(p: Vector2, s: String, z: float) -> void:
	var r := 8.0 * z
	_over.draw_rect(Rect2(p - Vector2(r + 1.5, r + 1.5), Vector2(r * 2 + 3, r * 2 + 3)), DARK)
	_over.draw_rect(Rect2(p - Vector2(r, r), Vector2(r * 2, r * 2)), BLUE)
	var fs := int(13 * z)
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_over.draw_string(_font, p + Vector2(-w * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, DARK)


## Something to pick up: three green bars, an orange dot, a blue shield.
func _find(p: Vector2, kind: String, z: float) -> void:
	match kind:
		"ammo":
			_over.draw_rect(Rect2(p - Vector2(4.8, 4.2) * z, Vector2(9.6, 8.4) * z), DARK)
			for i in 3:
				_over.draw_rect(Rect2(p + Vector2(-3.8 + i * 2.8, -3.2) * z, Vector2(2.0, 6.4) * z), GREEN)
		"grenade":
			_dot(p, 2.6 * z, Color(1.0, 0.62, 0.2))
			_over.draw_rect(Rect2(p + Vector2(-1.2, -5.6) * z, Vector2(2.4, 2.6) * z), Color(1.0, 0.62, 0.2))
		"armor":
			for q in [[1.4, DARK], [1.0, Color(0.55, 0.78, 1.0)]]:
				var s: float = float(q[0]) * z
				_over.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -4) * s, p + Vector2(0, -5.4) * s, p + Vector2(4, -4) * s, p + Vector2(3.4, 1.6) * s, p + Vector2(0, 5.4) * s, p + Vector2(-3.4, 1.6) * s]), q[1])


## On the small map, things too far away sit on its edge.
func _edge(p: Vector2) -> Vector2:
	return p.clamp(Vector2(11, 11), _clip.size - Vector2(11, 11))


func _paint_over() -> void:
	var o := _over
	var me: Node = game.me
	var m: Node = game.mission
	var z := lerpf(1.0, 1.25, k)
	var names := smoothstep(0.6, 1.0, k)
	if names > 0.0:
		_paint_names(names)
	# the gates: a brown bar while they're shut
	for g in m.gates:
		o.draw_line(_at(Vector2(g[0][0], g[0][1])), _at(Vector2(g[1][0], g[1][1])), Color(0.5, 0.29, 0.12), 2.6 * _ppm)
	for d in game.shots.drums:
		_dot(_at(plan(d["pos"])), 2.4 * z, ORANGE)
	for c in m.crates:
		_ammo(_at(plan(c)), 4.4 * z)
	if game.finds:
		for f in game.finds.items:
			_find(_at(plan(f["pos"])), str(f["kind"]), z * 0.85)
		for f in game.finds._drops:                  # a crate on its parachute
			var fp := _at(plan(f["to"]))
			_ammo(fp, 4.4 * z)
			o.draw_arc(fp, (8.0 + 2.0 * sin(game.clock * 6.0)) * z, 0, TAU, 20, GREEN, 2.0, true)
	# the way there: dots along the lanes
	if _route.size() > 1:
		var left := 2.0
		for i in _route.size() - 1:
			var a := plan(_route[i])
			var b := plan(_route[i + 1])
			var l := a.distance_to(b)
			while left < l:
				o.draw_circle(_at(a.lerp(b, left / l)), 1.7 * z, Color(GOLD, 0.8))
				left += 3.4
			left -= l
	for s in m.strikes:
		var sp := _at(plan(s["pos"]))
		o.draw_circle(sp, float(s["r"]) * _ppm, Color(RED, 0.25))
		o.draw_arc(sp, float(s["r"]) * _ppm, 0, TAU, 28, RED, 2.0, true)
	if m.get("flags") is Array:                # capture the flag: the letters, in their colours
		for i in m.flags.size():
			var fp := _at(plan(m.flags[i]["pos"]))
			var own := int(m.flags[i]["own"])
			o.draw_circle(fp, 9.0 * z, Color(0.16, 0.38, 0.80) if own == 1 else (Color(0.74, 0.16, 0.13) if own == -1 else Color(0.36, 0.37, 0.38)))
			o.draw_arc(fp, 9.0 * z, 0, TAU, 20, Color(1, 1, 1, 0.7), 1.2, true)
			o.draw_string(ThemeDB.fallback_font, fp + Vector2(-4.5, 5.0) * z, m.LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * z), Color.WHITE)
	for u in game.uses:
		if u.has("mark"):
			var up := _at(plan(u["pos"]))
			_gem(up, 6.0 * z, GOLD)
			if names > 0.0:
				_word(up + Vector2(0, 21), str(u["mark"]).to_upper(), 14, Color(GOLD, names))
	if is_instance_valid(m.animal) and str(m.animal_state) != "none":
		var dp := _at(plan(m.animal.global_position))
		_dot(dp, 4.5 * z, Color(0.72, 0.5, 0.3))
		if names > 0.0:
			_word(dp + Vector2(0, 17), m.animal_name, 13, Color(0.95, 0.8, 0.62, names))
	if m.aim != Vector3.INF:
		_gem(_edge(_at(plan(m.aim))), (7.0 + 1.2 * sin(game.clock * 5.0)) * z, GOLD)
	# enemies somebody sees; the ones out of sight fade where they were
	for id in seen:
		var s: Dictionary = seen[id]
		var who: Node = s["who"] if is_instance_valid(s["who"]) else null
		if who == null or not who.alive:
			continue
		var old: float = game.clock - float(s["t"])
		var pos: Vector3 = who.global_position if old < 0.7 else s["pos"]
		var a := 1.0 - smoothstep(1.5, KEEP, old)
		var p := _at(plan(pos))
		if bool(s["car"]):
			o.draw_rect(Rect2(p - Vector2(8, 6) * z, Vector2(16, 12) * z), Color(DARK, a))
			o.draw_rect(Rect2(p - Vector2(6.4, 4.4) * z, Vector2(12.8, 8.8) * z), Color(RED, a))
			continue
		_dot(p, 4.2 * z, Color(RED, a))
		var dy: float = pos.y - me.global_position.y
		if absf(dy) > 2.4 and Vector2(pos.x, pos.z).distance_to(Vector2(me.global_position.x, me.global_position.z)) < 45.0:      # on a floor above or below you
			var v := Vector2(0, -signf(dy))
			var c := p + Vector2(8.5 * z, 0)
			o.draw_colored_polygon(PackedVector2Array([c + v * 4.5, c - v * 3.0 + Vector2(4, 0), c - v * 3.0 - Vector2(4, 0)]), Color(RED, a))
	if not game.calls.mark.is_empty():
		o.draw_arc(_edge(_at(plan(game.calls.mark["pos"]))), (9.0 + 3.0 * sin(game.clock * 8.0)) * z, 0, TAU, 24, Color(RED, clampf(float(game.calls.mark["t"]) / 1.5, 0.0, 1.0)), 2.0, true)
	for s in game.squad():
		var p := _at(plan(s.global_position))
		if s.downed:
			_cross(_edge(p), 7.0 * z, RED)
		else:
			_dot(p, 4.2 * z, BLUE)
		if names > 0.0:
			_word(p + Vector2(0, 17), str(s.call_sign), 13, Color(RED if s.downed else BLUE, names))
	for mn in game.mines.list:
		if mn["known"]:
			var mp2 := _at(plan(mn["pos"]))
			o.draw_colored_polygon(PackedVector2Array([mp2 + Vector2(0, -6) * z, mp2 + Vector2(5.5, 4) * z, mp2 + Vector2(-5.5, 4) * z]), DARK)
			o.draw_colored_polygon(PackedVector2Array([mp2 + Vector2(0, -4) * z, mp2 + Vector2(3.8, 3) * z, mp2 + Vector2(-3.8, 3) * z]), Color(1.0, 0.35, 0.1))
	# where your pairs are sent, and the pointer while you choose
	for team in game.orders.active:
		var ap := _at(plan(game.orders.active[team]["pos"]))
		if team == "bravo" and game.orders.active.has("alpha") and ap.distance_to(_at(plan(game.orders.active["alpha"]["pos"]))) < 16.0:
			ap.x += 17.0 * z
		_letter(ap, str(team)[0].to_upper(), z)
	if game.orders.on and names > 0.0:
		var cp := _at(cursor)
		var cc := GOLD if not game.orders.spot.is_empty() else RED
		o.draw_arc(cp, 12.0, 0, TAU, 28, DARK, 5.0, true)
		o.draw_arc(cp, 12.0, 0, TAU, 28, cc, 2.5, true)
		for v in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			o.draw_line(cp + v * 6.0, cp + v * 19.0, cc, 2.5)
		_word(cp + Vector2(0, 32), str(game.orders.spot.get("name", "nobody can stand there")), 16, cc)
	# you: what's in front of you, and an arrow
	var mp := _at(plan(me.global_position))
	var dir := Vector2(-sin(game._yaw), -cos(game._yaw))
	var half := deg_to_rad(game.cam.fov * 0.72)
	var far := 34.0 * _ppm
	o.draw_polygon(PackedVector2Array([mp, mp + dir.rotated(-half) * far, mp + dir * far * 1.12, mp + dir.rotated(half) * far]),
		PackedColorArray([Color(1, 1, 1, 0.3), Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]))
	var n := dir.orthogonal()
	for q in [[1.45, DARK], [1.0, Color.WHITE]]:
		var s: float = float(q[0]) * z
		o.draw_colored_polygon(PackedVector2Array([mp + dir * 10.5 * s, mp - dir * 7.0 * s + n * 7.0 * s, mp - dir * 3.0 * s]), q[1])
		o.draw_colored_polygon(PackedVector2Array([mp + dir * 10.5 * s, mp - dir * 3.0 * s, mp - dir * 7.0 * s - n * 7.0 * s]), q[1])


## The frame, and what's written under the small one.
func _draw() -> void:
	var r := Rect2(_clip.position, _clip.size)
	draw_rect(r.grow(3.0), Color(DARK, 0.85))
	draw_rect(r.grow(3.0), Color(0.75, 0.74, 0.68, 0.55), false, 1.0)


# ---------------------------------------------------------------- what the marks mean (the HUD draws it beside the big map)
func legend(on: Control, at: Vector2, gap := 27.0) -> float:
	var was := _over
	_over = on
	var y := at.y
	for row in [["you", "You, and where you're looking"], ["squad", "Your squad"], ["down", "Needs a hand: get to them"], ["foe", "Enemies somebody can see"], ["aim", "Where to go"], ["way", "The way there"],
			["ammo", "Green box: ammo and armour"], ["f_ammo", "Ammo to pick up"], ["f_armor", "Armour plate"], ["f_grenade", "Grenade"], ["drum", "Red fuel drum: shoot it"], ["door", "A door you can go through"]]:
		var p := Vector2(at.x + 12, y)
		match row[0]:
			"you":
				on.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(7, 7), p + Vector2(0, 3), p + Vector2(-7, 7)]), Color.WHITE)
			"squad":
				_dot(p, 5.5, BLUE)
			"down":
				_cross(p, 8.0, RED)
			"foe":
				_dot(p, 5.5, RED)
			"aim":
				_gem(p, 8.0, GOLD)
			"way":
				for i in 3:
					on.draw_circle(p + Vector2(i * 8 - 8, 0), 2.2, GOLD)
			"ammo":
				_ammo(p, 6.0)
			"drum":
				_dot(p, 3.5, ORANGE)
			"f_ammo", "f_armor", "f_grenade":
				_find(p, str(row[0]).substr(2), 1.25)
			"door":
				on.draw_line(p - Vector2(7, 0), p + Vector2(7, 0), Color(1.0, 0.9, 0.62), 3.5)
		hud._txt(Vector2(at.x + 34, y + 6), row[1], 16, INK)
		y += gap
	_over = was
	return y
