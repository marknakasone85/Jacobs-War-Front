extends "res://scripts/line/mission_base.gd"
## Mission 13, The Fortress: everybody you helped comes to help you. The gorillas take the first gate, Lotus and Duchess the
## second, Flash opens the third from the inside. Then Scorn himself, alive, in zip ties. And then the end the owner asked for:
## the squad holds the landing pad, hundreds come to overrun it, and it IS overrun, until the jets come: "hold the line. This is
## the harbour, and we brought friends." They leave by helicopter with Scorn between them.

const Troop := preload("res://scripts/line/troop.gd")
const Horde := preload("res://scripts/line/horde.gd")
const Men := preload("res://scripts/line/soldier_model.gd")
const Strike := preload("res://scripts/line/airstrike.gd")
const MANY := {"easy": 60, "normal": 80, "hard": 100}          # on each of the mountain roads

var troop: Node3D
var _friends: Array = []           # animals that came along: {node, kind, st, home}
var _scorn: Node3D
var _boss: Node3D                  # him before you catch him: he looks out to sea, and turns round when you come in
var _boss_st := {"speed": 0.0}
var _bird: Node3D
var _horde: Node3D
var _film: Array = []              # what the camera shows: [seconds, from, to, zoom]
var _film_t := 0.0
var _film_secs := 26.7
var _said_t := 0.0
var _strikes := 0
var _air: Array = []


func shared() -> Array:
	return ["troop.friends", "troop.bananas", "troop.wild_t", "troop.rest_t"]


func shows() -> Array:
	return ["_army", "_army_falls", "_army_runs", "_army_pace", "_shoot_film", "_bye_film", "_jets", "_watch", "_flash_stands", "_finale", "_finale_over", "_dust_at"]


## With friends (wire.gd): the animals who came along walk on the host's computer.
func cast() -> Array:
	return _friends.map(func(f): return [f["node"], f["st"]])


func play(i: int, doing: Dictionary, dt: float, sp: float) -> void:
	doing["speed"] = sp
	Animals.animate(_friends[i]["node"], doing, dt)


## A friend's computer, every step.
func _follow(dt: float) -> void:
	super(dt)
	_boss_look(dt)
	if _bird == null and not carriers.is_empty():
		_bird = carriers[-1]
	for w in (level.get("weak") if level.get("weak") is Array else []):
		w["later"] = step == 1 and _phase == 0


func _set_up() -> void:
	_check = _spot("beach")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for b in level.spots.get("bananas", []):
		game.finds.add("banana", b)
	for p in plan.get("aa", []):
		add_mount("aa", _pt(p.slice(0, 2)), float(p[2]), PI)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.5)
	troop = Troop.new()
	game.add_child(troop)
	var homes := []
	for i in 6:
		homes.append(_by(_spot("beach"), Vector3(-8 + i * 2.6, 0, 5)))
	troop.setup(game, homes)
	troop.wall_down.connect(_wall_fell)
	for q in [["elephant", "lotus"], ["duchess", "duchess"], ["saint_bernard", "bruno"], ["llama", "carmen"], ["kangaroo", "matilda"], ["polar_bear", "snowball"], ["barnaby", "barnaby"]]:
		var kind: String = q[0]
		var s = level.spots.get(q[1], null)
		if kind == "" or not s is Vector3:
			continue
		var n: Node3D = Animals.build(kind, 1)
		game.add_child(n)
		n.global_position = s
		var look: Vector3 = _spot("beach") - (s as Vector3)          # they're looking at you when you turn round
		n.rotation.y = atan2(-look.x, -look.z)
		_friends.append({"node": n, "kind": kind, "name": q[1], "st": {"speed": 0.0}, "way": PackedVector3Array(), "i": 0, "v": 0.0})
	if game.wire:
		game.wire.cast("troop", troop)
		game.wire.cast("friends", self)


func _ride() -> void:
	put_us(_by(_spot("beach")), 0.0)
	say("hq", "All call signs, Home Plate. This is his island. He knows you're coming, and he thinks you're alone.", "r1")
	say("hq", "Look behind you.", "r2")
	say("heavy", "Is that Tumbo? He brought everybody!", "r3")
	_begin.call_deferred(1)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_troop_on()
			title = "Take the beach"
			hint = "They're up on the wall. Clear it, so Tumbo can get close."
			_ring(1)
			for w in (level.get("weak") if level.get("weak") is Array else []):
				w["later"] = true
			aim_name = ""
			say("sniper", "They're all along the wall! Tumbo can't get near it like this.", "a1", _spot("gate2"), 0.8)
		2:
			_check = _by(_spot("ring2"))
			title = "The second gate"
			hint = "Helicopters! Get to an anti-air gun. The gate needs somebody heavier than you."
			_ring(2)
			_air = [add_heli(_spot("ring2"), _spot("ring2") + Vector3(150, 40, -80), 46.0, 22.0)]
			if game.difficulty != "easy":
				_air.append(add_heli(_spot("ring2"), _spot("ring2") + Vector3(-160, 46, -60), 56.0, 27.0))
			aim_name = "Anti-air gun"
			say("sniper", "Two birds coming round the mountain!", "b1", _spot("ring2") + Vector3(60, 25, -40), 0.9)
		3:
			_check = _by(_spot("ring3"))
			title = "Hold the gate"
			hint = "The next lot is coming out through the hole. Let them come to you."
			_ring(3)
			aim = _spot("gate2")
			aim_name = "Second gate"
			_come(7, _spot("ring3"), _spot("ring2"), ["e_storm", "e_rifle", "e_storm"])
			_come_later(15.0, 7, _spot("ring3"), _spot("ring2"), ["e_rifle", "e_armor", "e_storm"])
			say("heavy", "Here they come, out of the hole! Thank you, Lotus!", "c0", _spot("gate2"), 0.9)
		4:
			_check = _by(_spot("ring3"))
			title = "Get Scorn"
			hint = "The control room, at the very top of the stairs."
			aim = _spot("scorn")
			aim_name = "Control room"
			_houses("keep", 6, _spot("ring3"), ["e_armor", "e_storm", "e_rifle", "e_mg", "e_armor"])
			_guards("keep", ["e_armor", "e_storm", "e_armor", "e_storm"])
			if (plan.get("groups", {}) as Dictionary).has("court"):
				_houses("court", 2, _spot("ring3"), ["e_rifle", "e_mg", "e_sniper"])
			game.uses.append({"id": "scorn", "pos": _spot("scorn"), "r": 2.6, "text": "Hold E: zip ties", "secs": 1.6, "mark": "Magnus Scorn", "job": "hold E there"})
		5:
			_check = _by(_spot("pad"))
			title = "To the landing pad"
			hint = "Up to the top terrace. The helicopter needs a few minutes."
			aim = _spot("pad")
			aim_name = "Landing pad"
			_come(8, _from("stairs"), _spot("pad"), ["e_storm", "e_rifle", "e_armor"])
		6:
			_check = _by(_spot("pad"))
			title = "Hold the line"
			hint = "Everything he has left is on its way up. Hold the landing pad."
			_hold = 5.0
			_wave = 1
			_phase = 0


func _ring(k: int) -> void:
	_guards("ring%d" % k, ["e_rifle", "e_storm", "e_armor", "e_rifle", "e_mg", "e_rocket"])
	_houses("ring%d" % k, 2, _spot("beach"), ["e_rifle", "e_sniper", "e_storm", "e_mg"])


func _troop_on() -> void:
	troop.friends = true
	for a in troop.apes:
		if a["job"] != "ride":
			a["job"] = "follow"
			a["st"]["sit"] = false


func _weak_marks(r: int) -> void:
	for w in (level.get("weak") if level.get("weak") is Array else []):
		if int(w["ring"]) == r and not bool(w["broken"]):
			game.uses.append({"id": "weak_" + str(w["id"]), "pos": (w["pos"] as Vector3) + Vector3(0, 1.4, 0), "r": 0.0, "text": "", "secs": 1.0, "mark": "Weak wall", "job": "look at it, press F"})


func _wall_fell(id: String) -> void:
	game.uses = game.uses.filter(func(u): return not str(u["id"]).begins_with("weak_"))
	if step == 1:
		game.hud.banner("The first wall is down!", "Everybody through!")
		say("heavy", "Knock knock, Mr. Scorn.", "a3", Vector3.INF, 0.7)
		_begin(2)
	elif id != "":
		pass


func _skipped(n: int) -> void:
	_troop_on()
	game.uses = game.uses.filter(func(u): return not str(u["id"]).begins_with("weak_"))
	if n >= 2:
		for w in (level.get("weak") if level.get("weak") is Array else []):
			if not bool(w["broken"]):
				act("break_wall", [str(w["id"])])
				w["broken"] = true
	if n >= 3:
		act("open_gate", ["gate2"])
	if n >= 4:
		act("open_gate", ["gate3"])
	if n >= 5:
		_catch(false)


func _run(dt: float, me: Vector3) -> void:
	_animals(dt)
	_he_waits(dt, me)
	match step:
		1:
			if _phase == 0:                    # first the people on the wall
				var up := _left()
				counter = "%d left on the wall" % up
				aim = _nearest_foe(me) if up <= 4 and up > 0 else level.near(_spot("beach").lerp(_spot("ring2"), 0.45)) + Vector3(0, 3.0, 0)
				_flush(dt, up)
				if up <= 2 or _t > 150.0:
					_phase = 1
					_t = 0.0
					counter = ""
					title = "The first gate"
					hint = "Look at the weak wall and press F. Tumbo has been looking forward to this."
					aim_name = "First wall"
					for w in (level.get("weak") if level.get("weak") is Array else []):
						w["later"] = false
					_weak_marks(0)
					game.hud.banner("The beach is ours", "Now Tumbo. Look at the weak wall and press F.")
					say("medic", "Tumbo is cracking his knuckles. Can gorillas do that?", "a2", Vector3.INF, 0.6)
				return
			var best := Vector3.INF
			for w in (level.get("weak") if level.get("weak") is Array else []):
				if int(w["ring"]) == 0 and not bool(w["broken"]) and (best == Vector3.INF or me.distance_to(w["pos"]) < me.distance_to(best)):
					best = w["pos"]
			aim = best + Vector3(0, 1.4, 0) if best != Vector3.INF else _spot("ring2")
			if best == Vector3.INF:
				_begin(2)
		2:
			_second(me)
		3:
			_third(me)
		4:
			counter = "Floor %d" % (level.floor_of(me) + 1) if level.has_method("floor_of") and level.floor_of(me) >= 0 else ""
		5:
			counter = "%d m to the pad" % int(me.distance_to(aim))
			if me.distance_to(aim) < 9.0:
				_begin(6)
		6:
			_last_stand(dt, me)


# ---- 2: helicopters, then two very heavy friends
func _second(me: Vector3) -> void:
	_air = _air.filter(func(h): return is_instance_valid(h) and h.alive)
	if _phase == 0:
		tasks = [["Shoot down the helicopters", _air.is_empty(), "anti-air gun: hold E to use it"], ["Open the second gate", false, ""]]
		aim = _air[0].global_position if not _air.is_empty() else _spot("gate2")
		if _air.is_empty() or _t > 200.0:
			_phase = 1
			_t = 0.0
			for f in _friends:
				if f["name"] in ["lotus", "duchess"]:
					f["way"] = level.path((f["node"] as Node3D).global_position, _spot("gate2") + Vector3(3.0 if f["name"] == "lotus" else -3.0, 0, 5))
					f["i"] = 0
			title = "Make room for Lotus and Duchess"
			hint = "They're coming up the road, and they aren't stopping for a gate."
			game.hud.banner(title, hint)
			say("medic", "Lotus and Duchess are coming through! MOVE!", "b2", _spot("gate2"), 0.9)
	elif _phase == 1:
		tasks = [["Shoot down the helicopters", true, ""], ["Open the second gate", false, "keep clear of it"]]
		aim = _spot("gate2")
		aim_name = "Second gate"
		var there: bool = _friends.all(func(f): return not f["name"] in ["lotus", "duchess"] or int(f["i"]) >= f["way"].size())
		if there and _t > 3.0 or _t > 45.0:
			_phase = 2
			_t = 0.0
			act("open_gate", ["gate2"])
			var p := _spot("gate2")
			game.bank.play("break/metal", p, 10.0, 0.5)
			game.bank.play("big/howitzer_short", p, -4.0, 0.7)
			game.shake(p, 16.0)
			all_do("_dust_at", [p + Vector3(0, 1.5, 0)], false)
			game.hud.banner("The second gate is flat!", "Lotus didn't even slow down.")
			_begin(3)


# ---- 3: Flash
func _third(me: Vector3) -> void:
	if _phase == 0:                            # out through the hole they come
		counter = "%d left" % _left()
		aim = _spot("gate2") if _left() > 4 else _nearest_foe(me)
		_flush(get_physics_process_delta_time(), _left())
		if _left() <= 3 and _t > 17.0 or _t > 130.0:
			_phase = 3
			_t = 0.0
			title = "The third gate"
			hint = "No way through and no way over. But somebody is already inside."
			aim = _spot("gate3")
			aim_name = "Third gate"
			say("engineer", "Solid steel. We'd need somebody on the inside. Somebody nobody ever notices.", "c1", _spot("gate3"))
	elif _phase == 3:
		counter = "%d m to the gate" % int(me.distance_to(aim))
		if me.distance_to(aim) < 12.0 and _t > 6.0:
			_phase = 4
			_t = 0.0
			title = "Give Flash time"
			hint = "He's walking to the lever, as fast as he can. They're coming up behind you!"
			game.hud.banner("Somebody is inside: FLASH!", "He's on his way to the lever. Hold them off.")
			say("sniper", "Did you hear that? Like a very... slow... slide whistle.", "c2", _spot("gate3"))
			game.bank._sets.merge((load("res://scripts/line/sloth_sounds.gd") as GDScript).all(), true)
			game.bank.play("sloth/up", _spot("gate3"), 10.0)
			_come(6, _spot("ring2"), _by(_spot("gate3"), Vector3(0, 0, 9)), ["e_rifle", "e_storm", "e_rifle"])
			_come_later(16.0, 6, _spot("ring2"), _by(_spot("gate3"), Vector3(0, 0, 9)), ["e_storm", "e_armor", "e_rifle"])
			say("medic", "Behind us! They came round through Tumbo's hole!", "c5", _spot("ring3"), 0.8)
	elif _phase == 4:                          # nine metres at Flash speed
		var walk := maxf(0.0, 9.0 - _t * 0.21)
		progress = clampf(1.0 - walk / 9.0, 0.0, 1.0)
		progress_text = "Flash: %.1f m to the lever" % walk
		counter = "%d left" % _left() if _left() > 0 else ""
		aim = _spot("gate3")
		if _t > 21.0 and not _said.has("nap"):
			_said["nap"] = true
			say("engineer", "Has he stopped?", "c6")
			say("medic", "He's thinking.", "c7")
		if walk <= 0.0:
			_phase = 1
			_t = 0.0
			progress = -1.0
			aim_name = ""
			game.bank.play("sloth/up", _spot("gate3"), 10.0)
	elif _phase == 1:
		counter = ""
		if _t > 1.8 and not _said.has("slap3"):
			_said["slap3"] = true
			game.bank.play("sloth/slap", _spot("gate3"), 18.0)
			game.shake(_spot("gate3"), 9.0)
		if _t > 3.6:
			_phase = 2
			act("open_gate", ["gate3"])
			game.bank.play("door/metal_open", _spot("gate3"), 6.0, 0.7)
			all_do("_flash_stands")
			game.hud.banner("Flash opened the gate!", "The gatekeeper is seeing stars.")
			say("engineer", "How long has he been in there?", "c3")
			say("medic", "Since level seven, I think.", "c4")
			_begin(4)


# ---- 4: Magnus Scorn
func _flash_stands() -> void:
	var n: Node3D = Animals.build("flash" if Animals.kinds().has("flash") else "sloth", 0)
	game.add_child(n)
	n.global_position = _by(_spot("gate3"), Vector3(1.5, 0, -3.0))
	_friends.append({"node": n, "kind": "flash", "name": "flash", "st": {"speed": 0.0, "wave": true}, "way": PackedVector3Array(), "i": 0, "v": 0.0})


func _dust_at(p: Vector3) -> void:
	troop._dust(p, 30, 2.2, Color(0.62, 0.58, 0.5, 0.6))


func _used(u: Dictionary) -> void:
	if str(u["id"]) != "scorn":
		return
	game.uses.erase(u)
	_catch(true)
	_begin(5)


## Magnus Scorn, before you catch him. Every computer has its own one: he turns to whoever is nearest.
func _boss_look(dt: float) -> void:
	if step != 4 or _scorn != null or not level.spots.get("scorn", null) is Vector3:
		if is_instance_valid(_boss):
			_boss.queue_free()
			_boss = null
		return
	if _boss == null:
		_boss = Men.build_soldier("assault", 0, "scorn_boss")
		game.add_child(_boss)
		_boss.global_position = _spot("scorn")
		var sea: Vector3 = _spot("beach") - _spot("scorn")
		_boss.rotation.y = atan2(-sea.x, -sea.z)
	var me: Vector3 = nearest_of_us(_boss.global_position).global_position
	var d := _boss.global_position.distance_to(me)
	if d < 40.0:
		if d < 7.5:
			var to := me - _boss.global_position
			_boss.rotation.y = lerp_angle(_boss.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 1.6))
			_boss_st["look_at"] = _boss.to_local(me + Vector3(0, 1.6, 0))
		Men.animate_soldier(_boss, _boss_st, dt)


func _he_waits(dt: float, _me: Vector3) -> void:
	_boss_look(dt)
	if _boss == null:
		return
	var d := _boss.global_position.distance_to(nearest_of_us(_boss.global_position).global_position)
	for u in game.uses:
		if str(u["id"]) == "scorn":
			aim = Vector3.INF if d < 8.0 else _spot("scorn")          # no marker in front of his face
			if d < 8.0:
				u.erase("mark")
			else:
				u["mark"] = "Magnus Scorn"
	if d < 7.5 and not _said.has("boss"):
		_said["boss"] = true
		game.calls.say("Scorn", "You're late. I expected you at midnight.", 5, "", 0.0, _boss.global_position)


func _catch(loud: bool) -> void:
	if is_instance_valid(_boss):
		_boss.queue_free()
		_boss = null
	_scorn = captive("scorn", _by(_spot("scorn")), 5.0 if loud else 0.0)          # there he stands, in zip ties
	if not loud:
		return
	game.bank.play("reload/pistol", _spot("scorn"), 6.0, 0.7)
	game.hud.banner("You have Magnus Scorn!", "Alive, and in zip ties. Now get him out of here.")
	game.calls.say("Scorn", "You took five kings. Kings are cheap. I have an army.", 5, "", 0.0, _spot("scorn"))
	say("heavy", "Five kings, one bald man. Good day at work.", "s2")
	say("hq", "I don't believe it. All call signs: get him to the landing pad. Your ride is coming.", "s3", _spot("pad"), 0.7)


# ---- 6: hold the line
func _last_stand(dt: float, me: Vector3) -> void:
	_said_t += dt
	match _phase:
		0:                                     # the first waves are like every wave before
			_phase = 1
			_t = 0.0
			_hold = 5.0
			say("hq", "Four minutes to the helicopter. Hold that pad.", "p1", Vector3.INF, 0.7)
			_come(9, _from("stairs"), _spot("pad"), ["e_rifle", "e_storm", "e_rifle"])
			_come(5, _from("west"), _spot("pad"), ["e_storm", "e_armor"])
			_come_later(16.0, 7, _from("stairs"), _spot("pad"), ["e_rifle", "e_storm", "e_rifle"])
		1:
			_pad_state(dt, me, "Wave 1")
			if _left() <= 1 and _t > 8.0 or _t > 100.0:
				_phase = 2
				_t = 0.0
				supply(_spot("pad"), "padcrate")
				_come(9, _from("west"), _spot("pad"), ["e_armor", "e_rifle", "e_storm"])
				_come(9, _from("east"), _spot("pad"), ["e_rifle", "e_rocket", "e_storm"])
				_come_later(18.0, 8, _from("stairs"), _spot("pad"), ["e_storm", "e_armor", "e_rifle"])
				say("sniper", "Both sides! Same as always. ...What's that noise?", "p2", _from("west"), 0.8)
		2:
			_pad_state(dt, me, "Wave 2")
			if _left() <= 3 and _t > 10.0 or _t > 110.0:
				_phase = 3
				_t = 0.0
				all_do("_army", [randi() % 100000, 46.0 if (level.spots.get("film", []) as Array).size() >= 2 else 0.0, game.clock])
				title = "Hold the line"
				hint = ""
				counter = ""
				var f: Array = level.spots.get("film", [])
				if f.size() >= 2:
					_all_film([[4.6, f[0][0], f[0][1], f[0][2]], [4.0, f[1][0], f[1][1], f[1][2]]])
				else:
					_all_film([[4.2, _cam_of(0), _horde_at(0), 50.0], [3.6, _cam_of(1), _horde_at(1), 46.0]])
				say("sniper", "The mountain. It's opening. There are... I can't count them.", "p3", _horde_at(0), 1.0)
				say("medic", "That's not a wave. That's all of them.", "p4")
				game.calls.say("Scorn", "I told you. An army.", 5, "", 0.0)
		3:                                     # more than anybody can stop
			counter = "%d of them" % _horde.left()
			_shoot_at_horde()
			if _t > 12.0 and _left() < 10 and not _said.has("x1"):
				_said["x1"] = true
				_come(12, _from("stairs"), _spot("pad"), ["e_storm", "e_rifle", "e_armor"])
			if _t > 20.0 and not _said.has("x2"):
				_said["x2"] = true
				say("heavy", "I'm out of ammo! No I'm not! ...Now I am!", "p5", Vector3.INF, 1.0)
				_come(10, _from("west"), _spot("pad"), ["e_storm", "e_rifle"])
			progress = clampf(1.0 - _horde.front() * 1.02, 0.0, 1.0)
			progress_text = "The line"
			if _horde.front() > 0.86 or _t > 48.0:
				_phase = 4
				_t = 0.0
				progress = -1.0
				counter = ""
				title = "OVERRUN"
				hint = ""
				game.hud.banner("OVERRUN", "They're through on every side.")
				game.calls.say(HQ, "All call signs... Home Plate is overr...", 5, "", 0.0)
				game.bank.play_flat("weather/siren", -6.0, 0.7)
				all_do("_army_pace", [1.5])        # right up to the edge of the pad
				_strikes = 0
		4:                                     # static. A crackle. And then:
			_shoot_at_horde()
			if _t > 4.6 and not _said.has("f0"):
				_said["f0"] = true
				Sfx.music_sting("capture")
				game.calls.say("The harbour", "Hold the line. This is the harbour, and we brought friends.", 5, "", 0.0)
				title = "HOLD THE LINE"
				game.hud.banner("HOLD THE LINE", "")
			if _t > 8.5:
				_phase = 5
				_t = 0.0
				_air_support()
		5:
			_after_film(dt)
		6:
			counter = "%d m to the helicopter" % int(me.distance_to(aim))
		7:
			var bye: Array = level.spots.get("bye", [])
			if _t > 3.6 and bye.size() >= 2 and not _said.has("bye"):       # the last pictures: off into the sun, and the island behind them
				_said["bye"] = true
				all_do("_bye_film", [], false)
			if _t > (14.0 if bye.size() >= 2 else 11.0):
				_finish()


func _pad_state(dt: float, me: Vector3, what: String) -> void:
	var c := _spot("pad")
	counter = "%s: %d left" % [what, _left()]
	aim = c if _left() > 3 else _nearest_foe(c)
	aim_name = ""
	_flush(dt, _left())
	if me.distance_to(c) > 34.0:
		game.hud.tip("padback", "Get back to the landing pad! They want it.", 5.0)


## Your bullets count against the army as well: where you shoot into it, some of them fall.
func _shoot_at_horde() -> void:
	if Engine.get_physics_frames() % 6 != 0:
		return
	for u in game.people():
		if u.fired_t <= 0.0:
			continue
		var e: Array = game.eyes_of(u)
		var q := PhysicsRayQueryParameters3D.create(e[0], e[0] + e[1] * 260.0, 1)
		var h: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty():
			continue
		var n: int = _horde.fall(h["position"], 2.2)
		if n > 0:
			tell_all("_army_falls", [h["position"], 2.2])
		if u == game.me:
			game.stats["kills"] += n
		elif n > 0:
			game.wire.tell_to(u.peer, "fell", [mini(n, 30)])


func _horde_at(i: int) -> Vector3:
	var w: Array = level.spots.get("horde_ways", [])
	if w.is_empty():
		return _spot("pad")
	var a: Array = Array(w[i % w.size()])
	return a[a.size() / 3]


func _cam_of(i: int) -> Vector3:
	var c: Array = level.spots.get("cams", [])
	return c[i % c.size()] if not c.is_empty() else _spot("pad") + Vector3(0, 14, 24)


# ---- the jets, wave after wave, and the camera wherever it's best
## The army on every computer: the same soldiers at the same places (whoever comes in later sees them as far along as they are).
func _army(luck: int, along: float, began: float) -> void:
	seed(luck)
	_horde = Horde.new()
	game.add_child(_horde)
	_horde.setup(game, level.spots.get("horde_ways", []), int(MANY.get(game.difficulty, 80)))
	randomize()
	_horde.ahead(along + clampf(game.clock - began, 0.0, 90.0) * Horde.RUN)


func _army_falls(p: Vector3, r: float) -> void:
	if is_instance_valid(_horde):
		_horde.fall(p, r)


func _army_runs() -> void:
	if is_instance_valid(_horde):
		_horde.flee()


func _army_pace(k: float) -> void:
	if is_instance_valid(_horde):
		_horde.pace = k


func _all_film(cuts: Array) -> void:
	all_do("_shoot_film", [cuts], false)


func _bye_film() -> void:
	var bye: Array = level.spots.get("bye", [])
	if bye.size() >= 2 and is_instance_valid(_bird):
		_shoot_film([[4.6, bye[0][0], _bird, bye[0][2]], [6.0, bye[1][0], bye[1][1], bye[1][2]]])


## Everybody watches.
func _watch(on: bool) -> void:
	game.playing = not on


## Three jets along a line.
func _jets(a: Vector3, b: Vector3) -> void:
	var s := Strike.new()
	game.add_child(s)
	s.run(game, a, b, 10, func(p: Vector3, r: float) -> void:
		if game.wire and not game.wire.host:          # (whom it hits, the host says)
			return
		_strikes += _horde.fall(p, r)
		tell_all("_army_falls", [p, r]))


func _shoot_film(cuts: Array) -> void:
	_film = cuts
	_film_t = 0.0


const LEAD := 2.6                          # a jet needs 3.4 s to its first bomb: the camera is there a second before
const CUT := 4.3

func _air_support() -> void:
	all_do("_watch", [true], false)            # you watch this one
	all_do("_army_pace", [0.8])
	var runs: Array = level.spots.get("strikes", [])          # [from, to, camera, look, zoom]: the place knows where the sea is
	if runs.is_empty():
		var ways: Array = level.spots.get("horde_ways", [])
		for i in ways.size():
			var w: Array = Array(ways[i])
			var a: Vector3 = w[int(w.size() * 0.30)]
			var b: Vector3 = w[w.size() - 1].lerp(w[w.size() - 2], 0.75)
			runs.append([a, b, _cam_of(i), a.lerp(b, 0.5), [52.0, 40.0, 34.0, 46.0][i % 4]])
	var sun: Array = level.spots.get("sun_cam", [_cam_of(9), _spot("pad"), 46.0])
	var cuts := [[LEAD, sun[0], sun[1], sun[2]]]
	for i in runs.size():
		var e: Array = runs[i]
		get_tree().create_timer(0.3 + i * CUT, true, true).timeout.connect(func() -> void: all_do("_jets", [e[0], e[1]], false))
		cuts.append([CUT, e[2], e[3], e[4]])
	_film_secs = LEAD + CUT * runs.size() + 5.2
	for u in game.foes():
		if u.brain:
			u.brain.scare(_spot("pad"), 20.0)
	cuts.append([5.0, _cam_of(9), _spot("pad"), 46.0])
	_all_film(cuts)
	var voices := [["The rooftops", "This is the rooftops. Trams are running late, jets aren't."], ["Avalanche Station", "Avalanche Station here. Your mountain needs some work. Let us help."], ["The rangers", "Rangers. The zebras say hello."], ["The village", "The village on stilts. Everybody with a boat is out here. Look at the sea."]]
	for i in voices.size():
		get_tree().create_timer(1.5 + i * 4.0, true, true).timeout.connect(func() -> void: game.calls.say(voices[i][0], voices[i][1], 5, "", 0.0))


func _after_film(_dt: float) -> void:
	if _t < _film_secs:
		return
	for u in game.foes():                       # nobody feels like fighting any more
		if u.brain:
			u._die(Vector3.ZERO, "gave up", false)
	all_do("_army_runs")                        # whoever is left runs home
	act("dawn", [1.0, 5.0])                     # and the sun is up
	all_do("_watch", [false], false)
	_phase = 6
	_t = 0.0
	say("sniper", "Splash. Splash ALL of them.", "z1")
	say("heavy", "Who... who was that?", "z2")
	say("hq", "Everybody. That was everybody. Your ride is landing, all call signs.", "z3", _spot("pickup"))
	game.calls.say("Scorn", "...", 5, "", 0.0)
	title = "Get on the helicopter"
	hint = "Bring Scorn. The animals have already taken the good seats."
	aim = _spot("pickup")
	aim_name = "Helicopter"
	game.hud.banner("The line held.", "Get on the helicopter.")
	var p := _spot("pickup")
	_bird = carrier("heli", p + Vector3(120, 50, 140))
	_bird.go([p + Vector3(120, 50, 140), p + Vector3(20, 14, 26), p + Vector3(0, 6.0, 0), p + Vector3(0, 0.9, 0)], 17.0)
	_bird.arrived.connect(func() -> void:
		offer_ride(_bird, p, "get on, with Scorn", "Helicopter", _away), CONNECT_ONE_SHOT)


func _away() -> void:
	_phase = 8
	title = ""
	hint = ""
	counter = ""
	aim = Vector3.INF
	if _scorn:
		_scorn.board(_bird, Vector3(0.0, 0.05, 0.4))
	if not game.auto or Settings.has_arg("farewell"):          # everybody together, before you go (finale.gd)
		tell_all("_finale")
		await _finale()
		tell_all("_finale_over")
	_phase = 7
	_t = 0.0
	var p: Vector3 = _bird.global_position
	_bird.go([p, p + Vector3(0, 16, 0), p + Vector3(60, 30, 70), p + Vector3(190, 60, 220), p + Vector3(420, 90, 460)], 15.0)
	say("medic", "Everybody's here. Everybody's fine. I'm almost disappointed.", "z5")
	say("hq", "Thank you, all call signs. Go home.", "z6")


func _finale() -> void:
	game.playing = false
	farewell = (load("res://scripts/line/finale.gd") as GDScript).new()
	game.add_child(farewell)
	farewell.play(game, "", "")
	await farewell.finished
	farewell = null
	game.playing = true


## The host has seen enough: on with it, for everybody.
func _finale_over() -> void:
	if is_instance_valid(farewell):
		farewell._end()


func film() -> bool:
	return not _film.is_empty()


## The camera belongs to the film while there is one.
func camera(dt: float) -> bool:
	if _film.is_empty():
		return super.camera(dt)
	_film_t += dt
	var c: Array = _film[0]
	var k := clampf(_film_t / float(c[0]), 0.0, 1.0)
	var from: Vector3 = c[1]
	if c[2] is Node3D and not is_instance_valid(c[2]):
		_film.clear()
		return super.camera(dt)
	var to: Vector3 = (c[2] as Node3D).global_position if c[2] is Node3D else c[2]          # (somebody who moves)
	game.cam.global_position = from + (Vector3.ZERO if c[2] is Node3D else (to - from) * 0.05 * k) + Vector3(sin(_film_t * 9.0), cos(_film_t * 7.0), 0) * 0.03 * game._shake
	game.cam.look_at(to + Vector3(0, 1.5, 0), Vector3.UP)
	game.cam.fov = lerpf(float(c[3]), float(c[3]) * 0.86, k)
	if _film_t >= float(c[0]):
		_film.pop_front()
		_film_t = 0.0
		if _film.is_empty():
			game.cam.fov = Settings.fov
	return true


# ---- the animals that came along
func _animals(dt: float) -> void:
	for f in _friends:
		var n: Node3D = f["node"]
		if not game.near_camera(n.global_position, 120.0) and f["way"].is_empty():
			continue
		var way: PackedVector3Array = f["way"]
		var want := 0.0
		if int(f["i"]) < way.size():
			var to := way[int(f["i"])] - n.global_position
			to.y = 0.0
			if to.length() < 1.2:
				f["i"] = int(f["i"]) + 1
			else:
				want = 6.0
				n.global_position += to.normalized() * float(f["v"]) * dt
				var g: Dictionary = game.ground_under(n.global_position + Vector3(0, 1.0, 0))
				if not g.is_empty():
					n.global_position.y = lerpf(n.global_position.y, g["position"].y, minf(1.0, dt * 10.0))
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, dt * 4.0))
		f["v"] = move_toward(float(f["v"]), want, dt * 5.0)
		f["st"]["speed"] = float(f["v"])
		Animals.animate(n, f["st"], dt)


func _animal_key() -> void:
	var t: String = troop.order(troop.look(by()), by())
	if t != "":
		game.hud.note(t)


func f_hint() -> String:
	if troop == null or not troop.friends or troop.wild_t > 0.0 or not _film.is_empty():
		return ""
	var w: Dictionary = troop.look()
	if w.is_empty():
		return ""
	return "F: " + str({"wall": "break the wall", "truck": "turn it over", "tree": "shake the tree", "soldier": "send the gorillas"}[w["kind"]]) + (" (a banana first)" if troop.rest_t > 0.0 and troop.bananas > 0 else "")


func f_line() -> String:
	return "F: gorillas %s   bananas %d" % ["going wild" if troop.wild_t > 0.0 else ("resting %d s" % ceili(troop.rest_t) if troop.rest_t > 0.0 else "ready"), troop.bananas] if troop and troop.friends else ""


func goodbye() -> String:
	return ""                                  # they come along: the wall map does the goodbyes


# ---------------------------------------------------------------- the test player's plans
var _ape_t := 0.0


func _auto() -> Vector3:
	_ape_t -= game.get_physics_process_delta_time()
	if _ape_t <= 0.0 and troop.friends and troop.wild_t <= 0.0:
		var best := {}
		var bd := 45.0
		for c in troop._things():
			var d: float = game.me.global_position.distance_to(c["pos"]) * (0.2 if c["kind"] == "wall" and step == 1 else 1.0)
			if d < bd and (c["kind"] != "wall" or step == 1):
				bd = d
				best = c
		if not best.is_empty():
			_ape_t = 3.0
			troop.order(best)
	match step:
		1:
			return _by(aim - Vector3(0, 1.4, 0), Vector3(0, 0, 5))
		2:
			return _by(_spot("ring2"))
		3:
			return _by(_spot("gate3"), Vector3(0, 0, 5))
		4:
			return _spot("scorn")
		5:
			return _spot("pad")
		6:
			return _spot("pickup") if _phase == 6 else _by(_spot("pad"), Vector3(-3, 0, 2))
	return Vector3.INF
