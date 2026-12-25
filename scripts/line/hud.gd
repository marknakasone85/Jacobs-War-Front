extends CanvasLayer
## What's on the screen: a compass, what to do now, your squad, the radio, your ammo. Nothing else unless it's needed:
## red circles where shells land, DODGE! for grenades, what E does here, and short tips the first time something comes up.

const G := preload("res://scripts/line/guns.gd")

const INK := Color(0.94, 0.95, 0.92)
const DIM := Color(0.86, 0.88, 0.84)
const GOLD := Color(1.0, 0.82, 0.38)
const RED := Color(1.0, 0.3, 0.22)
const GREEN := Color(0.55, 0.9, 0.55)
const BIG := 1.12                    # every text a little bigger than its number says
const ANSWERS := [["1", "Help me here!", "help"], ["2", "Attack with me!", "attack"], ["3", "Hold this spot!", "hold"], ["4", "Medic!", "medic"]]
const JOBS := {"sniper": "Sniper", "medic": "Medic", "engineer": "Engineer", "heavy": "Gunner", "rifleman": "Rifleman"}

var game: Node
var draw: Control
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
var _end: Control
var _fade := 0.0
var _feed: Array = []               # [text, time left]
var _wep_t := 0.0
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
	_build_pause()


# ---------------------------------------------------------------- news
func on_hurt(from: Vector3, dmg: float) -> void:
	_hurts.append([from, 1.6, dmg])
	if _hurts.size() > 6:
		_hurts.pop_front()
	_red = minf(1.0, _red + 0.15 + dmg * 0.012)


func on_hit(head: bool, kill: bool) -> void:
	_hit_t = 0.3 if kill else 0.18
	_hit_kind = 2 if kill else (1 if head else 0)


func on_dead(u: Node, s: Node, how: String) -> void:
	if s and s.is_player and u.team == 0:
		var what := {"head": "Head shot", "blast": "Blown up"}
		_feed.append(["%s: %s" % [what.get(how, "Down"), G.KIT[u.kit_id]["name"]], 3.0])
		if _feed.size() > 4:
			_feed.pop_front()


func note(t: String) -> void:
	_feed.append([t, 3.0])


func on_weapon() -> void:
	_wep_t = 5.0


## Each tip shows once a game (or again after a long while), one at a time.
func tip(key: String, text: String, secs: float) -> void:
	if not Settings.line_help or _seen.has(key):
		return
	_seen[key] = true
	_tips.append([text, secs])


func fade() -> void:
	_fade = 1.0


func toggle_answers() -> void:
	_answers = not _answers


func _input(e: InputEvent) -> void:
	if not _answers or get_tree().paused:
		return
	const PAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]
	for i in ANSWERS.size():
		var pad: bool = e is InputEventJoypadButton and e.pressed and int(e.button_index) == int(PAD[i])
		if e.is_action_pressed("weapon%d" % (i + 1)) or pad:
			_answers = false
			game.calls.answer(ANSWERS[i][2])
			get_viewport().set_input_as_handled()
			return


func _process(dt: float) -> void:
	if not get_tree().paused:
		_hit_t = maxf(0.0, _hit_t - dt)
		_red = maxf(0.0, _red - dt * 0.55)
		_wep_t = maxf(0.0, _wep_t - dt)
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
	_paint_hurt(sz, me)
	var scoped: bool = game.view != null and game.view.is_scope() and me.ads > 0.93 and me.active()
	if scoped:
		_paint_scope(sz)
	_paint_strikes(sz, me)
	_paint_marks(sz, me)
	if me.active():
		if not scoped:
			_paint_cross(sz, me)
		_paint_gun(sz, me)
		_paint_use(sz)
	else:
		_paint_down(sz, me)
	_paint_compass(sz, me)
	_paint_mission(sz)
	_paint_squad(sz)
	_paint_radio(sz)
	_paint_feed(sz)
	_paint_tip(sz)
	if _answers:
		_paint_answers(sz)
	if _fade > 0.0:
		draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, minf(1.0, _fade)))


func _paint_ride(sz: Vector2) -> void:
	var t: float = game.mission._ride_t
	var bar := 74.0
	draw.draw_rect(Rect2(0, 0, sz.x, bar), Color(0, 0, 0, 0.92))
	draw.draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color(0, 0, 0, 0.92))
	if t < 1.6:
		draw.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, clampf(1.6 - t, 0.0, 1.0)))
	var a := smoothstep(1.0, 2.2, t) * (1.0 - smoothstep(7.0, 8.5, t))
	_txt(Vector2(sz.x * 0.5, sz.y * 0.40), "HARBOUR AT DAWN", 62, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(sz.x * 0.5, sz.y * 0.40 + 40), "A Greek island. 05:52.", 24, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER)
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


func _paint_mission(sz: Vector2) -> void:
	var m: Node = game.mission
	if m.title == "":
		return
	var x := 28.0
	var y := 44.0
	draw.draw_rect(Rect2(x - 12, 18, 4, 78), GOLD)
	_txt(Vector2(x, y), m.title, 28, INK)
	y += 26
	if Settings.line_help or m.counter == "":
		y += _para(Vector2(x, y), m.hint, 17, DIM, minf(430.0, sz.x * 0.3))
	if m.counter != "":
		_txt(Vector2(x, y + 2), m.counter, 19, GOLD)
	if m.progress >= 0.0:
		var w := 360.0
		var c := Vector2(sz.x * 0.5, 84.0)
		draw.draw_rect(Rect2(c.x - w * 0.5 - 2, c.y, w + 4, 14), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(c.x - w * 0.5, c.y + 2, w * m.progress, 10), GOLD if m.progress_text != "They're taking it!" else RED)
		_txt(Vector2(c.x, c.y + 36), m.progress_text, 19, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _paint_squad(sz: Vector2) -> void:
	var y := sz.y - 28.0
	var list: Array = game.squad()
	for i in range(list.size() - 1, -1, -1):
		var s: Node = list[i]
		var c := INK if s.active() else RED
		_txt(Vector2(28, y), s.call_sign, 17, c)
		var job := str(JOBS.get(s.kit_id, ""))
		if s.downed:
			job = "WOUNDED  %d s" % int(s.bleed)
		_txt(Vector2(212, y), job, 14, Color(c, 0.8))
		var w := 74.0
		if s.active():
			draw.draw_rect(Rect2(312, y - 10, w, 6), Color(0, 0, 0, 0.5))
			draw.draw_rect(Rect2(312, y - 10, w * clampf(s.hp / s.max_hp, 0.0, 1.0), 6), GREEN if s.hp > s.max_hp * 0.4 else GOLD)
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
			_txt(Vector2(sz.x * 0.5, sz.y * 0.62), "OUT OF AMMO: press 1 or 2 for your other gun", 22, RED, HORIZONTAL_ALIGNMENT_CENTER)
		elif low and int(s["spare"]) > 0:
			_txt(Vector2(sz.x * 0.5, sz.y * 0.62), "R: reload", 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(r - Vector2(0, 48), str(g["name"]), 18, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	var extra := "F: grenades %d" % me.grenades
	var out: Array = game.shots.packs_of(me)
	var packs: int = out.size()
	if packs > 0:
		var near := 1e9
		for k in out:
			near = minf(near, me.global_position.distance_to(k["pos"]))
		var ok: bool = near > float(G.SATCHEL["blast"])
		extra = "B: SET OFF THE PACK     " + extra
		_txt(Vector2(sz.x * 0.5, sz.y * 0.76), "SAFE: press B" if ok else "TOO CLOSE: get %d m further away" % maxi(1, int(float(G.SATCHEL["blast"]) - near) + 1), 24, GREEN if ok else RED, HORIZONTAL_ALIGNMENT_CENTER)
	elif me.satchels > 0:
		extra = "B: bomb pack %d     " % me.satchels + extra
	_txt(r - Vector2(0, 74), extra, 17, GOLD if packs > 0 else DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	if _wep_t > 0.0 and Settings.line_help:
		_txt(r - Vector2(0, 104), str(g["how"]), 17, Color(INK, minf(1.0, _wep_t)), HORIZONTAL_ALIGNMENT_RIGHT)
	# health, and how you're standing
	var hw := 150.0
	draw.draw_rect(Rect2(r.x - hw, r.y + 18, hw, 7), Color(0, 0, 0, 0.5))
	draw.draw_rect(Rect2(r.x - hw, r.y + 18, hw * clampf(me.hp / me.max_hp, 0.0, 1.0), 7), GREEN if me.hp > me.max_hp * 0.5 else (GOLD if me.hp > me.max_hp * 0.25 else RED))
	if me.crouch > 0.5:
		_txt(Vector2(r.x - hw - 12, r.y + 27), "CROUCHING", 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)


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
		var label: String = str(G.KIT[_over.kit_id]["name"]) if foe else str(_over.call_sign)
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
		var col: Color = [INK, GOLD, RED][_hit_kind]
		var r := 9.0 + (4.0 if _hit_kind == 2 else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(c + d * r * 0.55, c + d * r * 1.25, col, 2.5)


func _paint_scope(sz: Vector2) -> void:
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
		var c := Color(0.45, 0.0, 0.0, a)
		var n := Color(0.45, 0.0, 0.0, 0.0)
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
		draw.draw_arc(c2, sz.y * 0.2, ang - 0.22, ang + 0.22, 14, Color(1, 0.15, 0.1, clampf(float(h[1]), 0.0, 1.0) * 0.85), 9.0, true)


## A place in the world on the screen; off to the side it slides along the edge with an arrow.
func _spot(sz: Vector2, p: Vector3) -> Array:
	var cam: Camera3D = game.cam
	var behind := cam.is_position_behind(p)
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
	if aim != Vector3.INF:
		var d: float = me.global_position.distance_to(aim)
		if d > 4.0:
			var s := _spot(sz, aim + Vector3(0, 0.6, 0))
			_diamond(s, GOLD, "%d m" % int(d), 0.9)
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
			draw.draw_rect(Rect2(p3 - Vector2(3, 11), Vector2(6, 22)), RED)
			draw.draw_rect(Rect2(p3 - Vector2(11, 3), Vector2(22, 6)), RED)
			_txt(p3 + Vector2(0, 32), "%s  %d m" % [u.call_sign, int(dd)], 16, RED, HORIZONTAL_ALIGNMENT_CENTER)
		elif dd < 26.0 and not game.cam.is_position_behind(top) and me.ads < 0.5:
			var s4 := _spot(sz, top)
			if s4[1]:
				_txt(s4[0], u.call_sign, 14, Color(0.62, 0.82, 1.0, clampf(1.2 - dd / 26.0, 0.0, 0.85)), HORIZONTAL_ALIGNMENT_CENTER)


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
		return
	var c := Vector2(sz.x * 0.5, sz.y * 0.68)
	_txt(c, str(u["text"]), 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if game.use_t > 0.0:
		var w := 260.0
		draw.draw_rect(Rect2(c.x - w * 0.5, c.y + 12, w, 10), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(c.x - w * 0.5 + 2, c.y + 14, (w - 4) * clampf(game.use_t / float(u["secs"]), 0.0, 1.0), 6), GOLD)


func _paint_down(sz: Vector2, me: Node) -> void:
	_txt(Vector2(sz.x * 0.5, sz.y * 0.42), "YOU'RE HIT", 52, RED, HORIZONTAL_ALIGNMENT_CENTER)
	var h := float(me.get_meta("help", 0.0))
	if h > 0.0:
		_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 42), "Somebody's got you. Hold on.", 24, GREEN, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var hope := "Nobody can reach you. Back to the checkpoint: %d s" if game.alone() else "Your squad is coming: %d s"
		_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 42), hope % int(me.bleed), 24, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(sz.x * 0.5, sz.y * 0.42 + 78), "Space: start again from the last checkpoint", 19, DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _paint_feed(sz: Vector2) -> void:
	var y := 44.0
	for f in _feed:
		_txt(Vector2(sz.x - 28, y), str(f[0]), 17, Color(INK, clampf(float(f[1]), 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 23.0


func _paint_tip(sz: Vector2) -> void:
	if _tips.is_empty() or _tip_t < 0.0 or not Settings.line_help:
		return
	var t := str(_tips[0][0])
	var a := minf(1.0, minf(_tip_t * 4.0, (float(_tips[0][1]) - _tip_t) * 2.0))
	var w := _wide(t, 21)
	var c := Vector2(sz.x * 0.5, 176.0)          # under the compass: the radio has the bottom left
	draw.draw_rect(Rect2(c.x - w * 0.5 - 18, c.y - 27, w + 36, 40), Color(0.02, 0.03, 0.03, 0.72 * a))
	draw.draw_rect(Rect2(c.x - w * 0.5 - 18, c.y - 27, 4, 40), Color(GOLD, a))
	_txt(c, t, 21, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER)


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
	var on := not get_tree().paused
	get_tree().paused = on
	if on:
		_pause.queue_free()            # built afresh, so its switches show how things are now
		_build_pause()
	_pause.visible = on
	if on:
		_focus_first(_pause)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if get_tree().paused and _pause.visible and e.is_action_pressed("menu"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# the window lost the keyboard: pause, so nobody shoots you while you're away
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game and game.me and (game.playing or game.mission.step == 0) and not game.auto and not get_tree().paused and DisplayServer.get_name() != "headless":
		toggle_pause()


## Something has to have the focus, or a controller can't press anything.
static func _focus_first(n: Node) -> void:
	var b := n.find_children("*", "Button", true, false)
	if not b.is_empty():
		(b[0] as Button).grab_focus.call_deferred()


func _panel(title: String) -> Array:
	var back := ColorRect.new()
	back.color = Color(0.01, 0.015, 0.02, 0.78)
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
	add_child(_pause)
	var v: VBoxContainer = p[1]
	_button(v, "Go on", toggle_pause)
	settings_rows(v)
	_button(v, "Back to the last checkpoint", func() -> void:
		toggle_pause()
		if game.mission.step == 0:
			game.mission.skip()
			return
		if not game.me.downed:
			game.me._go_down()
			game.stats["downs"] -= 1          # you asked for it, nobody shot you
		game.mission.give_up())
	_button(v, "Leave the mission", func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/line_start.tscn"))


## Mouse speed, volume, music, blood and the radio: shared with the start screen.
static func settings_rows(v: Control) -> void:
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
	for box in [["Blood", "blood"], ["The radio speaks out loud", "radio_english"], ["Tips and help on the screen (H)", "line_help"], ["Mouse up and down the other way round", "invert_y"]]:
		var c := CheckBox.new()
		c.text = box[0]
		c.add_theme_font_size_override("font_size", 18)
		c.button_pressed = bool(Settings.get(box[1]))
		var key2: String = box[1]
		c.toggled.connect(func(on: bool) -> void:
			Settings.set(key2, on)
			Settings.save())
		v.add_child(c)


func show_end() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := _panel("THE HARBOUR IS OURS")
	_end = p[0]
	add_child(_end)
	var v: VBoxContainer = p[1]
	var st: Dictionary = game.stats
	var story := Label.new()
	story.text = "The sun is up. The fishermen bring your boats in.\nOn the wall map, somebody draws the first line."
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.add_theme_font_size_override("font_size", 19)
	v.add_child(story)
	var acc := 100.0 * float(st["hits"]) / maxf(1.0, float(st["shots"]))
	for r in [["Time", "%d:%02d" % [int(game.clock) / 60, int(game.clock) % 60]], ["Enemies you stopped", str(st["kills"])], ["Head shots", str(st["heads"])], ["Shots that hit", "%d%%" % int(acc)],
			["People you picked up", str(st["revives"])], ["Fuel drums blown up", str(st["drums"])], ["Times you went down", str(st["downs"])]]:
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
	_focus_first.call_deferred(_end)
	_button(v, "Play it again", func() -> void: get_tree().reload_current_scene())
	_button(v, "Back to the start screen", func() -> void: get_tree().change_scene_to_file("res://scenes/line_start.tscn"))
