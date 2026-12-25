extends "res://scripts/line/farewell.gd"
## The last scene of the story (the owner, 2026-12-25: "a pretty nice scene with all the animals, people, and like the team,
## capturing the evil guy"). On the landing pad, in the first sun, before the helicopter leaves: Scorn is led in his zip ties past
## every animal and everybody you helped, Tumbo has something to say to him, they all get their medal, and then the picture with
## everybody in it, while the jets go over. About half a minute; Space skips it. The picture goes on the wall at the very end.
##   play(game, "", "")   -> signal finished          camera(dt) -> true while it runs (as the goodbyes, farewell.gd)
## Places are [f, r] in metres: f towards the sun (where the camera is), r to the camera's left, from the spot "pickup".

const Strike := preload("res://scripts/line/airstrike.gd")
const Levels := preload("res://scripts/line/levels.gd")
const SHOTS := [8.2, 5.2, 7.4, 6.6, 5.6]
const CLICK := 5.6                 # in the fourth one: the picture is taken

## [kind, variant, how it stands in the row [f, r, crate], in the picture [f, r, crate], what it does while it gets its medal]
const ALL := [
	["elephant", 1, [-6.6, 5.4, 0.0], [-4.6, 5.6, 0.0], {"trumpet": true}],
	["duchess", 1, [-3.6, 4.7, 0.0], [-4.4, 1.9, 0.0], {"chew": true}],
	["polar_bear", 1, [3.4, 4.6, 0.0], [-3.2, -5.0, 0.0], {"roar": true}],
	["llama", 1, [0.8, 4.4, 0.0], [-4.2, -2.0, 0.0], {"cross": true}],
	["saint_bernard", 1, [-5.2, 1.9, 0.0], [1.9, 2.6, 0.0], {"sit": true}],
	["barnaby", 1, [-3.4, 2.7, 0.0], [-1.6, 6.3, 0.0], {"chew": true}],
	["gorilla", 0, [-0.9, 2.9, 0.0], [0.3, -4.0, 0.0], {"beat": true, "up": 1.0}],
	["gorilla", 1, [-2.0, 5.2, 0.0], [-1.0, -6.2, 0.0], {"sit": true}],
	["gorilla", 4, [0.4, 2.3, 0.0], [1.5, -5.2, 0.0], {"sit": true}],
	["kangaroo", 1, [1.8, 2.7, 0.0], [0.6, 4.6, 0.0], {"alert": true}],
	["snow_monkey", 1, [2.8, 2.3, 0.45], [2.5, -2.6, 0.45], {"sit": true, "hold": true}],
	["flash", 1, [3.8, 2.4, 0.5], [2.4, 3.9, 0.5], {"wave": true}],
	["pigeon", 1, [-4.35, 3.1, 0.95], [2.7, 1.4, 0.95], {}],
	["giant_rat", 1, [-2.3, 1.95, 0.62], [2.7, -1.35, 0.62], {"sniff": true}],
	["quokka", 0, [1.1, 1.75, 0.0], [3.0, -0.45, 0.0], {"happy": 1.0}],
	["quokka", 1, [1.6, 1.60, 0.0], [3.2, 0.05, 0.0], {"happy": 1.0}],
	["quokka", 2, [2.2, 1.70, 0.0], [3.0, 0.50, 0.0], {"happy": 1.0}],
]
## Everybody who came back to help: [their level, body, face, in the row, in the picture].
const PEOPLE := [
	[1, "assault", 3, [-6.4, -2.3], [-1.9, -3.5]], [2, "scout", 4, [-5.3, -2.1], [-1.8, 3.6]], [3, "engineer", 6, [-4.2, -2.3], [-2.1, -2.6]],
	[4, "assault", 8, [-3.1, -2.1], [-2.0, 2.7]], [9, "scout", 9, [-2.0, -2.3], [-1.9, 4.5]], [10, "engineer", 10, [-0.9, -2.1], [-1.9, -4.4]]]
## Your fire team: the first two walk behind him.
const TEAM := {"heavy": [Vector2(-1.25, 0.62), [-0.6, 0.95]], "engineer": [Vector2(-1.35, -0.62), [-0.5, -0.95]], "rifleman": [Vector2.INF, [-0.9, 0.0]], "medic": [Vector2.INF, [1.2, 1.7]], "sniper": [Vector2.INF, [-0.7, -1.95]]}
const STAND := {"rifleman": [1.0, -2.2], "medic": [2.1, -2.0], "sniper": [3.2, -2.2]}
## [picture, second, who, what]
const LINES := [[0, 1.0, "Scorn", "An army. I had an ARMY."], [0, 4.6, "medic", "We had a donkey."], [1, 0.2, "heavy", "Tumbo wants to say something to you, Mr. Scorn."],
	[2, 0.5, "hq", "All call signs, Home Plate. Medals for everybody. Fur, feathers, all of them."], [2, 4.9, "engineer", "Barnaby already ate his."],
	[3, 0.3, "medic", "Everybody look at the camera! You too, Scorn."], [3, 3.2, "sniper", "Three... two... one..."]]

var _c := Vector3.ZERO
var _right := Vector3.RIGHT
var _beasts: Array = []            # {node, st, box, row, pic, does, kind}
var _folk: Array = []              # {node, st, row, pic}
var _boss: Node3D
var _boss_st := {"speed": 0.0, "captive": true}
var _bf := -7.4                    # how far down the row he is
var _br := 0.0
var _bird_at := Transform3D()
var _told := {}
var _shot_taken := false
var _white: ColorRect
var _frame: Control
var picture: Texture2D
var _was_done := false


func play(g: Node, _what: String, _nm: String) -> void:
	game = g
	_w = {"size": 1.0}
	for l in g.find_children("*", "DirectionalLight3D", true, false):
		_sun = (l as DirectionalLight3D).global_basis.z
		break
	_c = game.level.spots.get("pickup", g.me.global_position)
	_at = _c
	var flat := Vector3(_sun.x, 0, _sun.z)
	_front = (flat.normalized() if flat.length() > 0.1 else Vector3(1, 0, 0)).rotated(Vector3.UP, 0.45)          # the sun on their faces, a bit from the side
	_right = -_front.cross(Vector3.UP)
	_hide_everybody()
	_screen()
	_was_fov = g.cam.fov
	_was_done = game.mission.done
	game.mission.done = true                   # (the game's own display is off then)
	_build()
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.92, 0.82)
	_fill.omni_range = 16.0
	_fill.omni_attenuation = 0.7
	_fill.light_energy = 1.3
	_fill.light_specular = 0.2
	add_child(_fill)
	Sfx.music_sting("victory")
	_on = true
	_next()


func _p(f: float, r: float) -> Vector3:
	return _ground(_c + _front * f + _right * r)


func _face(n: Node3D, to: Vector3) -> void:
	var d := to - n.global_position
	n.rotation.y = atan2(-d.x, -d.z)


func _hide_everybody() -> void:
	super._hide_everybody()
	var m: Node = game.mission
	for f in m.get("_friends"):
		if is_instance_valid(f["node"]) and f["node"].visible:
			f["node"].visible = false
			_hid.append(f["node"])
	for n in [m.get("_scorn"), m.get("_horde")]:
		if n != null and is_instance_valid(n) and n.visible:
			n.visible = false
			_hid.append(n)
	var b = m.get("_bird")                     # the helicopter waits a bit further back
	if b != null and is_instance_valid(b):
		_bird_at = b.global_transform


func _build() -> void:
	var b = game.mission.get("_bird")
	if b != null and is_instance_valid(b):
		b.global_position = _c - _front * 13.5 - _right * 5.5 + Vector3(0, 0.9, 0)
		b.rotation.y = atan2(-_front.x, -_front.z) + 0.9
	for q in ALL:
		if not Animals.kinds().has(q[0]):
			continue
		var n: Node3D = Animals.build(q[0], q[1])
		add_child(n)
		var box: Node3D = null
		if float(q[2][2]) > 0.0:
			box = _crate(float(q[2][2]))
		if q[0] == "gorilla" and int(q[1]) == 1:
			var back := n.find_child("Rider", true, false)
			if back:
				var baby: Node3D = Animals.build("gorilla", 5)
				back.add_child(baby)
				_more.append([baby, {"ride": true}])
		if q[0] != "quokka" and (q[0] != "gorilla" or int(q[1]) == 0):
			var w: Dictionary = WHO.get(q[0], {})
			var medal := _make_medal(clampf(float(w.get("size", 1.0)), 0.4, 1.15))
			var hook := n.find_child("Medal", true, false) as Node3D
			(hook if hook else n).add_child(medal)
			medal.position = Vector3.ZERO if hook else w.get("medal", Vector3(0, 0.8, -0.5))
			medal.visible = false
			_beasts.append({"node": n, "st": {"speed": 0.0}, "box": box, "row": q[2], "pic": q[3], "does": q[4], "kind": q[0], "medal": medal})
		else:
			_beasts.append({"node": n, "st": {"speed": 0.0}, "box": box, "row": q[2], "pic": q[3], "does": q[4], "kind": q[0], "medal": null})
	for q in PEOPLE:
		var n: Node3D = Soldiers.build(q[1], 1, str(Levels.row(q[0]).get("cloth", "desert")), q[2])
		add_child(n)
		_folk.append({"node": n, "st": {"speed": 0.0, "aim": 0.0, "slung": true, "weapon": "rifle"}, "row": q[3], "pic": q[4], "kit": ""})
	var cloth := str(game.level_info.get("cloth", "desert"))
	for k in KITS:
		var n: Node3D = Soldiers.build(str(G.KIT[k]["body"]), 1, "medic:" + cloth if k == "medic" else cloth, 0)
		add_child(n)
		_folk.append({"node": n, "st": {"speed": 0.0, "aim": 0.0, "slung": true, "weapon": "rifle"}, "row": STAND.get(k, [0.0, 0.0]), "pic": TEAM[k][1], "kit": k})
	_boss = Soldiers.build_soldier("assault", 0, "scorn_boss")
	add_child(_boss)
	for q in _folk:
		_layers(q["node"])


## Everybody to their place: in the row he's led along, or in the picture.
func _stand(pic: bool) -> void:
	var lens := _c + _front * 12.0
	for q in _beasts:
		var a: Array = q["pic" if pic else "row"]
		var n: Node3D = q["node"]
		var g := _p(float(a[0]), float(a[1]) * (0.88 if pic else 1.0))
		n.global_position = g + Vector3(0, float(a[2]), 0)
		_face(n, lens if pic else _p(float(a[0]) + 1.2, 0.0))
		if q["box"]:
			(q["box"] as Node3D).global_position = g
			(q["box"] as Node3D).rotation.y = n.rotation.y + 0.1
	for q in _folk:
		var a: Array = q["pic" if pic else "row"]
		var n: Node3D = q["node"]
		if not pic and (TEAM.get(q["kit"], [Vector2.INF])[0] as Vector2) != Vector2.INF:
			continue
		n.global_position = _p(float(a[0]), float(a[1]) * (0.88 if pic else 1.0))
		_face(n, lens if pic else _p(float(a[0]) + 1.0, 0.0))
		q["st"]["speed"] = 0.0
		q["st"]["kneel"] = pic and q["kit"] == "medic"


# ---------------------------------------------------------------- the pictures
func _next() -> void:
	_cut += 1
	_t = 0.0
	if _cut >= SHOTS.size():
		_end()
		return
	match _cut:
		0:
			_stand(false)
			_bf = -7.4
		1:
			_bf = -1.9
		2:
			for q in _beasts:
				if q["medal"]:
					(q["medal"] as Node3D).visible = true
			_boss.visible = false              # he's sitting in the helicopter already, thinking about it
			for q in _folk:
				if q["kit"] in ["heavy", "engineer"]:
					q["node"].visible = false
		3:
			_stand(true)
			_boss.visible = true
			_boss.global_position = _p(0.55, 0.0)
			_face(_boss, _c + _front * 12.0)
			_boss_st = {"speed": 0.0, "captive": true}
			for q in _folk:
				q["node"].visible = true
			if DisplayServer.get_name() != "headless":
				var jets := Strike.new()          # over everybody's heads, out of the west, with nothing to drop any more
				game.add_child(jets)
				jets.run(game, _c - _front * 330.0 + Vector3(0, 8, 0), _c + _front * 40.0 + Vector3(0, 8, 0), 0, func(_a: Vector3, _b: float) -> void: pass)
	_who.text = ""
	_words.text = ""


func camera(dt: float) -> bool:
	if not _on:
		return false
	_t += dt
	var long: float = SHOTS[_cut]
	var k := clampf(_t / long, 0.0, 1.0)
	_black.color.a = maxf(1.0 - smoothstep(0.0, 0.9, _t) if _cut == 0 else (1.0 - smoothstep(0.0, 0.2, _t) if _cut == 2 or _cut == 3 else 0.0), smoothstep(long - 0.7, long - 0.05, _t) if _cut == SHOTS.size() - 1 else 0.0)
	_talk()
	_live(dt)
	var pos := game.cam.global_position as Vector3
	var to := pos + _front
	var fov := 44.0
	match _cut:
		0:                                     # down the row with him, the camera goes ahead
			var b := _p(_bf, _br)
			pos = _c + _front * (_bf + lerpf(6.6, 4.4, k)) + _right * lerpf(-0.55, 0.35, k)
			pos.y = b.y + lerpf(2.15, 1.65, k)
			to = b + Vector3(0, 1.35, 0) + _right * 0.35
			fov = lerpf(56.0, 46.0, k)
		1:                                     # Tumbo
			pos = _p(3.7, -0.75) + Vector3(0, 1.6, 0)
			to = _p(-0.95, 1.05) + Vector3(0, 1.30, 0)
			fov = lerpf(50.0, 46.0, k)
		2:                                     # along the animals, medal after medal
			var f := lerpf(-6.4, 3.6, smoothstep(0.0, 1.0, k))
			pos = _p(f + 1.3, -1.35) + Vector3(0, 1.45, 0)
			to = _p(f, 2.7) + Vector3(0, 1.10, 0)
			fov = 50.0
		_:                                     # everybody
			pos = _c + _front * lerpf(13.4, 12.0, smoothstep(0.0, 0.8, _t / CLICK if _cut == 3 else 1.0))
			pos.y = _c.y + 2.1
			to = _c + _right * 0.4 + Vector3(0, 1.45, 0)
			fov = 38.0
	if _cut < 3:
		pos = _clear(to, pos)
	game.cam.global_position = pos
	game.cam.look_at(to, Vector3.UP)
	game.cam.fov = fov
	_fill.global_position = pos + Vector3(0, 1.2, 0)
	if _cut == 3 and _t > CLICK and not _shot_taken:
		_shot_taken = true
		_click()
	if _white:
		_white.color.a = maxf(0.0, _white.color.a - dt * 1.5)
	if _t >= long:
		_next()
	return true


func _talk() -> void:
	for i in LINES.size():
		var l: Array = LINES[i]
		if int(l[0]) != _cut or _t < float(l[1]) or _told.has(i):
			continue
		_told[i] = true
		var who: String = "Scorn" if l[2] == "Scorn" else ("Home Plate" if l[2] == "hq" else _sign(str(l[2])))
		_who.text = who
		_words.text = str(l[3])
		game.calls.say(who, str(l[3]), 5, "", 0.0)


func _live(dt: float) -> void:
	var walk := 0.0
	if _cut == 0:
		walk = 0.95
	elif _cut == 1:
		walk = 0.85 if _t < 0.9 else (0.0 if _t < 2.6 else 2.2)
		if _t > 1.25 and _t < 1.7:             # he jumps
			_br = move_toward(_br, -0.75, dt * 3.4)
		if _t > 1.1 and not _told.has("roar"):
			_told["roar"] = true
			game.bank.play("ape/hoot", _p(-0.9, 2.9), 3.0)
	if _cut < 2:
		_bf += walk * dt
		_boss.global_position = _p(_bf, _br)
		var ahead := _p(_bf + 3.0, _br)
		var tumbo := _p(-0.9, 2.9) + Vector3(0, 1.6, 0)
		var scared := _cut == 1 and _t > 1.15 and _t < 3.0
		_face(_boss, tumbo if scared else ahead)
		_boss_st["speed"] = walk
		_boss_st["move"] = Vector2(0, 1)
		_boss_st["crouch"] = move_toward(float(_boss_st.get("crouch", 0.0)), 0.55 if scared else 0.0, dt * 4.0)
		_boss_st["look_at"] = _boss.to_local(tumbo if _cut == 1 else ahead + Vector3(0, 1.5, 0))
	else:
		_boss_st["look_at"] = _boss.to_local(_c + _front * 9.0 + Vector3(0, 0.4, 0))          # at the floor
	Soldiers.animate_soldier(_boss, _boss_st, dt)
	var lens := _c + _front * 13.0 + Vector3(0, 1.8, 0)
	for q in _folk:
		var n: Node3D = q["node"]
		var st: Dictionary = q["st"]
		var esc: Vector2 = TEAM.get(q["kit"], [Vector2.INF])[0]
		if _cut < 2 and esc != Vector2.INF:
			n.global_position = _p(_bf + esc.x, esc.y)
			_face(n, _p(_bf + esc.x + 3.0, esc.y * 0.8))
			st["speed"] = walk
			st["move"] = Vector2(0, 1)
		st["look_at"] = n.to_local(lens if _cut >= 3 else (_boss.global_position + Vector3(0, 1.6, 0) if _cut < 2 else _p(float(q["row"][0]), 3.0) + Vector3(0, 1.2, 0)))
		st["wave"] = _cut == 3 and q["kit"] == "" and _t > 1.4 and _t < 4.4
		st["salute"] = _cut == 2 and q["kit"] in ["rifleman", "sniper"]
		Soldiers.animate(n, st, dt)
	for m in _more:
		Animals.animate(m[0], m[1], dt)
	for i in _beasts.size():
		var q: Dictionary = _beasts[i]
		var st: Dictionary = q["st"]
		var on := false
		if _cut == 2:                          # each when the camera comes past
			on = absf(float(q["row"][0]) - lerpf(-6.4, 3.6, smoothstep(0.0, 1.0, _t / float(SHOTS[2])))) < 1.9
		elif _cut == 1:
			on = q["kind"] == "gorilla" and _t > 1.0
		elif _cut == 3:
			on = _t > 2.0 and q["kind"] in ["flash", "quokka", "elephant", "kangaroo", "gorilla"]
		for key in q["does"]:
			var v = q["does"][key]
			if key == "happy":
				st[key] = maxf(0.0, sin(_t * 3.2 + i)) if on else 0.0
			else:
				st[key] = v if on else (0.0 if v is float else false)
		if q["kind"] in ["saint_bernard", "snow_monkey"] or q["kind"] == "gorilla" and not on:
			st["sit"] = true
		Animals.animate(q["node"], st, dt)


# ---------------------------------------------------------------- the picture with everybody in it
func _click() -> void:
	_white = ColorRect.new()
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.color = Color(1, 1, 1, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if DisplayServer.get_name() != "headless":
		_layer.visible = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or not _on:
			return
		var im := get_viewport().get_texture().get_image()
		var h := im.get_height()                # the picture is cut close round everybody
		var w := mini(im.get_width(), int(h * 1.34))
		var cut := int(w / 1.85)
		im = im.get_region(Rect2i((im.get_width() - w) / 2, int(h * 0.60) - cut / 2, w, cut))
		im.resize(1280, int(1280.0 * im.get_height() / im.get_width()), Image.INTERPOLATE_LANCZOS)
		picture = ImageTexture.create_from_image(im)
		Engine.set_meta("line_photo", picture)
		_layer.visible = true
	_layer.add_child(_white)
	_white.color.a = 1.0
	game.bank.play_flat("reload/pistol", -4.0, 1.7)
	if picture == null:
		return
	_frame = Control.new()                     # a print of it, on the table
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_paint_picture)
	_layer.add_child(_frame)
	_layer.move_child(_frame, _black.get_index())
	_who.text = ""
	_words.text = ""


func _paint_picture() -> void:
	var sz := _frame.size
	_frame.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.05, 0.045))
	var h := sz.y * 0.66
	var w := h * picture.get_width() / picture.get_height()
	_frame.draw_set_transform(sz * 0.5 - Vector2(0, sz.y * 0.03), -0.035)
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	_frame.draw_rect(r.grow(18).grow_side(SIDE_BOTTOM, 58), Color(0, 0, 0, 0.5))
	_frame.draw_rect(r.grow(16).grow_side(SIDE_BOTTOM, 56), Color(0.96, 0.95, 0.91))
	_frame.draw_texture_rect(picture, r, false)
	var f := ThemeDB.fallback_font
	_frame.draw_string(f, Vector2(-w * 0.5, h * 0.5 + 50), "Everybody. Even Scorn.", HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color(0.16, 0.15, 0.20))
	_frame.draw_set_transform(Vector2.ZERO, 0.0)


func _process(dt: float) -> void:
	if not _on:
		return
	_all_t += dt
	var limit := 8.0
	for c in SHOTS:
		limit += float(c)
	if _all_t > limit:
		print("LINE the last scene took too long and was ended")
		_end()


func _end() -> void:
	if not _on:
		return
	game.mission.done = _was_done
	var b = game.mission.get("_bird")
	if b != null and is_instance_valid(b):
		b.global_transform = _bird_at
	super._end()
