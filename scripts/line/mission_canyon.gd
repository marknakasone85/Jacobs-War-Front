extends "res://scripts/line/mission_base.gd"
## Mission 6, Canyon Road: down a gorge on a four-man patrol car, shooting; up through a village in the rocks under the
## Falconer's drones; then a sandstorm, which grounds them all and hides everybody. Cut his control room off, hold the terrace
## when the sky clears, and let Duchess the camel carry the big charge to the hangar door.
## New here: the patrol car, drones everywhere, the storm.

const FLY := 9.0                  # seconds between new drones

var _jeep: Node3D
var _masts: Array = []            # aerials that steer the drones: {id, pos, up}
var _racks: Array = []            # drones on their racks in the hangar: {id, pos, up}
var _drone_t := 4.0
var _door_shut := true
var _falconer: Node3D
var _set := false                 # the storm is on


func _set_up() -> void:
	_check = _spot("gate")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("aa", []):
		add_mount("aa", _pt(p.slice(0, 2)), float(p[2]), PI)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)
	var i := 0
	for p in level.spots.get("masts", []):
		_masts.append({"id": "mast%d" % i, "pos": p, "up": true})
		i += 1
	i = 0
	for p in level.spots.get("racks", []):
		_racks.append({"id": "rack%d" % i, "pos": p, "up": true})
		i += 1


# ---------------------------------------------------------------- the ride in
func _ride() -> void:
	var way: Array = level.spots.get("road", [])
	_jeep = carrier("jeep", way[0] if not way.is_empty() else _spot("gate"))
	board_all(_jeep)
	say("hq", "All call signs, Home Plate. Down that gorge is the Falconer's nest. Every drone he has starts there.", "r1")
	say("hq", "And there's a sandstorm on its way. That's the good news.", "r2")
	_begin.call_deferred(1)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			title = "Down the gorge"
			hint = "The engineer drives. You shoot. Watch the ledges."
			_guards("gorge", ["e_rifle", "e_rifle", "e_storm", "e_rifle", "e_rocket"])
			_houses("gorge", 1, _spot("gate"), ["e_rifle"])
			var way: Array = level.spots.get("road", [])
			if way.size() > 1:
				_jeep.go(way, 7.0)
				_jeep.arrived.connect(func() -> void: _off(), CONNECT_ONE_SHOT)
			else:
				_off.call_deferred()
			say("heavy", "A car, a road, and somebody to shoot at. Merry Christmas.", "a1")
		2:
			_check = _by(_spot("gate"))
			title = "Take down his aerials"
			hint = "Two masts in the village steer the drones. Listen for the buzzing: get indoors, or shoot it."
			_houses("village", 2, _spot("gate"), ["e_rifle", "e_storm", "e_sniper"])
			_guards("village", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			for m in _masts:
				if m["up"]:
					bomb_job(m["id"], (m["pos"] as Vector3) + Vector3(0, 0.4, 0), "Aerial", "put a bomb pack on the aerial", "blow it up: hold E there", 3.2)
			say("sniper", "Drones over the village. Small, fast, and they talk to each other.", "b1", _spot("village"), 0.5)
			game.hud.tip("drones", "A blinking drone over your head tells everybody where you are. Shoot it. If one dives at you, run!", 10.0)
		3:
			_check = _by(_spot("storm"))
			title = "Go through the storm"
			hint = "Nobody sees more than a few steps, and nothing can fly. Get to the door in the cliff."
			aim = _spot("cliff_door")
			aim_name = "Door in the cliff"
			_storm(true)
			_guards("storm", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			say("hq", "Here it comes. For ten minutes he's blind. So are you.", "c1", Vector3.INF, 0.7)
			say("medic", "I have sand in places I didn't know I had.", "c2")
			game.hud.tip("storm", "They can't see you either. Get close, and press V. The dots on the map show the way.", 9.0)
			put_animal("duchess", "Duchess", _spot("camel"), PI * 0.5)
		4:
			_check = _by(_spot("cliff_door"))
			title = "Switch off the control room"
			hint = "Three floors of rooms in the rock. The control room is at the top."
			aim = _spot("control")
			aim_name = "Control room"
			_houses("cliff", 4, _spot("cliff_door"), ["e_rifle", "e_storm", "e_armor", "e_mg"])
			_guards("cliff", ["e_storm", "e_rifle", "e_armor"])
			game.uses.append({"id": "control", "pos": _spot("control"), "r": 2.6, "text": "Hold E: pull all the plugs", "secs": 4.0, "mark": "Control room", "job": "hold E there"})
		5:
			_check = _by(_spot("terrace"))
			title = "Take the terrace"
			hint = "The big open ledge in front of the cliff."
			aim = _spot("terrace")
			aim_name = "Terrace"
			_storm(false)
			_hold = 0.0
			_wave = 0
		6:
			_check = _by(_spot("terrace"))
			title = "Send Duchess to the hangar"
			hint = "Go to the camel and press F. She carries what nobody else can lift."
			aim = _spot("camel")
			aim_name = "Duchess"
			_guards("hangar_out", ["e_rifle", "e_storm", "e_mg"])
			say("engineer", "That door is a metre thick. I packed for that. The camel packed for that.", "f1", _spot("camel"))
		7:
			_check = _by(_spot("hangar_door"))
			title = "Finish the hangar"
			hint = "Every rack of drones, and the Falconer's safe."
			_tasks7()
			_houses("hangar", 4, _spot("hangar_door"), ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_guards("hangar", ["e_rifle", "e_armor", "e_storm"])
			for r in _racks:
				if r["up"]:
					bomb_job(r["id"], (r["pos"] as Vector3) + Vector3(0, 0.5, 0), "Drones", "put a bomb pack on the rack", "blow it up: hold E there", 3.2)
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("hq", "You're in. Every drone he ever built is in that room. Leave none.", "g1", _spot("hangar_door"))


func _off() -> void:
	get_off(_jeep, _by(_spot("gate")))
	_jeep.hover()
	_begin(2)


func _storm(on: bool) -> void:
	if _set == on:
		return
	_set = on
	if on:
		game.weather.start("sand", 0.15, Vector3(9, 0, 3))
		game.weather.change(1.0, 7.0)
	else:
		game.weather.change(0.0, 14.0)


func _skipped(n: int) -> void:
	if _jeep == null:
		_jeep = carrier("jeep", _spot("gate") + Vector3(3, 0, 0))
		_jeep.hover()
	if n >= 3:
		for m in _masts:
			m["up"] = false
	if n >= 5:
		put_animal("duchess", "Duchess", _spot("camel"), PI * 0.5)
	if n >= 7:
		_open_door(false)


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	if step in [2, 4, 7]:
		_flush(dt, n)
	_drones(dt, me)
	match step:
		1:
			_count_left()
			aim = _spot("gate")
			aim_name = "Roadblock"
		2:
			_masts_step(me)
		3:
			counter = "%d m to the door" % int(me.distance_to(aim))
			if me.distance_to(aim) < 5.0:
				_begin(4)
		4:
			counter = "Floor %d" % (level.floor_of(me) + 1) if level.has_method("floor_of") and level.floor_of(me) >= 0 else ""
		5:
			hold_place(dt, me, {"at": _spot("terrace"), "name": "terrace", "won": "The terrace is yours!", "check": _by(_spot("terrace")), "fall": "the cliff rooms",
				"then": "The storm is moving on, and they want their cliff back. There's an anti-air gun for the drones.",
				"lines": ["Is that all of them? No. It's never all of them.", "One more. I can hear engines."],
				"ready": func() -> void: say("sniper", "I can see the sky again. I don't like what's in it.", "d1", Vector3.INF, 0.7)},
				_send_wave, func() -> void: _begin(6))
		6:
			_camel_step(me)
		7:
			_hangar_step(me)


# ---- drones: more of them while the aerials stand, none in the storm
func _drones(dt: float, me: Vector3) -> void:
	if not step in [2, 5] or (step == 5 and _phase != 2):
		return
	_drone_t -= dt
	if _drone_t > 0.0:
		return
	_drone_t = FLY * {"easy": 1.8, "normal": 1.2, "hard": 0.9}[game.difficulty]
	var up: int = _mine.filter(func(u): return is_instance_valid(u) and u.kit_id == "e_drone" and u.alive).size()
	if up >= {"easy": 2, "normal": 3, "hard": 5}[game.difficulty]:
		return
	var from: Vector3 = me + Vector3(randf_range(-40, 40), 26, -45)
	if step == 5:                          # over the valley: behind you is the mountain, and they would hang inside it for good
		from = _spot("terrace") + Vector3(randf_range(-14, 14), 24, randf_range(12, 26))
	for m in _masts:
		if m["up"]:
			from = (m["pos"] as Vector3) + Vector3(0, 14, 0)
	add_drone(["scout", "gun", "bomb", "gun"][randi() % 4] if step == 5 or _phase > 0 else "scout", from)
	_phase = maxi(_phase, 1) if step == 2 else _phase


# ---- 2: the aerials
func _masts_step(me: Vector3) -> void:
	tasks = []
	var next := Vector3.INF
	for i in _masts.size():
		var m: Dictionary = _masts[i]
		tasks.append(["Blow up the %s aerial" % ["first", "second", "third"][mini(i, 2)], not m["up"], "hold E at the gold bomb pack, get back, press B"])
		if m["up"] and (next == Vector3.INF or me.distance_to(m["pos"]) < me.distance_to(next)):
			next = (m["pos"] as Vector3) + Vector3(0, 1.0, 0)
	aim = next
	aim_name = "Aerial"
	if next == Vector3.INF:
		say("engineer", "No aerials, no pilots. They're falling out of the sky by themselves.", "b3")
		for u in _mine.duplicate():
			if is_instance_valid(u) and u.kit_id == "e_drone" and u.alive:
				u.take_hit(9999.0, u.global_position + Vector3(0, 1, 0), game.me.uid, u.global_position, "blast")
		_begin(3)


func _blast(p: Vector3, r: float, who: Node) -> void:
	if who == null or int(who.team) != 1:
		return
	for m in _masts:
		if m["up"] and p.distance_to((m["pos"] as Vector3) + Vector3(0, 1, 0)) < r * 0.75 + 1.5:
			m["up"] = false
			job_gone(m["id"])
			if level.has_method("fell"):
				level.fell(m["id"])            # the mast comes down
			game.hud.banner("An aerial is gone!", "One more to go." if _masts.any(func(o): return o["up"]) else "The drones have nobody to listen to.")
	for k in _racks:
		if k["up"] and p.distance_to((k["pos"] as Vector3) + Vector3(0, 1, 0)) < r * 0.75 + 1.8:
			k["up"] = false
			job_gone(k["id"])
			if level.has_method("fell"):
				level.fell(k["id"])
			if game.fx:
				game.fx.wreck_fire((k["pos"] as Vector3) + Vector3(0, 0.8, 0), 1.4, 3600.0)
			for i in 3:
				_later.append([0.3 + i * randf_range(0.2, 0.5), (k["pos"] as Vector3) + Vector3(randf_range(-2.5, 2.5), 1.4, randf_range(-2.5, 2.5))])


# ---- 5: the terrace
func _send_wave(n: int) -> void:
	var c := _spot("terrace")
	match n:
		1:
			_come(9, _from("gorge"), c, ["e_rifle", "e_storm", "e_rifle"])
			_truck("gorge", 8, c)
			say("sniper", "Truck in the gorge, and drones above it!", "w1", _from("gorge"), 0.9)
		2:
			_come(9, _from("plateau"), c, ["e_storm", "e_rifle", "e_sniper"])
			_truck("wadi", 8, c, ["e_rifle", "e_mg", "e_storm"])
			say("heavy", "They're coming down the cliff paths! Look up!", "w2", _from("plateau"), 0.9)
		3:
			_come(9, _from("wadi"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(7, _from("plateau"), c, ["e_rifle", "e_rocket", "e_storm"])
			_truck("gorge", 8, c, ["e_storm", "e_armor", "e_rifle"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Everything with wheels, legs or rotors!", "w3", _from("wadi"), 1.0)


# ---- 6: Duchess
func _camel_step(me: Vector3) -> void:
	match animal_state:
		"waiting":
			counter = "%d m to Duchess" % int(me.distance_to(animal.global_position))
			aim = animal.global_position + Vector3(0, 1.6, 0)
			aim_name = "Duchess"
		"going":
			counter = "Duchess is on her way"
			aim = _spot("hangar_door")
			aim_name = "Hangar door"
		"back":
			counter = "Wait until she's clear"
		"clear":
			title = "Blow the hangar door"
			hint = "Duchess is safe. Press B."
			counter = ""
			aim = _spot("hangar_door")
			aim_name = "Hangar door"
			if _phase == 0:
				_phase = 1
				game.hud.banner(title, hint)
				say("engineer", "She's clear! Cover your ears!", "f3", _spot("hangar_door"), 0.9)


func _animal_key() -> void:
	if step != 6 or animal == null or animal_state != "waiting" or game.me.global_position.distance_to(animal.global_position) > 12.0:
		if step == 6 and animal_state == "waiting":
			game.hud.note("Get closer to Duchess")
		return
	var way := PackedVector3Array(level.spots.get("camel_way", [_spot("camel"), _spot("hangar_door")]))
	send_animal(way, 2.6, 24.0)
	say("medic", "Nobody shoot the camel. She'll never forgive us, and neither will I.", "f2", animal.global_position)


func _b_key() -> bool:
	if not charges or not _door_shut or animal_state != "clear":
		return false
	charges = false
	_open_door(true)
	_begin(7)
	return true


func _open_door(loud: bool) -> void:
	_door_shut = false
	if level.has_method("open_gate"):
		level.open_gate("hangar")
	if loud:
		var p := _spot("hangar_door")
		game.shots.explode(p + Vector3(0, 1.5, 0), 220.0, 8.0, game.me, 1, true)
		_later.append([0.25, p + Vector3(2.5, 2.5, 0)])
		_later.append([0.5, p + Vector3(-2.5, 2.0, 0)])


# ---- 7: the hangar
func _tasks7() -> void:
	var gone: int = _racks.filter(func(r): return not r["up"]).size()
	tasks = [["Blow up the drones: %d of %d" % [gone, _racks.size()], gone == _racks.size(), "gold bomb packs show where"], ["Crack the safe", _falconer != null, "hold E there for ten seconds"], ["Get to the car", false, ""]]


func _hangar_step(me: Vector3) -> void:
	if _phase < 2:
		_tasks7()
		var next := Vector3.INF
		for r in _racks:
			if r["up"] and (next == Vector3.INF or me.distance_to(r["pos"]) < me.distance_to(next)):
				next = (r["pos"] as Vector3) + Vector3(0, 1, 0)
		aim_name = "Drones"
		if next == Vector3.INF:
			next = _spot("safe")
			aim_name = "Safe"
		aim = next
		if tasks[0][1] and tasks[1][1]:
			_phase = 2
			_t = 0.0
			title = "Get to the car"
			hint = "Out of the hangar and back to the road. Bring the Falconer."
			tasks[2][2] = "follow the dots on the map"
			game.hud.banner("Nothing here will ever fly again!", "Now get to the car.")
			aim = _spot("exit")
			aim_name = "Car"
			_check = _by(_spot("hangar_door"))
			if is_instance_valid(_jeep):
				_jeep.global_position = _spot("exit") + Vector3(3.0, 0, 0)
			_come(8, _from("wadi"), _spot("exit"), ["e_storm", "e_rifle"])
			say("hq", "The sky is empty. First time in a year. Come home.", "g4", _spot("exit"), 0.6)
		return
	counter = "%d m to the car" % int(me.distance_to(aim))
	if me.distance_to(_spot("exit")) < 5.0:
		_finish()


func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"control":
			game.uses.erase(u)
			game.bank.play("break/metal", _spot("control"), 2.0)
			game.hud.banner("The control room is dark!", "Now hold the terrace: they'll want it back.")
			say("engineer", "I pulled everything that had a plug. One of them was the coffee machine.", "c4")
			_begin(5)
		"safe":
			game.uses.erase(u)
			game.bank.play("door/metal_open", _spot("safe"), 4.0)
			_falconer = (load("res://scripts/line/captive.gd") as GDScript).new()
			game.add_child(_falconer)
			_falconer.setup(game, "falconer", _by(_spot("safe"), Vector3(1.6, 0, 1.0)))
			game.hud.banner("You have the Falconer!", "He was hiding behind his own safe.")
			say("medic", "Every drone, the same factory. No name, no address. Just the circle with the line.", "g2")
			say("hq", "Somebody builds for all of them. We're getting closer.", "g3")


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	match step:
		1:
			return Vector3.INF
		2, 7:
			if step == 7 and _phase == 2:
				return _spot("exit")
			if not game.shots.packs_of(game.me).is_empty():
				return _by(_spot("gate") if step == 2 else _spot("hangar_door"))
			for u in game.uses:
				if u.get("pack", false):
					return u["pos"]
			return _spot("safe") if step == 7 else _spot("village")
		3:
			return _spot("cliff_door")
		4:
			return _spot("control")
		5:
			return _spot("terrace") if _phase == 0 else _by(_spot("terrace"), Vector3(-3, 0, 2))
		6:
			if animal_state == "waiting":
				return _by(animal.global_position, Vector3(2, 0, 2))
			return _by(_spot("terrace"))
	return Vector3.INF


func _auto_press() -> void:
	if step == 6:
		if animal_state == "waiting":
			_animal_key()
		elif animal_state == "clear":
			_b_key()
