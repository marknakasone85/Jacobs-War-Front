extends "res://scripts/line/mission_base.gd"
## Mission 2, Rooftops: you ride in on the skids of a small helicopter and shoot the roofs clear while it circles, land on the
## highest terrace, go down over the roofs, slide down a wire to the viewpoint, blow up two ammo trucks, hold the tram stop,
## get back on the helicopter for a run along the river, land at the customs hall, and leave by boat with the second file.
## New here: riding and shooting, roofs as a way through, the wire, and Pip the pigeon, who shows you where everybody is (F).

const Models := preload("res://scripts/battle/models.gd")
const TruckModel := "res://scripts/line/truck_model.gd"
const PIP_REST := 40.0            # seconds before Pip flies again
const PIP_SEES := 48.0            # metres round where it circles

var _bird: Node3D                 # the helicopter you ride on
var _landing_now := false
var _parked: Array = []           # ammo trucks: {id, node, pos, up}
var _pip_t := 0.0
var _pip_home := Vector3.ZERO
var _pip_look := 0.0
var _slid := false


func _set_up() -> void:
	_check = _spot("landing")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	var w: Array = level.spots.get("wire", [])
	if w.size() == 2:
		add_wire(w[0], w[1])
	var i := 0
	for p in plan.get("ammo_trucks", []):
		var n: Node3D = (load(TruckModel) as GDScript).build()
		game.add_child(n)
		var at_: Vector3 = at(float(p[0]), float(p[1]))
		n.global_position = at_
		n.rotation.y = -deg_to_rad(float(p[2]) if p.size() > 2 else 0.0)
		var wall := StaticBody3D.new()
		wall.collision_layer = 512
		wall.collision_mask = 0
		wall.set_meta("surface", "metal")
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(2.5, 2.6, 7.0)
		cs.shape = b
		cs.position.y = 1.3
		wall.add_child(cs)
		n.add_child(wall)
		_parked.append({"id": "ammo%d" % i, "node": n, "pos": at_, "up": true})
		i += 1


func _spot(n: String) -> Vector3:
	var s = level.spots.get(n, null)
	return s if s is Vector3 else _check


## A point of the plan with an optional height above the sea.
func _pt(p: Array) -> Vector3:
	var v := at(float(p[0]), float(p[1]))
	if p.size() > 2:
		v.y = float(p[2]) + 0.05
	return v


func _guards(group: String, kits: Array, n := 99) -> void:
	var list: Array = (plan.get("guards", {}) as Dictionary).get(group, [])
	for i in mini(n, list.size()):
		var p := _pt(list[i])
		var look: Vector3 = p - (game.me.global_position if game.me else _check)
		_put(str(kits[i % kits.size()]), "guard", p, look.rotated(Vector3.UP, randf_range(-1.2, 1.2)))


func _houses(group: String, each: int, face: Vector3, kits: Array, kind := "") -> void:
	for nm in (plan.get("groups", {}) as Dictionary).get(group, []):
		_posts(str(nm), each, face, kits, kind)


# ---------------------------------------------------------------- the ride in
func _ride() -> void:
	var top := _spot("landing")
	_bird = carrier("heli", top + Vector3(150, 24, 210))
	_bird.set_physics_process(false)
	var way := [top + Vector3(150, 24, 210), top + Vector3(70, 14, 130), top + Vector3(10, 11, 78), top + Vector3(-34, 11, 46)]
	ride_in([{"node": _bird, "way": way, "bank": 0.8, "shake": 1.0, "seats": _bird.SEATS["heli"],
		"each": func(dt: float, _k: float) -> void: Models.animate_vehicle(_bird.model, {"rotor": 1.0, "speed": 20.0}, dt)}], 15.0, func() -> void:
			_bird.set_physics_process(true)
			board_all(_bird)
			_bird.circle(top + Vector3(0, 0, 20), 42.0, 10.0, 10.0))
	say("hq", "All call signs, Home Plate. That file of yours points here: a customs hall on the river.", "r1")
	say("hq", "Every street is blocked. So you're not using the streets.", "r2")
	say("medic", "Roofs. He means roofs. I hate roofs.", "r3")


## Down to a place, everybody off, and away it goes until it's called again.
func _land_at(p: Vector3, then: Callable) -> void:
	if _landing_now:
		return
	_landing_now = true
	_bird.go([_bird.global_position, p + Vector3(0, 7.0, 0), p + Vector3(0, 0.9, 0)], 9.0)
	_bird.arrived.connect(func() -> void:
		get_off(_bird, p)
		_landing_now = false
		_bird.go([_bird.global_position, p + Vector3(12, 14, 10), p + Vector3(120, 45, 160)], 17.0)
		then.call(), CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = _spot("landing")
			title = "Clear the roofs from the air"
			hint = "Look round and shoot while the pilot circles. Then you land."
			_guards("top", ["e_rifle", "e_rifle", "e_storm", "e_sniper"])
			_houses("top", 2, _spot("landing") + Vector3(0, 0, 60), ["e_rifle", "e_storm"], "roof")
			_guards("lower", ["e_rifle", "e_rocket", "e_rifle"], 5)
			aim = _nearest_foe(_check)
			say("sniper", "They're all looking down at the street. Nobody ever looks up.", "a1", aim, 0.3)
			put_animal("pigeon", "Pip", _spot("landing") + Vector3(1.6, 0.0, 1.2))
			_animal_flies = true
			_pip_home = animal.global_position
		2:
			_check = _near_route(0.18)
			title = "Go down over the roofs"
			hint = "Follow the gold dots to the wire. The streets are full of them."
			aim = (level.spots["wire"] as Array)[0] - Vector3(0, 1.4, 0)
			aim_name = "The wire"
			_houses("lower", 2, _near_route(0.5), ["e_rifle", "e_storm", "e_armor"])
			_guards("lower", ["e_rifle", "e_storm", "e_rifle", "e_sniper"])
			say("engineer", "Pip's got a camera on. Press F and he'll tell us who's home.", "b1", animal.global_position)
			game.hud.tip("roof", "The planks and low walls between the roofs are your road. The dots on the map show the way.", 9.0)
			game.hud.tip("animal", "F sends Pip the pigeon: for a while you see every enemy near where you're going, through walls too.", 10.0)
		3:
			_check = _spot("square")
			title = "Blow up the ammo trucks"
			hint = "Two trucks near the viewpoint. Without them they run dry."
			_houses("square", 2, _spot("square"), ["e_rifle", "e_mg", "e_storm"])
			_guards("square", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			for t in _parked:
				if t["up"]:
					bomb_job(t["id"], (t["pos"] as Vector3) + (t["node"] as Node3D).global_basis.x * 1.7 + Vector3(0, 0.5, 0), "Ammo truck", "put a bomb pack on the ammo truck")
			say("hq", "Those two trucks feed every gun in the city. Send them up.", "c1", _parked[0]["pos"] if not _parked.is_empty() else Vector3.INF)
			say("heavy", "I like this plan.", "c2")
		4:
			_check = _near(_spot("tram_stop"), Vector3(-7, 0, 4))
			title = "Take the tram stop"
			hint = "Get to the shelter and clear everybody out."
			aim = _spot("tram_stop")
			aim_name = "Tram stop"
			_hold = 0.0
			_wave = 0
			_houses("tram", 1, _spot("tram_stop"), ["e_rifle", "e_storm"])
			_guards("tram", ["e_rifle", "e_storm", "e_rifle"])
			if Settings.has_arg("line-wave"):
				_wave = int(Settings.arg("line-wave"))
				_phase = 3
				_t = 12.0
		5:
			_check = _near(_spot("tram_stop"), Vector3(0, 0, 8))
			title = "Back on the helicopter"
			hint = "It's coming down at the viewpoint. Then once along the river, shooting."
			aim = _spot("square")
			aim_name = "Helicopter"
			_call_bird()
			say("hq", "The trams are ours. Your ride's coming back for you: viewpoint, one minute.", "p1", _spot("square"))
		6:
			_check = _spot("boat")
			title = "Take the customs hall"
			hint = "The big hall on the river. The office with the safe is upstairs."
			tasks = [["Get into the customs hall", false, "any door, or a hole you make yourself"], ["Crack the safe", false, ""], ["Get to the boat", false, ""]]
			aim = _spot("hall")
			aim_name = "Customs hall"
			_houses("hall", 6, _spot("tram_stop"), ["e_rifle", "e_mg", "e_storm", "e_armor", "e_rifle", "e_sniper"])
			_guards("hall", ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			say("hq", "Now the hall. Somebody in there has a safe he's very fond of.", "e1", aim)
		7:
			_check = _spot("hall")
			title = "Crack the safe"
			hint = "Hold E at the safe. Your squad keeps them off you."
			tasks = [["Get into the customs hall", true, ""], ["Crack the safe", false, "hold E there for ten seconds"], ["Get to the boat", false, ""]]
			aim = _spot("safe")
			aim_name = "Safe"
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("engineer", "Same make as the last one. Ten seconds.", "f1", _spot("safe"))


func _near(p: Vector3, off: Vector3) -> Vector3:
	return level.near(p + off) if level.has_method("near") else p + off


## A point this far (0..1) along the roof route.
func _near_route(k: float) -> Vector3:
	var r: Array = level.spots.get("route", [])
	return r[clampi(int(k * r.size()), 0, r.size() - 1)] if not r.is_empty() else _check


func _skipped(n: int) -> void:
	if n == 1:
		_bird = carrier("heli", _spot("landing") + Vector3(-34, 11, 46))
		board_all(_bird)
		_bird.circle(_spot("landing") + Vector3(0, 0, 20), 42.0, 10.0, 10.0)
	if n > 1:
		put_animal("pigeon", "Pip", _spot("landing") + Vector3(1.6, 0.0, 1.2))
		_animal_flies = true
	if n > 3:
		for t in _parked:
			_burn(t, false)


func _run(dt: float, me: Vector3) -> void:
	_pip(dt, me)
	var n := _left()
	match step:
		1:
			aim = _nearest_foe(_near_route(0.2))
			_count_left()
			if _phase == 0 and (n <= 3 or _t > 45.0):
				_phase = 1
				_bird.offer = "land on the terrace"
				game.calls.say(HQ, "Pilot says the terrace is clear enough. Tell him when.", 4, "land1", 30.0)
				_bird.chosen.connect(func() -> void: _land_at(_spot("landing"), func() -> void: _begin(2)), CONNECT_ONE_SHOT)
		2:
			var bottom: Vector3 = (level.spots["wire"] as Array)[1]
			counter = "%d m to the wire" % int(me.distance_to(aim))
			if sliding(game.me):
				_slid = true
			if (_slid and not sliding(game.me)) or me.distance_to(bottom) < 12.0:
				_begin(3)
		3:
			_trucks_step(me)
		4:
			hold_place(dt, me, {"at": _spot("tram_stop"), "name": "tram stop", "won": "The tram stop is yours!", "check": _near(_spot("tram_stop"), Vector3(-5, 0, 3)), "fall": "the viewpoint",
				"then": "Now hold it. They come along the street from both sides, up from the river, and over the roofs.",
				"lines": ["That's one tramload. Reload!", "One more lot. A big one."],
				"ready": func() -> void: say("hq", "They need that street. Hold it, and the hall is cut off.", "d1", Vector3.INF, 0.7)},
				_send_wave, func() -> void: _begin(5))
		5:
			_river_run(me, n)
		6:
			if level.place_name(me) == "Customs Hall" and level.floor_of(me) >= 0:
				_begin(7)
		7:
			_safe_step(me)


# ---- 5: the helicopter comes back
func _call_bird() -> void:
	var p := _spot("square")
	if _bird == null:
		_bird = carrier("heli", p + Vector3(120, 40, 120))
	_bird.go([p + Vector3(110, 34, 110), p + Vector3(30, 16, 30), p + Vector3(0, 7, 0), p + Vector3(0, 0.9, 0)], 14.0)
	_bird.global_position = p + Vector3(110, 34, 110)
	_bird.arrived.connect(func() -> void:
		offer_ride(_bird, p, "get on the helicopter", "Helicopter", func() -> void:
			_phase = 1
			_t = 0.0
			title = "Clear the river bank"
			hint = "The pilot circles the customs hall. Shoot everything in grey."
			game.hud.banner(title, hint)
			var h := _spot("hall")
			_guards("hall", ["e_rifle", "e_storm", "e_mg", "e_rifle"])
			_houses("hall", 3, h + Vector3(0, 0, 60), ["e_rifle", "e_rocket"])
			_come(6, _wave_at("river")[0], h, ["e_rifle", "e_storm"])
			if (plan.get("trucks", {}) as Dictionary).has("river"):
				_truck("river", 6, h)
			_bird.go([_bird.global_position, _bird.global_position + Vector3(0, 16, 0), h + Vector3(-50, 26, 40)], 13.0)
			_bird.arrived.connect(func() -> void: _bird.circle(h + Vector3(0, 0, 6), 48.0, 23.0, 11.0), CONNECT_ONE_SHOT)
			say("heavy", "I take it back. Best job in the world.", "p2")), CONNECT_ONE_SHOT)


func _river_run(me: Vector3, n: int) -> void:
	if _phase == 0:
		counter = "%d m to the helicopter" % int(me.distance_to(aim))
		return
	aim = _nearest_foe(_spot("hall"))
	aim_name = ""
	_count_left()
	if _phase == 1 and _t > 14.0 and (n <= 3 or _t > 55.0):
		_phase = 2
		_bird.offer = "land on the quay"
		game.calls.say(HQ, "Quay's clear enough. Tell the pilot when.", 4, "land2", 30.0)
		_bird.chosen.connect(func() -> void: _land_at(_spot("boat"), func() -> void: _begin(6)), CONNECT_ONE_SHOT)


# ---- Pip
func _animal_key() -> void:
	if step < 2 or animal == null or game.me.riding:
		return
	if animal_state == "waiting" or animal_state == "clear":
		if _pip_t > 0.0:
			game.hud.note("Pip is resting: %d s" % ceili(_pip_t))
			return
		var c: Vector3 = aim if aim != Vector3.INF else game.me.global_position
		var from: Vector3 = game.me.global_position
		if c.distance_to(from) > 60.0:
			c = from + (c - from).normalized() * 60.0
		animal.global_position = from + Vector3(0.8, 1.6, 0.4)
		_pip_home = from
		var way := PackedVector3Array([from + Vector3(1.5, 5.0, 0)])
		for i in 9:
			var a := TAU * i / 5.0
			way.append(c + Vector3(cos(a) * 14.0, 17.0, sin(a) * 14.0))
		_pip_look = 0.0
		send_animal(way, 11.0, 6.0)
		say("engineer", "Go on, Pip. Tell us who's home.", "", animal.global_position)


func _pip(dt: float, me: Vector3) -> void:
	_pip_t = maxf(0.0, _pip_t - dt)
	if animal == null:
		return
	if animal_state == "going":
		_pip_look -= dt
		if _animal_i > 0 and _pip_look <= 0.0:
			_pip_look = 0.6
			var p := animal.global_position
			var n: int = game.mark_enemies(Vector3(p.x, p.y - 12.0, p.z), PIP_SEES, 14.0)
			if n > 0:
				game.calls.say(_who("engineer"), "Pip sees %d of them. Look for the red marks." % n if n > 1 else "Pip sees one. Look for the red mark.", 3, "pip", 25.0)
	elif animal_state == "waiting" or animal_state == "clear":
		# it follows you about, a few steps behind, and flies up when you're far ahead
		var to := me + Vector3(1.4, 0, 1.0)
		if animal.global_position.distance_to(me) > 12.0:
			animal.global_position = _near(to, Vector3.ZERO)


func _animal_clear() -> void:
	charges = false
	animal_state = "waiting"
	_pip_t = PIP_REST
	animal.global_position = _near(game.me.global_position, Vector3(1.4, 0, 1.0))


# ---- 3: the ammo trucks
func _trucks_step(me: Vector3) -> void:
	tasks = []
	var next := Vector3.INF
	for i in _parked.size():
		var t: Dictionary = _parked[i]
		tasks.append(["Blow up the %s ammo truck" % ["first", "second"][mini(i, 1)], not t["up"], "hold E at the gold bomb pack, get back, press B"])
		if t["up"] and (next == Vector3.INF or me.distance_to(t["pos"]) < me.distance_to(next)):
			next = (t["pos"] as Vector3) + Vector3(0, 1.0, 0)
	aim = next
	aim_name = "Ammo truck"
	if next == Vector3.INF:
		say("heavy", "Best fireworks I've seen all year.", "c3")
		_begin(4)


func _blast(p: Vector3, r: float, who: Node) -> void:
	if who == null or int(who.team) != 1:
		return
	for t in _parked:
		if t["up"] and p.distance_to((t["pos"] as Vector3) + Vector3(0, 1, 0)) < r * 0.75 + 1.5:
			_burn(t, true)


func _burn(t: Dictionary, loud: bool) -> void:
	t["up"] = false
	job_gone(t["id"])
	(load(TruckModel) as GDScript).set_wrecked(t["node"])
	if game.fx:
		game.fx.wreck_fire((t["pos"] as Vector3) + Vector3(0, 1.3, 0), 1.8, 3600.0)
	if not loud:
		return
	# the ammunition goes up, one lot after the other
	for i in 5:
		_later.append([0.35 + i * randf_range(0.3, 0.55), (t["pos"] as Vector3) + Vector3(randf_range(-2.5, 2.5), 1.2, randf_range(-2.5, 2.5))])
	var left := _parked.filter(func(o): return o["up"]).size()
	game.hud.banner("An ammo truck is gone!", "One more to go." if left > 0 else "Next: the tram stop.")
	say("engineer", ["Remind me not to park next to one of those.", "And that's the other one."][mini(1, 1 - left)], "", t["pos"])


# ---- 4: the tram stop
func _wave_at(n: String) -> Array:
	var w: Dictionary = (level.spots.get("waves", {}) as Dictionary).get(n, {})
	return [w.get("from", _spot("tram_stop") + Vector3(60, 0, 0)), _spot("tram_stop")]


func _send_wave(n: int) -> void:
	var c := _spot("tram_stop")
	match n:
		1:
			_come(8, _wave_at("west")[0], c, ["e_rifle", "e_storm", "e_rifle"])
			_truck("east", 8, c)
			say("sniper", "Truck from the east, people from the west! Tram Street, both ends!", "w1", _wave_at("east")[0], 0.9)
		2:
			_come(7, _wave_at("roofs")[0], c, ["e_storm", "e_rifle"])
			_come(5, _wave_at("river")[0], c, ["e_rifle", "e_armor"])
			_truck("west", 8, c, ["e_rifle", "e_mg", "e_storm"])
			say("heavy", "They're on the roofs! That was our idea!", "w2", _wave_at("roofs")[0], 0.9)
		3:
			_come(8, _wave_at("east")[0], c, ["e_armor", "e_rifle", "e_storm"])
			_come(7, _wave_at("river")[0], c, ["e_rifle", "e_rocket", "e_storm"])
			_truck("west", 8, c, ["e_storm", "e_armor", "e_rifle"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Everybody at once, and an armoured car on the rails!", "w3", _wave_at("east")[0], 1.0)


# ---- 7: the safe and the boat
func _used(u: Dictionary) -> void:
	if str(u["id"]) != "safe":
		return
	game.uses.erase(u)
	_phase = 2
	_t = 0.0
	game.bank.play("door/metal_open", _spot("safe"), 4.0)
	say("medic", "Another file. Same black circle.", "f2")
	say("hq", "Two armies that never met, and one stamp. Somebody is paying for all of this. Get to the boat!", "f3", _spot("boat"), 0.7)
	title = "Get to the boat"
	hint = "Out of the hall and along the quay. Don't stop to fight."
	tasks = [["Get into the customs hall", true, ""], ["Crack the safe", true, ""], ["Get to the boat", false, "follow the dots on the map"]]
	game.hud.banner("You have the file!", "Now get to the boat.")
	aim = _spot("boat")
	aim_name = "Boat"
	_check = _spot("hall")
	_come(8, _wave_at("east")[0], _spot("hall"), ["e_storm", "e_rifle"])
	if (plan.get("trucks", {}) as Dictionary).has("river"):
		_truck("river", 8, _spot("boat"), ["e_storm", "e_rifle", "e_armor"])


func _safe_step(me: Vector3) -> void:
	if _phase == 0:
		_count_left()
		if game.use_t > 1.0:
			_phase = 1
			_come(9, _wave_at("river")[0], _spot("safe"), ["e_storm", "e_rifle", "e_storm", "e_armor"])
			say("heavy", "Company! They're coming in through the front!", "f4", Vector3.INF, 1.0)
	elif _phase == 2:
		counter = "%d m to the boat" % int(me.distance_to(aim))
		if me.distance_to(_spot("boat")) < 5.0:
			_finish()


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	match step:
		1:
			return Vector3.INF
		2:
			return aim
		3:
			if not game.shots.packs_of(game.me).is_empty():
				return _spot("square")
			for u in game.uses:
				if u.get("pack", false):
					return u["pos"]
			return _spot("square")
		4:
			return _spot("tram_stop") if _phase == 0 else _near(_spot("tram_stop"), Vector3(-3, 0, 2))
		5:
			return _spot("square") if _phase == 0 else Vector3.INF
		6:
			return _spot("hall")
		7:
			return _spot("safe") if _phase < 2 else _spot("boat")
	return Vector3.INF


func _auto_press() -> void:
	if step >= 2 and _pip_t <= 0.0 and (animal_state == "waiting" or animal_state == "clear"):
		_animal_key()
