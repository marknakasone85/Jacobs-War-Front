extends "res://scripts/line/mission_base.gd"
## Mission 11, The Iron Train: down the mountain on a sledge, take the snowed-in village and its station, turn the signal red so
## the Admiral's armoured train has to stop, jump on, and fight your way from the last wagon to the first while the mountains fly
## past; over the roofs where the doors are locked, or let Momo the snow monkey steal the key (F). Stop it on the bridge.
## New here: fighting inside and on top of a moving train. (The train stands still in its own corner of the map; the place lets
## the world go by: level.roll(metres a second).)

const MOMO_REST := 12.0

var _sledge: Node3D
var _wagon := 0
var _momo_t := 0.0
var _door := ""                    # which door Momo is getting the key for
var _admiral: Node3D
var _bird: Node3D
var _on := false                   # on the train
var _fell_t := 0.0


func _set_up() -> void:
	_check = _spot("village")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)
	add_targets("coupling", level.spots.get("couplings", []), {"mark": "Coupling", "text": "put a bomb pack on the coupling", "lift": 0.5, "bangs": 2, "r": 3.0})


# ---------------------------------------------------------------- the sledge
func _make_sledge() -> Node3D:
	var n := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.28, 0.14)
	wood.roughness = 0.8
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.55, 0.10, 0.10)
	red.roughness = 0.7
	var add := func(size: Vector3, p: Vector3, r: Vector3, m: Material) -> void:
		var b := BoxMesh.new()
		b.size = size
		n.add_child(_part(b, m, p, r))
	for sx in [-1.0, 1.0]:
		add.call(Vector3(0.09, 0.09, 4.6), Vector3(sx * 0.62, 0.08, 0.1), Vector3.ZERO, red)
		add.call(Vector3(0.09, 0.09, 0.8), Vector3(sx * 0.62, 0.28, -2.45), Vector3(0.6, 0, 0), red)
		for z in [-1.7, -0.5, 0.7, 1.9]:
			add.call(Vector3(0.07, 0.34, 0.07), Vector3(sx * 0.62, 0.26, z), Vector3.ZERO, wood)
	for i in 6:
		add.call(Vector3(0.20, 0.045, 4.2), Vector3(-0.58 + i * 0.232, 0.45, 0.2), Vector3.ZERO, wood)
	return n


func _ride() -> void:
	_sledge = _make_sledge()
	game.add_child(_sledge)
	var way: Array = level.spots.get("sledge", [])
	if way.size() < 2:
		way = [_spot("village") + Vector3(0, 20, 90), _spot("village")]
	ride_in([{"node": _sledge, "way": way, "bank": 1.1, "shake": 1.4, "seats": [Vector3(0.0, 0.42, -1.3), Vector3(0.0, 0.42, -0.4), Vector3(0.0, 0.42, 0.5), Vector3(0.0, 0.42, 1.4), Vector3(0.0, 0.42, 2.2)],
		"each": func(_dt: float, _k: float) -> void:
			if game.fx:
				for sx in [-1.0, 1.0]:
					game.fx._puff(_sledge.to_global(Vector3(sx * 0.6, 0.1, 2.3)), Vector3(sx * 1.2, 1.4, 0), Color(0.95, 0.97, 1.0, 0.6), 0.25, 1.3, 0.9, 0.5, 1.8, 0.0, 1.0)}], 20.0, func() -> void: put_us(_by(_spot("village")), -PI / 2))          # the street runs east
	game.weather.start("snow", 0.35, Vector3(3, 0, 1))
	say("hq", "All call signs, Home Plate. The Admiral's train comes through that valley in ten minutes. It doesn't stop for anybody.", "r1")
	say("heavy", "Who's steering?", "r2")
	say("engineer", "I thought you were steering.", "r3")


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = _by(_spot("village"))
			title = "Take the village"
			hint = "Down the main street to the station."
			aim = _spot("station")
			aim_name = "Station"
			_guards("village", ["e_rifle", "e_storm", "e_rifle", "e_sniper"])
			_houses("village", 2, _spot("village"), ["e_rifle", "e_storm", "e_sniper"])
			put_animal("snow_monkey", "Momo", _by(_spot("spring")), 0.0)
			say("medic", "There are monkeys in the hot spring. One of them has somebody's hat on.", "a1", _spot("spring"))
		2:
			_check = _by(_spot("station"))
			title = "Turn the signal red"
			hint = "The lever is upstairs in the signal box. Even an Admiral stops at red."
			aim = _spot("signal")
			aim_name = "Signal box"
			_guards("station", ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_houses("station", 3, _spot("station"), ["e_rifle", "e_storm", "e_mg"])
			game.uses.append({"id": "signal", "pos": _spot("signal"), "r": 2.4, "text": "Hold E: pull the signal lever", "secs": 1.8, "mark": "Signal", "job": "hold E there"})
		3:
			_check = _by(_spot("platform"))
			title = "Take the platform"
			hint = "The train is slowing down. Hold the platform until it's here."
			aim = _spot("platform")
			aim_name = "Platform"
			_hold = 0.0
			_wave = 0
		4:
			_check = _spot("last")
			title = "To the engine, wagon by wagon"
			hint = "Inside, or over the roofs. Don't fall off."
			_wagon = 0
			_get_on()
			game.hud.tip("train", "A locked door? Climb the ladder and go over the roof, or look at the door and press F: Momo gets the key.", 10.0)
			say("sniper", "We're on a moving train. On top of a mountain. In the snow. I'm just saying it out loud.", "d1")
		5:
			_check = _spot("command")
			title = "Get the Admiral"
			hint = "His own wagon: carpets, maps, and a very big desk."
			aim = _spot("map")
			aim_name = "Map table"
			_guards("command", ["e_armor", "e_storm", "e_armor", "e_rifle"])
			game.uses.append({"id": "map", "pos": _spot("map"), "r": 2.4, "text": "Hold E: take the map", "secs": 4.0, "mark": "Map table", "job": "hold E there"})
			game.uses.append({"id": "desk", "pos": _spot("desk"), "r": 2.2, "text": "Hold E: look under the desk", "secs": 0.8})
		6:
			_check = _spot("engine")
			title = "Stop the train on the bridge"
			hint = "Pull the brake in the engine. Then a bomb pack on each coupling, and off you go."
			aim = _spot("brake")
			aim_name = "Brake"
			_guards("engine", ["e_storm", "e_rifle"])
			game.uses.append({"id": "brake", "pos": _spot("brake"), "r": 2.3, "text": "Hold E: pull the brake", "secs": 1.2, "mark": "Brake", "job": "hold E there"})
			say("hq", "The bridge is one minute ahead. Stop it there, and it'll never carry anything again.", "f1", _spot("brake"), 0.8)


func _get_on() -> void:
	_on = true
	var p := _spot("last")
	var i := 0
	for u in [game.me] + game.squad():
		u.global_position = p + Vector3((i % 2) * 1.0 - 0.5, 0.15, i * 0.9)
		u.velocity = Vector3.ZERO
		i += 1
	if animal:
		animal.global_position = p + Vector3(0.9, 0.1, 1.0)
		animal_state = "waiting"
	if level.has_method("roll"):
		level.roll(19.0)
	game.weather.change(0.7, 5.0)
	_fill_wagon(0)
	_fill_wagon(1)


func _skipped(n: int) -> void:
	put_animal("snow_monkey", "Momo", _by(_spot("spring")), 0.0)
	game.weather.start("snow", 0.4, Vector3(3, 0, 1))
	if n >= 4:
		_on = true
		if level.has_method("roll"):
			level.roll(19.0)


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	_momo(dt, me)
	if step in [1, 2]:
		_flush(dt, n)
	if _on:
		_stay_on(dt, me)
	match step:
		1:
			counter = "%d m to the station" % int(me.distance_to(aim))
			if me.distance_to(aim) < 14.0 and (n <= 4 or _t > 160.0):
				_begin(2)
		3:
			hold_place(dt, me, {"at": _spot("platform"), "r": 16.0, "clear": 16.0, "name": "platform", "won": "The platform is yours!", "check": _by(_spot("platform")), "fall": "the waiting room", "waves": 2,
				"then": "They know what you're up to. Hold it until the train is here.",
				"lines": ["I can hear it. Big. Angry. Late."],
				"ready": func() -> void: say("engineer", "Signal's red. It's braking. It really doesn't want to.", "c1")},
				_send_wave, _train_is_here)
		4:
			_wagons(me)
		6:
			_brake_step(me)


# ---- 3: the platform
func _send_wave(n: int) -> void:
	var c := _spot("platform")
	if n == 1:
		_come(9, _from("village"), c, ["e_rifle", "e_storm", "e_rifle"])
		_come(5, _from("forest"), c, ["e_rifle", "e_sniper"])
		say("sniper", "Out of the village, and some on skis from the forest!", "w1", _from("forest"), 0.9)
	else:
		_come(9, _from("tunnel"), c, ["e_storm", "e_armor", "e_rifle"])
		_come(8, _from("village"), c, ["e_rifle", "e_rocket", "e_storm"])
		say("heavy", "They're coming out of the railway tunnel!", "w2", _from("tunnel"), 0.9)


func _train_is_here() -> void:
	_phase = 9
	title = "Get on the train!"
	hint = "Last wagon. It won't wait."
	counter = ""
	progress = -1.0
	aim = _spot("board")
	aim_name = "Last wagon"
	if level.has_method("train_in"):
		level.train_in()
	game.bank.play("weather/siren", _spot("platform"), -4.0, 1.8)
	game.hud.banner(title, hint)
	get_tree().create_timer(8.0).timeout.connect(func() -> void:          # when it stands still, not before
		if step == 3 and not done:
			game.uses.append({"id": "board_train", "pos": _spot("board"), "r": 4.5, "text": "Hold E: jump on", "secs": 0.5, "mark": "Last wagon", "job": "hold E there"}))


# ---- 4: the wagons
## `spots.wagons`: a point inside every wagon, the last one first.
func _wagons(me: Vector3) -> void:
	var w: Array = level.spots.get("wagons", [])
	while _wagon < w.size() - 1 and me.distance_to(w[_wagon + 1]) < 7.0:
		_wagon += 1
		_check = _spot_v(w[_wagon])
		_fill_wagon(_wagon + 1)
	counter = "Wagon %d of %d" % [_wagon + 1, w.size()]
	aim = w[mini(_wagon + 1, w.size() - 1)] if not w.is_empty() else _spot("command")
	aim_name = "Next wagon"
	if me.distance_to(_spot("command")) < 6.0 or _wagon >= w.size() - 1 and w.size() > 0 and me.distance_to(w[-1]) < 5.0:
		_begin(5)


func _spot_v(p: Vector3) -> Vector3:
	return p


func _fill_wagon(i: int) -> void:
	if _said.has("wagon%d" % i):
		return
	_said["wagon%d" % i] = true
	_guards("wagon%d" % i, [["e_rifle", "e_storm"], ["e_storm", "e_rifle", "e_storm"], ["e_armor", "e_rifle"], ["e_storm", "e_mg", "e_rifle"], ["e_rifle", "e_armor", "e_storm"]][i % 5])


## Whoever falls off is pulled back on, at the last wagon they were in.
func _stay_on(dt: float, _me: Vector3) -> void:
	_fell_t = maxf(0.0, _fell_t - dt)
	if not level.has_method("on_train"):
		return
	for u in game.fighters.duplicate():
		if not u is CharacterBody3D or not u.alive or u.riding or level.on_train(u.global_position):
			continue
		if u.team == 0:
			u.fling(Vector3(randf_range(-2, 2), 2.0, 14.0), game.me.uid)          # off he goes, into a snowdrift
			continue
		var w: Array = level.spots.get("wagons", [])
		u.global_position = (w[clampi(_wagon, 0, w.size() - 1)] if not w.is_empty() else _spot("last")) + Vector3(randf_range(-0.6, 0.6), 0.2, 0)
		u.velocity = Vector3.ZERO
		u._fall = 0.0
		if u.is_player and _fell_t <= 0.0:
			_fell_t = 3.0
			game.hud.banner("You fell off!", "The squad pulled you back in. Hold on!")


# ---- Momo
func _aimed_door() -> String:
	for u in game.uses:
		var id := str(u["id"])
		if id.begins_with("lock"):
			var to: Vector3 = (u["pos"] as Vector3) - game.cam.global_position
			if to.length() < 14.0 and (-game.cam.global_basis.z).angle_to(to) < 0.35:
				return id
	return ""


func f_hint() -> String:
	if animal == null or animal_state != "waiting" or _aimed_door() == "":
		return ""
	return "F: Momo gets the key" if _momo_t <= 0.0 else "Momo is counting his watches: %d s" % ceili(_momo_t)


func _animal_key() -> void:
	if animal == null or animal_state != "waiting" or _door != "":
		return
	var d := _aimed_door()
	if d == "":
		game.hud.note("Look at a locked door, then press F")
		return
	if _momo_t > 0.0:
		game.hud.note("Momo is counting his watches: %d s" % ceili(_momo_t))
		return
	_door = d
	_momo_t = 4.5
	animal.visible = false             # out of the window, over the roof, and in at the other end
	game.bank.play("break/glass", animal.global_position, -6.0, 1.4)
	say("engineer", ["Off he goes. Somebody in there is about to lose his keys.", "Momo! Only the keys! ONLY the keys!"][randi() % 2], "", animal.global_position)


func _momo(dt: float, me: Vector3) -> void:
	if animal == null:
		return
	_momo_t = maxf(0.0, _momo_t - dt)
	if _door != "" and _momo_t <= 0.0:
		var id := _door
		_door = ""
		_momo_t = MOMO_REST
		animal.visible = true
		animal.global_position = me + Vector3(0.8, 0.05, 0.8)
		animal_does = {"hold": true, "sit": true}
		game.uses = game.uses.filter(func(u): return str(u["id"]) != id)
		if level.has_method("open_gate"):
			level.open_gate(id)
		game.bank.play("door/metal_open", me, 3.0)
		game.hud.banner("Momo has the key!", "And a watch. And somebody's sandwich.")
	elif _door == "" and animal.visible and step >= 2 and animal.global_position.distance_to(me) > 9.0:
		animal.global_position = (_by(me, Vector3(1.0, 0, 1.4)) if not _on else me + Vector3(0.7, 0.05, 1.0))


# ---- 5, 6
func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"signal":
			game.uses.erase(u)
			game.bank.play("door/metal_open", _spot("signal"), 4.0, 0.8)
			game.hud.banner("The signal is red!", "Now to the platform.")
			_begin(3)
		"board_train":
			game.uses.erase(u)
			_begin(4)
			for id in level.spots.get("locks", {}):
				var p: Vector3 = level.spots["locks"][id]
				game.uses.append({"id": id, "pos": p + Vector3(0, 1.1, 0), "r": 0.0, "text": "", "secs": 1.0, "mark": "Locked door", "job": "look at it, press F, or go over the roof"})
		"map":
			game.uses.erase(u)
			_said["got_map"] = true
			say("engineer", "Every line on this map ends in the same place. An island. There's nothing there on any other map.", "e2")
			say("hq", "Now there is. That's where he lives.", "e3")
			_both()
		"desk":
			game.uses.erase(u)
			_said["got_admiral"] = true
			_admiral = (load("res://scripts/line/captive.gd") as GDScript).new()
			game.add_child(_admiral)
			_admiral.setup(game, "admiral", _spot("desk"))
			game.hud.banner("You found the Admiral!", "Under his own desk. With a cushion.")
			say("heavy", "Permission to come aboard. ...Out. Permission to come OUT.", "e4", _spot("desk"))
			_both()
		"brake":
			game.uses.erase(u)
			_phase = 1
			_t = 0.0
			game.bank.play("break/metal", _spot("brake"), 8.0, 0.5)
			if level.has_method("roll"):
				level.roll(0.0)
			game.shake(game.me.global_position, 10.0)
			ask_targets("coupling")
			title = "Blow the couplings"
			hint = "Then up to the roof: the helicopter is coming."
			game.hud.banner("The train stands on the bridge!", "A bomb pack on each coupling.")
			_bird = carrier("heli", _spot("pickup") + Vector3(60, 30, -40))
			_bird.go([_spot("pickup") + Vector3(60, 30, -40), _spot("pickup") + Vector3(0, 6, 0), _spot("pickup") + Vector3(0, 1.0, 0)], 12.0)


func _both() -> void:
	if _said.has("got_map") and _said.has("got_admiral"):
		_begin(6)
	else:
		title = "Find the Admiral" if _said.has("got_map") else "Take the map"
		hint = "He can't have got off. Nobody gets off." if _said.has("got_map") else "It's on the big table."
		aim = _spot("desk") if _said.has("got_map") else _spot("map")
		aim_name = "Somebody's breathing" if _said.has("got_map") else "Map table"


func _brake_step(me: Vector3) -> void:
	if _phase == 0:
		return
	if _phase == 1:
		var set_: int = game.shots.packs_of(game.me).size()
		tasks = [["Pull the brake", true, ""], ["Bomb packs on the couplings: %d of %d" % [mini(set_, _targets["coupling"].size()), _targets["coupling"].size()], set_ >= _targets["coupling"].size(), "don't press B yet"], ["Get on the helicopter", false, "up on the roof"]]
		for t in _targets["coupling"]:
			if game.shots.packs_of(game.me).any(func(k): return (k["pos"] as Vector3).distance_to(t["pos"]) < 3.5):
				job_gone(t["id"])
		aim = _spot("pickup")
		aim_name = "Helicopter"
		for u in game.uses:
			if u.get("pack", false):
				aim = u["pos"]
				aim_name = "Coupling"
				break
		if set_ >= _targets["coupling"].size() and not game.uses.any(func(o): return str(o["id"]) == "board"):
			offer_ride(_bird, _spot("pickup"), "get on the helicopter", "Helicopter", func() -> void:
				_phase = 2
				_t = 0.0
				_on = false
				if is_instance_valid(_admiral):
					_admiral.board(_bird, Vector3(0, 0.45, 0.9))
				if is_instance_valid(animal):          # he was quicker than anybody
					animal.visible = false
					say("medic", "%s is in the helicopter already. In my seat." % animal_name, "momo_seat")
				charges = true
				title = "Press B!"
				hint = ""
				tasks = []
				aim = Vector3.INF
				game.hud.banner("Everybody's off!", "Press B.")
				_bird.go([_bird.global_position, _bird.global_position + Vector3(18, 14, 26), _bird.global_position + Vector3(40, 24, 60)], 9.0))
	elif _phase == 2 and _t > 25.0:
		_b_key()
	elif _phase == 3 and _t > 7.0:
		_finish()


func b_waits() -> bool:
	return step == 6 and _phase == 1


func film() -> bool:
	return step == 6 and _phase == 3


func _b_key() -> bool:
	if step == 6 and _phase == 1:
		game.hud.note("Not while you're standing on it!")
		return true
	if step != 6 or _phase != 2:
		return false
	_phase = 3
	_t = 0.0
	charges = false
	game.shots.set_off(game.me)
	if level.has_method("fell"):
		level.fell("train")
	var w: Array = level.spots.get("wagons", [])
	for i in w.size():
		_later.append([0.2 + i * 0.3, (w[i] as Vector3) + Vector3(0, 1.5, 0)])
	game.hud.banner("End of the line!", "", true)
	say("sniper", "Mind the gap.", "g1")
	say("hq", "We have the map, we have the Admiral, and we know where Scorn lives. Come home.", "g2")
	return true


func _auto() -> Vector3:
	match step:
		1:
			return _spot("station")
		2:
			return _spot("signal")
		3:
			return _spot("board") if _phase == 9 else (_spot("platform") if _phase == 0 else _by(_spot("platform"), Vector3(-3, 0, 1)))
		4:
			var d := ""
			for u in game.uses:
				if str(u["id"]).begins_with("lock") and (u["pos"] as Vector3).distance_to(game.me.global_position) < 9.0:
					d = str(u["id"])
			if d != "" and _door == "" and _momo_t <= 0.0:
				_door = d
				_momo_t = 4.5
			return aim
		5:
			return _spot("map") if not _said.has("got_map") else _spot("desk")
		6:
			return _spot("brake") if _phase == 0 else aim
	return Vector3.INF


func _auto_press() -> void:
	if step == 6 and _phase == 2 and _t > 3.0:
		_b_key()


## The last picture: the bridge and the train go down, seen from out over the gorge. (In the helicopter you'd only see your squad's backs.)
func camera(dt: float) -> bool:
	if super.camera(dt):
		return true
	if step == 6 and _phase == 3 and not done and level.has_method("last_shot"):
		level.last_shot(game.cam, _t)
		return true
	return false
