extends "res://scripts/line/mission_base.gd"
## Mission 5, Gorilla Country (the owner's own idea): up a jungle river on a patrol boat, meet a troop of gorillas and make
## friends with a banana, then take the Marshal's fortress with them: they throw soldiers into the bushes, turn trucks over
## and break the walls down. New here: a troop that fights beside you (F, troop.gd), bananas, walls that come down.

const Troop := preload("res://scripts/line/troop.gd")
const Banana := preload("res://scripts/line/banana.gd")
const RINGS := ["outer", "middle", "inner"]

var troop: Node3D
var _boat: Node3D
var _meet := 0                    # 0 on your way, 1 he drums, 2 he comes, 3 he waits, 4 he takes it, 5 he eats, 6 friends
var _meet_t := 0.0
var _hello := {}                  # where Tumbo stood before he came
var _in_hand: Node3D
var _hat: Node3D
var _ring := 0
var _marshal: Node3D
var _ape_t := 0.0                 # the test player's F
var _boom_once := false


func shared() -> Array:
	return ["troop.friends", "troop.bananas", "troop.wild_t", "troop.rest_t", "_meet"]


func shows() -> Array:
	return ["_calm", "_hand", "_hat_trick", "_beret", "_offers"]


func _set_up() -> void:
	_check = _spot("landing")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for b in level.spots.get("bananas", []):
		game.finds.add("banana", b)
	troop = Troop.new()
	game.add_child(troop)
	var homes: Array = level.spots.get("nests", [])
	troop.setup(game, homes if not homes.is_empty() else [_spot("clearing")])
	troop.wall_down.connect(_on_wall_down)
	if game.wire:
		game.wire.cast("troop", troop)


func goodbye() -> String:
	return "gorilla"


# ---------------------------------------------------------------- the ride in
func _ride() -> void:
	var way: Array = level.spots.get("river", [])
	_boat = carrier("boat", way[0] if not way.is_empty() else _spot("landing"))
	board_all(_boat)
	say("hq", "All call signs, Home Plate. The Marshal is in a fortress up this river. He thinks nobody can find it.", "r1")
	say("hq", "The people here say: go to the clearing first. And bring a banana. They wouldn't say why.", "r2")
	_begin.call_deferred(1)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			_check = _spot("landing")
			title = "Up the river"
			hint = "Look round and shoot from the boat. The towers on the banks see everything."
			_guards("river", ["e_rifle", "e_sniper", "e_rifle", "e_storm"])
			_houses("river", 2, _spot("landing"), ["e_rifle", "e_storm"])
			var way: Array = level.spots.get("river", [])
			if way.size() > 1:
				_boat.go(way, 7.5)
				_boat.arrived.connect(func() -> void: _ashore(), CONNECT_ONE_SHOT)
			else:
				_ashore.call_deferred()
			say("sniper", "Tower, right bank. Somebody's fishing on duty.", "a1", _spot("river_tower"), 0.4)
		2:
			_check = _by(_spot("landing"))
			title = "Follow the trail"
			hint = "Flattened leaves, and something heavy made them. Go and see who lives here."
			aim = _spot("clearing")
			aim_name = "The clearing"
			_meet = 0
			say("medic", "What was that? Somebody's drumming.", "b1", _spot("clearing"), 0.6)
			say("sniper", "That's not a drum.", "b2")
		3:
			_check = _by(_spot("clearing"))
			title = "Take the camp, together"
			hint = "Look at a soldier or a truck and press F. Then stand back and watch."
			tasks = [["Send the troop with F", false, "look at soldiers or the truck"], ["Clear the camp", false, ""]]
			aim = _spot("camp")
			aim_name = "Camp"
			_guards("camp", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			_houses("camp", 1, _spot("clearing"), ["e_rifle", "e_storm"])
			game.hud.tip("troop", "F sends the gorillas at whatever you look at. Afterwards they need a rest, or a banana. Bunches hang on the plants.", 12.0)
			say("engineer", "Soldiers with traps, right by their home. Tumbo doesn't look happy about it.", "c1", _spot("camp"))
		4:
			_check = _by(_spot("camp"))
			title = "Break into the fortress"
			hint = "Look at a cracked wall and press F. Tumbo does the rest."
			_ring = _first_ring()
			_ring_guards(_ring)
			say("hq", "Three walls, each thicker than the last. We have no plan for three walls.", "d1", _spot("yard"))
			say("heavy", "We do now. He weighs two hundred kilos and he likes me.", "d2")
			game.hud.tip("walls", "Weak places in the walls have a gold mark. Each wall has two: pick the one you like.", 10.0)
		5:
			_check = _by(_spot("yard"))
			title = "Take the courtyard"
			hint = "Get to the middle and clear everybody out."
			aim = _spot("yard")
			aim_name = "Courtyard"
			_hold = 0.0
			_wave = 0
			_houses("yard", 2, _spot("yard"), ["e_rifle", "e_mg", "e_storm"])
			_guards("yard", ["e_rifle", "e_storm", "e_armor"])
		6:
			_check = _by(_spot("yard"))
			title = "Find the Marshal"
			hint = "He's somewhere in the keep. So is the safe."
			tasks = [["Crack the safe", false, "hold E there for ten seconds"], ["Find the Marshal", false, "look in every corner"], ["Get to the boat", false, ""]]
			_houses("keep", 5, _spot("yard"), ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_guards("keep", ["e_storm", "e_armor"])
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			game.uses.append({"id": "cupboard", "pos": _spot("cupboard"), "r": 2.2, "text": "Hold E: open the cupboard", "secs": 0.8})
			_sit_tumbo()
			say("hq", "The Marshal's in the keep. He was shouting orders a minute ago. Now he's very quiet.", "e1", _spot("safe"))


func _skipped(n: int) -> void:
	if n >= 2 and _boat == null:
		_boat = carrier("boat", (level.spots.get("river", [_spot("landing")]) as Array)[-1])
		_boat.hover()
	if n >= 3:
		_meet = 6
		_friends(false)
	if n >= 5:
		for w in level.get("weak"):
			if not bool(w["broken"]):
				level.break_wall(str(w["id"]))
				w["broken"] = true


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	if step in [3, 6]:                     # (hold_place does it in the courtyard)
		_flush(dt, n)
	match step:
		1:
			_count_left()
			aim = _spot("landing")
			aim_name = "Jetty"
		2:
			_meeting(dt, me)
		3:
			_camp(n)
		4:
			_walls(me)
		5:
			hold_place(dt, me, {"at": _spot("yard"), "r": 17.0, "clear": 18.0, "name": "courtyard", "won": "The courtyard is yours!", "check": _by(_spot("yard")), "fall": "the broken wall",
				"then": "Now hold it. Trucks through the gate, soldiers from the forest. And you have gorillas.",
				"lines": ["I haven't fired a shot. I'm just watching.", "One more. Somebody give that gorilla a banana."],
				"ready": func() -> void: say("hq", "Everything he has left is on its way back to you. Hold that yard.", "h1", Vector3.INF, 0.7)},
				_send_wave, func() -> void: _begin(6))
		6:
			_keep(me)


func _ashore() -> void:
	get_off(_boat, _by(_spot("landing")))
	_boat.hover()
	_begin(2)


# ---- 2: a banana
func _meeting(dt: float, me: Vector3) -> void:
	var a: Dictionary = troop.ape(0)
	var st: Dictionary = a["st"]
	var p: Vector3 = a["pos"]
	var d := me.distance_to(p)
	_meet_t += dt
	if _meet in [1, 2, 3] and game.clock - game.our_shot < 0.3:          # a shot, right next to them
		_meet = 0
		_meet_t = -6.0
		a["job"] = "go"
		a["goal"] = a["home"]
		st["reach"] = 0.0
		st["beat"] = false
		st["up"] = 0.0
		all_do("_calm", [false])
		game.uses = game.uses.filter(func(u): return str(u["id"]) != "banana")
		game.hud.banner("You frightened them", "Don't shoot. Come back slowly.")
		game.bank.play("ape/hoot", p, 4.0)
		return
	match _meet:
		0:
			counter = "%d m to the clearing" % int(me.distance_to(_spot("clearing")))
			if d < 20.0 and _meet_t > 0.0 and lead.active():
				_meet = 1
				_meet_t = 0.0
				counter = ""
				all_do("_calm", [true])
				a["job"] = "stay"
				a["yaw"] = Troop._yaw_to(p, me)
				st["sit"] = false
				st["up"] = 1.0
				st["beat"] = true
				game.bank.play("ape/drum", p, 8.0)
				game.hud.banner("Don't shoot!", "Stand still. He only wants to know who you are.")
				title = "Stand still"
				hint = "Don't shoot. He only wants to know who you are."
				say("medic", "Nobody move. Nobody. Move.", "m1", p, 0.9)
		1:
			a["yaw"] = Troop._yaw_to(p, me)
			if _meet_t > 1.3 and _meet_t - dt <= 1.3:
				game.bank.play("ape/drum", p, 8.0)
			if _meet_t > 2.7:
				_meet = 2
				_meet_t = 0.0
				st["beat"] = false
				st["up"] = 0.0
				game.bank.play("ape/hoot", p, 6.0)
		2:                                     # he comes at you, and stops right in front of you
			st["charge"] = true
			a["job"] = "stay"
			var to := me + (p - me).normalized() * 2.7
			troop._walk(a, to, 7.0, dt, 0.4)
			a["v"] = 7.0
			if d < 3.3 or _meet_t > 6.0:
				_meet = 3
				_meet_t = 0.0
				a["yaw"] = Troop._yaw_to(p, me)
				st["charge"] = false
				st["slam"] = int(st["slam"]) + 1
				game.bank.play("ape/slam", p, 6.0)
				game.shake(p, 6.0)
				title = "Give him a banana"
				hint = "Hold E. You have six in your pack."
				game.hud.banner(title, hint)
				say("engineer", "Banana. Give him the banana!", "m2", p, 0.9)
				game.uses.append({"id": "banana", "pos": p + Vector3(0, 0.8, 0), "r": 4.4, "text": "Hold E: give him a banana", "secs": 0.9, "mark": "Tumbo"})
		3:
			a["yaw"] = Troop._yaw_to(p, me)
			st["reach"] = move_toward(float(st.get("reach", 0.0)), 1.0 if _meet_t > 1.2 else 0.0, dt * 1.6)
			for u in game.uses:
				if str(u["id"]) == "banana":
					u["pos"] = p + Vector3(0, 0.8, 0)
			if d > 4.0 and a["job"] == "stay" and _meet_t > 1.5:          # not close enough yet, or you walked off: he comes to you
				a["job"] = "go"
				a["goal"] = me + (p - me).normalized() * 2.8
		4:
			if _meet_t > 1.15:
				_meet = 5
				_meet_t = 0.0
				troop.bananas -= 1
				st["reach"] = 0.0
				st["sit"] = true
				st["eat"] = true
				all_do("_hand", [0])
				game.bank.play("ape/munch", p, 5.0)
				title = "He likes it"
				hint = ""
				_others_come(me)
		5:
			if _meet_t > 1.6 and _meet_t - dt <= 1.6:
				all_do("_hand", [1])
				game.bank.play("ape/munch", p, 5.0)
			if _meet_t > 3.4 and _meet_t - dt <= 3.4:
				all_do("_hand", [2])
				all_do("_hat_trick")
			if _meet_t > 5.2:
				_meet = 6
				all_do("_hand", [-1])
				st["eat"] = false
				_friends(true)


## Your gun goes down by itself, and so does everybody else's.
func _calm(on: bool) -> void:
	if game.view:
		game.view.calm = on
	game.calm = on


func _hand(state: int) -> void:
	var a: Dictionary = troop.ape(0)
	if _in_hand:
		_in_hand.queue_free()
		_in_hand = null
	if state < 0:
		return
	_in_hand = Banana.build(state)
	_in_hand.scale = Vector3.ONE * 1.15
	var h := (a["node"] as Node3D).find_child("Hold", true, false)
	(h if h else a["node"]).add_child(_in_hand)
	if h == null:
		_in_hand.position = Vector3(0.2, 1.1, -0.6)


## The rest of the troop comes out of the leaves and sits down beside your squad.
func _others_come(_me: Vector3) -> void:
	var squad: Array = game.squad()
	for i in range(1, 6):
		var o: Dictionary = troop.ape(i)
		if o["job"] == "ride":
			continue
		var by: Vector3 = squad[(i - 1) % squad.size()].global_position if not squad.is_empty() else troop.boss()
		o["job"] = "go"
		o["goal"] = _by(by + ((o["pos"] as Vector3) - by).normalized() * 1.7)
		o["st"]["sit"] = false


## Biscuit has seen the medic's hat.
func _hat_trick() -> void:
	say("medic", "Hey! That's my hat. Give me my... all right. Keep it.", "hat", (troop.ape(5)["pos"] as Vector3))
	if _hat:
		return
	_hat = Node3D.new()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.42, 0.40, 0.26)
	green.roughness = 0.95
	var top := CylinderMesh.new()
	top.top_radius = 0.10
	top.bottom_radius = 0.115
	top.height = 0.10
	var brim := CylinderMesh.new()
	brim.top_radius = 0.20
	brim.bottom_radius = 0.205
	brim.height = 0.012
	_hat.add_child(_part(top, green, Vector3(0, 0.05, 0), Vector3.ZERO))
	_hat.add_child(_part(brim, green, Vector3.ZERO, Vector3(0.06, 0, 0)))
	var head := (troop.ape(5)["node"] as Node3D).find_child("Hat", true, false)
	if head:
		head.add_child(_hat)
		troop.ape(5)["st"]["hat"] = true


func _friends(loud: bool) -> void:
	troop.friends = true
	for a in troop.apes:
		if a["job"] == "ride":
			continue
		a["job"] = "follow"
		a["st"].merge({"sit": false, "reach": 0.0, "eat": false, "beat": false, "up": 0.0}, true)
	all_do("_calm", [false])
	if not loud:
		return
	game.uses = game.uses.filter(func(u): return str(u["id"]) != "banana")
	game.bank.play("ape/hoot", troop.boss(), 6.0)
	say("hq", "Say again, all call signs? You have a WHAT?", "g1")
	say("heavy", "A troop, Home Plate. We have a troop.", "g2")
	_begin(3)
	game.hud.banner("You have a troop!", "Tumbo, Mama Safi, Knuckles, Pepper, Moto and Biscuit. F sends them where you look.")


# ---- F
func _animal_key() -> void:
	if not troop.friends:
		if step == 2:
			game.hud.note("They don't know you yet")
		return
	var what: Dictionary = troop.look(by())
	var t: String = troop.order(what, by())
	if t != "":
		game.hud.note(t)
	elif step == 3 and not tasks.is_empty():
		tasks[0][1] = true


func f_hint() -> String:
	if troop == null or not troop.friends or troop.wild_t > 0.0:
		return ""
	var w: Dictionary = troop.look()
	if w.is_empty():
		return ""
	var tired := ""
	if troop.rest_t > 0.0:
		tired = " (a banana first)" if troop.bananas > 0 else " (in %d s)" % ceili(troop.rest_t)
	return "F: %s%s" % [{"wall": "break the wall", "truck": "turn it over", "tree": "shake the tree", "soldier": "send the gorillas"}[w["kind"]], tired]


func f_line() -> String:
	if troop == null or not troop.friends:
		return ""
	var s := "ready"
	if troop.wild_t > 0.0:
		s = "going wild"
	elif troop.rest_t > 0.0:
		s = "resting %d s" % ceili(troop.rest_t)
	return "F: gorillas %s   bananas %d" % [s, troop.bananas]


# ---- 3: the camp
func _camp(n: int) -> void:
	tasks[1][1] = n == 0
	aim = _nearest_foe(_spot("camp"))
	_count_left()
	if _phase == 0 and (n <= 5 or _t > 40.0):
		_phase = 1
		var roads: Dictionary = plan.get("trucks", {})
		if roads.has("camp"):
			_truck("camp", 6, _spot("camp"))
			say("sniper", "Truck coming in! Point Tumbo at it!", "c2", _spot("camp"), 0.9)
	elif _phase == 1 and n == 0 and _t > 6.0:
		say("medic", "They let the truck lie there like a beetle. I love them.", "c3")
		_begin(4)


# ---- 4: three walls
func _first_ring() -> int:
	for r in 3:
		if not _ring_open(r):
			return r
	return 3


func _ring_open(r: int) -> bool:
	return level.get("weak").any(func(w): return int(w["ring"]) == r and bool(w["broken"]))


func _ring_guards(r: int) -> void:
	if r > 2:
		return
	_guards("ring%d" % (r + 1), ["e_rifle", "e_storm", "e_rifle", "e_mg", "e_armor"])
	_houses("ring%d" % (r + 1), 2, _spot("camp"), ["e_rifle", "e_sniper", "e_storm"])
	for w in level.get("weak"):
		if int(w["ring"]) == r:
			game.uses.append({"id": "weak_" + str(w["id"]), "pos": (w["pos"] as Vector3) + Vector3(0, 1.4, 0), "r": 0.0, "text": "", "secs": 1.0, "mark": "Weak wall", "job": "look at it, press F"})


func _walls(me: Vector3) -> void:
	tasks = []
	for r in 3:
		tasks.append(["Break through the %s wall" % RINGS[r], _ring_open(r), "look at a gold mark, press F"])
	var best := Vector3.INF
	for w in level.get("weak"):
		if int(w["ring"]) == _ring and not bool(w["broken"]):
			var p: Vector3 = w["pos"]
			if best == Vector3.INF or me.distance_to(p) < me.distance_to(best):
				best = p
	aim = best + Vector3(0, 1.4, 0) if best != Vector3.INF else _spot("yard")
	aim_name = "Weak wall"
	if _ring > 2:
		_begin(5)


func _on_wall_down(id: String) -> void:
	for w in level.get("weak"):
		if str(w["id"]) != id:
			continue
		game.uses = game.uses.filter(func(u): return str(u["id"]) != "weak_" + id)
		if step != 4 or int(w["ring"]) != _ring:
			return
		game.uses = game.uses.filter(func(u): return not str(u["id"]).begins_with("weak_"))
		_check = _by(w["pos"])
		_ring += 1
		var left := 3 - _ring
		game.hud.banner("The %s wall is down!" % RINGS[_ring - 1], ["Now for the courtyard.", "One wall to go.", "Two walls to go."][clampi(left, 0, 2)])
		say("heavy", ["Knock knock.", "I'm never using a door again.", "Three walls. Three!"][_ring - 1], "", w["pos"], 0.7)
		_ring_guards(_ring)
		return


# ---- 5: the yard
func _send_wave(n: int) -> void:
	var c := _spot("yard")
	match n:
		1:
			_come(9, _from("road"), c, ["e_rifle", "e_storm", "e_rifle"])
			_truck("gate", 8, c)
			say("sniper", "Truck at the gate! Gorillas, that one's yours!", "w1", _from("road"), 0.9)
		2:
			_come(9, _from("north"), c, ["e_storm", "e_rifle", "e_armor"])
			_come(5, _from("east"), c, ["e_rifle", "e_rocket"])
			_truck("gate", 8, c, ["e_rifle", "e_mg", "e_storm"])
			say("medic", "From the north, out of the trees! Lots of them!", "w2", _from("north"), 0.9)
		3:
			_come(10, _from("road"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(9, _from("east"), c, ["e_rifle", "e_storm", "e_rocket"])
			_truck("gate", 8, c, ["e_storm", "e_armor", "e_rifle"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Everybody he's got, and an armoured car!", "w3", _from("road"), 1.0)


# ---- 6: the keep
## While nobody was looking, Tumbo has found the best chair in the house, and a hat.
func _sit_tumbo() -> void:
	var s = level.spots.get("chair", null)
	if not s is Vector3:
		return
	var a: Dictionary = troop.ape(0)
	a["job"] = "stay"
	a["pos"] = s
	a["yaw"] = Troop._yaw_to(s, _spot("cupboard"))
	a["st"].merge({"sit": true, "charge": false, "push": false, "up": 0.0, "beat": false, "hat": true}, true)
	all_do("_beret")


## The Marshal's hat looks good on him.
func _beret() -> void:
	var head := (troop.ape(0)["node"] as Node3D).find_child("Hat", true, false)
	if head:
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.48, 0.07, 0.08)
		red.roughness = 0.9
		var beret := SphereMesh.new()
		beret.radius = 0.19
		beret.height = 0.15
		head.add_child(_part(beret, red, Vector3(0.03, 0.03, 0), Vector3(0, 0, -0.22)))


func _used(u: Dictionary) -> void:
	match str(u["id"]):
		"banana":
			game.uses.erase(u)
			_meet = 4
			_meet_t = 0.0
			all_do("_offers", [by().uid])
		"safe":
			game.uses.erase(u)
			tasks[0][1] = true
			game.bank.play("door/metal_open", _spot("safe"), 4.0)
			say("engineer", "Radio orders. Every day at six, from very far south. And the circle with the line.", "k1")
			say("hq", "So the Marshal takes orders too. Ask him who from.", "k2")
			_come(8, _from("road"), _spot("yard"), ["e_storm", "e_rifle", "e_armor"])
			_both()
		"cupboard":
			game.uses.erase(u)
			tasks[1][1] = true
			game.bank.play("door/wood_slam", _spot("cupboard"), 4.0)
			_out_he_comes()
			game.hud.banner("You found the Marshal!", "He was hiding from Tumbo, who is sitting in his chair. In his hat.")
			say("heavy", "He wants to surrender. To us. Not to the gorilla.", "k3", _spot("cupboard"), 0.6)
			_both()


## Your hand with the banana in it.
func _offers(who: int) -> void:
	if game.view and game.me and game.me.uid == who:
		game.view.calm = false
		game.view.offer()


func _both() -> void:
	if not (tasks[0][1] and tasks[1][1]) or _phase == 2:
		return
	_phase = 2
	_t = 0.0
	title = "Get to the boat"
	hint = "Back through the holes in the walls, down to the river."
	aim = _spot("landing")
	aim_name = "Boat"
	_check = _by(_spot("yard"))
	troop.ape(0)["job"] = "follow"
	troop.ape(0)["st"]["sit"] = false
	troop.rest_t = 0.0
	say("hq", "That's the Marshal and his papers. Bring them both down to the river.", "k4", _spot("landing"))


## The Marshal walks along behind you, very politely.
func _out_he_comes() -> void:
	_marshal = captive("marshal", _by(_spot("cupboard")))


func _keep(me: Vector3) -> void:
	if _phase < 2:
		aim = _spot("safe") if not tasks[0][1] else _spot("cupboard")
		aim_name = "Safe" if not tasks[0][1] else ("The Marshal?" if _t > 45.0 or me.distance_to(_spot("cupboard")) < 7.0 else "")
		counter = "Somebody is sneezing in here" if tasks[0][1] and not tasks[1][1] else ""
		return
	counter = "%d m to the boat" % int(me.distance_to(aim))
	if me.distance_to(_spot("landing")) < 5.0:
		game.bank.play("ape/drum", troop.boss(), 8.0)
		_finish()


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	_ape_t -= game.get_physics_process_delta_time()
	if troop.friends and _ape_t <= 0.0 and troop.wild_t <= 0.0 and (troop.rest_t <= 0.0 or troop.bananas > 0):
		var what := _auto_target()
		if not what.is_empty():
			_ape_t = 3.0
			troop.order(what)
			if step == 3 and not tasks.is_empty():
				tasks[0][1] = true
	match step:
		1:
			return Vector3.INF
		2:
			if _meet == 0:
				return _spot("clearing")
			return troop.boss() if _meet == 3 and game.me.global_position.distance_to(troop.boss()) > 3.8 else Vector3.INF
		3:
			return _by(_spot("camp"), Vector3(-8, 0, 0)) if _left() > 0 else _spot("camp")
		4:
			return _by(aim - Vector3(0, 1.4, 0), Vector3(-6, 0, 0)) if _ring <= 2 else _spot("yard")
		5:
			return _spot("yard") if _phase == 0 else _by(_spot("yard"), Vector3(-3, 0, 2))
		6:
			if _phase == 2:
				return _spot("landing")
			return _spot("safe") if not tasks[0][1] else _spot("cupboard")
	return Vector3.INF


func _auto_target() -> Dictionary:
	var me: Vector3 = game.me.global_position
	var best := {}
	var bd := 45.0
	for c in troop._things():
		var d: float = me.distance_to(c["pos"])
		if step == 4:
			d *= 0.2 if c["kind"] == "wall" and int(c["ref"]["ring"]) == _ring else 1.0
		elif c["kind"] == "wall":
			continue
		if d < bd:
			bd = d
			best = c
	return best
