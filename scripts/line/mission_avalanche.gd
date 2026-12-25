extends "res://scripts/line/mission_base.gd"
## Mission 3, Avalanche Station: up by cable car, through the village in thickening snow, into the mountain, catch the
## Regent, blow the radar dish off its legs, and run from what that starts. New here: snowfall that hides everybody, ice, a
## fight in tunnels, and Bruno the Saint Bernard, who finds the wounded and gets them back on their feet.

const Slide := preload("res://scripts/line/avalanche.gd")
const RUN_LEAD := 34.0             # metres the avalanche starts behind you

var _cabin: Node3D
var _dog_t := 0.0
var _dog_to: Node = null           # whom Bruno is helping
var _dog_v := 0.0
var _gens := [true, true]
var _snow_slide: Node3D
var _door_shut := true
var _dish_up := true
var _caught := 0                   # how often the avalanche was faster than you
var _legs := [false, false]
var _way := PackedVector3Array()
var _way_i := 0
var _way_t := 0.0


func shows() -> Array:
	return ["_snow_comes", "_snow_stops"]


func _set_up() -> void:
	_check = _spot("arrive")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("mounts", []):
		add_mount("hmg", at(float(p[0]), float(p[1])), float(p[2]), 1.3)
	game.weather.start("snow", 0.45, Vector3(2.5, 0, 1.0))
	game.ice = plan.get("ice", [])


func _list(n: String) -> Array:
	var s = level.spots.get(n, [])
	return s if s is Array else []


func _guards(group: String, kits: Array, n := 99) -> void:
	var list: Array = (plan.get("guards", {}) as Dictionary).get(group, [])
	for i in mini(n, list.size()):
		_put(str(kits[i % kits.size()]), "guard", _pt(list[i]), Vector3(randf_range(-1, 1), 0, 1.0))


func _wave_from(n: String) -> Vector3:
	var w: Dictionary = (level.spots.get("waves", {}) as Dictionary).get(n, {})
	return w.get("from", _spot("plateau") + Vector3(30, 0, 0))


func _near(p: Vector3) -> Vector3:
	return level.near(p) if level.has_method("near") else p


# ---------------------------------------------------------------- the way in
## A cabin of a cable car: red, windows all round, an arm up to the cable.
func _make_cabin() -> Node3D:
	var n := Node3D.new()
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.08, 0.06)
	red.roughness = 0.45
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.24, 0.25, 0.26)
	steel.metallic = 0.6
	steel.roughness = 0.5
	var add := func(size: Vector3, p: Vector3, m: Material) -> void:
		var b := BoxMesh.new()
		b.size = size
		n.add_child(_part(b, m, p, Vector3.ZERO))
	add.call(Vector3(2.5, 0.12, 4.2), Vector3(0, 0.0, 0), steel)
	add.call(Vector3(2.5, 0.12, 4.2), Vector3(0, 2.35, 0), red)
	for sx in [-1.0, 1.0]:
		add.call(Vector3(0.07, 0.85, 4.2), Vector3(sx * 1.22, 0.45, 0), red)
		add.call(Vector3(0.05, 0.05, 4.2), Vector3(sx * 1.22, 1.55, 0), steel)
		for z in [-2.05, -0.7, 0.7, 2.05]:
			add.call(Vector3(0.09, 1.5, 0.09), Vector3(sx * 1.22, 1.6, z), red)
	for sz in [-1.0, 1.0]:
		add.call(Vector3(2.5, 0.85, 0.07), Vector3(0, 0.45, sz * 2.08), red)
	add.call(Vector3(0.16, 2.6, 0.16), Vector3(0, 3.6, 0), steel)
	add.call(Vector3(0.3, 0.3, 1.6), Vector3(0, 4.9, 0), steel)
	return n


func _ride() -> void:
	_cabin = _make_cabin()
	game.add_child(_cabin)
	var way: Array = _list("cabin_way")
	if way.size() < 2:
		way = [_spot("arrive") + Vector3(0, -60, 200), _spot("arrive") + Vector3(0, 0.2, 0)]
	_line(way)
	ride_in([{"node": _cabin, "way": way, "bank": 0.15, "shake": 0.7, "seats": [Vector3(0.6, 0.1, -1.2), Vector3(-0.6, 0.1, -1.0), Vector3(0.65, 0.1, 0.4), Vector3(-0.65, 0.1, 0.6), Vector3(0.0, 0.1, 1.5)]}], 24.0, func() -> void: put_us(_spot("arrive"), 0.0))
	say("hq", "All call signs, Home Plate. That radar up there sees every plane from here to the sea.", "r1")
	say("hq", "The Regent moved in with it. He thinks nobody comes up here in winter.", "r2")
	say("medic", "He's right. Nobody sane.", "r3")


## The cable itself, over the whole way.
func _line(way: Array) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.1)
	for i in way.size() - 1:
		var a: Vector3 = (way[i] as Vector3) + Vector3(0, 5.0, 0)
		var b: Vector3 = (way[i + 1] as Vector3) + Vector3(0, 5.0, 0)
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.035
		c.height = a.distance_to(b)
		c.radial_segments = 6
		var m := MeshInstance3D.new()
		m.mesh = c
		m.material_override = mat
		game.add_child(m)
		m.global_position = (a + b) * 0.5
		m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = _spot("arrive")
			title = "Take the lower station"
			hint = "They think the cabin is bringing their breakfast."
			_guards("station", ["e_rifle", "e_storm", "e_rifle"])
			_houses("station", 2, _spot("arrive"), ["e_rifle"])
			say("sniper", "Two at the turnstile, one with a sandwich.", "a1", _nearest_foe(_check), 0.3)
		2:
			title = "Find the rescue hut"
			hint = "Up through the village. The snow is getting thicker: they can't see you, and you can't see them."
			aim = _spot("hut")
			aim_name = "Rescue hut"
			_houses("low", 2, _spot("arrive"), ["e_rifle", "e_storm", "e_sniper"])
			_guards("low", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			game.weather.change(0.85, 40.0)
			put_animal("saint_bernard", "Bruno", _spot("hut"), PI)
			say("medic", "There's a mountain rescue hut in the village. They left somebody behind who's worth finding.", "b1", _spot("hut"))
			game.hud.tip("snow", "Nobody sees far in this. Get close, tag them from behind (V), and watch the red marks on the map.", 9.0)
		3:
			_check = _near(_spot("hut") + Vector3(2, 0, 2))
			title = "Get to the tunnel door"
			hint = "Up the road to a steel door in the rock. Bruno comes with you."
			aim = _spot("tunnel_door")
			aim_name = "Tunnel door"
			_houses("high", 2, _spot("hut"), ["e_rifle", "e_mg", "e_storm", "e_sniper"])
			_guards("high", ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_guards("road", ["e_rifle", "e_rocket", "e_storm"])
			bomb_job("door", _spot("tunnel_door") + Vector3(0, 0.6, -1.4), "Tunnel door", "put a bomb pack on the tunnel door", "blow it open: hold E there", 3.2)
			say("medic", "This is Bruno. If you go down, stay where you are. He'll find you.", "c1", animal.global_position if animal else Vector3.INF)
			game.hud.tip("bruno", "Bruno runs to whoever is down, you too, and gets them back on their feet.", 9.0)
			if _phase == 0:
				_come(6, _wave_from("village"), _spot("hut"), ["e_storm", "e_rifle"])
		4:
			_check = _spot("tunnel_door")
			title = "Switch off the power"
			hint = "Two generators in the big hall. Without them the office door opens and the lights go."
			_houses("tunnel", 1, _spot("tunnel_door"), ["e_rifle", "e_storm"])
			_guards("tunnel", ["e_storm", "e_rifle", "e_armor", "e_storm", "e_mg"])
			var g: Array = _list("generators")
			for i in mini(2, g.size()):
				game.uses.append({"id": "gen%d" % i, "pos": (g[i] as Vector3) + Vector3(0, 0.8, 0), "r": 2.4, "text": "Hold E: switch the generator off", "secs": 2.0, "mark": "Generator", "job": "hold E there"})
			game.weather.change(0.2, 5.0)
			say("hq", "You're inside the mountain. Find the power. Then find the Regent.", "d1")
		5:
			_check = _spot("control")
			title = "Get the Regent"
			hint = "He's locked himself in the office, with a safe and no plan."
			aim = _spot("safe")
			aim_name = "Office"
			tasks = [["Crack the safe", false, "hold E there for ten seconds"], ["Take the Regent with you", false, ""]]
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.6, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("engineer", "He's hiding under the desk. I can see his boots.", "e1", _spot("safe"))
		6:
			_check = _near(_spot("plateau") + Vector3(0, 0, 6))
			title = "Take the plateau"
			hint = "Up the stairs to the radar dish. Two fixed guns up there are yours if you want them."
			aim = _spot("plateau")
			aim_name = "Plateau"
			_hold = 0.0
			_wave = 0
			_guards("plateau", ["e_rifle", "e_storm", "e_mg", "e_armor"])
			game.weather.change(0.75, 12.0)
		7:
			_check = _near(_spot("plateau") + Vector3(0, 0, 4))
			title = "Bring the dish down"
			hint = "One bomb pack on each of the two marked legs."
			var l: Array = _list("dish_legs")
			for i in mini(2, l.size()):
				if not _legs[i]:
					bomb_job("leg%d" % i, (l[i] as Vector3) + Vector3(0, 0.4, 0), "Leg %d" % (i + 1), "put a bomb pack on the leg")
			say("engineer", "Two legs, two packs. It falls downhill. Everything up here falls downhill.", "g1", _spot("plateau"))
		8:
			var r: Array = _list("run")
			_check = r[0] if not r.is_empty() else _spot("plateau")
			title = "RUN!"
			hint = "To the cable car! Don't stop for anything!"
			aim = _spot("cabin")
			aim_name = "Cable car"
			_start_slide()


func _skipped(n: int) -> void:
	if _cabin:
		_cabin.queue_free()
		_cabin = null
	if n >= 3:
		put_animal("saint_bernard", "Bruno", _spot("hut"), PI)
	if n >= 4:
		_open_door()
	if n >= 6:
		_gens = [false, false]
	if n >= 8:
		_legs = [true, true]
		_drop_dish()


func _run(dt: float, me: Vector3) -> void:
	_bruno(dt, me)
	var n := _left()
	match step:
		1:
			aim = _nearest_foe(_spot("arrive"))
			_count_left()
			if n <= 1:
				say("hq", "Station's ours. The village is next. Mind the locals: they're on our side.", "a2")
				_begin(2)
		2:
			counter = "%d m to the rescue hut" % int(me.distance_to(aim))
			if me.distance_to(_spot("hut")) < 6.0:
				_begin(3)
		3:
			counter = "%d m to the tunnel door" % int(me.distance_to(_spot("tunnel_door")))
			if not _door_shut:
				_begin(4)
		4:
			var left := _gens.count(true)
			tasks = [["Switch off both generators", left == 0, "%d of 2 are off" % (2 - left)], ["Get the Regent", false, "in the office behind the control room"]]
			var next := Vector3.INF
			for u in game.uses:
				if str(u["id"]).begins_with("gen") and (next == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(next)):
					next = u["pos"]
			aim = next
			aim_name = "Generator"
			if left == 0:
				say("engineer", "Lights out. Who's afraid of the dark? He is.", "d2")
				_begin(5)
		5:
			if _phase == 0 and game.held("safe") > 1.0:
				_phase = 1
				_come(8, _wave_from("tunnel"), _spot("control"), ["e_storm", "e_rifle", "e_armor"])
				say("heavy", "They want him back! I don't know why!", "e2", Vector3.INF, 1.0)
		6:
			hold_place(dt, me, {"at": _spot("plateau"), "name": "plateau", "waves": 2, "won": "The plateau is yours!", "check": _near(_spot("plateau") + Vector3(0, 0, 4)), "clear": 20.0, "r": 18.0,
				"then": "They're coming up both sides. Use the fixed guns.", "lines": ["That was half of them. Reload!"],
				"ready": func() -> void: say("hq", "Hold them off while the engineer looks at those legs.", "f1", Vector3.INF, 0.7)},
				_send_wave, func() -> void: _begin(7))
		7:
			tasks = [["Blow the first leg", _legs[0], "hold E at the gold bomb pack, get back, press B"], ["Blow the second leg", _legs[1], "both can go off together"]]
			var nx := Vector3.INF
			for u in game.uses:
				if str(u["id"]).begins_with("leg") and (nx == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(nx)):
					nx = u["pos"]
			aim = nx
			aim_name = "Dish"
			if _legs[0] and _legs[1]:
				_begin(8)
		8:
			_run_step(dt, me)


func _send_wave(n: int) -> void:
	var c := _spot("plateau")
	match n:
		1:                                 # you see 30 m in this snow: they come one side after the other, with time to reload
			_come(6, _wave_from("plateau_west"), c, ["e_rifle", "e_storm", "e_rifle"])
			_come_later(22.0, 4, _wave_from("plateau_east"), c, ["e_rifle", "e_storm"])
			say("sniper", "Shapes in the snow, both sides!", "w1", _wave_from("plateau_west"), 0.9)
		2:
			_come(6, _wave_from("plateau_east"), c, ["e_armor", "e_rifle", "e_storm"])
			_come_later(24.0, 5, _wave_from("plateau_west"), c, ["e_rifle", "e_rocket", "e_storm"])
			_come_later(50.0, 4, _wave_from("tunnel"), c, ["e_storm", "e_armor"])
			say("heavy", "All of them now! I can't even see how many!", "w2", _wave_from("plateau_east"), 1.0)


# ---- things that change
func _used(u: Dictionary) -> void:
	var id := str(u["id"])
	if id.begins_with("gen"):
		game.uses.erase(u)
		_gens[int(id.substr(3))] = false
		game.bank.play("hit/metal", u["pos"], 6.0, 0.5)
		game.hud.banner("Generator off!", "One more." if _gens.has(true) else "Next: the Regent.")
	elif id == "safe":
		game.uses.erase(u)
		game.bank.play("door/metal_open", _spot("safe"), 4.0)
		say("medic", "A bill for one radar. Paid in advance, and the stamp again: black circle, one line.", "e3")
		say("hq", "So the Regent isn't in charge. Bring him along, zip ties and all. And get rid of that dish.", "e4", _spot("plateau"), 0.7)
		game.hud.banner("You have the Regent!", "Now the dish. Up the stairs to the plateau.")
		_begin(6)


func _blast(p: Vector3, r: float, who: Node) -> void:
	if who == null or int(who.team) != 1:
		return
	if _door_shut and step >= 3 and p.distance_to(_spot("tunnel_door")) < r + 1.0:
		_open_door()
		say("heavy", "Knock knock.", "c2")
		game.hud.banner("The door is open!", "Into the mountain.")
	var l: Array = _list("dish_legs")
	for i in mini(2, l.size()):
		if not _legs[i] and step >= 7 and p.distance_to(l[i]) < r * 0.8 + 1.0:
			_legs[i] = true
			job_gone("leg%d" % i)
			if _legs[0] and _legs[1]:
				_drop_dish()
			else:
				game.hud.banner("One leg gone!", "Now the other one.")


func _open_door() -> void:
	if _door_shut:
		_door_shut = false
		job_gone("door")
		act("open_gate", ["tunnel_door"])


func _drop_dish() -> void:
	if not _dish_up:
		return
	_dish_up = false
	act("wreck", ["dish"])
	game.shake(_spot("plateau"), 60.0)
	game.bank.play("boom/cannon", _spot("plateau"), 6.0, 0.6)


# ---- 8: the run
func _start_slide() -> void:
	auto_runs = true
	var last := -1.0e9                    # it starts behind the last one of you
	for u in game.people():
		last = maxf(last, game.plan_of(u.global_position).y)
	var y0: float = last + RUN_LEAD + 8.0 + 5.0 * _caught
	var z: Array = plan["size"]
	var fast: float = {"easy": 4.6, "normal": 5.2, "hard": 5.7}[game.difficulty] * pow(0.9, _caught)          # every time it catches you it comes a little slower
	all_do("_snow_comes", [y0, game.plan_of(_spot("cabin")).y - 14.0, float(z[0]) - 20.0, fast])
	say("sniper", "Uh. The mountain is moving.", "h1", Vector3.INF, 1.0)
	say("medic", "RUN!", "h2", Vector3.INF, 1.0)


func _snow_comes(from: float, to: float, wide: float, fast: float) -> void:
	if _snow_slide:
		_snow_slide.queue_free()
	_snow_slide = Slide.new()
	game.add_child(_snow_slide)
	_snow_slide.setup(game, from, to, 20.0, wide, fast)
	if _cabin == null:
		_cabin = _make_cabin()
		game.add_child(_cabin)
	_cabin.global_position = _list("cabin_out")[0] if not _list("cabin_out").is_empty() else _spot("cabin")


func _snow_stops() -> void:
	if _snow_slide:
		_snow_slide.stop()


func _run_step(_dt: float, me: Vector3) -> void:
	counter = "%d m to the cable car" % int(me.distance_to(aim))
	if _snow_slide == null:
		return
	for u in game.people():                # with friends: whoever the snow catches is put back beside the others
		if u != lead and _snow_slide.gap(u.global_position) < 0.0 and level.floor_of(u.global_position) < 0:
			u.global_position = _near(me + Vector3(1.0, 0, 0.6)) + Vector3(0, 0.2, 0)
			u.velocity = Vector3.ZERO
			if u.downed:
				u.get_up(1.0)
			game.note_for(u.uid, "The snow got you. Run!")
	var gap: float = _snow_slide.gap(me)
	progress = clampf(gap / 45.0, 0.0, 1.0)
	progress_text = "The avalanche is %d m behind you" % maxi(0, int(gap))
	if gap < 0.0 and level.floor_of(me) < 0:
		# buried: from the top again, a little slower this time
		_caught += 1
		game.off_mount()
		game.hud.fade()
		var i := 0
		for u in [game.me] + game.squad():
			u.global_position = _check + Vector3((i % 3) * 1.2 - 1.2, 0.25, (i / 3) * 1.3)
			u.velocity = Vector3.ZERO
			i += 1
		game.hud.banner("The snow was faster!", "Once more, from the dish. Hold Shift to run.")
		_start_slide()
		return
	if me.distance_to(_spot("cabin")) < 3.6:
		all_do("_snow_stops")
		_finish()


# ---- Bruno
## He stays with you, and runs to whoever is down: first you, then the others. When he's there they get up, faster than any medic.
func _bruno(dt: float, me: Vector3) -> void:
	if animal == null or step < 3:
		return
	_dog_t -= dt
	if _dog_to == null or not is_instance_valid(_dog_to) or not _dog_to.downed or not _dog_to.alive:
		_dog_to = null
		var hurt: Array = game.people().filter(func(u): return u.downed)
		if not hurt.is_empty():
			_dog_to = hurt[0]
		else:
			for u in game.squad():
				if u.downed and u.alive:
					_dog_to = u
					break
	var yaw := yaw_of(lead)
	var to: Vector3 = _dog_to.global_position if _dog_to else me + Vector3(sin(yaw), 0, cos(yaw)) * 2.2 + Vector3(1.0, 0, 0)
	var here := animal.global_position
	var d := here.distance_to(to)
	if d > 34.0:
		animal.global_position = _near(to + Vector3(sin(yaw), 0, cos(yaw)) * 9.0)      # he knows a shorter way
		_way = PackedVector3Array()
		return
	if _dog_to and d < 1.5:
		_dog_v = move_toward(_dog_v, 0.0, dt * 12.0)
		var h: float = float(_dog_to.get_meta("help", 0.0)) + dt * 1.8
		_dog_to.set_meta("help", h)
		_dog_to.bleed = maxf(_dog_to.bleed, 5.0)
		if h >= G.REVIVE:
			_dog_to.set_meta("help", 0.0)
			_dog_to.get_up()
			for u in game.people():
				game.note_for(u.uid, "Bruno got %s back up" % ("you" if _dog_to == u else _dog_to.call_sign))
			_dog_to = null
	elif d > (1.4 if _dog_to else 2.6):
		_way_t -= dt
		if _way_t <= 0.0 or _way.is_empty():
			_way_t = 0.8
			var got = game.find_path(here, to)
			if got != null:
				_way = got
				_way_i = 1
		if _way_i < _way.size():
			var q := _way[_way_i] - here
			if Vector2(q.x, q.z).length() < 0.5:
				_way_i += 1
			else:
				_dog_v = move_toward(_dog_v, 7.2 if _dog_to or d > 7.0 else 3.4, dt * 9.0)
				var dir := Vector3(q.x, 0, q.z).normalized()
				animal.global_position += dir * _dog_v * dt + Vector3(0, clampf(q.y, -1, 1) * _dog_v * dt * 0.6, 0)
				var g: Dictionary = game.ground_under(animal.global_position + Vector3(0, 0.5, 0))
				if not g.is_empty():
					animal.global_position.y = lerpf(animal.global_position.y, (g["position"] as Vector3).y, minf(1.0, dt * 12.0))
				animal.rotation.y = lerp_angle(animal.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 9.0))
	else:
		_dog_v = move_toward(_dog_v, 0.0, dt * 12.0)
	animal_does = {"speed": _dog_v, "alert": _dog_to != null and d < 2.0}


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	match step:
		1:
			return _ground(_nearest_foe(_spot("arrive")))
		2:
			return _spot("hut")
		3:
			return _spot("tunnel_door") if game.shots.packs_of(game.me).is_empty() else _spot("tunnel_door") + Vector3(4, 0, 14)
		4:
			for u in game.uses:
				if str(u["id"]).begins_with("gen"):
					return (u["pos"] as Vector3) - Vector3(0, 0.8, 0)
			return _spot("control")
		5:
			return _spot("safe")
		6:
			return _spot("plateau")
		7:
			if not game.shots.packs_of(game.me).is_empty():
				return _spot("plateau") + Vector3(0, 0, 14)
			for u in game.uses:
				if u.get("pack", false):
					return u["pos"]
			return _spot("plateau")
		8:
			return _spot("cabin")
	return Vector3.INF
