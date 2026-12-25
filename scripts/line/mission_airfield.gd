extends "res://scripts/line/mission_base.gd"
## Mission 4, Savanna Airfield: through a minefield with a giant rat called Peanut, past the fence, blow up the parked
## helicopters and the fuel, hold out against the ones that got off the ground, take the tower (the Marshal gets away: level 5), and leave
## by truck. New here: mines, helicopters in the air, anti-air guns you use yourself.

const Heli := preload("res://scripts/line/heli.gd")
const TruckModel := "res://scripts/line/truck_model.gd"

var _parked: Array = []            # helicopters on their pads: {id, node, pos, up}
var _tanks: Array = []             # fuel tanks: {id, pos, up}
var _flying: Array = []
var _truck_out: Node3D
var _sniff_t := 0.0
var _way := PackedVector3Array()
var _way_i := 0
var _rat_v := 0.0
var _found := 0


func _set_up() -> void:
	_check = _spot("camp")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("aa", []):
		add_mount("aa", at(float(p[0]), float(p[1])), float(p[2]), PI)
	for p in plan.get("mines", []):
		game.mines.add(at(float(p[0]), float(p[1])))
	var i := 0
	for p in level.spots.get("pads", []):
		var h: Node = Heli.new()
		h.on_ground = true
		game.add_child(h)
		h.setup(game, game.next_uid(), PackedVector3Array([p, p]))
		h.global_position = p
		h.rotation.y = randf_range(-0.4, 0.4) + PI
		_parked.append({"id": "heli%d" % i, "node": h, "pos": p, "up": true})
		i += 1
	i = 0
	for p in level.spots.get("tanks", []):
		_tanks.append({"id": "tank%d" % i, "pos": p, "up": true})
		i += 1


func _spot(n: String) -> Vector3:
	var s = level.spots.get(n, null)
	return s if s is Vector3 else _check


func _pt(p: Array) -> Vector3:
	var v := at(float(p[0]), float(p[1]))
	if p.size() > 2:
		v.y = float(p[2]) + 0.05
	return v


func _guards(group: String, kits: Array, n := 99) -> void:
	var list: Array = (plan.get("guards", {}) as Dictionary).get(group, [])
	for i in mini(n, list.size()):
		_put(str(kits[i % kits.size()]), "guard", _pt(list[i]), Vector3(-1.0, 0, randf_range(-1, 1)))


func _houses(group: String, each: int, face: Vector3, kits: Array) -> void:
	for nm in (plan.get("groups", {}) as Dictionary).get(group, []):
		_posts(str(nm), each, face, kits)


func _wave_from(n: String) -> Vector3:
	var w: Dictionary = (level.spots.get("waves", {}) as Dictionary).get(n, {})
	return w.get("from", _spot("hold") + Vector3(70, 0, 0))


func _near(p: Vector3) -> Vector3:
	return level.near(p) if level.has_method("near") else p


# ---------------------------------------------------------------- the way in: on foot from the camp, with a word first
func _ride() -> void:
	put_us(_spot("camp"), -PI / 2)
	put_animal("giant_rat", "Peanut", _near(_spot("camp") + Vector3(2.0, 0, -1.5)), -PI / 2)
	say("hq", "All call signs, Home Plate. The Marshal has six helicopters on that field. In an hour they'll be in the air.", "r1")
	say("hq", "The rangers will show you a hole in the fence. They'll also show you why nobody uses it.", "r2")
	_begin.call_deferred(1)


# ---------------------------------------------------------------- the steps
func _step(n: int) -> void:
	match n:
		1:
			title = "Cross the minefield"
			hint = "The grass is full of mines. Peanut the rat smells them: walk behind her, round the little flags."
			aim = _spot("hole")
			aim_name = "Hole in the fence"
			_guards("west", ["e_rifle", "e_rifle", "e_sniper"])
			_houses("post", 1, _spot("camp"), ["e_rifle", "e_sniper"])
			say("engineer", "Her name's Peanut. She finds mines with her nose. She's found four hundred. I've found my lunch.", "a1", animal.global_position if animal else Vector3.INF)
			game.hud.tip("mines", "Send Peanut ahead with F. Where a flag stands there's a mine: walk round it, or shoot it.", 10.0)
		2:
			_check = _spot("hole")
			title = "Blow up the helicopters"
			hint = "Bomb packs, rockets, grenades, a red drum: anything that burns."
			_guards("hangars", ["e_rifle", "e_storm", "e_rifle", "e_armor"])
			_houses("hangars", 2, _spot("hole"), ["e_rifle", "e_storm", "e_mg"])
			for h in _parked:
				if h["up"]:
					bomb_job(h["id"], (h["pos"] as Vector3) + Vector3(1.6, 0.5, 0), "Helicopter", "put a bomb pack on the helicopter", "blow it up: hold E there", 3.4)
			for t in _tanks:
				if t["up"]:
					bomb_job(t["id"], (t["pos"] as Vector3) + Vector3(0, 0.4, 0), "Fuel tank", "put a bomb pack on the fuel tank", "blow it up: hold E there", 3.4)
			say("hq", "You're inside. Helicopters first, fuel second, questions never.", "b1")
			say("heavy", "Christmas came early.", "b2")
		3:
			_check = _near(_spot("hold") + Vector3(-3, 0, 2))
			title = "Shoot down the helicopters"
			hint = "Two of them were in the air. Get to an anti-air gun, or behind something thick."
			aim_name = "Anti-air gun"
			_houses("barracks", 2, _spot("hold"), ["e_rifle", "e_storm"])
			_come(6, _wave_from("barracks"), _spot("hold"), ["e_rifle", "e_storm", "e_rifle"])
			var c := _spot("hold")
			_flying = [add_heli(c, c + Vector3(150, 40, -90), 46.0, 22.0)]
			if game.difficulty != "easy":
				_flying.append(add_heli(c, c + Vector3(-160, 46, -70), 58.0, 27.0))
			say("sniper", "Rotors! There's more of them, and they're not parked!", "c1", c + Vector3(100, 20, -60), 1.0)
		4:
			_check = _near(_spot("hold") + Vector3(-3, 0, 2))
			title = "Take the tower crossroads"
			hint = "Between the hangar and the tower. Dig in there."
			aim = _spot("hold")
			aim_name = "Crossroads"
			_hold = 0.0
			_wave = 0
		5:
			_check = _near(_spot("hold"))
			title = "Take the control tower"
			hint = "Five floors. The radio room with the safe is up there."
			aim = _spot("safe")
			aim_name = "Radio room"
			tasks = [["Get up the tower", false, "stairs inside"], ["Crack the safe", false, "hold E there for ten seconds"], ["Get to the truck", false, ""]]
			_houses("tower", 5, _spot("hold"), ["e_rifle", "e_storm", "e_armor", "e_sniper", "e_mg"])
			_guards("tower", ["e_storm", "e_rifle", "e_armor"])
			game.uses.append({"id": "safe", "pos": _spot("safe"), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("hq", "The Marshal is in the tower. He keeps shouting orders at helicopters you've already shot down.", "e1", _spot("tower_top"))


func _skipped(n: int) -> void:
	put_animal("giant_rat", "Peanut", _near(_spot("camp") + Vector3(2.0, 0, -1.5)), -PI / 2)
	if n >= 2:
		game.mines.mark_near(_spot("hole"), 200.0)
	if n >= 3:
		for h in _parked:
			h["up"] = false
			if is_instance_valid(h["node"]) and h["node"].alive:
				h["node"].hp = 0.0
				h["node"]._blow_up("test")
		for t in _tanks:
			t["up"] = false


func _run(dt: float, me: Vector3) -> void:
	_peanut(dt, me)
	match step:
		1:
			var known: int = game.mines.list.filter(func(q): return q["known"]).size()
			counter = "%d m to the fence, %d mines found" % [int(me.distance_to(aim)), known]
			if me.distance_to(_spot("hole")) < 4.5:
				_begin(2)
		2:
			_boom_step(me)
		3:
			var up := _flying.filter(func(h): return is_instance_valid(h) and h.alive)
			tasks = [["Shoot down the helicopters", up.is_empty(), "%d still flying; the anti-air guns are marked" % up.size()]]
			aim = _nearest_mount(me) if game.mounted == null else (up[0].global_position if not up.is_empty() else Vector3.INF)
			aim_name = "Anti-air gun" if game.mounted == null else "Helicopter"
			if up.is_empty() and _left() <= 3:
				_begin(4)
		4:
			hold_place(dt, me, {"at": _spot("hold"), "name": "crossroads", "won": "The crossroads is yours!", "check": _near(_spot("hold") + Vector3(-3, 0, 2)), "fall": "the hangar", "r": 16.0,
				"then": "Hold it. They come from the barracks, across the runway, and by truck.",
				"lines": ["That's one lot. Reload!", "Last lot, and it's a big one."],
				"ready": func() -> void: say("hq", "Everybody he has left is coming at you. That's good: then they're not somewhere else.", "d1", Vector3.INF, 0.7)},
				_send_wave, func() -> void: _begin(5))
		5:
			_tower_step(me)


func _nearest_mount(me: Vector3) -> Vector3:
	var best := _spot("hold")
	var bd := 1e9
	for m in game.mounts:
		if m.kind == "aa" and m.global_position.distance_to(me) < bd:
			bd = m.global_position.distance_to(me)
			best = m.global_position + Vector3(0, 1.0, 0)
	return best


# ---- Peanut
## F sends her ahead towards the hole in the fence, sniffing; without an order she stays by you. She's far too light to set
## off a mine, and nobody shoots at a rat.
func _animal_key() -> void:
	if step != 1 or animal == null:
		return
	_sniff_t = 26.0
	_way = PackedVector3Array()
	say("engineer", ["Go on, girl. Find it.", "Nose down, Peanut."][randi() % 2], "", animal.global_position)


func _peanut(dt: float, me: Vector3) -> void:
	if animal == null:
		return
	_sniff_t = maxf(0.0, _sniff_t - dt)
	var here := animal.global_position
	var to := me + Vector3(1.3, 0, 0.8)
	if step == 1 and _sniff_t > 0.0:
		to = _spot("hole")
		if here.distance_to(me) > 22.0:
			to = here                                    # she waits when you're too far behind
	if here.distance_to(me) > 45.0:
		animal.global_position = _near(to)
		return
	if here.distance_to(to) > 1.4:
		if _way.is_empty() or _way_i >= _way.size() or _way[-1].distance_to(to) > 3.0:
			var got = game.find_path(here, to)
			if got != null:
				_way = got
				_way_i = 1
		if _way_i < _way.size():
			var q := _way[_way_i] - here
			if Vector2(q.x, q.z).length() < 0.4:
				_way_i += 1
			else:
				_rat_v = move_toward(_rat_v, 2.6 if _sniff_t > 0.0 else 5.0, dt * 6.0)
				var dir := Vector3(q.x, 0, q.z).normalized()
				animal.global_position += dir * _rat_v * dt
				animal.global_position.y = lerpf(animal.global_position.y, level.ground_at(animal.global_position.x, animal.global_position.z) if level.floor_of(animal.global_position) < 0 else me.y, minf(1.0, dt * 10.0))
				animal.rotation.y = lerp_angle(animal.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 8.0))
	else:
		_rat_v = move_toward(_rat_v, 0.0, dt * 12.0)
	var n: int = game.mines.mark_near(here, 5.5)
	if n > 0:
		_found += n
		game.bank.play("reload/pistol", here, -6.0, 2.4)
		if _found <= 3 or _found % 6 == 0:
			game.calls.say(_who("engineer"), ["Peanut's got one. Good girl.", "Another one. Mind the flag.", "She's better at this than the army."][randi() % 3], 3, "peanut", 9.0, here)
	animal_does = {"speed": _rat_v, "sniff": _sniff_t > 0.0, "alert": n > 0}


# ---- 2: helicopters and fuel
func _boom_step(me: Vector3) -> void:
	var left := _parked.filter(func(h): return h["up"])
	var fuel := _tanks.filter(func(t): return t["up"])
	tasks = [["Blow up the helicopters", left.is_empty(), "%d of %d are burning" % [_parked.size() - left.size(), _parked.size()]], ["Blow up the fuel tanks", fuel.is_empty(), "%d of %d are burning" % [_tanks.size() - fuel.size(), _tanks.size()]]]
	for h in _parked:
		if h["up"] and (not is_instance_valid(h["node"]) or not h["node"].alive):
			h["up"] = false
			job_gone(h["id"])
			game.hud.banner("A helicopter less!", "%d to go." % (left.size() - 1) if left.size() > 1 else "That was the last one on the ground.")
	var next := Vector3.INF
	for u in game.uses:
		if u.get("pack", false) and (next == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(next)):
			next = u["pos"]
			aim_name = u["mark"]
	aim = next
	if left.is_empty() and fuel.is_empty():
		say("hq", "I can see the smoke from here. Beautiful.", "b9")
		_begin(3)


func _blast(p: Vector3, r: float, who: Node) -> void:
	if who == null or int(who.team) != 1:
		return
	for h in _parked:
		if h["up"] and is_instance_valid(h["node"]) and h["node"].alive and p.distance_to((h["pos"] as Vector3) + Vector3(0, 1, 0)) < r * 0.8 + 1.2:
			h["node"].last_shooter = who.uid
			h["node"].hp = 0.0
			h["node"]._blow_up("blast")
	for t in _tanks:
		if t["up"] and p.distance_to(t["pos"]) < r * 0.8 + 2.5:
			t["up"] = false
			job_gone(t["id"])
			if level.has_method("wreck"):
				level.wreck("tank", int(str(t["id"]).substr(4)))
			if game.fx:
				game.fx.wreck_fire((t["pos"] as Vector3) + Vector3(0, 1.0, 0), 3.0, 3600.0)
			for i in 4:                       # a fuel tank doesn't go quietly
				_later.append([0.2 + i * 0.35, (t["pos"] as Vector3) + Vector3(randf_range(-3, 3), 1.5 + i, randf_range(-3, 3))])


# ---- 4: the crossroads
func _send_wave(n: int) -> void:
	var c := _spot("hold")
	match n:
		1:
			_come(8, _wave_from("barracks"), c, ["e_rifle", "e_storm", "e_rifle"])
			_truck("west", 8, c)
			say("sniper", "Truck from the west gate! And the barracks just emptied!", "w1", _wave_from("barracks"), 0.9)
		2:
			_come(8, _wave_from("runway"), c, ["e_rifle", "e_armor", "e_storm"])
			_truck("east", 8, c, ["e_rifle", "e_mg", "e_storm"])
			add_heli(c, c + Vector3(160, 40, 60), 50.0, 24.0)
			say("heavy", "Across the runway! And another bird!", "w2", _wave_from("runway"), 0.9)
		3:
			_come(8, _wave_from("east"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(7, _wave_from("west"), c, ["e_rifle", "e_rocket", "e_storm"])
			_truck("east", 8, c, ["e_storm", "e_armor", "e_rifle"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Everything he's got! East, west, and an armoured car!", "w3", _wave_from("east"), 1.0)


# ---- 5: the tower, and out
func _used(u: Dictionary) -> void:
	if str(u["id"]) != "safe":
		return
	game.uses.erase(u)
	_phase = 2
	game.bank.play("door/metal_open", _spot("safe"), 4.0)
	say("medic", "It's a map. A fortress, right in the middle of the rainforest. And the circle with the line.", "e2")
	say("hq", "So that's where he's running to. Bring me that map. There's a ranger truck at the east gate.", "e3", _spot("exit"), 0.7)
	title = "Get to the truck"
	hint = "Out through the east gate. The rangers are waiting, engine running."
	tasks = [["Get up the tower", true, ""], ["Crack the safe", true, ""], ["Get to the truck", false, "follow the dots on the map"]]
	game.hud.banner("You have his map!", "The Marshal flew off to his fortress. Get to the truck at the east gate.")
	aim = _spot("exit")
	aim_name = "Truck"
	_check = _near(_spot("hold"))
	_come(7, _wave_from("runway"), _spot("hold"), ["e_storm", "e_rifle"])
	_truck_out = (load(TruckModel) as GDScript).build()
	game.add_child(_truck_out)
	_truck_out.global_position = _spot("exit") + Vector3(3.4, 0, 0)


func _tower_step(me: Vector3) -> void:
	if _phase == 0:
		if level.place_name(me) == "Control Tower" and not tasks[0][1]:
			tasks[0][1] = true
		if game.use_t > 1.0:
			_phase = 1
			_come(7, _wave_from("barracks"), _spot("safe"), ["e_storm", "e_rifle", "e_storm", "e_armor"])
			say("heavy", "Boots on the stairs! A lot of boots!", "e4", Vector3.INF, 1.0)
	elif _phase == 2:
		counter = "%d m to the truck" % int(me.distance_to(aim))
		if me.distance_to(_spot("exit")) < 5.0:
			_finish()


# ---------------------------------------------------------------- the test player's plans
func _auto() -> Vector3:
	match step:
		1:
			return _spot("hole") if _sniff_t < 22.0 else game.me.global_position
		2:
			if not game.shots.packs_of(game.me).is_empty():
				return _spot("hole")
			for u in game.uses:
				if u.get("pack", false):
					return u["pos"]
			return _spot("hold")
		3:
			return _spot("hold")
		4:
			return _spot("hold")
		5:
			return _spot("safe") if _phase < 2 else _spot("exit")
	return Vector3.INF


func _auto_press() -> void:
	if step == 1 and _sniff_t <= 0.0:
		_animal_key()
	if step == 3 or step == 4:                     # the test player can't use the guns: the birds get tired of it after a while
		for h in game.foes():
			if h.kit_id == "e_heli" and _t > 60.0:
				h.take_hit(25.0, game.me.global_position, game.me.uid, h.chest(), "bullet")
