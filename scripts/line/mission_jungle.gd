extends "res://scripts/line/mission_base.gd"
## Mission 7, Sloth Border: down a rope from a helicopter into the forest, wake the slowest spy in the world, take the village
## on stilts, go through the tunnels under it, stop the bulldozers, hold the camp, and chase the Colonel down the river.
## New here: the rope, traps in the leaves, tunnels, and Flash the sloth (sloth.gd): a leaf, F, and the giant sloth slap.

var _bird: Node3D
var _boat: Node3D
const Sloth := preload("res://scripts/line/sloth.gd")

var flash: Node3D
var _slap_t := 8.0                # the test player's F
var _got_map := false


func shared() -> Array:
	return ["flash.job", "flash.leaves"]


func shows() -> Array:
	return ["_rope"]


func _set_up() -> void:
	_check = _spot("clearing")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("traps", []):
		game.mines.add(_pt(p))
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)
	for p in level.spots.get("leaves", []):
		game.finds.add("leaf", p)
	flash = Sloth.new()
	game.add_child(flash)
	flash.setup(game, _spot("sloth"))
	if game.wire:
		game.wire.cast("flash", flash)
	animal = flash.node
	animal_name = "Flash"
	animal_kind = "flash"
	animal_state = "waiting"
	add_targets("dozer", level.spots.get("dozers", []), {"mark": "Bulldozer", "text": "put a bomb pack on the bulldozer", "lift": 0.5, "bangs": 1})
	add_targets("fuel", level.spots.get("fuel", []), {"mark": "Fuel store", "text": "put a bomb pack on the fuel tank", "lift": 0.4, "bangs": 5, "r": 3.6})


# ---------------------------------------------------------------- the rope
func _ride() -> void:
	var p := _spot("clearing")
	_bird = carrier("heli", p + Vector3(-70, 40, 90))
	board_all(_bird)
	_bird.go([p + Vector3(-70, 40, 90), p + Vector3(-20, 24, 26), p + Vector3(0, 15.0, 0)], 13.0)
	say("hq", "All call signs, Home Plate. The Colonel is flattening this forest to hide a camp in it. Yes, I know.", "r1")
	say("hq", "The trees are too thick to land. You'll be using the rope.", "r2")
	_begin.call_deferred(1)


func _rope(a: Vector3, b: Vector3) -> void:
	var rope := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.022
	c.bottom_radius = 0.022
	c.height = a.y - b.y
	c.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.17, 0.12)
	rope.mesh = c
	rope.material_override = mat
	game.add_child(rope)
	rope.global_position = (a + b) * 0.5
	get_tree().create_timer(9.0).timeout.connect(rope.queue_free)


func _down_the_rope() -> void:
	var b := _spot("clearing")
	var a := Vector3(b.x, _bird.global_position.y - 0.6, b.z)
	all_do("_rope", [a, b])
	var i := 0
	for u in [game.me] + game.squad():
		_bird.let_off(u, a)
		if not u.is_player or u == game.me:
			u.set_physics_process(false)          # whoever waits for the rope hangs on; _slide lets them go at the bottom
		send_down(u, a, b + Vector3((i % 2) * 0.9 - 0.45, 0.1, (i / 2) * 0.9), i * 1.1, 0.0)
		i += 1
	game.bank.play("knife/swish", a, 4.0, 0.5)
	say("medic", "Who invented ropes? I want a word with him.", "r3")
	_bird.hover()
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		_bird.go([_bird.global_position, b + Vector3(40, 45, 60), b + Vector3(200, 70, 260)], 18.0))
	_phase = 2


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			title = "Down into the forest"
			hint = "Hold E when the pilot is over the clearing."
			aim = _spot("clearing")
			aim_name = "Clearing"
		2:
			_check = _by(_spot("clearing"))
			title = "Get to the village on stilts"
			hint = "Slowly. There are traps in the leaves, and ears in the trees."
			aim = _spot("village")
			aim_name = "Village"
			_guards("forest", ["e_rifle", "e_sniper", "e_rifle", "e_storm"])
			_guards("village", ["e_rifle", "e_storm", "e_rifle", "e_armor", "e_sniper"])
			_houses("village", 1, _spot("clearing"), ["e_rifle", "e_storm"])
			say("engineer", "This is Flash. He does anything for a leaf, and nobody has ever seen him move.", "a1", _spot("sloth"))
			game.hud.tip("animal", "Look at a soldier and press F. Flash wants one leaf for it, and then... wait for it. With nobody in sight he shows you where they all are.", 11.0)
			game.hud.tip("traps", "A small dark plate in the leaves is a trap. Walk round it, or shoot it from far away.", 9.0)
		3:
			_check = _by(_spot("village"))
			title = "Find the way into the camp"
			hint = "The big hut in the middle has a map in it."
			aim = _spot("map")
			aim_name = "Big hut"
			game.uses.append({"id": "map", "pos": _spot("map"), "r": 2.3, "text": "Hold E: take the map", "secs": 1.5, "mark": "Map", "job": "hold E there"})
			_come(7, _from("forest"), _spot("village"), ["e_storm", "e_rifle", "e_storm"])
			say("sniper", "They heard that. More of them, through the trees!", "b1", _from("forest"), 0.9)
		4:
			_check = _by(_spot("village"))
			title = "Through the tunnels"
			hint = "They go right under the river, and come up in the middle of the camp."
			aim = _spot("tunnel_door")
			aim_name = "Tunnel"
			_guards("tunnel", ["e_storm", "e_storm", "e_rifle", "e_armor"])
			say("heavy", "I don't fit in tunnels. I'll make it wider.", "c1", _spot("tunnel_door"))
		5:
			_check = _by(_spot("tunnel_end"))
			title = "Stop the bulldozers"
			hint = "Three of them, and the fuel they drink. Bomb packs."
			_guards("camp", ["e_rifle", "e_storm", "e_rifle", "e_mg", "e_armor"])
			_houses("camp", 2, _spot("tunnel_end"), ["e_rifle", "e_storm", "e_sniper"])
			ask_targets("dozer")
			ask_targets("fuel")
			say("engineer", "Those machines push over a hundred trees a day. Not after today.", "d1", _spot("camp"))
		6:
			_check = _by(_spot("camp"))
			title = "Take the camp"
			hint = "The open place between the huts."
			aim = _spot("camp")
			aim_name = "Camp"
			_hold = 0.0
			_wave = 0
		7:
			_check = _by(_spot("dock"))
			title = "After the Colonel"
			hint = "His boat is gone. Yours is at the jetty."
			aim = _spot("dock")
			aim_name = "Boat"
			_boat = carrier("boat", (level.spots.get("river", [_spot("dock")]) as Array)[0], PI)          # in the river, beside the jetty
			_boat.hover()
			offer_ride(_boat, _spot("dock"), "get on the boat", "Boat", _downriver)
			say("hq", "The Colonel's on the river! There's a boat at the jetty, and nobody's using it.", "g1", _spot("dock"), 0.9)


func _skipped(n: int) -> void:
	if n >= 6:
		for g in ["dozer", "fuel"]:
			for t in _targets[g]:
				drop_target(t, false)


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	if step in [3, 5]:
		_flush(dt, n)
	match step:
		1:
			if _phase == 0 and (_bird.mode == "hover" or _t > 14.0):
				_phase = 1
				_bird.offer = "slide down the rope"
				_bird.chosen.connect(_down_the_rope, CONNECT_ONE_SHOT)
				game.hud.banner("Over the clearing", "Hold E: slide down the rope.")
			elif _phase == 2 and _sliders.is_empty():
				_begin(2)
		2:
			counter = "%d m to the village" % int(me.distance_to(aim))
			if me.distance_to(aim) < 15.0 and (n <= 3 or game.foes().filter(func(u): return u.global_position.distance_to(aim) < 22.0).size() <= 2):
				_begin(3)
		3:
			if _got_map:
				_begin(4)
		4:
			if _phase == 0 and me.distance_to(_spot("tunnel_door")) < 6.0:
				_phase = 1
				aim = _spot("tunnel_end")
				aim_name = "Way out"
				say("engineer", "Watch the corners. They know these tunnels. We don't.", "c2")
			counter = "%d m to go" % int(me.distance_to(aim))
			if me.distance_to(_spot("tunnel_end")) < 5.0:
				_begin(5)
		5:
			tasks = [["Stop the bulldozers: %d of %d" % [_targets["dozer"].size() - targets_left("dozer"), _targets["dozer"].size()], targets_left("dozer") == 0, "gold bomb packs show where"],
				["Blow up the fuel", targets_left("fuel") == 0, "stand well back"]]
			aim = next_target("dozer", me) if targets_left("dozer") > 0 else next_target("fuel", me)
			aim_name = "Bulldozer" if targets_left("dozer") > 0 else "Fuel store"
			if targets_left("dozer") + targets_left("fuel") == 0:
				say("medic", "Listen. You can hear birds again.", "d3")
				_begin(6)
		6:
			hold_place(dt, me, {"at": _spot("camp"), "name": "camp", "won": "The camp is yours!", "check": _by(_spot("camp")), "fall": "the tunnel", "waves": 2 if game.difficulty == "easy" else 3,
				"then": "They come out of the forest and up from the river. You won't see them until they're close, so listen.",
				"lines": ["I heard that one before I saw it.", "One more lot. I hear engines."],
				"ready": func() -> void: say("sniper", "I can't see ten metres. Everybody be quiet and listen.", "h1")},
				_send_wave, func() -> void: _begin(7))
		7:
			if _phase == 1:
				_count_left()
				aim = _nearest_foe(_spot("houseboat"))
				aim_name = ""
			elif _phase == 0:
				counter = "%d m to the boat" % int(me.distance_to(aim))


# ---- Flash
func _animal_key() -> void:
	if step < 2 or by().riding:
		return
	var t: String = flash.order(flash.look(by()), by())
	if t != "":
		game.hud.note(t)


func _walk_animal(_dt: float) -> void:          # he does that himself
	pass


func f_hint() -> String:
	return flash.hint() if flash and step >= 2 and not game.me.riding else ""


func f_line() -> String:
	return flash.line() if flash and step >= 2 else ""


func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"map":
			game.uses.erase(u)
			_got_map = true
			game.hud.banner("You have the map!", "There's a tunnel under the village.")
			say("engineer", "Tunnels. Under the river, into the camp. They drew us a map. How kind.", "b3")
		"safe":
			game.uses.erase(u)
			game.bank.play("door/metal_open", _spot("safe"), 4.0)
			say("medic", "A contract. 'Clear the forest, ask nothing.' Signed with the circle and the line.", "g4")
			say("hq", "The Colonel got away to his mine. That's all right. We know where it is now.", "g5")
			_finish()


func _blast(p: Vector3, r: float, who: Node) -> void:
	for t in hit_targets(p, r, who):
		var doz := str(t["id"]).begins_with("dozer")
		game.hud.banner("A bulldozer is done!" if doz else "The fuel is gone!", "%d to go." % (targets_left("dozer") + targets_left("fuel")) if targets_left("dozer") + targets_left("fuel") > 0 else "The forest is quiet.")


func _send_wave(n: int) -> void:
	var c := _spot("camp")
	match n:
		1:
			_come(9, _from("forest"), c, ["e_storm", "e_rifle", "e_storm"])
			say("medic", "Leaves moving, everywhere!", "w1", _from("forest"), 0.9)
		2:
			_come(8, _from("river"), c, ["e_rifle", "e_storm", "e_armor"])
			_come(6, _from("north"), c, ["e_rifle", "e_sniper"])
			if (plan.get("trucks", {}) as Dictionary).has("camp"):
				_truck("camp", 8, c)
			say("sniper", "Boats on the river, and a truck on the logging road!", "w2", _from("river"), 0.9)
		3:
			_come(9, _from("north"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(8, _from("forest"), c, ["e_storm", "e_rifle", "e_rocket"])
			if (plan.get("trucks", {}) as Dictionary).has("camp"):
				_truck("camp", 8, c, ["e_storm", "e_armor", "e_rifle"])
			say("heavy", "All of them! The whole forest is full of them!", "w3", _from("north"), 1.0)


# ---- 7: down the river
func _downriver() -> void:
	_phase = 1
	_t = 0.0
	title = "Down the river"
	hint = "Shoot from the boat. The Colonel's houseboat is round the bend."
	game.hud.banner(title, hint)
	_guards("river", ["e_rifle", "e_storm", "e_rocket", "e_rifle", "e_mg"])
	_houses("river", 1, _spot("dock"), ["e_rifle", "e_storm"])
	_boat.go(level.spots.get("river", [_spot("dock"), _spot("houseboat")]), 7.5)
	_boat.arrived.connect(func() -> void:
		get_off(_boat, _by(_spot("houseboat")))
		_phase = 2
		_check = _by(_spot("houseboat"))
		title = "Search the houseboat"
		hint = "The Colonel left in a hurry. His safe didn't."
		counter = ""
		aim = _spot("safe")
		aim_name = "Safe"
		_houses("houseboat", 3, _spot("houseboat"), ["e_storm", "e_rifle"])
		game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 8.0, "mark": "Safe", "job": "hold E there"})
		game.hud.banner(title, hint), CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	_slap_t -= game.get_physics_process_delta_time()
	if _slap_t <= 0.0 and step >= 2 and flash.job == "idle":
		_slap_t = 14.0
		var near: Array = game.foes().filter(func(u): return u.brain and u.global_position.distance_to(game.me.global_position) < 40.0)
		if not near.is_empty():
			flash.order({"kind": "soldier", "ref": near[0], "pos": near[0].global_position})
	match step:
		2:
			return _spot("village")
		3:
			return _spot("map")
		4:
			return _spot("tunnel_door") if _phase == 0 else _spot("tunnel_end")
		5:
			return _auto_bombs(_by(_spot("tunnel_end")), _spot("camp"))
		6:
			return _spot("camp") if _phase == 0 else _by(_spot("camp"), Vector3(-3, 0, 2))
		7:
			return _spot("dock") if _phase == 0 else (_spot("safe") if _phase == 2 else Vector3.INF)
	return Vector3.INF
