extends "res://scripts/line/mission_hunt.gd"
## Hunt 7: The Stacker in the container port. Somebody has tidied up the lawn: a forklift on a tractor on a container. There's a crane beside
## your van that wasn't there last week. You walk right under it. Then: ding-dong, "PLEASE STAND CLEAR", four lamps come on, and it picks
## up your van, puts it neatly on top of the pile, and turns round to look for more cargo. Three phases: the lawn, the quay, the buoy yard.
## At the end all its legs are closed. It gives your van back, says thank you for your patience, and folds up like a deckchair.

const Kit := preload("res://scripts/line/town_kit.gd")
const Props := preload("res://scripts/line/place_port_props.gd")
const VAN := [240.5, 196.0]
const STOOD := [226.0, 188.0]                    # where it stands when you come
const PILES := [[196.5, 192.0, 0.0, ["tractor", "forklift"]], [184.5, 197.5, 0.5, ["forklift", "van"]], [201.5, 198.5, -0.4, []]]
const KEEP := [Rect2(137, 176, 90, 23), Rect2(95, 97, 34, 42), Rect2(95, 14, 55, 41)]
const CHECKS := [[184.0, 182.0], [121.0, 141.0], [122.0, 58.5]]

var _told := {}
var _after := []
var _hint_t := 9.0
var _van: Node3D
var _van_body: StaticBody3D
var _pile_top := Vector3.ZERO
var _gone_quiet := false


func more_shows() -> Array:
	return ["_no_van_here", "_van_goes"]


## (nobody bumps into it any more: the claw has it)
func _van_goes() -> void:
	if is_instance_valid(_van_body):
		_van_body.queue_free()


func _place() -> void:
	_check = at(239.5, 190.0)
	for d in [[152.6, 180.4], [214.0, 198.6], [101.0, 131.6], [124.4, 101.6], [104.4, 47.0], [132.6, 24.6], [146.4, 46.8]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[168, 183], [206, 183], [146, 197], [127.5, 137], [96.5, 113], [126.4, 98.6], [119.6, 55], [98.6, 33], [140, 30], [154, 41]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	beast.put(at(STOOD[0], STOOD[1]), -PI * 0.5)
	beast.look_at_me = false
	beast._claw_do = "asleep"
	beast._lamp = [0.0, 0.0, 0.0, 0.0]
	beast.glow = 0.0
	beast.ask("droop", 0.35, 0.01)
	beast.ask("tired", 1.0, 0.01)
	beast.claw.global_position = beast._home()
	_van = _wheels("van")
	game.add_child(_van)
	_van.global_position = at(VAN[0], VAN[1])
	_van.rotation.y = 0.35
	_van_body = _solid_for(_van, "van")
	mover("van", _van)
	mover("claw", beast.claw)
	if game.wire:                     # whoever hangs in the claw rides on it (wire.gd "sit")
		carriers.append(beast.seat)
	for p in PILES:
		_pile(p)
	_robot_voice.call_deferred()


## It speaks with the voice of a railway station, if this computer has one.
func _robot_voice() -> void:
	if not Settings.radio_english or DisplayServer.get_name() == "headless" or game.calls._voices.is_empty():
		return
	for want in ["zarvox", "shelley (english (uk))", "flo (english (uk))", "shelley", "flo", "fred"]:
		for v in DisplayServer.tts_get_voices():
			if str(v.get("name", "")).to_lower().begins_with(want) and str(v.get("language", "")).to_lower().begins_with("en"):
				game.calls._voices = game.calls._voices + [str(v["id"])]
				game.calls._voice_of["The Stacker"] = game.calls._voices.size() - 1
				return


# ---------------------------------------------------------------- what it has tidied up
func _wheels(kind: String) -> MeshInstance3D:
	var g := Kit.Geo.new()
	Props.vehicle(g, kind, Transform3D())
	var m := MeshInstance3D.new()
	m.mesh = g.mesh(Kit.material())
	return m


func _solid_for(n: Node3D, kind: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("surface", "metal")
	for q: Array in Props.vehicle(Kit.Geo.new(), kind, Transform3D()):
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = q[1]
		cs.shape = s
		cs.position = q[0]
		body.add_child(cs)
	n.add_child(body)
	game.blocks.append([n, 1.3, 2.8])
	return body


const TALL := {"tractor": 2.95, "forklift": 2.65, "van": 2.2}

## A container, and on it one thing on top of the other, all exactly in the middle.
func _pile(p: Array) -> void:
	var c := at(p[0], p[1])
	var root := Node3D.new()
	game.add_child(root)
	root.global_position = c
	root.rotation.y = float(p[2])
	var y := 0.0
	for i in (1 if not (p[3] as Array).is_empty() else 2):
		var m := MeshInstance3D.new()
		m.mesh = beast._box_mesh((int(p[0]) + i) % 5)
		root.add_child(m)
		m.position.y = y
		y += 2.6
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6.1, 12.0, 2.44)
	cs.shape = s
	cs.position.y = 6.0
	body.add_child(cs)
	root.add_child(body)
	for k: String in p[3]:
		var v := _wheels(k)
		root.add_child(v)
		v.position.y = y
		v.rotation.y = PI * 0.5
		y += float(TALL[k])
	if _pile_top == Vector3.ZERO:
		_pile_top = c + Vector3(0, y, 0)
	game.blocks.append([root, 3.2, 1.4])
	beast.ways.shut(c, 6.0)


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, PI * 0.5)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(239.5, 190.0) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		all_do("_no_van_here")
		_ready_to_work()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
		for i in beast.phase - 1:
			beast.off[[1, 2][i]] = true
	if n >= 3:
		var p: Array = [[112, 112], [122, 36]][mini(n, 4) - 3]
		beast.put(beast.ways.near(at(p[0], p[1])), 0.0)


func _ready_to_work() -> void:
	beast._claw_do = ""
	beast.film_over()
	beast.glow = -1.0
	beast.ask("droop", 0.0, 0.3)
	beast.ask("tired", 0.0, 0.2)
	beast.ask("brow", -0.45, 0.3)
	beast.lamps_on(true)
	beast.look_at_me = true
	beast.downed = false
	beast.mood = "fight"
	game.calm = false


## Your van is on the pile now.
func _no_van_here() -> void:
	if is_instance_valid(_van_body):
		_van_body.queue_free()
	game.blocks = game.blocks.filter(func(b): return b[0] != _van)
	_van.global_position = _pile_top
	_van.rotation = Vector3(0, float(PILES[0][2]) + PI * 0.5, 0)


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Find out who's been tidying up"
			hint = "Look at that pile on the lawn."
			aim = at(203, 189) + Vector3(0, 1.4, 0)
			aim_name = "A very neat pile"
			tasks = [["Have a look at the pile on the lawn", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.6, "from": at(150, 262) + Vector3(0, 52, 0), "to": at(164, 246) + Vector3(0, 40, 0), "at": at(200, 184) + Vector3(0, 6, 0), "fov": 52.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The port says somebody works there at night. Nobody has worked there since we threw Scorn out.", "s1")
			say("medic", "Whoever it is, they're very tidy.", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Switch off the Stacker"
			hint = "Shoot out its four lamps. Then it can't see you."
			aim_name = ""
			tasks = []
			beast.keep = KEEP[0]
			beast.calm_t = 2.5
			game.hud.tip("hunt7", "A dark shape on the ground is a container coming down: get out from under it. When the claw is after you, run and don't stop.", 9.0)
			say("heavy", "It took our van. It put our van ON TOP.", "w1", Vector3.INF, 0.7)
			say("sniper", "Those lamps are its eyes. Shoot them out, and it can't find us!", "w2", beast.eye(), 0.7)
			say("engineer", "Every machine has a red button. I can see four! One on each leg!", "w3", Vector3.INF, 0.7)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "After it!"
			hint = "Round the office and down the quay, past the red crane."
			beast.phase = 2
			beast.keep = KEEP[1]
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "Two legs to go"
			hint = "It's down at the buoys, at the south end of the quay."
			beast.phase = 3
			beast.keep = KEEP[2]
			if beast.mood != "own":
				beast.mood = "fight"
		5:
			title = ""
			hint = ""
			aim = Vector3.INF
			_goodbye()


func _soon(secs: float, what: Callable) -> void:
	_after.append([secs, what])


func _each(dt: float) -> void:
	for q in _after.duplicate():
		q[0] = float(q[0]) - dt
		if float(q[0]) <= 0.0:
			_after.erase(q)
			(q[1] as Callable).call()
	_hint_t -= dt
	_buttons()


func _hunting(_dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	if step == 1:
		_way_in(me, q)
		return
	aim = beast.global_position + Vector3(0, 7, 0) if me.distance_to(beast.global_position) > 45.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "THE CORE" if beast.core_open else "A LAMP: %d LEFT" % beast.lit()
	if beast.mood == "fight" and not beast.blind() and _hint_t <= 0.0:
		_hint_t = 15.0
		now("SHOOT OUT ITS LAMPS: %d LEFT" % beast.lit(), 5.0)


func _way_in(me: Vector3, q: Vector2) -> void:
	if q.x < 236.0 and not _told.has("crane"):
		_told["crane"] = true
		say("engineer", "That yellow crane. Was that there last week?", "t1", beast.global_position + Vector3(0, 8, 0))
		say("sniper", "Cranes don't walk about.", "t2")
	if me.distance_to(beast.global_position) < 5.5 and not _told.has("under"):
		_told["under"] = true
		game.bank.play("hit/metal", beast.global_position + Vector3(0, 10, 0), 0.0, 0.4)
		say("medic", "Did it just... tick?", "t3", Vector3.INF, 0.1)
	if q.x < 216.0 and not _told.has("pile"):
		_told["pile"] = true
		say("heavy", "A forklift. On a tractor. On a container. Who parks like that?", "t4", _pile_top)
	if q.x < 206.5 or me.distance_to(_pile_top) < 14.0:
		_meet_it()


# ---------------------------------------------------------------- more cargo
func _meet_it() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	game.calls._queue.clear()
	var v := _van.global_position
	var b := at(226, 188)
	var pile := _pile_top
	var c := at(PILES[0][0] + 14.5, PILES[0][1] - 0.5)
	play_film([
		{"secs": 3.5, "from": b + Vector3(-15.5, 1.3, 3.6), "to": b + Vector3(-14.5, 1.5, 3.2), "at": func() -> Vector3: return beast.eye() + Vector3(0, -2.2, 0), "fov": 56.0, "text": "Ding-dong.", "run": func() -> void:
			beast.put(b, PI * 0.5)
			beast._claw_do = ""
			beast.ask("tired", 0.0, 1.0)
			beast.ask("droop", 0.0, 0.8)
			beast.ask("brow", 0.5, 0.8)
			beast.glow = 0.5
			game.big_sound("crane_servo", beast.eye(), 6.0, 0.7)
			_soon(0.8, func() -> void: beast.announce("PLEASE STAND CLEAR.", 5))},
		{"secs": 4.2, "from": v + Vector3(-3.0, 1.2, 12.5), "to": v + Vector3(-3.6, 1.5, 13.4), "at": func() -> Vector3: return v.lerp(_van.global_position, 0.6) + Vector3(-3.6, 4.4, 0), "fov": 72.0, "text": "That's our van.", "run": func() -> void:
			beast.put(at(228, 194.5), -PI * 0.5)
			beast.take_up(_van, 3.6, 2.7)
			all_do("_van_goes")
			_soon(1.95, func() -> void: game.bank.play("break/metal", v + Vector3(0, 2, 0), 6.0, 0.9))},
		{"secs": 4.4, "from": pile + Vector3(2.0, -5.5, 14.5), "to": pile + Vector3(3.4, -4.2, 13.4), "at": func() -> Vector3: return pile.lerp(beast.eye(), 0.45) + Vector3(0, 0.4, 0), "fov": 66.0, "text": "Neatly.", "run": func() -> void:
			beast.put(c, PI * 0.5)
			beast.claw.global_position = pile + Vector3(3.0, 8.5, 0)
			beast._film_move = {"node": _van, "do": "take", "t": 1.0, "secs": 1.0, "high": 2.7, "from": pile, "at": pile}
			beast._claw_do = "film"
			_van.rotation = Vector3(0, float(PILES[0][2]) + PI * 0.5, 0)
			beast.put_down(pile, 3.4)
			beast.ask("brow", 0.2, 0.3)
			_soon(3.0, func() -> void:
				game.bank.play("hit/metal", pile, 6.0, 0.6)
				game.big_sound("crane_chime", pile, 0.0, 1.2))},
		{"secs": 3.9, "from": c + Vector3(-16.0, 1.3, 7.5), "to": c + Vector3(-15.0, 1.5, 6.6), "at": func() -> Vector3: return beast.eye() + Vector3(0, -2.4, 0), "fov": 66.0, "name": true, "run": func() -> void:
			all_do("_no_van_here")
			beast.film_over()
			put_us(at(CHECKS[0][0], CHECKS[0][1]), -PI * 0.5)
			beast.ask("brow", -0.9, 0.5)
			beast.roar()
			beast.announce("MORE CARGO DETECTED.", 5)}],
		func() -> void:
			all_do("_no_van_here")
			beast.put(c, PI * 0.5)
			_ready_to_work()
			beast.target = lead
			_begin(2))


# ---------------------------------------------------------------- red buttons
## The four buttons are there to be pressed as long as it's blind.
func _buttons() -> void:
	if step < 2 or step > 4:
		return
	var next := -1                     # one marker, on the one nearest to you: four on top of each other say nothing
	var from: Vector3 = (lead if is_instance_valid(lead) else game.me).global_position
	for i in 4:
		if beast.can_press(i) and (next < 0 or beast.button_at(i).distance_to(from) < beast.button_at(next).distance_to(from)):
			next = i
	for i in 4:
		var id := "button%d" % i
		if beast.can_press(i):
			var p: Vector3 = beast.button_at(i)
			var stand := Vector3(p.x, beast.global_position.y + 0.9, p.z)
			var has := false
			for u in game.uses:
				if str(u["id"]) == id:
					u["pos"] = stand
					has = true
					if i == next:
						u["mark"] = "Red button"
					else:
						u.erase("mark")
			if not has:
				game.uses.append({"id": id, "pos": stand, "r": 2.5, "text": "Hold E: press the red button", "secs": {"easy": 0.8, "normal": 1.1, "hard": 1.3}[game.difficulty], "job": "run underneath, hold E", "button": i})
		elif has_job(id):
			job_gone(id)


func _used(u: Dictionary) -> void:
	if u.has("button"):
		beast.press(int(u["button"]), by())


func on_lamp(left: int) -> void:
	now("SHOOT OUT ITS LAMPS: %d LEFT" % left, 4.0)
	_hint_t = 12.0
	if left == 3 and not _told.has("l%d" % beast.phase):
		_told["l%d" % beast.phase] = true
		shout("sniper", ["One lamp out! Three more!", "That's one! Keep shooting!", "One down! Come on, the others!"][beast.phase - 1], beast.eye())


func on_blind() -> void:
	now("IT'S BLIND! RUN UNDER IT: HOLD E AT A RED BUTTON!", beast.dark_all, true)
	shout("engineer", ["It can't see! Run underneath! The red button! NOW!", "Lights out! Go, go, the button!", "It's dark! Under its legs, quick!"][beast.phase - 1] if not _told.has("b%d%d" % [beast.phase, beast.tricks_seen()]) else "Quick! The button!", beast.button_at(0), func() -> bool: return beast.blind())
	_told["b%d%d" % [beast.phase, beast.tricks_seen()]] = true


func on_light() -> void:
	if beast.mood == "fight" and step >= 2 and step <= 4:
		now("IT CAN SEE AGAIN. GET OUT FROM UNDER IT!", 3.5, true)
		_hint_t = 5.0


func on_pressed(_i: int, who: Node, n: int) -> void:
	tricks += 1
	for u in game.people():
		game.reward(u.uid, 25, "click!")
	if who:
		game.note_for(who.uid, "Leg %d is off" % n)


func on_core(fresh: bool) -> void:
	now("ITS BELLY IS OPEN! SHOOT THE CORE!", beast.stun_t, true)
	if fresh:
		shout("heavy", ["Click! One leg down! Shoot that glowing thing!", "Sorry for the inconvenience! Shoot the core!", "Three! One more button after this! Fire!"][clampi(beast.tricks_seen() - 1, 0, 2)], beast.core(), func() -> bool: return beast.core_open)


func on_grabbed(who: Node) -> void:
	if who.is_player:
		now_for(who, "YOU'RE CARGO NOW. YOU CAN STILL SHOOT!", 4.0, true)
	if who == game.me and game.people().size() == 1:
		shout("medic", "It's got you! Hang on! Shoot it in the eye!", Vector3.INF, func() -> bool: return beast.cargo != null)
	else:
		shout("medic", "It's got %s! It's picked up %s!" % [who.call_sign, who.call_sign], who.global_position, func() -> bool: return beast.cargo != null)


func on_look(who: Node) -> void:
	if who.is_player:
		now_for(who, "IT'S LOOKING AT YOU. SHOOT ITS LAMPS!", 3.2, true)


# ---------------------------------------------------------------- between the phases
func give_up(all := false) -> void:
	if is_instance_valid(beast) and (game.wire == null or all):
		beast.let_go()
	super.give_up(all)


func _phase_over(n: int) -> void:
	beast.roar()
	for i in 4:
		job_gone("button%d" % i)
	if n == 1:
		game.hud.banner("One leg is off", "It's limping away, down to the quay. After it!")
		shout("sniper", "It's going! Round the office, down to the quay!", at(124, 150))
		_soon(2.2, func() -> void: beast.announce("THE LAWN IS FULL. PLEASE USE THE QUAY.", 5))
		_soon(3.4, func() -> void: _off_to(at(112, 116), 3))
	else:
		game.hud.banner("Two legs are off", "Now it's going to the buoys, in the south!")
		shout("sniper", "It's off again! South, past the yellow crane!", at(125, 70))
		_soon(2.2, func() -> void: beast.announce("THE QUAY IS FULL. PLEASE FOLLOW THE BUOYS.", 5))
		_soon(3.4, func() -> void: _off_to(at(122, 38), 4))


func _off_to(p: Vector3, next: int) -> void:
	beast.keep = Rect2()
	beast.march(p)
	beast.marched.connect(func() -> void:
		if beast.mood == "own":
			beast.mood = "fight", CONNECT_ONE_SHOT)
	_begin(next)


func _beaten() -> void:
	for i in 4:
		job_gone("button%d" % i)
	game.hud.banner("All four legs are off!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- thank you for your patience
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	beast.let_go()
	beast._stop_act()
	beast.everywhere("_no_boxes")
	beast.film_over()
	beast.mood = "film"
	beast.downed = true
	beast.look_at_me = false
	beast.dark_t = 0.0
	beast.lamps_on(true)
	beast.ask("core", 0.0, 0.8)
	beast.ask("blind", 0.0, 0.5)
	beast.ask("droop", 0.15, 0.8)
	beast.ask("brow", 0.7, 0.8)
	beast.glow = 0.3
	var spot := beast.ways.near(at(120, 43))
	beast.put(spot, PI)
	var b := beast.global_position
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var there := _by(b + f * 11.5 - side * 1.5)
	var bird: Node3D = null
	var line_up := func() -> void:
		_stand_round(b + f * 14.0 + side * 6.5, (side + f * 0.6).normalized(), b + Vector3(0, 5, 0))
	play_film([
		{"secs": 4.4, "from": b + f * 20.0 - side * 4.0 + Vector3(0, 1.7, 0), "to": b + f * 19.0 - side * 3.4 + Vector3(0, 1.9, 0), "at": func() -> Vector3: return beast.eye() + Vector3(0, -2.8, 0), "fov": 60.0, "run": func() -> void:
			line_up.call()
			_van.rotation = Vector3(0, atan2(-side.x, -side.z), 0)
			_van.global_position = there + Vector3(0, 11.0, 0)
			beast.claw.global_position = there + Vector3(0, 13.7, 0)
			beast._film_move = {"node": _van, "do": "take", "t": 1.0, "secs": 1.0, "high": 2.7, "from": there, "at": there + Vector3(0, 11.0 - 7.0 + 2.7, 0)}
			beast._claw_do = "film"
			_soon(0.5, func() -> void: beast.announce("ALL LEGS ARE NOW CLOSED.", 5))},
		{"secs": 4.6, "from": there + f * 8.0 - side * 7.0 + Vector3(0, 1.5, 0), "to": there + f * 7.4 - side * 6.4 + Vector3(0, 1.7, 0), "at": func() -> Vector3: return _van.global_position.lerp(beast.eye(), 0.22) + Vector3(0, 0.8, 0), "fov": 62.0, "text": "It puts the last thing down very gently.", "run": func() -> void:
			beast.put_down(there, 3.8)
			beast.ask("brow", 0.3, 0.6)
			_soon(3.3, func() -> void:
				game.bank.play("hit/metal", there, 2.0, 0.7)
				game.big_sound("crane_chime", there, 0.0, 1.2))},
		{"secs": 6.4, "from": b + f * 20.0 - side * 7.0 + Vector3(0, 2.4, 0), "to": b + f * 18.0 - side * 5.6 + Vector3(0, 2.6, 0), "at": func() -> Vector3: return b + Vector3(0, lerpf(8.5, 3.4, smoothstep(0.0, 1.0, float(beast._pose.get("fold", 0.0)))), 0), "fov": 60.0, "text": "And it folds up, like a deckchair.", "run": func() -> void:
			_van.global_position = there
			beast.film_over()
			beast._claw_do = "asleep"
			beast.ask("droop", 0.0, 1.0)
			beast.ask("fold", 1.0, 3.6)
			beast.ask("tired", 1.0, 5.0)
			game.big_sound("crane_down", b + Vector3(0, 6, 0), 5.0, 0.7)
			beast.announce("THANK YOU FOR YOUR PATIENCE.", 5)
			_soon(3.5, func() -> void:
				game.big_sound("monster_step", b, 3.0)
				game.shake(b, 5.0)
				for i in 4:
					beast.everywhere("_steam_from", [i, 10]))
			for i in 4:
				_soon(4.2 + i * 0.4, func() -> void:
					beast.lamp_hp[3 - i] = 0.0
					beast._lamp[3 - i] = 0.0
					game.bank.play("reload/pistol", beast.eye(), 2.0, 0.7))
			beast.glow = 0.0}],
		func() -> void:
			beast.mood = "gone"
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "It gave us our van back!", "g1", Vector3.INF, 0.4)
	say("heavy", "It washed it, too.", "g2", Vector3.INF, 0.1)
	say("engineer", "Can we keep it?", "g3", Vector3.INF, 0.3)


# ---------------------------------------------------------------- the test player: under it when it's blind
func _auto_fight(me: Vector3) -> Vector3:
	var best := {}
	for u in game.uses:
		if u.has("button") and (best.is_empty() or (u["pos"] as Vector3).distance_to(me) < (best["pos"] as Vector3).distance_to(me)):
			best = u
	if not best.is_empty():
		auto_runs = true
		var p: Vector3 = best["pos"]
		var c := beast.global_position
		var in_ := c - p
		in_.y = 0.0
		return _by(p + in_.normalized() * 1.1)
	if beast._claw_do == "chase" and beast.target == game.me:
		auto_runs = true
		var away2: Vector3 = me - beast._claw_to
		away2.y = 0.0
		return _by(me + (away2.normalized() if away2.length() > 0.2 else beast.look()) * 9.0)
	var p2 := beast.global_position
	var away := me - p2
	away.y = 0.0
	if away.length() < 13.0 and not beast.core_open:
		return _by(p2 + away.normalized() * 19.0)
	if away.length() > 32.0 or not game.can_see(game.me, beast):
		return _by(p2 + away.normalized() * 16.0)
	return me
