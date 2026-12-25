extends "res://scripts/line/mission_base.gd"
## Mission 1, Harbour at Dawn (HOLD_THE_LINE_STORY.md): ride in, the beach, the fish market, the lanes, hold the square,
## Barnaby the donkey, the fort in any order, the safe, and out.

const RIDE := 21.0                # seconds the boat ride takes

var _boats: Array = []            # [node, from, to]
var _seats := {}
var _radar_up := true
var _guns_up: Array = [true, true, true]
var _gate_shut := true
var _shell_t := 14.0


func shared() -> Array:
	return ["_radar_up", "_guns_up", "_gate_shut"]


func _set_up() -> void:
	_check = at(20, 48)
	for d in plan["drums"]:
		game.shots.add_drum(at(float(d[0]), float(d[1])))
	for c in [[58, 60], [108, 58], [72, 106], [126, 117], [139, 133], [46, 165], [87, 209], [140, 199]]:
		_ammo_box(at(float(c[0]), float(c[1])))
	gates = [[[80, 203.5], [80, 208.5]], [[127.5, 184], [134.5, 184]]]


# ---------------------------------------------------------------- the ride in
func _ride() -> void:
	var ends: Array = plan["boats"]
	for i in 2:
		var b := _boat()
		game.add_child(b)
		var to := Vector3(float(ends[i][0]) - 130.0 + 2.0, 0.05, 116.0 - float(ends[i][1]) - 3.0)
		_boats.append([b, to + Vector3(26.0 + i * 5.0, 0, 128.0 + i * 9.0), to])
	var all: Array = [game.me] + game.squad()
	var seat := [Vector3(0.45, 0.35, 1.0), Vector3(-0.5, 0.35, -0.9), Vector3(0.5, 0.35, -0.2), Vector3(-0.45, 0.35, -1.0), Vector3(0.45, 0.35, 0.7)]
	for i in all.size():
		var u: Node = all[i]
		u.set_physics_process(false)
		_seats[u] = [0 if i < 3 else 1, seat[i]]
	say("hq", "All call signs, this is Home Plate. The Regent took this island last night.", "r1")
	say("hq", "The fishermen say his guns are up in the old fort. No guns, no Regent. Bring me that fort.", "r2")
	say("medic", "Stay close, keep low, and nobody steps on my boots.", "r3")


func _boat() -> Node3D:
	var n := Node3D.new()
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.13, 0.14, 0.15)
	rubber.roughness = 0.7
	var deck := StandardMaterial3D.new()
	deck.albedo_color = Color(0.22, 0.23, 0.22)
	for sx in [-1.0, 1.0]:
		n.add_child(_part(_cap(0.27, 4.6), rubber, Vector3(sx * 0.85, 0.28, 0.2), Vector3(PI / 2, 0, 0)))
		n.add_child(_part(_cap(0.27, 1.6), rubber, Vector3(sx * 0.45, 0.36, -2.25), Vector3(PI / 2, sx * 0.75, 0)))
	var fl := BoxMesh.new()
	fl.size = Vector3(1.5, 0.08, 4.3)
	n.add_child(_part(fl, deck, Vector3(0, 0.2, 0.1), Vector3.ZERO))
	var eng := BoxMesh.new()
	eng.size = Vector3(0.36, 0.62, 0.42)
	n.add_child(_part(eng, rubber, Vector3(0, 0.72, 2.35), Vector3(0.12, 0, 0)))
	return n


## True while the mission moves the camera.
func camera(dt: float) -> bool:
	if step != 0 or done or _seats.is_empty():          # (nobody sits in them: a friend has come into a test that starts further on)
		return false
	_ride_t += dt
	var k := clampf(_ride_t / RIDE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 1.7)
	for i in _boats.size():
		var b: Node3D = _boats[i][0]
		var a: Vector3 = _boats[i][1]
		var z: Vector3 = _boats[i][2]
		var p := a.lerp(z, e)
		var sway := (1.0 - k * 0.7)
		b.position = p + Vector3(0, sin(_ride_t * 1.9 + i) * 0.09 * sway, 0)
		b.look_at(b.position + (z - a).normalized() * 10.0, Vector3.UP)
		b.rotate_object_local(Vector3.RIGHT, (0.05 + sin(_ride_t * 2.3 + i * 2.0) * 0.022) * sway)
		b.rotate_object_local(Vector3.BACK, sin(_ride_t * 1.4 + i) * 0.03 * sway)
	for u in _seats:
		var s: Array = _seats[u]
		var bt: Node3D = _boats[int(s[0])][0]
		u.global_position = bt.to_global(s[1])
		u.rotation.y = bt.rotation.y
		u.ctl["yaw"] = bt.rotation.y
		u.crouch = 1.0
		u._animate(dt)
	var mine: Array = _seats.get(game.me, _seats.values()[0])
	var boat: Node3D = _boats[int(mine[0])][0]
	var cam: Camera3D = game.cam
	cam.global_position = boat.to_global((mine[1] as Vector3) + Vector3(0, 0.95, 0))
	# you look where the mouse goes, starting towards the town
	if _ride_t < 0.1:
		game._yaw = boat.rotation.y
	cam.rotation = Vector3(game._pitch, game._yaw, 0) + Vector3(boat.rotation.x, 0, boat.rotation.z) * 0.5
	cam.fov = Settings.fov
	if k >= 1.0:
		_land()
	return true


func skip() -> void:
	if game.wire and game.wire.skip():
		return
	if step == 0 and _ride_t > 1.0:
		_ride_t = RIDE


func _land() -> void:
	var i := 0
	for u in _seats:
		u.set_physics_process(true)
		var p := at(17.0 + i * 2.2, 47.0 + (i % 2) * 2.0)
		u.global_position = (level.near(p) if level.has_method("near") else p) + Vector3(0, 0.15, 0)
		u.velocity = Vector3.ZERO
		i += 1
	_seats.clear()
	_begin(1)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = at(20, 47)
			title = "Take the beach"
			hint = "Two guards by the boats. Q looks down the sights, click to fire. C crouches."
			aim = at(36, 56)
			for p in [[33, 52], [38, 56]]:
				_put("e_rifle", "guard", at(p[0], p[1]), Vector3(1, 0, 0.3))
			say("sniper", "Two guards, by the boats, %s. They haven't seen us." % game.calls.far_word(at(35, 54)), "b1", at(35, 54), 0.2)
			game.hud.tip("move", "W A S D walks, the mouse looks round. Shift runs, C crouches.", 9.0)
			game.hud.tip("sight", "Press Q (or right click) to look down the sights. Press it again to stop.", 9.0)
			game.hud.tip("knife", game.both("V is your knife. Crouch (C), sneak up behind a guard, and nobody hears a thing.", "Crouch (C), sneak up behind a guard and press V: a tap on the shoulder, and he's out."), 9.0)
			game.hud.tip("map", "M makes the map big, M again makes it small. H shows every button.", 9.0)
		2:
			_check = at(48, 56)
			title = "Clear the fish market"
			hint = "Stay behind things. Red drums blow up when you shoot them."
			aim = _centre("Fish Market")
			for p in [[66, 57], [74, 55], [84, 57], [95, 55], [101, 57], [79, 60]]:
				_put("e_rifle", "guard", at(p[0], p[1]), Vector3(-1, 0, 0))
			_posts("Fish Market", 2, at(56, 54), ["e_storm"])
			_posts("Ice House", 1, at(56, 54), ["e_rifle"])
			_posts("Net Loft", 2, at(66, 54), ["e_rifle", "e_mg"])
			_put("e_rocket", "guard", at(88, 60), Vector3(-1, 0, 0))
			say("engineer", "See the red drums? They don't like bullets.", "f1", at(78, 63.5))
			game.hud.tip("cover", "Crouch behind a wall and nobody can hit you. Come up, shoot, go down again.", 9.0)
			game.hud.tip("grenade", "G throws a grenade. Red DODGE! marks are theirs: run!", 8.0)
		3:
			_check = at(70, 60)
			title = "Get to the square"
			hint = "Stay off Main Street. Go through the houses: every door is open."
			aim = at(131, 124)
			_posts("Hotel Aegean", 2, at(125, 90), ["e_mg", "e_rifle"])
			_posts("Bakery", 2, at(66, 84), ["e_rifle", "e_storm"])
			_posts("Grocer", 2, at(80, 84), ["e_rifle"])
			_posts("Barber", 1, at(92, 90), ["e_storm"])
			_posts("School", 4, at(100, 90), ["e_rifle", "e_armor", "e_sniper", "e_rifle"])
			_posts("Taverna", 2, at(105, 62), ["e_rifle", "e_storm"])
			for p in [[70, 110], [84, 110], [100, 110], [112, 117], [122, 121], [138, 119], [74, 84], [98, 84], [119, 113], [127, 124]]:
				_put(["e_rifle", "e_storm"][randi() % 2], "guard", at(p[0], p[1]), Vector3(0, 0, 1))
			say("sniper", "Machine gun, Hotel Aegean, top floor! Get off Main Street!", "l1", _centre("Hotel Aegean") + Vector3(0, 9, 0), 0.9)
			say("engineer", "Bakery has a back door. Nobody guards a bakery.", "l2", _centre("Bakery"))
			game.hud.tip("finds", "Look in the houses: ammo, grenades and armour plates are yours when you walk over them.", 9.0)
			game.hud.tip("squad", "T talks to your squad: help me, hold this spot, attack with me.", 8.0)
			game.hud.tip("order", "X sends your fire team: look at a window or a wall, then 1 Alpha, 2 Bravo, 3 everybody.", 10.0)
		4:
			_check = at(120, 114)
			title = "Take the square"
			hint = "Get to the fountain and clear everybody out."
			aim = at(131, 128)
			_hold = 0.0
			_wave = 0
			if Settings.has_arg("line-wave"):          # tests: straight to this wave
				_wave = int(Settings.arg("line-wave"))
				_phase = 3
				_t = 12.0
		5:
			_check = at(56, 146)
			title = "Find the donkey at the stables"
			hint = "A fisherman's donkey, Barnaby, knows the old steps to the fort's back gate."
			aim = at(38, 167)
			for p in [[46, 170], [62, 170], [30, 172], [40, 160], [52, 150]]:
				_put("e_rifle", "guard", at(p[0], p[1]), Vector3(0, 0, 1))
			_posts("Tall House", 2, at(50, 150), ["e_sniper", "e_rifle"], "roof")
			_posts("Stables", 1, at(50, 146), ["e_storm"])
			put_animal("barnaby", "Barnaby", at(33, 167), -PI / 2)
			say("hq", "Good work. Every gun they have looks at the front gate. There's another way in: old steps, west side.", "d1")
		6:
			_check = at(60, 204)
			title = "Take the fort"
			hint = "In any order: the radar, the guns, or straight for the headquarters."
			for p in [[92, 192], [103, 194], [98, 206], [112, 197], [122, 192], [136, 192], [118, 206], [128, 200], [140, 198], [150, 194], [106, 208]]:
				_put(["e_rifle", "e_storm", "e_rifle", "e_armor"][randi() % 4], "guard", at(p[0], p[1]), Vector3(-1, 0, 0.4))
			_posts("Headquarters", 6, at(110, 200), ["e_rifle", "e_mg", "e_sniper", "e_rifle", "e_storm", "e_rocket"])
			_posts("Barracks", 5, at(150, 195), ["e_rifle", "e_storm"])
			_put("e_mg", "guard", at(131, 188), Vector3(-1, 0, 0))
			for p in [[216, 200], [226, 200], [222, 210]]:
				_put("e_rifle", "guard", at(p[0], p[1]), Vector3(-1, 0, 1))
			bomb_job("radar", _radar(), "Radar", "put a bomb pack on the radar", "blow it up: hold E there", 3.4)
			bomb_job("guns", _battery(), "Guns", "put a bomb pack in the gun battery", "blow them up: hold E there", 4.0)
			say("hq", "You're in! Radar, guns, headquarters. Your call which one first.", "o1")
		7:
			title = "Crack the safe"
			hint = "Hold E at the safe. Your squad keeps them off you."
			aim = _safe()
			_check = _centre("Headquarters") + Vector3(0, 0.2, 0)
			tasks = [["Crack the safe", false, "hold E there for ten seconds"], ["Get the file to the boats", false, ""]]
			game.uses.append({"id": "safe", "pos": _safe(), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("engineer", "There's the safe. Ten seconds. Keep them off me. Keep them off you, I mean.", "s1", _safe())


func _skipped(n: int) -> void:
	_radar_up = true
	if n >= 6:
		act("open_gate", ["back_gate"])
		_gate_open()


func _gate_open() -> void:
	_gate_shut = false
	gates = [gates[-1]]


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	match step:
		1:
			if _phase == 0 and (_mine.any(func(u): return u.brain.awake) or n < 2 or _t > 40.0):
				_phase = 1
				_come(7, _centre("Boat Shed"), at(24, 50), ["e_rifle", "e_storm"], 2.5)
				say("heavy", "Well, now they've seen us!", "b2", _centre("Boat Shed"), 0.8)
			elif _phase == 1:
				aim = _nearest_foe(at(36, 56))
				if n == 0:
					say("hq", "Beach is yours. Fish market next, along the quay.", "b3")
					_begin(2)
		2:
			aim = _nearest_foe(_centre("Fish Market"))
			if _phase == 0 and (n <= 4 or _t > 45.0):
				_phase = 1
				_truck("quay", 7, at(86, 57))
				say("heavy", "Truck on the quay! Hit it before they get out!", "f3", at(170, 57), 0.9)
			elif _phase == 1 and n <= 1:
				say("sniper", "Market's clear.", "f2")
				_begin(3)
		3:
			var sq := at(131, 126)
			counter = "%d m to the square" % int(me.distance_to(sq))
			if me.distance_to(sq) < 17.0:
				say("medic", "That's the square!", "l3", sq)
				_begin(4)
		4:
			_square(dt, me)
		5:
			_donkey_step(me)
		6:
			_fort_step(dt, me)
		7:
			_safe_step(dt, me)
	if step in [1, 2, 7]:
		_count_left()


# ---- 4: the square
func _square(dt: float, me: Vector3) -> void:
	hold_place(dt, me, {"at": at(131, 128), "name": "square", "won": "The square is yours!", "check": at(124, 118), "fall": "the school", "drop": at(131.0 + (_wave - 2) * 3.0, 121.0),
		"then": "Get behind the sandbags. They come from the north, the east, and over the roofs in the west.",
		"lines": ["That's one lot. Reload!", "One more. Here comes the big one."],
		"ready": func() -> void:
			say("hq", "They want that square back. Company's coming from the north and the east. Dig in.", "q1", at(131, 160), 0.7)
			game.hud.tip("hold", "Stay near the fountain. If they push you all out of the square, they take it back.", 9.0)},
		_send_wave, func() -> void:
			say("hq", "The square is ours! Dig in, fishermen are on their way up to help you hold it.", "q9")
			_begin(5))


func _send_wave(n: int) -> void:
	var c := at(131, 130)
	var kits := ["e_rifle", "e_storm", "e_rifle", "e_rifle"]
	match n:
		1:
			_come(9, at(131, 176), c, kits)
			_truck("east", 8, c)
			say("sniper", "Here they come! North, down Main Street!", "w1", at(131, 165), 0.9)
		2:
			_come(6, at(226, 146), c, kits)
			_come(6, at(40, 138), c, ["e_storm", "e_rifle", "e_storm"])
			_truck("west", 9, c, ["e_storm", "e_rifle", "e_armor", "e_mg"])
			_posts("Red House", 1, c, ["e_sniper"], "roof")
			say("heavy", "They're coming from the west! Clock tower side!", "w2", at(98, 128), 0.9)
		3:
			_come(9, at(131, 176), c, ["e_armor", "e_rifle", "e_mg", "e_storm"])
			_truck("east", 9, c, ["e_rocket", "e_rifle", "e_storm"])
			_come(6, at(40, 138), c, ["e_storm"])
			_car((plan["car"] as Array).slice(0, 2) + [[128.2, 156.0], [127.8, 149.6]])          # to the left edge of the steps: it sees the square, others can pass
			say("sniper", "All of them, all sides! And there's an armoured car on Fort Road!", "w3", at(160, 170), 1.0)
			say("engineer", "Bullets won't touch it. Rockets, grenades, or lure it past a red drum!", "w3b", at(131, 160), 0.8)


# ---- 5: Barnaby
func _donkey_step(me: Vector3) -> void:
	match _phase:
		0:
			counter = "%d m to the stables" % int(me.distance_to(aim))
			if me.distance_to(animal.global_position) < 9.0:
				_phase = 1
				title = "Send Barnaby up the steps"
				hint = "Press F. He carries two charges to the gate and comes back."
				game.hud.banner(title, hint)
				counter = ""
				say("engineer", "I'm trusting a donkey with my best explosives. Write that down.", "d2", animal.global_position)
				game.hud.tip("animal", "Press F to send Barnaby. Nobody shoots a donkey.", 9.0)
		2:
			counter = "Barnaby is on his way" if animal_state == "going" else "Wait until he's clear"
			if animal_state == "clear":
				_phase = 3
				title = "Blow the gate"
				hint = "Barnaby is safe. Press B."
				game.hud.banner(title, hint)
				counter = ""
				aim = at(80, 206)
				say("engineer", "Barnaby's clear! Light it up!", "d3", at(80, 206), 0.9)
				game.hud.tip("boom", "Press B to set off the charges.", 8.0)


func _animal_key() -> void:
	if step == 5 and _phase == 1 and animal_state == "waiting":
		_phase = 2
		var way := PackedVector3Array()
		for q in plan["streets"]:
			if str(q["name"]) == "Donkey Steps":
				for p in q["pts"]:
					way.append(at(float(p[0]), float(p[1])))
		send_animal(way)
		say("medic", "Barnaby's going in. Nobody shoot the donkey!", "d4", animal.global_position)
		aim = at(80, 206)


func _b_key() -> bool:
	if not charges or not _gate_shut or animal_state != "clear":
		return false
	charges = false
	_gate_open()
	var g := at(80, 206) + Vector3(0, 0.6, 0)
	game.shots.explode(g, 500.0, 8.0, by(), 1, true)
	act("open_gate", ["back_gate"])
	say("sniper", "Whoa! There goes the gate!", "d5", g, 0.9)
	_begin(6)
	return true


# ---- 6: the fort
func _radar() -> Vector3:
	var r: Array = plan["radar"]["at"]
	return at(float(r[0]), float(r[1]) - 2.6)


func _battery() -> Vector3:
	return at(102, 197)


func _safe() -> Vector3:
	var s = level.spots.get("safe", null)
	if s is Vector3:
		return s
	var q: Array = plan["fort"]["safe"]
	return at(float(q[0]), float(q[1]))


func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"safe":
			game.uses.erase(u)
			_phase = 2
			_t = 0.0
			game.bank.play("door/metal_open", _safe(), 4.0)
			say("medic", "Got something. HQ, you'll want to see this.", "s2")
			say("hq", "Read me the stamp on that file.", "s3")
			say("medic", "A black circle, with a line through it.", "s4")
			say("hq", "That's not the Regent's. Who else is in this war? Get that file down to the boats!", "s5", at(20, 47), 0.7)
			_check = at(58, 205)
			title = "Get the file to the boats"
			hint = "Down through the town, back to the beach. Don't stop to fight."
			tasks = [["Crack the safe", true, ""], ["Get the file to the boats", false, "follow the dots on the map"]]
			game.hud.banner("You have the file!", "Now get it down to the boats.")
			aim = at(22, 47)
			_come(8, at(150, 188), _safe(), ["e_storm", "e_rifle"])
			_come(4, at(131, 160), at(131, 150), ["e_rifle"])
			_truck("baker", 8, at(56, 109))


func _blast(p: Vector3, r: float, who: Node) -> void:
	if step < 6 or who == null or int(who.team) != 1:
		return
	if _radar_up and p.distance_to(_radar()) < r:
		_radar_up = false
		act("wreck", ["radar"])
		job_gone("radar")
		fire(_radar(), 2.0, 60.0)
		say("hq", "Their radar's dark. They're shooting blind.", "o2", _radar())
		game.hud.banner("The radar is gone!", "Next: the guns, or the headquarters." if _guns_up.has(true) else "Next: into the headquarters.")
	# a pack among the shells takes the whole battery with it, one gun after the other
	var all_three: bool = p.distance_to(_battery()) < 5.0 and r > 7.5
	for i in 3:
		var g: Array = plan["fort"]["guns"][i]
		if _guns_up[i] and (all_three or p.distance_to(at(float(g[0]), float(g[1]))) < r + 1.5):
			if all_three:
				_later.append([0.5 + i * 0.6, at(float(g[0]), float(g[1])) + Vector3(0, 0.8, 0)])
			_guns_up[i] = false
			act("wreck", ["gun", i])
			fire(at(float(g[0]), float(g[1])), 1.6, 60.0)
	if not _guns_up.has(true) and not _said.has("o3"):
		job_gone("guns")
		say("hq", "The guns are gone! That's what we came for. Now the man who gave the orders.", "o3")
		game.hud.banner("The guns are gone!", "Next: into the headquarters, the big house with three floors.")


func _fort_step(dt: float, me: Vector3) -> void:
	var guns: bool = _guns_up.has(true)
	tasks = [["Blow up the guns", not guns, "hold E at the gold bomb pack, get back, press B"], ["Blow up the radar", not _radar_up, "on the hill in the east; with it gone they shell you blind" if guns else "a bonus now: the guns are gone"],
		["Get into the headquarters", false, "the big house with three floors; the safe is inside"]]
	if not guns:
		tasks.append(tasks.pop_at(1))              # the radar is only a bonus now: the headquarters comes first
		title = "Take the headquarters"
		hint = "The guns are gone. Go in and find the safe."
	var hq := _centre("Headquarters")
	aim = hq + Vector3(0, 1.5, 0)
	aim_name = "Headquarters"
	if _guns_up.has(true) and me.distance_to(_battery()) < me.distance_to(hq):
		aim = _battery() + Vector3(0, 1.2, 0)
		aim_name = "Guns"
	# while the guns stand they shell you in the open; with the radar gone they mostly miss
	if _guns_up.has(true) and level.floor_of(me) < 0:
		_shell_t -= dt
		if _shell_t <= 0.0:
			_shell_t = randf_range(17.0, 26.0)
			var miss := 4.5 if _radar_up else 16.0
			shell(me, miss, _battery())
			if _radar_up:
				say("hq", "They can see you! Get that radar or keep moving!", "o4", _radar(), 0.8)
	if level.place_name(me) == "Headquarters" and level.floor_of(me) >= 0:
		_begin(7)


# ---- 7: the safe, and out
func _safe_step(_dt: float, me: Vector3) -> void:
	if _phase == 0:
		if game.held("safe") > 1.0:
			_phase = 1
			_come(9, at(136, 190), _safe(), ["e_storm", "e_rifle", "e_storm", "e_armor"])
			say("heavy", "They're coming up the stairs!", "s6", Vector3.INF, 1.0)
	elif _phase == 2:
		counter = "%d m to the boats" % int(me.distance_to(aim))
		if me.distance_to(at(22, 47)) < 9.0:
			_finish()


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	match step:
		1, 2:
			return _ground(_nearest_foe(aim))
		3:
			return at(131, 122)
		4:
			return at(131, 123) if _phase == 0 else at(127, 119)
		5:
			return at(34, 164) if _phase < 3 else at(40, 175)
		6:
			if _guns_up.has(true) and game.shots.packs_of(game.me).is_empty():
				return _battery()
			if not game.shots.packs_of(game.me).is_empty():
				return at(130, 200)
			return _centre("Headquarters")
		7:
			return _safe() if _phase < 2 else at(22, 47)
	return Vector3.INF


func _auto_press() -> void:
	if step == 5 and _phase == 1:
		_animal_key()
	if step == 5 and _phase == 3:
		_b_key()
