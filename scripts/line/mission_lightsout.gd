extends "res://scripts/line/mission_base.gd"
## Mission 12, Lights Out: up through the ice from a submarine, in the dark that lasts four months. Cut three generators and the
## whole base goes black: they can't see, and you can (N: green eyes, or warm bodies). Snowball the polar bear clears a corridor
## faster than any grenade (F). In the lab, something enormous breaks out of its tank... and all it wants is to go home.
## New here: night vision and thermal, enemies with torches who are afraid of the dark, a very big, very shy animal.

const Creature := "res://scripts/line/creature.gd"
const BEAR_REST := 20.0

var _roar_t := 0.0
var _roaring := 0.0
var _thing: Node3D
var _dark := false


func shared() -> Array:
	return ["_roar_t", "_roaring"]


func shows() -> Array:
	return ["_creature_comes"]


## The thing in the tank. It walks on the host's computer, and the others see it.
func _creature_comes() -> void:
	_thing = (load(Creature) as GDScript).new()
	game.add_child(_thing)
	_thing.setup(game, _spot("tank"), level.spots.get("creature_way", [_spot("tank"), _spot("ice")]))
	if game.wire:
		game.wire.cast("creature", _thing)


func _set_up() -> void:
	_check = _spot("hatch")
	game.night.have = true
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)


func _ride() -> void:
	put_us(_by(_spot("hatch")), PI)
	game.weather.start("snow", 0.3, Vector3(4, 0, 1))
	say("hq", "All call signs, Home Plate. That lab is where Scorn makes the things he doesn't want anybody to see.", "r1")
	say("hq", "It's dark there until February. Bring your good eyes: N.", "r2")
	say("medic", "I can't feel my nose. Is it still there?", "r3")
	_begin.call_deferred(1)


func _step(n: int) -> void:
	match n:
		1:
			title = "Get into the base"
			hint = "Searchlights and torches. Stay out of the light, or shoot it out."
			aim = _spot("fence")
			aim_name = "Gap in the fence"
			_guards("outside", ["e_rifle", "e_sniper", "e_rifle", "e_storm"])
			_houses("outside", 1, _spot("hatch"), ["e_rifle", "e_sniper"])
			game.hud.tip("night", "N changes your eyes: green to see the way, white to see warm bodies, even through snow and smoke.", 12.0)
			put_animal("polar_bear", "Snowball", _by(_spot("den")), 0.0)
			say("sniper", "Something big and white is following us.", "a1", _spot("den"))
			say("medic", "It has a collar. It says... Snowball?", "a2")
		2:
			_check = _by(_spot("fence"))
			title = "Turn off the lights"
			hint = "Three generators. Each one makes a part of the base go dark."
			_guards("base", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			_houses("base", 2, _spot("fence"), ["e_rifle", "e_storm", "e_mg"])
			var g: Array = level.spots.get("generators", [])
			for i in g.size():
				game.uses.append({"id": "gen%d" % i, "pos": (g[i] as Vector3) + Vector3(0, 0.8, 0), "r": 2.5, "text": "Hold E: switch it off", "secs": 2.0, "mark": "Generator", "job": "hold E there"})
			game.hud.tip("animal", "F sends Snowball round the corner. Nobody stays where a polar bear stands up and roars.", 10.0)
		3:
			_check = _by(_spot("lab_door"))
			title = "Into the lab"
			hint = "Pitch dark. They have torches, you have better eyes."
			aim = _spot("tank")
			aim_name = "The big tank"
			_houses("lab", 3, _spot("lab_door"), ["e_rifle", "e_storm", "e_armor"])
			_guards("lab", ["e_storm", "e_rifle", "e_storm", "e_armor", "e_rifle"])
			say("engineer", "No lights, no heating, no alarm. And something in there is... humming?", "c1", _spot("tank"))
		4:
			_check = _by(_spot("tank"))
			title = "Hold the lab"
			hint = "The engineer needs three minutes with those computers."
			aim = _spot("tank")
			aim_name = "Lab"
			_hold = 0.0
			_wave = 0
		5:
			_check = _by(_spot("tank"))
			title = "Don't shoot it!"
			hint = "It isn't after you. It wants to get to the sea. Clear the way for it."
			_let_out()
		6:
			_check = _by(_spot("ice"))
			title = "Back to the submarine"
			hint = "Over the ice, before they find their torches."
			aim = _spot("hatch")
			aim_name = "Submarine"
			_come(8, _from("base"), _spot("hatch"), ["e_rifle", "e_storm"])
			say("hq", "Everything he made here is in your bag, and the best of it just swam home. Get out of there.", "f1", _spot("hatch"))


func _skipped(n: int) -> void:
	game.weather.start("snow", 0.3, Vector3(4, 0, 1))
	put_animal("polar_bear", "Snowball", _by(_spot("den")), 0.0)
	if n >= 3:
		for i in (level.spots.get("generators", []) as Array).size():
			_lights(i, false)
		_dark = true


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	_bear(dt, me)
	if step in [2, 3, 6]:
		_flush(dt, n)
	match step:
		1:
			counter = "%d m to the fence" % int(me.distance_to(aim))
			if me.distance_to(aim) < 5.0:
				_begin(2)
		2:
			var all: int = (level.spots.get("generators", []) as Array).size()
			var up: Array = game.uses.filter(func(u): return str(u["id"]).begins_with("gen"))
			tasks = [["Generators off: %d of %d" % [all - up.size(), all], up.is_empty(), "hold E at each of them"]]
			aim = Vector3.INF
			for u in up:
				if aim == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(aim):
					aim = u["pos"]
			aim_name = "Generator"
			if up.is_empty():
				_dark = true
				_begin(3)
		3:
			counter = "%d m to the tank" % int(me.distance_to(aim))
			if me.distance_to(aim) < 7.0:
				_begin(4)
		4:
			hold_place(dt, me, {"at": _spot("tank"), "r": 15.0, "clear": 13.0, "name": "lab", "won": "The lab is yours!", "check": _by(_spot("tank")), "fall": "the corridor", "waves": 2 if game.difficulty == "easy" else 3, "drop": _spot("lab_door"),
				"then": "They come with torches. Shoot what shines.",
				"lines": ["Did the tank just knock?", "It knocked again. I knocked back."],
				"ready": func() -> void: say("engineer", "Three minutes. Every file Scorn has on this place. Keep them off me.", "d1", _spot("tank"))},
				_send_wave, func() -> void: _begin(5))
		5:
			_going_home(dt, me)
		6:
			counter = "%d m to the submarine" % int(me.distance_to(aim))
			if me.distance_to(aim) < 5.0:
				_finish()


func _lights(i: int, loud: bool) -> void:
	act("lights_off", [i])
	if loud:
		game.bank.play("break/metal", (level.spots["generators"] as Array)[i], 0.0, 0.6)


func _used(u: Dictionary) -> void:
	var id := str(u["id"])
	if not id.begins_with("gen"):
		return
	game.uses.erase(u)
	var i := int(id.right(1))
	_lights(i, true)
	var left: int = game.uses.filter(func(o): return str(o["id"]).begins_with("gen")).size()
	game.hud.banner("Lights out!" if left == 0 else "One part is dark", "Press N." if left == 0 else "%d to go." % left)
	say("sniper", ["They're bumping into each other. It's lovely.", "Half the base is dark.", "Now it's OUR night."][mini(2 - left, 2)] if left < 3 else "", "", u["pos"])
	for f in game.foes():                      # whoever loses the light stands there blinking
		if f.brain and f.global_position.distance_to(u["pos"]) < 40.0:
			f.brain.puzzled(3.0)


func _send_wave(n: int) -> void:
	var c := _spot("tank")
	match n:
		1:
			_come(9, _from("base"), c, ["e_rifle", "e_storm", "e_rifle"])
			say("sniper", "Torches in the corridor! Six, eight, more!", "w1", _from("base"), 0.9)
		2:
			_come(8, _from("hangar"), c, ["e_storm", "e_armor", "e_rifle"])
			_come(5, _from("base"), c, ["e_rifle", "e_mg"])
			say("heavy", "Both doors! And somebody down there is afraid of the dark, I can hear him!", "w2", _from("hangar"), 0.9)
		3:
			_come(9, _from("base"), c, ["e_armor", "e_storm", "e_rifle"])
			_come(8, _from("hangar"), c, ["e_storm", "e_rocket", "e_rifle"])
			say("sniper", "Everybody who's still awake!", "w3", _from("base"), 1.0)


# ---- 5: it only wants to go home
func _let_out() -> void:
	all_do("_creature_comes")
	_thing.smashed.connect(func(i: int) -> void: act("fell", ["wall%d" % i]))
	game.calm = true
	act("fell", ["tank"])
	game.bank.play("break/glass_big", _spot("tank"), 6.0, 0.7)
	game.shake(_spot("tank"), 14.0)
	say("medic", "It's out. It's OUT. It's... looking at us.", "e1", _spot("tank"), 1.0)
	say("engineer", "Wait. Read this: 'Caught off the coast. Won't eat. Cries at night.' It's a baby!", "e2")
	say("hq", "Then let it go home. Clear the way, and nobody shoots it.", "e3")
	_guards("way", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
	aim_name = "It"


func _going_home(_dt: float, me: Vector3) -> void:
	if _thing == null or not is_instance_valid(_thing):
		_begin(6)
		return
	aim = _thing.global_position + Vector3(0, 3.0, 0)
	game.calm = _t < 7.0
	me = nearest_of_us(_thing.global_position).global_position          # one of you beside it is enough
	counter = "%d m to the sea" % int(_thing.left())
	# it's shy: it waits while there's shooting in front of it, and it won't leave you behind
	var danger: bool = game.foes().any(func(u): return u.brain and u.global_position.distance_to(_thing.ahead(9.0)) < 9.0)
	_thing.wait = danger or me.distance_to(_thing.global_position) > 26.0 or _t < 5.0
	if danger:
		hint = "There are soldiers in its way."
	elif me.distance_to(_thing.global_position) > 26.0:
		hint = "It's waiting for you."
	else:
		hint = "It isn't after you. It wants to get to the sea."
	if _thing.home:
		say("medic", "It's waving. Is that a flipper? It's waving!", "e5", _spot("ice"))
		if _phase == 0:
			_phase = 1
			_t = 100.0
			game.hud.banner("It's home!", "Something big swam away under the ice.")
		if _t > 104.5:
			_begin(6)


# ---- Snowball
func f_hint() -> String:
	if animal == null or animal_state != "waiting" or _roaring > 0.0 or step < 1:
		return ""
	var near: bool = game.foes().any(func(u): return is_man(u) and u.global_position.distance_to(game.me.global_position) < 45.0)
	return ("F: send Snowball round the corner" if _roar_t <= 0.0 else "Snowball is eating a fish: %d s" % ceili(_roar_t)) if near else ""


func _animal_key() -> void:
	if animal == null or animal_state != "waiting" or _roaring > 0.0:
		return
	if _roar_t > 0.0:
		game.hud.note("Snowball is eating a fish: %d s" % ceili(_roar_t))
		return
	var to := Vector3.INF
	var bd := 45.0
	var from: Vector3 = by().global_position
	var ahead: Vector3 = from + game.eyes_of(by())[1] * Vector3(1, 0, 1) * 16.0
	for u in game.foes():
		if u.brain and u.global_position.distance_to(ahead) < bd and absf(u.global_position.y - from.y) < 3.0:
			bd = u.global_position.distance_to(ahead)
			to = u.global_position
	if to == Vector3.INF:
		game.hud.note("Nobody near enough to frighten")
		return
	if animal.global_position.distance_to(from) > 10.0:
		animal.global_position = _by(from, Vector3(1.8, 0, 2.4))
	var way: PackedVector3Array = level.path(animal.global_position, to)
	if way.size() < 2:
		return
	send_animal(way, 6.8, 0.0)
	say("heavy", ["Good bear. GOOD bear.", "I'd run too."][randi() % 2], "", animal.global_position)


func _animal_there() -> void:
	animal_state = "clear"
	_roaring = 4.5
	animal_does = {"roar": true}
	game.bank.play("ape/grunt" if game.bank.has("ape/grunt") else "weather/thunder", animal.global_position, 8.0, 0.55)
	game.shake(animal.global_position, 8.0)


func _bear(dt: float, me: Vector3) -> void:
	_roar_t = maxf(0.0, _roar_t - dt)
	if animal == null:
		return
	if animal_state in ["going", "clear"] and Engine.get_physics_frames() % 15 == 0:
		for u in game.foes():
			if u.brain and u.global_position.distance_to(animal.global_position) < 16.0:
				u.brain.scare(animal.global_position, 4.0)
	if _roaring > 0.0:
		_roaring -= dt
		if _roaring <= 0.0:
			animal_does = {}
			animal_state = "waiting"
			charges = false
			_roar_t = BEAR_REST
	elif animal_state == "waiting" and animal.global_position.distance_to(me) > 15.0 and not game.cam.is_position_in_frustum(animal.global_position + Vector3(0, 0.8, 0)):
		animal.global_position = _by(me, Vector3(2.2, 0, 3.0))


func _auto() -> Vector3:
	if animal_state == "waiting" and _roar_t <= 0.0 and _roaring <= 0.0 and step in [2, 3, 5] and fmod(_t, 7.0) < 0.05 and _t > 3.0:
		_animal_key()
	match step:
		1:
			return _spot("fence")
		2:
			return aim if aim != Vector3.INF else _spot("lab_door")
		3:
			return _spot("tank")
		4:
			return _spot("tank") if _phase == 0 else _by(_spot("tank"), Vector3(-3, 0, 2))
		5:
			return _by(_thing.ahead(6.0)) if is_instance_valid(_thing) else _spot("ice")
		6:
			return _spot("hatch")
	return Vector3.INF
