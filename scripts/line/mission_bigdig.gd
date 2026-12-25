extends "res://scripts/line/mission_base.gd"
## Mission 8, The Big Dig: into a mine like a giant staircase, on its own little train, shooting; down from terrace to terrace
## (always somebody above you or below you); stop the crusher, hold the lift, blow up the explosives store and the great digger
## it feeds, and pull the Colonel out of his office. New here: height, the mine train, and Carmen the llama, who spits (F).

const SPIT_REST := 25.0

var _train: Node3D
var _spit_t := 0.0
var _spits := 0.0                 # she's at it now
var _colonel: Node3D


func _set_up() -> void:
	_check = _spot("station")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)
	add_targets("crusher", level.spots.get("crusher", []), {"mark": "Crusher motor", "text": "put a bomb pack on the motor", "lift": 0.5, "bangs": 1})
	add_targets("store", level.spots.get("store", []), {"mark": "Explosives store", "text": "put a bomb pack on the door", "lift": 0.5, "bangs": 9, "r": 3.6})
	add_targets("digger", level.spots.get("digger", []), {"mark": "The great digger", "text": "put a bomb pack on its foot", "lift": 0.6, "bangs": 4, "r": 3.8})


# ---------------------------------------------------------------- the mine train
func _make_train() -> Node3D:
	var n := Node3D.new()
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.30, 0.22, 0.17)
	iron.metallic = 0.4
	iron.roughness = 0.7
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.80, 0.55, 0.10)
	yellow.roughness = 0.6
	var add := func(size: Vector3, p: Vector3, m: Material) -> void:
		var b := BoxMesh.new()
		b.size = size
		n.add_child(_part(b, m, p, Vector3.ZERO))
	for c in 3:                            # an engine and two open trucks
		var z := -3.0 + c * 3.1
		add.call(Vector3(1.6, 0.18, 2.7), Vector3(0, 0.45, z), iron)
		if c == 0:
			add.call(Vector3(1.3, 0.8, 1.5), Vector3(0, 0.95, z - 0.4), yellow)
			add.call(Vector3(0.18, 0.7, 0.18), Vector3(0.3, 1.7, z - 0.8), iron)
			continue
		for sx in [-1.0, 1.0]:
			add.call(Vector3(0.08, 0.62, 2.7), Vector3(sx * 0.78, 0.85, z), iron)
		for sz in [-1.0, 1.0]:
			add.call(Vector3(1.6, 0.62, 0.08), Vector3(0, 0.85, z + sz * 1.32), iron)
	for z in [-3.9, -2.1, -0.8, 1.0, 2.3, 4.1]:
		for sx in [-1.0, 1.0]:
			var w := CylinderMesh.new()
			w.top_radius = 0.26
			w.bottom_radius = 0.26
			w.height = 0.1
			n.add_child(_part(w, iron, Vector3(sx * 0.55, 0.26, z), Vector3(0, 0, PI * 0.5)))
	return n


func _ride() -> void:
	_train = _make_train()
	game.add_child(_train)
	var way: Array = level.spots.get("rails", [])
	if way.size() < 2:
		way = [_spot("station") + Vector3(0, 0, 60), _spot("station")]
	ride_in([{"node": _train, "way": way, "bank": 0.25, "shake": 1.6, "seats": [Vector3(0.35, 0.55, -0.4), Vector3(-0.35, 0.55, 0.5), Vector3(0.35, 0.55, 2.6), Vector3(-0.35, 0.55, 3.4), Vector3(-0.35, 0.55, -0.5)]}], 26.0, func() -> void: put_us(_by(_spot("station")), PI))
	say("hq", "All call signs, Home Plate. That hole is four hundred metres deep, and the Colonel is at the bottom of it.", "r1")
	say("hq", "He says he's looking for copper. Nobody guards copper like that.", "r2")
	say("heavy", "A train ride! ...It goes down. Why does it go down?", "r3")


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = _by(_spot("station"))
			title = "Take the top terrace"
			hint = "Look over the edge before you walk along it. They're above you and below you."
			_guards("top", ["e_rifle", "e_sniper", "e_rifle", "e_storm"])
			_houses("top", 2, _spot("station"), ["e_rifle", "e_storm", "e_sniper"])
			put_animal("llama", "Carmen", _spot("llama"), PI)
			say("medic", "That llama has been staring at me since we got here.", "a1", _spot("llama"))
			game.hud.tip("animal", "F sends Carmen to the guards nearest to where you look. She spits. They hate it, and they forget all about you.", 11.0)
		2:
			_check = _by(_spot("ramp"))
			title = "Stop the crusher"
			hint = "Down the ramp, into the tall building. Its motors are inside."
			ask_targets("crusher")
			_guards("crusher", ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_houses("crusher", 4, _spot("ramp"), ["e_rifle", "e_storm", "e_mg"])
			say("engineer", "Stop that machine and the whole mine stands still.", "b1", next_target("crusher", _check))
		3:
			_check = _by(_spot("lift"), Vector3(-3, 0, 0))
			title = "Take the lift platform"
			hint = "It's the quickest way to the bottom, and everybody can see it."
			aim = _spot("lift")
			aim_name = "Lift"
			_hold = 0.0
			_wave = 0
			_guards("lift", ["e_rifle", "e_storm", "e_rifle"])
		4:
			_check = _by(_spot("bottom"))
			title = "Blow up the explosives store"
			hint = "He keeps it right beside his favourite machine. That was a mistake."
			_guards("bottom", ["e_rifle", "e_storm", "e_armor", "e_rifle", "e_mg"])
			_houses("bottom", 3, _spot("bottom"), ["e_rifle", "e_storm", "e_rocket"])
			ask_targets("store")
			ask_targets("digger")
			say("heavy", "Look at the size of that thing. Can I have it? ...No. Fine.", "d1", next_target("digger", _check))
		5:
			_check = _by(_spot("bottom"))
			title = "Get the Colonel"
			hint = "His office hangs on the wall of the pit. Up the stairs."
			tasks = [["Get into the office", false, "stairs on the outside"], ["Crack the safe", false, "hold E there for ten seconds"], ["Get to the helicopter", false, ""]]
			aim = _spot("safe")
			aim_name = "Office"
			_houses("office", 4, _spot("bottom"), ["e_rifle", "e_storm", "e_armor", "e_sniper"])
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("hq", "He's in the office on the wall. He can't get out without passing you.", "e1", _spot("safe"))


func _skipped(n: int) -> void:
	put_animal("llama", "Carmen", _by(_spot("llama")), PI)
	if n >= 3:
		for t in _targets["crusher"]:
			drop_target(t, false)
	if n >= 5:
		for g in ["store", "digger"]:
			for t in _targets[g]:
				drop_target(t, false)


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	_carmen(dt)
	if step in [1, 2, 4, 5]:
		_flush(dt, n)
	match step:
		1:
			_count_left()
			aim = _nearest_foe(_spot("ramp"))
			if n <= 2 and _t > 8.0 or _t > 150.0 and me.distance_to(_spot("ramp")) < 8.0:
				_begin(2)
		2:
			tasks = [["Stop the crusher: %d of %d motors" % [_targets["crusher"].size() - targets_left("crusher"), _targets["crusher"].size()], targets_left("crusher") == 0, "gold bomb packs show where"]]
			aim = next_target("crusher", me)
			aim_name = "Motor"
			if targets_left("crusher") == 0:
				say("engineer", "Hear that? No? Exactly.", "b3")
				_begin(3)
		3:
			hold_place(dt, me, {"at": _spot("lift"), "name": "lift", "won": "The lift is yours!", "check": _by(_spot("lift"), Vector3(-3, 0, 0)), "fall": "the crusher",
				"then": "It takes a while to come up. They'll be on the terraces above you, and on the ramp below.",
				"lines": ["Never fight under somebody. Who said that? Somebody above me, probably.", "One more. The lift's nearly here."],
				"ready": func() -> void:
					if level.has_method("lift"):
						level.lift(false)
					say("hq", "The lift is on its way up. Hold that platform.", "h1", Vector3.INF, 0.7)},
				_send_wave, _lift_down)
		4:
			tasks = [["Blow up the explosives store", targets_left("store") == 0, "stand very far back"], ["Stop the great digger", targets_left("digger") == 0, "a bomb pack on each foot"]]
			aim = next_target("store", me) if targets_left("store") > 0 else next_target("digger", me)
			aim_name = "Explosives store" if targets_left("store") > 0 else "The great digger"
			if targets_left("store") + targets_left("digger") == 0:
				say("medic", "The mountain just got taller.", "d3")
				_begin(5)
		5:
			_office(me)


## The platform goes down with everybody on it: a few seconds of dark, and you're at the bottom.
func _lift_down() -> void:
	if level.has_method("lift"):
		level.lift(true)
	put_us(_by(_spot("bottom")), 0.0)
	game.bank.play("break/metal", _spot("bottom"), 0.0, 0.5)
	_begin(4)


func _send_wave(n: int) -> void:
	var c := _spot("lift")
	match n:
		1:
			_come(9, _from("above"), c, ["e_rifle", "e_sniper", "e_storm"])
			_truck("ramp", 8, c)
			say("sniper", "On the terrace above us! And a truck on the ramp!", "w1", _from("above"), 0.9)
		2:
			_come(9, _from("below"), c, ["e_storm", "e_rifle", "e_armor"])
			_truck("ramp", 8, c, ["e_rifle", "e_mg", "e_storm"])
			say("heavy", "Below us! They're climbing up!", "w2", _from("below"), 0.9)
		3:
			_come(8, _from("above"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(8, _from("below"), c, ["e_rifle", "e_rocket", "e_storm"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Above, below, and something with armour on the ramp!", "w3", _from("above"), 1.0)


func _blast(p: Vector3, r: float, who: Node) -> void:
	for t in hit_targets(p, r, who):
		var id := str(t["id"])
		if id.begins_with("store"):
			game.hud.banner("The store is gone!", "And half the terrace with it.")
			game.shake(p, 30.0)
			for o in _targets["digger"]:          # it stands right beside it: one of its feet goes too
				if o["up"] and (o["pos"] as Vector3).distance_to(t["pos"]) < 26.0:
					drop_target(o, true)
					break
		elif id.begins_with("digger"):
			game.hud.banner("The great digger falls!" if targets_left("digger") == 0 else "One foot is gone!", "" if targets_left("digger") == 0 else "It's still standing.")
			if targets_left("digger") == 0 and level.has_method("topple"):
				level.topple()
		else:
			game.hud.banner("A motor has stopped!", "%d to go." % targets_left("crusher") if targets_left("crusher") > 0 else "The crusher stands still.")


# ---- Carmen
func _animal_key() -> void:
	if animal == null or not animal_state in ["waiting", "clear"]:
		return
	if _spit_t > 0.0:
		game.hud.note("Carmen is chewing: %d s" % ceili(_spit_t))
		return
	var who := _nearest_foe(Vector3.INF)
	var look: Vector3 = game.cam.global_position - game.cam.global_basis.z * 22.0
	var bd := 1e9
	for u in game.foes():
		if u.brain and u.global_position.distance_to(look) < bd and absf(u.global_position.y - game.me.global_position.y) < 3.0:
			bd = u.global_position.distance_to(look)
			who = u.global_position
	if who == Vector3.INF or who.distance_to(game.me.global_position) > 60.0:
		game.hud.note("Nobody near enough to spit at")
		return
	animal.global_position = _by(game.me.global_position, Vector3(1.5, 0, 1.0)) if animal.global_position.distance_to(game.me.global_position) > 14.0 else animal.global_position
	var way: PackedVector3Array = level.path(animal.global_position, who)
	if way.size() < 2:
		return
	if way.size() > 2:
		way = way.slice(0, way.size() - 1) if way[-2].distance_to(way[-1]) < 5.0 else way
	send_animal(way, 4.6, 0.0)
	say("medic", "Go on, Carmen. Show them what you think of them.", "", animal.global_position)


func _animal_there() -> void:
	_spits = 7.0
	animal_state = "clear"
	animal_does = {"cross": true, "spit": true}
	say("sniper", "She got him right in the visor. I've never been so proud.", "spit")


func _carmen(dt: float) -> void:
	_spit_t = maxf(0.0, _spit_t - dt)
	if animal == null:
		return
	if _spits > 0.0:
		_spits -= dt
		for u in game.foes():
			if u.brain and u.global_position.distance_to(animal.global_position) < 14.0:
				u.brain.scare(animal.global_position, 1.5)
				game.mark_enemies(u.global_position, 1.0, 4.0)
		if _spits <= 0.0:
			_spit_t = SPIT_REST
			animal_does = {}
			animal_state = "waiting"
			charges = false
	elif animal_state == "waiting" and step > 1 and animal.global_position.distance_to(game.me.global_position) > 16.0:
		animal.global_position = _by(game.me.global_position, Vector3(2.0, 0, 2.5))


# ---- 5: the office
func _office(me: Vector3) -> void:
	if _phase == 0 and me.distance_to(_spot("safe")) < 7.0:
		_phase = 1
		tasks[0][1] = true
	if _phase == 1 and game.use_t > 1.0:
		_phase = 2
		_come(8, _from("below"), _spot("safe"), ["e_storm", "e_rifle", "e_armor"])
		say("heavy", "They're on the stairs!", "e2", Vector3.INF, 0.9)
	if _phase == 3:
		counter = "%d m to the helicopter" % int(me.distance_to(aim))
		if me.distance_to(_spot("exit")) < 5.0:
			_finish()


func _used(u: Dictionary) -> void:
	if str(u["id"]) != "safe":
		return
	game.uses.erase(u)
	_phase = 3
	_t = 0.0
	tasks = [["Get into the office", true, ""], ["Crack the safe", true, ""], ["Get to the helicopter", false, "follow the dots on the map"]]
	game.bank.play("door/metal_open", _spot("safe"), 4.0)
	_colonel = (load("res://scripts/line/captive.gd") as GDScript).new()
	game.add_child(_colonel)
	_colonel.setup(game, "colonel", _by(_spot("safe"), Vector3(1.5, 0, 1.0)))
	game.hud.banner("You have the Colonel!", "Carmen spat on his hat. Get him to the helicopter.")
	say("engineer", "Crates. Hundreds of them. All for an island that isn't on any map.", "e3")
	say("hq", "Then we'll have to draw it. Bring him up, all call signs.", "e4")
	title = "Get to the helicopter"
	hint = "It's landing on the terrace outside."
	aim = _spot("exit")
	aim_name = "Helicopter"
	_check = _by(_spot("safe"))
	var h := carrier("heli", _spot("exit") + Vector3(0, 0.9, 0))
	h.hover()


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	if animal_state == "waiting" and _spit_t <= 0.0 and step in [1, 2, 4] and _t > 6.0 and fmod(_t, 9.0) < 0.1:
		_animal_key()
	match step:
		1:
			return aim if aim != Vector3.INF else _spot("ramp")
		2:
			return _auto_bombs(_by(_spot("ramp")), _spot("ramp"))
		3:
			return _spot("lift") if _phase == 0 else _by(_spot("lift"), Vector3(-3, 0, 2))
		4:
			return _auto_bombs(_by(_spot("bottom")), _spot("bottom"))
		5:
			return _spot("exit") if _phase == 3 else _spot("safe")
	return Vector3.INF
