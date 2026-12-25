extends CanvasLayer
## What's on the screen: a compass, what to do now, your squad, the radio, your ammo. Nothing else unless it's needed:
## red circles where shells land, DODGE! for grenades, what E does here, and short tips the first time something comes up.

const Gear := preload("res://scripts/line/gear.gd")
const Version := preload("res://scripts/line/version.gd")
const G := preload("res://scripts/line/guns.gd")
const Map := preload("res://scripts/line/map.gd")
const Keys := preload("res://scripts/line/keys.gd")
const Icons := preload("res://scripts/line/gun_icons.gd")
const Scope := preload("res://scripts/line/view_guns_scope.gd")
const WallMap := preload("res://scripts/line/wall_map.gd")

const INK := Color(0.94, 0.95, 0.92)
const DIM := Color(0.86, 0.88, 0.84)
const GOLD := Color(1.0, 0.82, 0.38)
const RED := Color(1.0, 0.3, 0.22)
const GREEN := Color(0.55, 0.9, 0.55)
const BLUE := Color(0.5, 0.78, 1.0)
const BIG := 1.12                    # every text a little bigger than its number says
const ANSWERS := [["1", "Help me here!", "help"], ["2", "Attack with me!", "attack"], ["3", "Hold this spot!", "hold"], ["4", "Medic!", "medic"]]
const JOBS := {"sniper": "Sniper", "medic": "Medic", "engineer": "Engineer", "heavy": "Gunner", "rifleman": "Rifleman"}

var game: Node
var draw: Control
var map: Control                    # small in the corner, big with M
var keys: Control                   # every button, with H
var _coins: Array = []             # [text, seconds left]
var left_end := 96.0               # where the list of what to do ends, on the left
var font: Font
var _hurts: Array = []              # [from, time left, how much]
var _hit_t := 0.0
var _hit_kind := 0                  # 0 hit, 1 head, 2 kill
var _red := 0.0
var _tips: Array = []               # [text, secs]
var _tip_t := 0.0
var _seen := {}
var _answers := false
var _pause: Control
var menu_up := false                # the Esc menu is open (with friends the game goes on behind it)
var _end: Control
var _fade := 0.0
var _feed: Array = []               # [text, time left]
var _wep_t := 0.0
var _ban := ["", ""]                # the big message in the middle: what you did, what's next
var _ban_t := 0.0
var _ban_next: Array = []
var _over: Node = null              # who is under the crosshair
var _over_t := 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func setup(g: Node) -> void:
	game = g
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	draw = Control.new()
	draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)
	map = Map.new()
	add_child(map)
	map.setup(g, self)
	keys = Keys.new()
	add_child(keys)
	keys.setup(g, self)
	_build_pause()


# ---------------------------------------------------------------- news
func on_hurt(from: Vector3, dmg: float) -> void:
	map.shrink()
	_hurts.append([from, 1.6, dmg])
	if _hurts.size() > 6:
		_hurts.pop_front()
	_red = minf(1.0, _red + 0.15 + dmg * 0.012)


func on_hit(head: bool, kill: bool) -> void:
	_hit_t = 0.3 if kill else 0.18
	_hit_kind = 2 if kill else (1 if head else 0)


func on_plate() -> void:
	_hit_t = 0.18
	_hit_kind = 3


## "real\u0001family": the one for the version that's played on this computer (game.gd both).
static func words(t: String) -> String:
	return t if not "\u0001" in t else t.split("\u0001")[0 if Settings.blood else 1]


func on_dead(u: Node, s: Node, how: String) -> void:
	if how in ["gorilla", "sloth"]:
		_feed.append([("The gorillas: %s" if how == "gorilla" else "SLAP! %s") % G.KIT[u.kit_id]["name"], 3.0])
		if _feed.size() > 4:
			_feed.pop_front()
		return
	if s and s == game.me and u.team == 0:
		feed_kill(u.kit_id, how)


func feed_kill(kit: String, how: String) -> void:
	var what := {"head": "Head shot", "blast": "Blown up", "knife": "Knife"} if Settings.blood else {"head": "Bullseye", "blast": "Out", "knife": "Quiet tag"}
	if kit in ["e_car", "e_truck", "e_heli"]:
		_feed.append(["%s destroyed" % G.KIT[kit]["name"], 3.0])
		return
	_feed.append(["%s: %s" % [what.get(how, "Down"), G.KIT[kit]["name"]], 3.0])
	if _feed.size() > 4:
		_feed.pop_front()


func note(t: String) -> void:
	if game.wire and game.wire.pass_on("note", [t]):
		return
	_feed.append([words(t), 3.0])


func on_weapon() -> void:
	_wep_t = 5.0


## A big message in the middle for a few seconds: something is done, or this is what comes next.
func banner(what: String, next := "", now := false) -> void:
	if game.wire:
		game.wire.pass_on("banner", [what, next, now])
	what = words(what)
	next = words(next)
	if what == "" or what == _ban[0] and _ban_t > 0.0:
		return
	if _ban_t > 1.2 and not now:              # let the one that's there be read first
		_ban_next = [what, next]
		return
	_ban = [what, next]
	_ban_t = 5.0


## Each tip shows once a game (or again after a long while), one at a time.
func tip(key: String, text: String, secs: float) -> void:
	if game.wire and game.wire.pass_on("tip", [key, text, secs]):
		return
	text = words(text)
	if not Settings.line_help or _seen.has(key):
		return
	_seen[key] = true
	_tips.append([text, secs])


## Out of the dark: longer than 1 = it stays black for a moment first.
func fade(k := 1.0) -> void:
	if game.wire:
		game.wire.pass_on("fade", [k])
	_fade = k


## X: what you can choose, and a mark where they'll go.
func _paint_orders(sz: Vector2, me: Node, beside := false) -> void:
	var o: Node = game.orders
	if not beside:
		for t in o.active:
			var a: Dictionary = o.active[t]
			var p: Vector3 = a["pos"] + Vector3(0, 1.0, 0)
			var d: float = me.global_position.distance_to(p)
			if d < 5.0 or bool(a["set"]) and me.ads > 0.5:
				continue
			var s := _spot(sz, p)
			if s[1]:
				var q: Vector2 = s[0] + Vector2(24.0 if t == "bravo" and bool(a["with"]) else 0.0, 0)
				draw.draw_rect(Rect2(q - Vector2(10, 10), Vector2(20, 20)), Color(0.02, 0.03, 0.04, 0.8))
				draw.draw_rect(Rect2(q - Vector2(8.5, 8.5), Vector2(17, 17)), Color(BLUE, 0.9))
				_txt(q + Vector2(0, 6), str(t)[0].to_upper(), 14, INK, HORIZONTAL_ALIGNMENT_CENTER)
				if t == "alpha" or not bool(a["with"]):
					_txt(q + Vector2(0, 27), "%d m" % int(d), 13, Color(BLUE, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	if not o.on:
		return
	if not beside:
		if o.spot.is_empty():
			_txt(Vector2(sz.x * 0.5, sz.y * 0.5 + 48), "Look at the ground, a door, a window or a roof", 18, RED, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_paint_ring(o.spot, me)
	var pad: bool = Keys.pad()
	var p := Vector2(44, maxf(246.0 if game.mission.tasks.is_empty() else 374.0, sz.y * 0.27 + 34.0) + 24.0)          # on the left, clear of your gun
	draw.draw_rect(Rect2(p - Vector2(16, 28), Vector2(376, 172)), Color(0.02, 0.03, 0.03, 0.8))
	draw.draw_rect(Rect2(p - Vector2(16, 28), Vector2(4, 172)), GOLD)
	_txt(p + Vector2(0, -4), ("Move the stick to a spot, then:" if pad else "Move the mouse to a spot, then:") if beside else "Send your fire team there:", 17, GOLD)
	for i in o.CHOICES.size():
		var c: Array = o.CHOICES[i]
		var n: int = o.members("all" if c[0] == "back" else c[0]).size()
		var a := 1.0 if n > 0 else 0.4
		var y: float = 26.0 + i * 28.0
		_txt(p + Vector2(4, y), ["↑", "→", "↓", "←"][i] if pad else str(i + 1), 20, Color(GOLD, a))
		_txt(p + Vector2(32, y), c[1], 18, Color(INK, a))
		if str(c[2]) != "":
			_txt(p + Vector2(348, y), c[2], 14, Color(DIM, 0.8 * a), HORIZONTAL_ALIGNMENT_RIGHT)


## A gold ring on the ground, or round the window.
func _paint_ring(spot: Dictionary, me: Node) -> void:
	var at: Vector3 = spot["pos"]
	var post: Dictionary = spot["post"]
	var pts := PackedVector2Array()
	var top := 1e9
	for i in 25:
		var x := cos(TAU * i / 24.0)
		var y := sin(TAU * i / 24.0)
		var v := Vector3(x, 0, y) * 0.9 + Vector3(0, 0.1, 0)
		if not post.is_empty():
			var look: Vector3 = post["look"]
			v = (Vector3(-look.z, 0, look.x) * x + Vector3.UP * y) * 0.95 + look * 0.5 + Vector3(0, 0.7 if post["kind"] == "roof" else 1.35, 0)
		if game.cam.is_position_behind(at + v):
			return
		pts.append(game.cam.unproject_position(at + v))
		top = minf(top, pts[-1].y)
	draw.draw_polyline(pts, Color(0, 0, 0, 0.7), 7.0, true)
	draw.draw_polyline(pts, GOLD, 3.5, true)
	var place := str(spot["name"])
	_txt(Vector2((pts[0].x + pts[12].x) * 0.5, top - 12), "%s  %d m" % [place.substr(0, 1).to_upper() + place.substr(1), int(me.global_position.distance_to(at))], 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER)


func toggle_answers() -> void:
	_answers = not _answers


func _input(e: InputEvent) -> void:
	if game == null or game.orders == null or not (_answers or game.orders.on) or get_tree().paused or menu_up:
		return
	const PAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]
	for i in ANSWERS.size():
		var pad: bool = e is InputEventJoypadButton and e.pressed and int(e.button_index) == int(PAD[i])
		if e.is_action_pressed("weapon%d" % (i + 1)) or pad:
			if game.orders.on:
				game.orders.choose(i)
			else:
				_answers = false
				game.calls.answer(ANSWERS[i][2])
			get_viewport().set_input_as_handled()
			return


func _process(dt: float) -> void:
	for c in _coins.duplicate():
		c[1] = float(c[1]) - dt
		if float(c[1]) <= 0.0:
			_coins.erase(c)
	if not get_tree().paused:
		_hit_t = maxf(0.0, _hit_t - dt)
		_red = maxf(0.0, _red - dt * 0.55)
		_wep_t = maxf(0.0, _wep_t - dt)
		_ban_t = maxf(0.0, _ban_t - dt)
		if _ban_t < 1.2 and not _ban_next.is_empty():
			_ban = _ban_next
			_ban_next = []
			_ban_t = 5.0
		_fade = maxf(0.0, _fade - dt * 0.8)
		for h in _hurts:
			h[1] = float(h[1]) - dt
		_hurts = _hurts.filter(func(h): return float(h[1]) > 0.0)
		for f in _feed:
			f[1] = float(f[1]) - dt
		_feed = _feed.filter(func(f): return float(f[1]) > 0.0)
		if not _tips.is_empty() and game.playing:
			_tip_t += dt
			if _tip_t > float(_tips[0][1]):
				_tips.pop_front()
				_tip_t = -0.6
	draw.queue_redraw()


# ---------------------------------------------------------------- drawing
func _wide(s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * BIG)).x


func _txt(p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if align == HORIZONTAL_ALIGNMENT_CENTER and w < 0.0:
		p.x -= _wide(s, size) * 0.5
		align = HORIZONTAL_ALIGNMENT_LEFT
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and w < 0.0:
		p.x -= _wide(s, size)
		align = HORIZONTAL_ALIGNMENT_LEFT
	size = int(size * BIG)
	draw.draw_string(font, p + Vector2(1.5, 2.0), s, align, w, size, Color(0, 0, 0, 0.55 * c.a))
	draw.draw_string_outline(font, p, s, align, w, size, maxi(2, size / 8), Color(0.02, 0.02, 0.03, 0.72 * c.a))
	draw.draw_string(font, p, s, align, w, size, c)


## Words wrapped to a width; returns the height used.
func _para(p: Vector2, s: String, size: int, c: Color, width: float) -> float:
	var line := ""
	var y := 0.0
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if _wide(t, size) > width and line != "":
			_txt(p + Vector2(0, y), line, size, c)
			y += size * BIG * 1.25
			line = word
		else:
			line = t
	_txt(p + Vector2(0, y), line, size, c)
	return y + size * BIG * 1.25


func _paint() -> void:
	var sz := draw.size
	var me: Node = game.me
	if me == null:
		return
	if game.mission.step == 0:
		_paint_ride(sz)
		return
	if game.mission.done:
		return
	if game.mission.film():
		map.shrink()
		if game.mission.has_method("paint_film"):          # a monster hunt
			game.mission.paint_film(self, sz)
		_paint_subtitles(sz)
		_paint_banner(sz)
		if _fade > 0.0:
			draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, minf(1.0, _fade)))
		return
	_paint_hurt(sz, me)
	if not me.active():
		map.shrink()
	if map.k > 0.5:
		_paint_beside_map(sz, me)
		return
	var scoped: bool = game.view != null and game.view.is_scope() and me.ads > 0.93 and me.active()
	if scoped:
		_paint_scope(sz)
	_paint_strikes(sz, me)
	_paint_marks(sz, me)
	if game.mounted:
		_paint_mount(sz)
	elif me.active():
		if not scoped:
			_paint_cross(sz, me)
		_paint_gun(sz, me)
		_paint_use(sz)
	else:
		_paint_down(sz, me)
	_paint_compass(sz, me)
	if game.pixel and me.active() and not scoped:
		game.pixel.paint(draw, Vector2(sz.x * 0.5 - 275.0, sz.y - 74.0), 50.0)
	_paint_flags(sz, me)
	_paint_mission(sz)
	_paint_squad(sz)
	if Settings.line_keys:                    # the left belongs to the buttons: the radio is under the picture, like in a film
		_paint_subtitles(sz)
	else:
		_paint_radio(sz)
		_txt(Vector2(28, left_end + 30.0), "%s: show the buttons" % ("Pad up" if Keys.pad() else "H"), 15, DIM)
	_paint_feed(sz)
	_paint_coins(sz)
	_paint_banner(sz)
	_paint_tip(sz)
	_paint_under_map(sz, me)
	_paint_orders(sz, me)
	if game.mission.has_method("paint_over"):          # a monster hunt: its health, its weak spot, the red on the ground
		game.mission.paint_over(self, sz)
	if _answers:
		_paint_answers(sz)
	if _fade > 0.0:
		draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, minf(1.0, _fade)))


func _paint_banner(sz: Vector2) -> void:
	if _ban_t <= 0.0:
		return
	var a := minf(1.0, minf((5.0 - _ban_t) * 5.0, _ban_t * 1.6))
	var c := Vector2(sz.x * 0.5, sz.y * 0.31)
	var w := maxf(_wide(_ban[0], 40), _wide(_ban[1], 21)) + 80.0
	var mid := Color(0.01, 0.015, 0.02, 0.62 * a)
	var out := Color(0.01, 0.015, 0.02, 0.0)
	for s in [-1.0, 1.0]:              # dark in the middle, fading out to both sides
		draw.draw_polygon(PackedVector2Array([c + Vector2(0, -46), c + Vector2(s * w * 0.62, -46), c + Vector2(s * w * 0.62, 48), c + Vector2(0, 48)]), PackedColorArray([mid, out, out, mid]))
	_txt(c, _ban[0], 40, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER)
	if _ban[1] != "":
		_txt(c + Vector2(0, 32), _ban[1], 21, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)


## With the big map open the left side stays: what to do, what the marks mean, the radio and your squad.
func _paint_beside_map(sz: Vector2, me: Node) -> void:
	draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.015, 0.02, 0.6 * map.k))
	_paint_mission(sz, true)
	var y := maxf(212.0 if game.mission.tasks.is_empty() else 340.0, sz.y * 0.27)
	_txt(Vector2(28, y), "You're at: " + _here(me), 19, GOLD)
	var pad: bool = Keys.pad()
	if game.orders.on:
		_paint_orders(sz, me, true)
	else:
		var end: float = map.legend(draw, Vector2(28, y + 32), 25.0 if game.mission.tasks.is_empty() else 21.0)
		_txt(Vector2(28, end + 14), "%s: small map      %s: send your team" % (["Back", "Pad right twice"] if pad else ["M", "X"]), 18, GOLD)
	_paint_radio_narrow(sz)
	_paint_squad(sz)
	_look_out(me)


func _paint_under_map(sz: Vector2, me: Node) -> void:
	var r: Rect2 = map.small_rect(sz)
	_txt(Vector2(r.end.x, r.end.y + 23), _here(me), 16, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var pad: bool = Keys.pad()
	_txt(Vector2(r.end.x, r.end.y + 43), "%s: big map" % ("Back" if pad else "M"), 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT)


## "Bakery, upstairs", "Fish Lane"
func _here(me: Node) -> String:
	var s: String = me.place
	if s == "":
		return "outside"
	var f: int = game.level.floor_of(me.global_position)
	var floors := 0
	for p in game.level.places:
		if str(p["name"]) == s:
			floors = int(p.get("floors", 0))
			break
	if f > 0 and floors > 0:
		s += ", the roof" if f >= floors else (", top floor" if f == floors - 1 else ", upstairs")
	return s.substr(0, 1).to_upper() + s.substr(1)


## Something is about to land on you: the big map goes small.
func _look_out(me: Node) -> void:
	for s in game.mission.strikes:
		if me.global_position.distance_to(s["pos"]) < float(s["r"]) + 4.0:
			map.shrink()
	if not game.shots.grenades_near(me.global_position, 8.0, me.team).is_empty():
		map.shrink()


## The last two calls, wrapped, above the squad.
func _paint_radio_narrow(sz: Vector2) -> void:
	var lines: Array = game.calls.lines
	var y: float = sz.y - 28.0 - 24.0 * game.squad().size() - 22.0
	for i in range(lines.size() - 1, maxi(-1, lines.size() - 3), -1):
		var l: Array = lines[i]
		var text := "%s:  %s" % [l[0], l[1]]
		var n := ceili(_wide(text, 17) / 400.0)
		y -= (n - 1) * 17 * BIG * 1.25
		_para(Vector2(28, y), text, 17, Color(GOLD if bool(l[3]) else INK, clampf(float(l[2]) / 1.2, 0.0, 1.0)), 430.0)
		y -= 26.0


func _paint_ride(sz: Vector2) -> void:
	var t: float = game.mission._ride_t
	var bar := 74.0
	draw.draw_rect(Rect2(0, 0, sz.x, bar), Color(0, 0, 0, 0.92))
	draw.draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color(0, 0, 0, 0.92))
	if t < 1.6:
		draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, clampf(1.6 - t, 0.0, 1.0)))
	var a := smoothstep(1.0, 2.2, t) * (1.0 - smoothstep(7.0, 8.5, t))
	_txt(Vector2(sz.x * 0.5, sz.y * 0.40), str(game.level_info["name"]).to_upper(), 62, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(sz.x * 0.5, sz.y * 0.40 + 40), str(game.level_info["clock"]), 24, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER)
	_paint_radio(sz, sz.y - bar - 26.0, true)
	_txt(Vector2(sz.x - 24, sz.y - 28), "Space: skip", 18, DIM, HORIZONTAL_ALIGNMENT_RIGHT)


func _paint_compass(sz: Vector2, me: Node) -> void:
	var w := minf(520.0, sz.x * 0.36)
	var c := Vector2(sz.x * 0.5, 30.0)
	var yaw: float = game._yaw
	draw.draw_rect(Rect2(c.x - w * 0.5 - 8, 10, w + 16, 34), Color(0, 0, 0, 0.32))
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg in range(0, 360, 15):
		var off := rad_to_deg(angle_difference(-yaw, deg_to_rad(deg)))
		if absf(off) > 62.0:
			continue
		var x := c.x + off / 62.0 * w * 0.5
		var a := 1.0 - pow(absf(off) / 62.0, 3.0)
		if names.has(deg):
			_txt(Vector2(x, 35), str(names[deg]), 20 if deg % 90 == 0 else 15, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw.draw_line(Vector2(x, 20), Vector2(x, 30), Color(INK, a * 0.5), 1.5)
	_on_compass(c, w, me, game.mission.aim, GOLD, 1.0)
	if not game.calls.mark.is_empty():
		_on_compass(c, w, me, game.calls.mark["pos"], RED, 0.45 + 0.55 * absf(sin(game.clock * 7.0)))
	for s in game.squad():
		if s.downed:
			_on_compass(c, w, me, s.global_position, Color(1, 0.55, 0.5), 0.9)
	draw.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 17), c + Vector2(6, 17), c + Vector2(0, 9)]), INK)


func _on_compass(c: Vector2, w: float, me: Node, p: Vector3, col: Color, a: float) -> void:
	if p == Vector3.INF:
		return
	var d: Vector3 = p - me.global_position
	var off := rad_to_deg(angle_difference(-game._yaw, atan2(d.x, -d.z)))
	var x := c.x + clampf(off / 62.0, -1.0, 1.0) * w * 0.5
	draw.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, 44), Vector2(x + 8, 44), Vector2(x, 55)]), Color(col, a))


func _paint_mission(sz: Vector2, beside := false) -> void:
	var m: Node = game.mission
	if m.title == "":
		return
	var x := 28.0
	var y := 44.0
	draw.draw_rect(Rect2(x - 12, 18, 4, 78 + 48.0 * m.tasks.size()), GOLD)
	_txt(Vector2(x, y), m.title, 28, INK)
	y += 26
	if Settings.line_help or m.counter == "":
		y += _para(Vector2(x, y), m.hint, 17, DIM, minf(430.0, sz.x * 0.3))
	if m.counter != "":
		_txt(Vector2(x, y + 2), m.counter, 19, GOLD)
		y += 26.0
	# the list to tick off: it stays there until everything is done
	var first := true
	for t in m.tasks:
		var ok: bool = t[1]
		var now: bool = not ok and first
		first = first and ok
		var b := Rect2(x + 1, y - 9, 15, 15)
		draw.draw_rect(b.grow(1), Color(0, 0, 0, 0.55))
		draw.draw_rect(b, GREEN if ok else (GOLD if now else DIM), false, 2.0)
		if ok:
			draw.draw_polyline(PackedVector2Array([b.position + Vector2(3, 7), b.position + Vector2(6.5, 11), b.position + Vector2(13, 2)]), GREEN, 3.0)
		_txt(Vector2(x + 26, y + 5), t[0], 19, Color(GREEN, 0.75) if ok else (GOLD if now else INK))
		y += 25.0
		if not ok and str(t[2]) != "":
			y += _para(Vector2(x + 26, y - 1), t[2], 15, DIM, minf(400.0, sz.x * 0.27)) - 1.0
		y += 4.0
	if m.progress >= 0.0:
		var w := 360.0
		var c := Vector2(28.0 + w * 0.5, y + 20.0) if beside else Vector2(sz.x * 0.5, 84.0 if not m.get("flags") else 126.0)
		draw.draw_rect(Rect2(c.x - w * 0.5 - 2, c.y, w + 4, 14), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(c.x - w * 0.5, c.y + 2, w * m.progress, 10), GOLD if m.progress_text != "They're taking it!" else RED)
		_txt(Vector2(c.x, c.y + 36), m.progress_text, 19, INK, HORIZONTAL_ALIGNMENT_CENTER)
	left_end = y


func _paint_squad(sz: Vector2) -> void:
	var y := sz.y - 28.0
	var list: Array = game.squad()
	for i in range(list.size() - 1, -1, -1):
		var s: Node = list[i]
		var c := INK if s.active() else GREEN
		_txt(Vector2(28, y), s.call_sign, 17, c if not s.is_player or s.downed else BLUE)          # (blue: one of your friends)
		var job := str(JOBS.get(s.kit_id, ""))
		if s.downed:
			job = ("WOUNDED  %d s" if Settings.blood else "NEEDS A HAND  %d s") % int(s.bleed)
		_txt(Vector2(212, y), job, 14, Color(c, 0.8))
		var w := 74.0
		if s.active():
			draw.draw_rect(Rect2(312, y - 10, w, 6), Color(0, 0, 0, 0.5))
			draw.draw_rect(Rect2(312, y - 10, w * clampf(s.hp / s.max_hp, 0.0, 1.0), 6), GREEN if s.hp > s.max_hp * 0.4 else GOLD)
			if s.is_player:
				y -= 24.0
				continue
			var team: String = game.orders.team_of(s.kit_id)
			var sent: bool = game.orders.active.has(team)
			_txt(Vector2(396, y), str(game.orders.NAMES[team]) + ((": there" if game.orders.active[team]["set"] else ": moving") if sent else ""), 14, Color(BLUE, 1.0 if sent else 0.55))
		y -= 24.0


func _paint_radio(sz: Vector2, bottom := -1.0, middle := false) -> void:
	var y: float = bottom if bottom > 0.0 else sz.y - 28.0 - 24.0 * game.squad().size() - 22.0
	var lines: Array = game.calls.lines
	for i in range(lines.size() - 1, maxi(-1, lines.size() - (2 if middle else 5)), -1):
		var l: Array = lines[i]
		var a := clampf(float(l[2]) / 1.2, 0.0, 1.0) * (1.0 if i == lines.size() - 1 else 0.62)
		var who := str(l[0]) + ":  "
		var fs := 22 if middle else 18
		var ww := _wide(who, fs)
		var tw := _wide(str(l[1]), fs)
		var x := sz.x * 0.5 - (ww + tw) * 0.5 if middle else 28.0
		_txt(Vector2(x, y), who, fs, Color(GOLD if bool(l[3]) else Color(0.62, 0.82, 1.0), a))
		_txt(Vector2(x + ww, y), str(l[1]), fs, Color(INK, a))
		y -= fs * 1.42


## The latest call, under the picture like in a film: wrapped, between the squad's names and your ammo.
func _paint_subtitles(sz: Vector2) -> void:
	var lines: Array = game.calls.lines
	if lines.is_empty():
		return
	var l: Array = lines[-1]
	var a := clampf(float(l[2]) / 1.2, 0.0, 1.0)
	if a <= 0.01:
		return
	var who := str(l[0]) + ":  "
	var fs := 20
	var most := minf(720.0, sz.x - 880.0)
	var rows: Array = [who]
	for w in str(l[1]).split(" "):
		if _wide(rows[-1] + w, fs) > most and rows[-1] != who:
			rows.append("")
		rows[-1] += w + " "
	var wide := 0.0
	for t in rows:
		wide = maxf(wide, _wide(str(t).strip_edges(), fs))
	var y := sz.y - (142.0 if game.pixel else 34.0) - (rows.size() - 1) * 27.0          # over the sensor's little screen, if you have one
	draw.draw_rect(Rect2(sz.x * 0.5 - wide * 0.5 - 14, y - 24, wide + 28, rows.size() * 27.0 + 8), Color(0.02, 0.03, 0.03, 0.5 * a))
	for i in rows.size():
		var t := str(rows[i]).strip_edges()
		var x := sz.x * 0.5 - _wide(t, fs) * 0.5
		if i == 0:
			_txt(Vector2(x, y), who, fs, Color(GOLD if bool(l[3]) else Color(0.62, 0.82, 1.0), a))
			_txt(Vector2(x + _wide(who, fs), y), t.substr(who.length()), fs, Color(INK, a))
		else:
			_txt(Vector2(x, y), t, fs, Color(INK, a))
		y += 27.0


## Everything you carry, as little pictures over your ammo: 1 pistol, 2 main gun, 3 special, G grenades, B bomb packs. The one in your
## hand is lit, an empty one is red.
func _paint_guns(r: Vector2, me: Node) -> void:
	var h := 46.0
	var y := r.y - 144.0
	var x := r.x
	if me.satchels > 0:
		x = _tile(x, y, 58.0, h, "B", str(me.satchels), false, false)
		Icons.pack(draw, Vector2(x + 22, y + 9), 21.0, Color(INK, 0.8))
		x -= 6.0
	x = _tile(x, y, 58.0, h, "Pad B" if Keys.pad() else "G", str(me.grenades), false, me.grenades <= 0)
	Icons.grenade(draw, Vector2(x + 23, y + 8), 23.0, Color(INK, 0.8 if me.grenades > 0 else 0.25))
	x -= 6.0
	for key in [3, 2, 1]:
		var i: int = game.gun_at(key)
		if i < 0:
			continue
		var s: Dictionary = me.guns[i]
		var here: bool = me.slot == i
		var all := int(s["ammo"]) + int(s["spare"])
		x = _tile(x, y, 104.0, h, str(key), str(all) if all < 900 else "", here, all <= 0)
		Icons.paint(draw, str(s["id"]), Vector2(x + 20, y + 7), 80.0, Color(GOLD if here else INK, (1.0 if here else 0.62) if all > 0 else 0.25), s.get("fit", {}))
		x -= 6.0


## One of them; returns its left edge.
func _tile(right: float, y: float, w: float, h: float, key: String, n: String, lit: bool, empty: bool) -> float:
	var b := Rect2(right - w, y, w, h)
	draw.draw_rect(b, Color(0.02, 0.03, 0.03, 0.62 if lit else 0.42))
	draw.draw_rect(b, Color(GOLD, 0.95) if lit else Color(1, 1, 1, 0.16), false, 2.0 if lit else 1.0)
	_txt(b.position + Vector2(5, 15), key if key.length() < 3 else "", 14, GOLD if lit else INK)
	_txt(b.end - Vector2(5, 5), n, 13, RED if empty else (INK if lit else DIM), HORIZONTAL_ALIGNMENT_RIGHT)
	return b.position.x


## Coins you've just earned rise beside the crosshair (what they're worth: gear.gd reward).
func coin(n: int, why := "") -> void:
	_coins.append(["+%d%s" % [n, "  " + why if why != "" else ""], 1.5])
	if _coins.size() > 4:
		_coins.pop_front()


func _paint_coins(sz: Vector2) -> void:
	for i in _coins.size():
		var c: Array = _coins[i]
		var a := clampf(float(c[1]) * 1.6, 0.0, 1.0)
		var p := Vector2(sz.x * 0.5 + 46.0, sz.y * 0.5 - 20.0 - (1.5 - float(c[1])) * 34.0 - (_coins.size() - 1 - i) * 20.0)
		draw.draw_circle(p + Vector2(0, -6), 6.0, Color(GOLD, a))
		draw.draw_arc(p + Vector2(0, -6), 6.0, 0, TAU, 20, Color(0.45, 0.30, 0.05, a), 1.5, true)
		_txt(p + Vector2(12, 0), str(c[0]), 17, Color(GOLD, a))


func _paint_gun(sz: Vector2, me: Node) -> void:
	var s: Dictionary = me.gun()
	var g: Dictionary = s["g"]
	var r := Vector2(sz.x - 28, sz.y - 34)
	var low := int(s["ammo"]) <= int(int(g["mag"]) * 0.25)
	if float(s["reload"]) > 0.0:
		_txt(r, "RELOADING", 30, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		var k := 1.0 - float(s["reload"]) / float(g["reload"])
		draw.draw_rect(Rect2(r.x - 180, r.y + 8, 180, 5), Color(0, 0, 0, 0.5))
		draw.draw_rect(Rect2(r.x - 180, r.y + 8, 180 * k, 5), GOLD)
	else:
		var spare := " / %d" % int(s["spare"])
		var sw := _wide(spare, 22)
		_txt(r, spare, 22, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		_txt(r - Vector2(sw + 2, 0), str(int(s["ammo"])), 46, RED if low else INK, HORIZONTAL_ALIGNMENT_RIGHT)
		if int(s["ammo"]) == 0 and int(s["spare"]) == 0:
			_txt(Vector2(sz.x * 0.5, sz.y * 0.62), "OUT OF AMMO: 1 is your pistol, 2 your main gun, 3 your special one", 22, RED, HORIZONTAL_ALIGNMENT_CENTER)
		elif low and int(s["spare"]) > 0:
			_txt(Vector2(sz.x * 0.5, sz.y * 0.62), "R: reload", 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(r - Vector2(0, 48), str(g["name"]), 18, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_paint_guns(r, me)
	var extra := ""
	var out: Array = game.shots.packs_of(me)
	var packs: int = 0 if game.mission.b_waits() else out.size()
	if packs > 0:
		var near := 1e9
		for k in out:
			near = minf(near, me.global_position.distance_to(k["pos"]))
		var ok: bool = near > float(G.SATCHEL["blast"])
		extra = "B: SET OFF THE PACK"
		_txt(Vector2(sz.x * 0.5, sz.y * 0.76), "SAFE: press B" if ok else "TOO CLOSE: get %d m further away" % maxi(1, int(float(G.SATCHEL["blast"]) - near) + 1), 24, GREEN if ok else RED, HORIZONTAL_ALIGNMENT_CENTER)
	if game.pixel and game.pixel.line() != "":
		extra = game.pixel.line() + ("     " + extra if extra != "" else "")
	if game.mission.f_line() != "":
		extra = game.mission.f_line() + ("     " + extra if extra != "" else "")
	_txt(r - Vector2(0, 74), extra, 17, GOLD if packs > 0 else DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if _wep_t > 0.0 and Settings.line_help:
		_txt(r - Vector2(0, 158), str(g["how"]), 17, Color(INK, minf(1.0, _wep_t)), HORIZONTAL_ALIGNMENT_RIGHT)
	# health, and how you're standing
	var hw := 150.0
	draw.draw_rect(Rect2(r.x - hw, r.y + 18, hw, 7), Color(0, 0, 0, 0.5))
	draw.draw_rect(Rect2(r.x - hw, r.y + 18, hw * clampf(me.hp / me.max_hp, 0.0, 1.0), 7), GREEN if me.hp > me.max_hp * 0.5 else (GOLD if me.hp > me.max_hp * 0.25 else RED))
	# armour plates, beside it
	var left := r.x - hw - 12.0
	if me.max_armor > 0.0:
		var aw := 90.0
		draw.draw_rect(Rect2(left - aw, r.y + 18, aw, 7), Color(0, 0, 0, 0.5))
		draw.draw_rect(Rect2(left - aw, r.y + 18, aw * clampf(me.armor / me.max_armor, 0.0, 1.0), 7), Color(0.55, 0.75, 0.95))
		var q := Vector2(left - aw - 12.0, r.y + 21.0)
		draw.draw_colored_polygon(PackedVector2Array([q + Vector2(-6, -7), q + Vector2(0, -9), q + Vector2(6, -7), q + Vector2(5, 2), q + Vector2(0, 8), q + Vector2(-5, 2)]), Color(0.55, 0.75, 0.95) if me.armor > 0.0 else Color(0.5, 0.5, 0.5, 0.6))
		left -= aw + 28.0
	if me.crouch > 0.5:
		_txt(Vector2(left, r.y + 27), "CROUCHING", 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


## Who you're aiming at: their name in blue, or what they are in red.
func _look_who(me: Node) -> void:
	_over = null
	var from: Vector3 = game.cam.global_position
	_ray.from = from
	_ray.to = from - game.cam.global_basis.z * 95.0
	_ray.collision_mask = 1 | 4
	_ray.exclude = [me.get_rid()] as Array[RID]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty() and (hit["collider"] as Object).has_method("take_hit") and hit["collider"].alive:
		_over = hit["collider"]


func _paint_cross(sz: Vector2, me: Node) -> void:
	var c := sz * 0.5
	_look_who(me)
	if _over:
		var foe: bool = int(_over.team) == 0
		var label: String = str(_over.kit["name"]) if foe else str(_over.call_sign)
		if foe and _over.kit.has("plates") and _over.armor > 0.0:
			label += ": aim for the head" if Settings.blood else ": aim for the helmet"
		_txt(c + Vector2(0, sz.y * 0.1), label, 16, RED if foe else Color(0.62, 0.82, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	var a: float = 1.0 - me.ads
	if me.sprinting:
		a = 0.0
	if a > 0.02:
		var px := tan(deg_to_rad(me.spread())) / tan(deg_to_rad(game.cam.fov) * 0.5) * sz.y * 0.5
		var gap := clampf(px, 5.0, 90.0)
		var tint := INK if _over == null else (RED if int(_over.team) == 0 else Color(0.62, 0.82, 1.0))
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw.draw_line(c + d * gap, c + d * (gap + 9.0), Color(0, 0, 0, a * 0.5), 4.0)
			draw.draw_line(c + d * gap, c + d * (gap + 9.0), Color(tint, a), 2.0)
		draw.draw_circle(c, 1.6, Color(tint, a))
	if _hit_t > 0.0:
		var col: Color = [INK, GOLD, RED if Settings.blood else GREEN, BLUE][_hit_kind]
		var r := 9.0 + (4.0 if _hit_kind == 2 else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(c + d * r * 0.55, c + d * r * 1.25, col, 2.5)


func _paint_scope(sz: Vector2) -> void:
	if game.view and game.view.scope_kind() != "":          # the 3x and the 10x have their own picture
		Scope.paint(draw, sz, game.view.scope_kind(), font)
		return
	var c := sz * 0.5
	var r := sz.y * 0.44
	# everything outside the lens is black
	var ring := PackedVector2Array()
	for i in 65:
		ring.append(c + Vector2(cos(TAU * i / 64.0), sin(TAU * i / 64.0)) * r)
	for i in 64:
		var a0 := ring[i]
		var a1 := ring[i + 1]
		var o0 := c + (a0 - c).normalized() * sz.length()
		var o1 := c + (a1 - c).normalized() * sz.length()
		draw.draw_colored_polygon(PackedVector2Array([a0, a1, o1, o0]), Color(0.01, 0.01, 0.01))
	draw.draw_arc(c, r, 0, TAU, 96, Color(0, 0, 0, 0.9), 10.0, true)
	draw.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0, 0, 0, 0.75), 1.2)
	draw.draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0, 0, 0, 0.75), 1.2)
	for s in [-1.0, 1.0]:
		draw.draw_line(c + Vector2(s * r * 0.45, 0), c + Vector2(s * r, 0), Color(0, 0, 0, 0.9), 5.0)
		for i in range(1, 6):
			draw.draw_line(c + Vector2(s * r * 0.08 * i, -5), c + Vector2(s * r * 0.08 * i, 5), Color(0, 0, 0, 0.85), 1.5)
	for i in range(1, 6):
		draw.draw_line(c + Vector2(-5, r * 0.08 * i), c + Vector2(5, r * 0.08 * i), Color(0, 0, 0, 0.85), 1.5)
	draw.draw_circle(c, 2.0, RED)


func _paint_hurt(sz: Vector2, me: Node) -> void:
	var low := clampf(1.0 - me.hp / (me.max_hp * 0.6), 0.0, 1.0)
	var a := clampf(_red * 0.5 + low * (0.45 + 0.08 * sin(game.clock * 5.0)), 0.0, 0.85)
	if a > 0.01:
		var e := sz.y * 0.32
		var c := Color(0.45, 0.0, 0.0, a) if Settings.blood else Color(0.92, 0.90, 0.84, a * 0.7)          # gentle: a pale edge, like dust in your eyes
		var n := Color(c, 0.0)
		draw.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), Vector2(sz.x, e), Vector2(0, e)]), PackedColorArray([c, c, n, n]))
		draw.draw_polygon(PackedVector2Array([Vector2(0, sz.y - e), Vector2(sz.x, sz.y - e), sz, Vector2(0, sz.y)]), PackedColorArray([n, n, c, c]))
		draw.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(e, 0), Vector2(e, sz.y), Vector2(0, sz.y)]), PackedColorArray([c, n, n, c]))
		draw.draw_polygon(PackedVector2Array([Vector2(sz.x - e, 0), Vector2(sz.x, 0), sz, Vector2(sz.x - e, sz.y)]), PackedColorArray([n, c, c, n]))
	# where it came from
	for h in _hurts:
		var d: Vector3 = (h[0] as Vector3) - me.global_position
		if Vector2(d.x, d.z).length() < 0.4:
			continue
		var ang := angle_difference(-game._yaw, atan2(d.x, -d.z)) - PI * 0.5
		var c2 := sz * 0.5
		draw.draw_arc(c2, sz.y * 0.2, ang - 0.22, ang + 0.22, 14, Color(Color(1, 0.15, 0.1) if Settings.blood else Color(1.0, 0.72, 0.25), clampf(float(h[1]), 0.0, 1.0) * 0.85), 9.0, true)


## A place in the world on the screen; off to the side it slides along the edge with an arrow.
func _spot(sz: Vector2, p: Vector3) -> Array:
	var cam: Camera3D = game.cam
	var behind := cam.is_position_behind(p)
	if absf((p - cam.global_position).dot(cam.global_basis.z)) < 0.02:          # exactly beside you: that has no place in the picture
		p -= cam.global_basis.z * 0.05
	var q := cam.unproject_position(p)          # already in this layer's units, whatever the window's size
	if behind:
		q = sz - q
		q.y = sz.y
	var pad := 70.0
	var inside := not behind and Rect2(pad, pad + 40, sz.x - pad * 2, sz.y - pad * 2 - 90).has_point(q)
	if not inside:
		var c := sz * 0.5
		var d := (q - c).normalized()
		var kx := (sz.x * 0.5 - pad) / maxf(0.001, absf(d.x))
		var ky := (sz.y * 0.5 - pad - 60) / maxf(0.001, absf(d.y))
		q = c + d * minf(kx, ky)
		return [q, false, d]
	return [q, true, Vector2.ZERO]


func _paint_marks(sz: Vector2, me: Node) -> void:
	var aim: Vector3 = game.mission.aim
	# the jobs in the fort: what it is, how far, and what to do there
	for u in game.uses:
		if not u.has("mark"):
			continue
		var at: Vector3 = u["pos"]
		var far: float = me.global_position.distance_to(at)
		if aim != Vector3.INF and aim.distance_to(at) < 5.0:
			aim = Vector3.INF
		if far > 3.0:
			var sp := _spot(sz, at + Vector3(0, 1.6, 0))
			_diamond(sp, GOLD, "%s  %d m%s" % [u["mark"], int(far), _floor_word(me, at)], 0.95)
			if far < 45.0 and sp[1]:
				_txt((sp[0] as Vector2) + Vector2(0, 47), str(u.get("job", "")), 14, INK, HORIZONTAL_ALIGNMENT_CENTER)
	for k in game.shots.packs_of(me):
		if k.has("task") and not game.mission.b_waits() and me.global_position.distance_to(k["pos"]) > 3.0:
			_diamond(_spot(sz, (k["pos"] as Vector3) + Vector3(0, 1.2, 0)), RED, "Bomb pack: press B", 0.6 + 0.4 * sin(game.clock * 8.0))
	if aim != Vector3.INF:
		var d: float = me.global_position.distance_to(aim)
		if d > 4.0:
			var s := _spot(sz, aim + Vector3(0, 0.6, 0))
			_diamond(s, GOLD, (game.mission.aim_name + "  " if game.mission.aim_name != "" else "") + "%d m" % int(d) + _floor_word(me, aim), 0.9)
	# low on ammo: where the nearest green box is
	var gun: Dictionary = me.gun()
	if int(gun["ammo"]) + int(gun["spare"]) < int(gun["g"]["mag"]) * 2 and me.active():
		var best := Vector3.INF
		for c in game.mission.crates:
			if best == Vector3.INF or me.global_position.distance_to(c) < me.global_position.distance_to(best):
				best = c
		if best != Vector3.INF and me.global_position.distance_to(best) > 3.0:
			_diamond(_spot(sz, best + Vector3(0, 0.8, 0)), GREEN, "ammo  %d m" % int(me.global_position.distance_to(best)), 0.95)
			tip("ammo", "You're low on ammo. Green boxes fill your pockets: follow the green marker.", 8.0)
	# enemies somebody has marked (a pigeon, a drone...): seen through walls
	for u in game.fighters:
		if u.team == 0 and u.alive and game.is_marked(u):
			var head: Vector3 = u.global_position + Vector3(0, 2.15, 0)
			if game.cam.is_position_behind(head):
				continue
			var m2: Vector2 = game.cam.unproject_position(head)
			if not Rect2(-40, -40, sz.x + 80, sz.y + 80).has_point(m2):          # beside the picture (far to the side the numbers get huge)
				continue
			var fade := clampf(float(game.marked[u.uid]) - game.clock, 0.0, 1.0)
			draw.draw_colored_polygon(PackedVector2Array([m2 + Vector2(-7, -11), m2 + Vector2(7, -11), m2]), Color(RED, 0.9 * fade))
			draw.draw_polyline(PackedVector2Array([m2 + Vector2(-7, -11), m2 + Vector2(7, -11), m2, m2 + Vector2(-7, -11)]), Color(0, 0, 0, 0.7 * fade), 1.5)
	if not game.calls.mark.is_empty():
		var s2 := _spot(sz, (game.calls.mark["pos"] as Vector3) + Vector3(0, 1.0, 0))
		var a := clampf(float(game.calls.mark["t"]) / 1.5, 0.0, 1.0)
		var p: Vector2 = s2[0]
		draw.draw_arc(p, 17.0 + 3.0 * sin(game.clock * 8.0), 0, TAU, 24, Color(RED, a), 2.5, true)
		draw.draw_line(p + Vector2(0, -7), p + Vector2(0, 2), Color(RED, a), 3.0)
		draw.draw_circle(p + Vector2(0, 7), 1.8, Color(RED, a))
	for u in game.squad():
		var top: Vector3 = u.global_position + Vector3(0, 2.05 if u.active() else 0.9, 0)
		var dd: float = me.global_position.distance_to(top)
		if u.downed:
			var s3 := _spot(sz, top)
			var p3: Vector2 = s3[0]
			_heart(draw, p3, 11.0, GREEN)
			_txt(p3 + Vector2(0, 32), "%s  %d m" % [u.call_sign, int(dd)], 16, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
		elif dd < 26.0 and not game.cam.is_position_behind(top) and me.ads < 0.5:
			var s4 := _spot(sz, top)
			if s4[1]:
				_txt(s4[0], u.call_sign, 14 if not u.is_player else 17, Color(0.62, 0.82, 1.0, clampf(1.2 - dd / 26.0, 0.0, 0.85) if not u.is_player else 0.95), HORIZONTAL_ALIGNMENT_CENTER)
		elif u.is_player and me.ads < 0.5 and dd > 12.0:          # a friend far away or behind you: where to
			var s5 := _spot(sz, top)
			_txt(s5[0], "%s  %d m" % [u.call_sign, int(dd)], 16, Color(0.62, 0.82, 1.0, 0.8), HORIZONTAL_ALIGNMENT_CENTER)


## Somebody needs a hand: a heart.
static func _heart(on: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	for q in [[r + 2.0, Color(0.02, 0.03, 0.03, 0.85)], [r, c]]:
		var pts := PackedVector2Array()
		for i in 24:
			var t := TAU * i / 24.0
			pts.append(p + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * float(q[0]) / 16.0)
		on.draw_colored_polygon(pts, q[1])


## Close by, but on another floor.
func _floor_word(me: Node, at: Vector3) -> String:
	var dy: float = at.y - me.global_position.y
	if absf(dy) < 2.3 or Vector2(at.x - me.global_position.x, at.z - me.global_position.z).length() > 26.0 or game.level.floor_of(at) < 0:
		return ""
	return "  upstairs" if dy > 0.0 else "  downstairs"


## Capture the flag: all of them in a row at the top, blue for us, red for them, a ring that fills as one is being taken; how many of
## them are left and how long we can go on, on both sides. And the same letters in the world, over the flags.
func _paint_flags(sz: Vector2, me: Node) -> void:
	var m: Node = game.mission
	var list: Array = m.get("flags") if m.get("flags") is Array else []
	if list.is_empty():
		return
	var gap := 50.0
	var y := 74.0
	var x := sz.x * 0.5 - gap * (list.size() - 1) * 0.5
	var wide := gap * list.size() * 0.5 + 150.0
	draw.draw_rect(Rect2(sz.x * 0.5 - wide, y - 24, wide * 2.0, 48), Color(0, 0, 0, 0.34))
	for i in list.size():
		_badge(Vector2(x + gap * i, y), 17.0, m.LETTERS[i], int(list[i]["own"]), float(list[i]["k"]), 1.0)
	var l := sz.x * 0.5 - wide + 16.0
	var r := sz.x * 0.5 + wide - 16.0
	var left: int = int(m.reserve) + m._mine.size()
	_txt(Vector2(l, y - 3), "US", 15, OURS)
	_txt(Vector2(l + 34, y), str(int(ceilf(m.points))), 24, INK)
	draw.draw_rect(Rect2(l, y + 8, 116, 6), Color(0, 0, 0, 0.5))
	draw.draw_rect(Rect2(l, y + 8, 116.0 * clampf(m.points / m.POINTS, 0.0, 1.0), 6), OURS)
	_txt(Vector2(r, y - 3), "THEM", 15, RED, HORIZONTAL_ALIGNMENT_RIGHT)
	_txt(Vector2(r - 56, y), str(left), 24, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	draw.draw_rect(Rect2(r - 116, y + 8, 116, 6), Color(0, 0, 0, 0.5))
	var part := clampf(float(left) / maxf(1.0, float(m.at_first)), 0.0, 1.0)
	draw.draw_rect(Rect2(r - 116.0 * part, y + 8, 116.0 * part, 6), RED)
	for i in list.size():
		var p: Vector3 = list[i]["pos"]
		var far := p.distance_to(me.global_position)
		if far < 7.0:
			continue
		var s := _spot(sz, p + Vector3(0, 7.0, 0))
		var q: Vector2 = s[0]
		if q.y < y + 46.0 and absf(q.x - sz.x * 0.5) < wide + 20.0:
			q.y = y + 46.0
		_badge(q, 14.0 if s[1] else 12.0, m.LETTERS[i], int(list[i]["own"]), float(list[i]["k"]), 0.92 if s[1] else 0.7)
		if not s[1]:
			var d: Vector2 = s[2]
			var n := Vector2(-d.y, d.x)
			draw.draw_colored_polygon(PackedVector2Array([q + d * 30, q + d * 19 + n * 8, q + d * 19 - n * 8]), Color(1, 1, 1, 0.7))
		_txt(q + Vector2(0, 32), "%d m" % int(far), 14, Color(INK, 0.9 if s[1] else 0.6), HORIZONTAL_ALIGNMENT_CENTER)


const OURS := Color(0.35, 0.62, 1.0)


func _badge(p: Vector2, r: float, letter: String, own: int, k: float, a: float) -> void:
	var c: Color = Color(0.16, 0.38, 0.80) if own == 1 else (Color(0.74, 0.16, 0.13) if own == -1 else Color(0.36, 0.37, 0.38))
	draw.draw_circle(p, r, Color(c, 0.92 * a))
	draw.draw_arc(p, r, 0, TAU, 28, Color(1, 1, 1, 0.55 * a), 1.5, true)
	if absf(k) > 0.02 and absf(k) < 0.995:
		draw.draw_arc(p, r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * absf(k), 28, Color(OURS if k > 0.0 else RED, a), 4.0, true)
	_txt(p + Vector2(0, r * 0.42), letter, int(r * 1.15), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER)


func _diamond(s: Array, c: Color, label: String, a: float) -> void:
	var p: Vector2 = s[0]
	var r := 9.0
	draw.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), Color(c, a))
	draw.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), Color(0, 0, 0, 0.6), 1.5)
	if not s[1]:
		var d: Vector2 = s[2]
		var n := Vector2(-d.y, d.x)
		draw.draw_colored_polygon(PackedVector2Array([p + d * 28, p + d * 15 + n * 9, p + d * 15 - n * 9]), Color(c, a))
	_txt(p + Vector2(0, 28), label, 16, Color(c, a), HORIZONTAL_ALIGNMENT_CENTER)


func _paint_strikes(sz: Vector2, me: Node) -> void:
	var cam: Camera3D = game.cam
	var dodge := false
	for s in game.mission.strikes:
		var c: Vector3 = s["pos"]
		var r := float(s["r"])
		var pts := PackedVector2Array()
		for i in 37:
			var q := c + Vector3(cos(TAU * i / 36.0) * r, 0.15, sin(TAU * i / 36.0) * r)
			if cam.is_position_behind(q):
				if pts.size() > 1:
					draw.draw_polyline(pts, RED, 4.0, true)
				pts = PackedVector2Array()
				continue
			pts.append(cam.unproject_position(q))
		if pts.size() > 1:
			draw.draw_polyline(pts, Color(RED, 0.6 + 0.4 * sin(game.clock * 14.0)), 4.0, true)
		if me.global_position.distance_to(c) < r + 1.0:
			dodge = true
	var gr: Array = game.shots.grenades_near(me.global_position, 8.0, me.team)
	for g in gr:
		var s2 := _spot(sz, (g["node"] as Node3D).global_position)
		draw.draw_circle(s2[0], 9.0, RED)
		_txt((s2[0] as Vector2) + Vector2(0, 28), "GRENADE", 16, RED, HORIZONTAL_ALIGNMENT_CENTER)
		dodge = true
	if dodge and me.active():
		_txt(Vector2(sz.x * 0.5, sz.y * 0.34), "DODGE!", 58, Color(RED, 0.7 + 0.3 * sin(game.clock * 16.0)), HORIZONTAL_ALIGNMENT_CENTER)


func _paint_use(sz: Vector2) -> void:
	var u: Dictionary = game.use_now
	if u.is_empty():
		if game.mission.f_hint() != "":
			_txt(Vector2(sz.x * 0.5, sz.y * 0.66), game.mission.f_hint(), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		if is_instance_valid(game.knife_at):
			var asleep: bool = game.knife_at.brain != null and not game.knife_at.brain.awake or game.knife_at.asleep
			_txt(Vector2(sz.x * 0.5, sz.y * 0.62), ("%s: knife%s" if Settings.blood else "%s: tag him%s") % ["L bumper" if Keys.pad() else "V", " (nobody will hear)" if asleep else ""], 22, INK, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var c := Vector2(sz.x * 0.5, sz.y * 0.68)
	_txt(c, str(u["text"]), 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if game.use_t > 0.0:
		var w := 260.0
		draw.draw_rect(Rect2(c.x - w * 0.5, c.y + 12, w, 10), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(c.x - w * 0.5 + 2, c.y + 14, (w - 4) * clampf(game.use_t / float(u["secs"]), 0.0, 1.0), 6), GOLD)


## Behind a fixed gun: a ring to aim with, and how hot it is.
func _paint_mount(sz: Vector2) -> void:
	var m: Node = game.mounted
	var c := sz * 0.5
	var col := RED if m.hot else (GOLD if m.heat > 0.7 else INK)
	for r in ([26.0, 64.0] if m.kind == "aa" else [22.0]):
		draw.draw_arc(c, r, 0, TAU, 48, Color(0, 0, 0, 0.5), 4.0, true)
		draw.draw_arc(c, r, 0, TAU, 48, Color(col, 0.9), 2.0, true)
	draw.draw_circle(c, 2.2, col)
	for h in game.fighters:           # where to aim ahead of what flies
		if h.team == 0 and h.alive and h.kit_id in ["e_heli", "e_drone"]:
			var q: Vector3 = h.chest()
			if not game.cam.is_position_behind(q):
				draw.draw_arc(game.cam.unproject_position(q), 20.0, 0, TAU, 24, Color(RED, 0.8), 2.0, true)
	if _hit_t > 0.0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(c + d * 6.0, c + d * 13.0, [INK, GOLD, RED if Settings.blood else GREEN, BLUE][_hit_kind], 2.5)
	var w := 220.0
	draw.draw_rect(Rect2(c.x - w * 0.5, sz.y - 74, w, 12), Color(0, 0, 0, 0.6))
	draw.draw_rect(Rect2(c.x - w * 0.5 + 2, sz.y - 72, (w - 4) * clampf(m.heat, 0.0, 1.0), 8), RED if m.hot else (GOLD if m.heat > 0.6 else GREEN))
	_txt(Vector2(c.x, sz.y - 82), "TOO HOT: wait" if m.hot else str(m.state["g"]["name"]), 18, RED if m.hot else INK, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(c.x, sz.y - 38), "E: let go", 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _paint_down(sz: Vector2, me: Node) -> void:
	_txt(Vector2(sz.x * 0.5, sz.y * 0.42), "YOU'RE HIT" if Settings.blood else "YOU'RE DOWN", 52, RED if Settings.blood else GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var h := float(me.get_meta("help", 0.0))
	if h > 0.0:
		_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 42), "Somebody's got you. Hold on.", 24, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var hope := "Nobody can reach you. Back to the checkpoint: %d s" if game.alone() else ("Your squad is coming: %d s" if game.wire == null else "Your friends can help you up (E). Back in: %d s")
		_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 42), hope % int(me.bleed), 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 78), "Space: start again from the last checkpoint" if game.wire == null or game.alone() else "Space: start again near the others", 19, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _paint_feed(sz: Vector2) -> void:
	var y := 44.0
	var x: float = map.small_rect(sz).position.x - 18.0          # beside the small map
	for f in _feed:
		_txt(Vector2(x, y), str(f[0]), 17, Color(INK, clampf(float(f[1]), 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 23.0


func _paint_tip(sz: Vector2) -> void:
	if _tips.is_empty() or _tip_t < 0.0 or not Settings.line_help:
		return
	var t := str(_tips[0][0])
	var a := minf(1.0, minf(_tip_t * 4.0, (float(_tips[0][1]) - _tip_t) * 2.0))
	# in one line or two, never as wide as the list on the left or the map on the right
	var lines: Array = [t]
	if _wide(t, 20) > 640.0:
		var words := t.split(" ")
		var top := ""
		while not words.is_empty() and _wide(top + words[0], 20) < _wide(t, 20) * 0.52:
			top += words[0] + " "
			words.remove_at(0)
		lines = [top.strip_edges(), " ".join(words)]
	var w := 0.0
	for l in lines:
		w = maxf(w, _wide(l, 20))
	var tall := 14.0 + 27.0 * lines.size()
	var c := Vector2(sz.x * 0.5, 160.0)          # under the compass: the radio has the bottom left
	draw.draw_rect(Rect2(c.x - w * 0.5 - 18, c.y - 27, w + 36, tall), Color(0.02, 0.03, 0.03, 0.72 * a))
	draw.draw_rect(Rect2(c.x - w * 0.5 - 18, c.y - 27, 4, tall), Color(GOLD, a))
	for i in lines.size():
		_txt(c + Vector2(0, i * 27.0), lines[i], 20, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)


func _paint_answers(sz: Vector2) -> void:
	var p := Vector2(sz.x * 0.5 - 130, sz.y * 0.55)
	draw.draw_rect(Rect2(p - Vector2(18, 32), Vector2(296, 152)), Color(0.02, 0.03, 0.03, 0.8))
	for i in ANSWERS.size():
		_txt(p + Vector2(0, i * 34), ["↑", "→", "↓", "←"][i] if not Input.get_connected_joypads().is_empty() else ANSWERS[i][0], 22, GOLD)
		_txt(p + Vector2(32, i * 34), ANSWERS[i][1], 22, INK)


# ---------------------------------------------------------------- pause and the end
func toggle_pause() -> void:
	if game.mission.done:
		return
	var on := not menu_up
	menu_up = on
	get_tree().paused = on and game.wire == null          # with friends the game goes on (and nobody can hurt you while you're in the menu)
	if on:
		_pause.queue_free()            # built afresh, so its switches show how things are now
		_build_pause()
	_pause.visible = on
	if on:
		_focus_first(_pause)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if (get_tree().paused or menu_up) and _pause.visible and e.is_action_pressed("menu"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# the window lost the keyboard: pause, so nobody shoots you while you're away
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game and game.me and (game.playing or game.mission.step == 0) and not game.auto and not Settings.has_arg("line-hands") and not menu_up and DisplayServer.get_name() != "headless":
		toggle_pause()


## Something has to have the focus, or a controller can't press anything.
static func _focus_first(n: Node) -> void:
	var b := n.find_children("*", "Button", true, false)
	if not b.is_empty():
		var f := func() -> void:
			if is_instance_valid(b[0]) and (b[0] as Button).is_inside_tree():
				(b[0] as Button).grab_focus()
		f.call_deferred()


func _panel(title: String) -> Array:
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.02, 0.84)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(mid)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 12)
	mid.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_color", GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return [back, v]


func _button(v: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	v.add_child(b)


func _build_pause() -> void:
	var p := _panel("PAUSED")
	_pause = p[0]
	_pause.visible = false
	# every button beside it
	var menu: VBoxContainer = p[1]
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 56)
	menu.get_parent().add_child(both)
	menu.reparent(both, false)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	both.add_child(side)
	var l := Label.new()
	l.text = "THE BUTTONS"
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_color", GOLD)
	side.add_child(l)
	side.add_child(keys.sheet())
	add_child(_pause)
	var v: VBoxContainer = p[1]
	_button(v, "Go on", toggle_pause)
	if game.wire:
		game.wire.menu_words(v)
	settings_rows(v)
	_button(v, "Back to the last checkpoint", func() -> void:
		toggle_pause()
		if game.mission.step == 0:
			game.mission.skip()
			return
		if game.wire:
			game.wire.restart()
			return
		if not game.me.downed:
			game.me._go_down()
			game.stats["downs"] -= 1          # you asked for it, nobody shot you
		game.mission.give_up())
	if game.wire:
		game.wire.menu_buttons(v, self)
		return
	_button(v, "Leave the mission", func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/line_start.tscn"))


## An empty tick box you can see on black (Godot's own is dark grey).
static func _empty_box() -> Texture2D:
	var im := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for x in range(1, 15):
		for y in range(1, 15):
			var edge := x < 3 or x > 12 or y < 3 or y > 12
			im.set_pixel(x, y, Color(0.8, 0.8, 0.78, 0.95) if edge else Color(0, 0, 0, 0.35))
	return ImageTexture.create_from_image(im)


## Version, mouse speed, volume, music and the radio: shared with the start screen.
static func settings_rows(v: Control) -> void:
	Version.row(v)
	for row in [["Mouse speed", 0.0006, 0.006, "mouse_sensitivity"], ["Volume", 0.0, 1.0, "master_volume"], ["Music", 0.0, 1.0, "music_volume"], ["Field of view", 60.0, 95.0, "fov"]]:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = row[0]
		l.custom_minimum_size = Vector2(150, 0)
		l.add_theme_font_size_override("font_size", 18)
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = row[1]
		s.max_value = row[2]
		s.step = (float(row[2]) - float(row[1])) / 100.0
		s.value = float(Settings.get(row[3]))
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(260, 30)
		var key: String = row[3]
		s.value_changed.connect(func(x: float) -> void:
			Settings.set(key, x)
			Settings.apply_audio()
			if Sfx.has_method("set_music_volume"):
				Sfx.set_music_volume(Settings.music_volume)
			Settings.save())
		h.add_child(s)
		v.add_child(h)
	for box in [["The radio speaks out loud", "radio_english"], ["Tips while you play", "line_help"], ["Every button on the screen (H)", "line_keys"], ["Mouse up and down the other way round", "invert_y"]]:
		var c := CheckBox.new()
		c.text = box[0]
		c.add_theme_icon_override("unchecked", _empty_box())
		c.add_theme_font_size_override("font_size", 18)
		c.button_pressed = bool(Settings.get(box[1]))
		var key2: String = box[1]
		c.toggled.connect(func(on: bool) -> void:
			Settings.set(key2, on)
			Settings.save())
		v.add_child(c)


## A level is won: the wall at Home Plate first (what this level added to the story), then the numbers.
func show_end() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if game.mission.get("quick"):              # a quick battle adds nothing to the story
		_show_numbers()
		return
	var wall := WallMap.new()
	add_child(wall)
	wall.bank = game.bank
	wall.play(int(game.level_info["n"]))
	if not (game.auto and Settings.has_arg("probe")):
		await wall.finished
		if int(game.level_info["n"]) == WallMap.LAST:          # the end of the story: every place again, in order, and everybody's names
			wall.credits = _credits()
			wall.play_all()
			await wall.finished
	_show_numbers()


## With friends: you came in when the level was already over.
func show_wait() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := _panel("You're just in time")
	_end = p[0]
	add_child(_end)
	game.wire.end_buttons(p[1], self)


func _credits() -> Array:
	var o := ["# HOLD THE LINE", "", "# The fire team"]
	for u in [game.me] + game.squad():
		o.append("%s, %s" % [u.call_sign, str(G.KIT[u.kit_id]["name"]).to_lower()])
	o += ["", "# The ones who did the real work", "Barnaby, who asked for carrots", "Pip, who asked for bread", "Bruno, who asked for nothing", "Peanut, who asked for peanuts", "Tumbo, Mama Safi, Knuckles, Pepper, Moto and Biscuit",
		"Duchess, who was never asked", "Flash, who is still on his way", "Carmen, who does not like you", "Matilda, and the little one in the pouch", "The quokkas, one grenade at a time", "Lotus, who remembers",
		"Momo, who still has your keys", "Snowball, who only wanted a hug"]
	o += ["", "# Who came back to help", "The harbour", "The rooftops", "Avalanche Station", "The rangers", "The village on stilts", "and everybody with a boat"]
	o += ["", "Every animal in this story got home.", "", "# Made for Jacob and his friends", "by his family, with Claude", "", "The sounds are from people all over the world:", "their names are in the file CREDITS", "", "", "# Thank you for playing"]
	return o


func _show_numbers() -> void:
	var p := _panel(str(game.level_info["end"]))
	_end = p[0]
	add_child(_end)
	var v: VBoxContainer = p[1]
	var st: Dictionary = game.stats
	var story := Label.new()
	story.text = str(game.level_info["story"])
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_size_override("font_size", 19)
	v.add_child(story)
	var acc := minf(100.0, 100.0 * float(st["hits"]) / maxf(1.0, float(st["shots"])))          # (every pellet of a shotgun counts as a hit)
	var rows: Array = [["Time", "%d:%02d" % [int(game.clock) / 60, int(game.clock) % 60]], ["Enemies you stopped", str(st["kills"])], ["Head shots" if Settings.blood else "Bullseyes", str(st["heads"])], ["Shots that hit", "%d%%" % int(acc)],
		["People you picked up", str(st["revives"])], ["Fuel drums blown up", str(st["drums"])], ["Times you went down", str(st["downs"])]]
	if game.mission.has_method("numbers"):
		rows = game.mission.numbers(acc)
	for r in rows:
		var h := HBoxContainer.new()
		var a := Label.new()
		a.text = r[0]
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_theme_font_size_override("font_size", 20)
		h.add_child(a)
		var b := Label.new()
		b.text = r[1]
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_color_override("font_color", GOLD)
		h.add_child(b)
		v.add_child(h)
	var got: Array = Gear.earned(st, game.difficulty) if not game.mission.get("quick") else []
	for m in got:
		var ml := Label.new()
		ml.text = ("★  " if m[1] else "☆  ") + str(m[0])
		ml.add_theme_font_size_override("font_size", 18)
		ml.add_theme_color_override("font_color", GOLD if m[1] else Color(0.6, 0.6, 0.58))
		v.add_child(ml)
	var pay := 0
	for q in game.mission.coins:
		pay += int(q[1])
	var sum := Label.new()
	sum.text = "+ %d coins   (%s)\nYou have %d. The team room has parts for your guns." % [pay, ", ".join(game.mission.coins.map(func(q): return "%s %d" % [q[0], q[1]])), Gear.cash()]
	sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum.custom_minimum_size = Vector2(620, 0)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum.add_theme_font_size_override("font_size", 18)
	sum.add_theme_color_override("font_color", GOLD)
	v.add_child(sum)
	_focus_first.call_deferred(_end)
	if game.wire:
		game.wire.end_buttons(v, self)
		return
	var next := int(game.level_info["n"]) + 1
	if game.Levels.ready(next) and next <= game.Levels.ROWS.size() and not game.mission.get("quick"):
		_button(v, "Level %d: %s" % [next, game.Levels.row(next)["name"]], func() -> void:
			Profile.data["line_level"] = next
			Profile.save()
			get_tree().reload_current_scene())
	_button(v, "Spend your coins in the team room", func() -> void:
		Engine.set_meta("line_team_room", true)
		get_tree().change_scene_to_file("res://scenes/line_start.tscn"))
	_button(v, "Play it again", func() -> void: get_tree().reload_current_scene())
	_button(v, "Back to the start screen", func() -> void: get_tree().change_scene_to_file("res://scenes/line_start.tscn"))
