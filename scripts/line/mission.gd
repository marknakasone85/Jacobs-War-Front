extends Node
## Mission 1, Harbour at Dawn (HOLD_THE_LINE_STORY.md): ride in, the beach, the fish market, the lanes, hold the square,
## Barnaby the donkey, the fort in any order, the safe, and out. It puts the enemies in, says what to do, and keeps the
## checkpoints. Nobody loses: if you go down and nobody reaches you, you start again from the last checkpoint.

const G := preload("res://scripts/line/guns.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")
const HQ := "Home Plate"
const Car := preload("res://scripts/line/car.gd")
const Truck := preload("res://scripts/line/truck.gd")
const ALIVE := 30                 # never more of them at once than this: the rest wait their turn just out of town

const RIDE := 21.0                # seconds the boat ride takes

var game: Node
var level: Node3D
var plan: Dictionary
var step := 0
var title := ""                   # what to do, for the panel
var hint := ""                    # how
var aim := Vector3.INF            # where the marker points
var progress := -1.0              # 0..1 for a bar, -1 = none
var progress_text := ""
var counter := ""                 # "4 enemies left"
var tasks: Array = []             # a list to tick off, on the screen as long as there is one: [text, done, note]
var done := false
var strikes: Array = []           # shells on their way: {pos, r, t, all}

var _check := Vector3.ZERO
var _mine: Array = []             # enemies of this step
var _t := 0.0
var _phase := 0
var _wave := 0
var _flush_t := 0.0
var _rocket_t := 0.0
var _lost := false                # the square was taken back once in this wave
var _hold := 0.0
var _ride_t := 0.0
var _boats: Array = []            # [node, from, to]
var _seats := {}
var _said := {}
var _radar_up := true
var _guns_up: Array = [true, true, true]
var _gate_shut := true
var _donkey: Node3D
var _donkey_path := PackedVector3Array()
var _donkey_i := 0
var _donkey_state := "none"       # none waiting going back clear
var _donkey_t := 0.0
var _charges := false             # Barnaby's charges are at the gate
var _shell_t := 14.0
var _auto_t := 0.0
var _end_t := 0.0
var _intro := {}
var _last_n := -1
var _later: Array = []             # [seconds, place]: bangs still to come
var crates: Array = []            # green ammo boxes
var _coming: Array = []           # soldiers waiting for room: [kit, from, to]
var _ghost := {}                  # where a bomb pack goes: a gold one blinks there


func setup(g: Node) -> void:
	game = g
	level = g.level
	plan = JSON.parse_string(FileAccess.get_file_as_string(g.PLAN))
	_check = at(20, 48)
	for d in plan["drums"]:
		game.shots.add_drum(at(float(d[0]), float(d[1])))
	for c in [[58, 60], [108, 58], [72, 106], [126, 117], [139, 133], [46, 165], [87, 209], [140, 199]]:
		_ammo_box(at(float(c[0]), float(c[1])))
	_make_us()
	var from := int(Settings.arg("line-step", "0"))
	if from > 0:
		_skip_to(from)
	else:
		_start_ride()


## A point of the plan (metres east and north) on the ground.
func at(x: float, y: float) -> Vector3:
	var gx := x - 130.0
	var gz := 116.0 - y
	return Vector3(gx, level.ground_at(gx, gz), gz)


func checkpoint() -> Vector3:
	return _check


func _make_us() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var signs: Array = Profile.data.get("line_squad", [])
	if signs.size() != 4:
		signs = G.call_signs(4, rng)
		Profile.data["line_squad"] = signs
		if Profile.has_method("save"):
			Profile.save()
	var you := str(Profile.data.get("line_sign", ""))
	if you == "":
		you = "Player 1"
	var p := _check
	var m: Node = game.add_fighter(1, game.kit, you, p, 0.0)
	game.take_over(m)
	var kits := ["sniper", "medic", "engineer", "heavy"]
	for i in 4:
		var f: Node = game.add_fighter(1, kits[i], str(signs[i]), p + Vector3(-3.0 + i * 1.8, 0.2, 2.0), 0.0)
		f.role = kits[i]
		game.add_brain(f, "squad")


func _who(role: String) -> String:
	for s in game.squad():
		if s.kit_id == role and s.active():
			return s.call_sign
	var any: Array = game.squad().filter(func(o): return o.active())
	return any[0].call_sign if not any.is_empty() else HQ


func say(role: String, text: String, key := "", at_pos := Vector3.INF, urge := 0.4) -> void:
	if key != "":
		if _said.has(key):
			return
		_said[key] = true
	game.calls.say(HQ if role == "hq" else _who(role), text, 5, "", 0.0, at_pos, Callable(), urge)


# ---------------------------------------------------------------- the ride in
func _start_ride() -> void:
	step = 0
	game.playing = false
	title = ""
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
	say("medic", "Stay close, keep low, and nobody bleeds on my boots.", "r3")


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


static func _cap(r: float, l: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = l
	return c


static func _part(m: Mesh, mat: Material, p: Vector3, r: Vector3) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.position = p
	i.rotation = r
	return i


## True while the mission moves the camera.
func camera(dt: float) -> bool:
	if step != 0 or done:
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
	var mine: Array = _seats[game.me]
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


# ---------------------------------------------------------------- enemies
func _put(kit: String, mode: String, p: Vector3, look := Vector3.ZERO) -> Node:
	if mode != "post" and level.has_method("near"):
		p = level.near(p)
	var yaw := atan2(-look.x, -look.z) if look.length() > 0.1 else randf() * TAU
	var f: Node = game.add_fighter(0, kit, "", p, yaw)
	var b = game.add_brain(f, mode)
	b.post = p
	b.post_look = look
	_mine.append(f)
	return f


## `n` of a building's windows (or roof): the ones that look most towards `face`.
func _posts(place: String, n: int, face: Vector3, kits: Array, kind := "") -> void:
	n = _some(n)
	var list: Array = level.posts.filter(func(q): return str(q["place"]) == place and (kind == "" or str(q["kind"]) == kind) and not _said.has(q["pos"]))
	var ranked := list.map(func(q): return [_worth(q, face), q])
	ranked.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for i in mini(n, ranked.size()):
		var q: Dictionary = ranked[i][1]
		_said[q["pos"]] = true
		_put(str(kits[i % kits.size()]), "post", q["pos"], q["look"])
	if list.size() < n:
		var c := _centre(place)
		for i in n - list.size():
			_put(str(kits[i % kits.size()]), "guard", c + Vector3(randf_range(-2, 2), 0.1, randf_range(-2, 2)))


func _worth(q: Dictionary, face: Vector3) -> float:
	var to := (face - (q["pos"] as Vector3))
	to.y = 0
	return to.normalized().dot(q["look"]) + int(q["floor"]) * 0.25 + randf() * 0.15


func _centre(place: String) -> Vector3:
	for b in plan["buildings"] + plan["fort"]["buildings"]:
		if str(b[0]) == place:
			var x := float(b[1]) + float(b[3]) * 0.5
			var y := float(b[2]) + float(b[4]) * 0.5
			var p := at(x, y)
			for pl in level.places:
				if str(pl["name"]) == place:
					p.y = (pl["box"] as AABB).position.y
			return p
	return _check


## Fewer of them on the easier settings.
func _some(n: int) -> int:
	return maxi(1, int(round(n * float(game.level_data["many"]))))


func _come(n: int, from: Vector3, to: Vector3, kits: Array, spread := 3.5) -> void:
	n = _some(n)
	for i in n:
		if game.foes().size() >= ALIVE:
			_coming.append([str(kits[i % kits.size()]), from, to])
			continue
		_one(str(kits[i % kits.size()]), from, to, spread)


func _one(kit: String, from: Vector3, to: Vector3, spread := 3.5) -> void:
	var p := from + Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))
	p.y = level.ground_at(p.x, p.z) + 0.05
	var f := _put(kit, "wave", p, to - from)
	f.brain.goal = to
	f.brain.alert(to)


## A truck full of soldiers comes down one of the plan's truck roads; they jump off the back and go for `to`.
func _truck(road: String, n: int, to: Vector3, kits := ["e_rifle", "e_storm", "e_rifle"]) -> Node:
	var way := PackedVector3Array()
	for p in plan["trucks"][road]:
		way.append(at(float(p[0]), float(p[1])))
	var c := Truck.new()
	game.add_child(c)
	c.setup(game, game.next_uid(), way)
	c.cargo = _some(n)
	c.goal = to
	c.kits = kits
	c.unloaded.connect(func(p: Vector3, kit: String) -> void: _one(kit, p, c.goal, 0.3))
	c.start()
	game.fighters.append(c)
	game.hulls.append(c)
	_mine.append(c)
	game.hud.tip("truck", "A truck full of soldiers! Stop it before they jump out: rockets, grenades (G), or lots of bullets.", 8.0)
	return c


func _left() -> int:
	_mine = _mine.filter(func(u): return is_instance_valid(u) and u.alive and not u.is_queued_for_deletion())
	var n := _coming.size()
	for u in _mine:
		n += int(u.cargo) if u.kit_id == "e_truck" else 1
	return n


func on_dead(_u: Node) -> void:
	pass


# ---------------------------------------------------------------- the steps
func _begin(n: int) -> void:
	step = n
	_t = 0.0
	_coming = []
	_mine = []                       # whoever you slipped past is still there, but doesn't count any more
	_replace_lost()
	for u in game.squad():
		if u.brain:
			u.brain.recall()
	for u in [game.me] + game.squad():
		refill(u, false)
	_phase = 0
	progress = -1.0
	progress_text = ""
	counter = ""
	tasks = []
	game.playing = true
	print("STEP %d t=%.0f" % [n, game.clock])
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
			game.hud.tip("knife", "V is your knife. Crouch (C), sneak up behind a guard, and nobody hears a thing.", 9.0)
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
			_put_donkey()
			say("hq", "Good work. The front gate is a killing ground. There's another way in: old steps, west side.", "d1")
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
			_task_uses()
			say("hq", "You're in! Radar, guns, headquarters. Your call which one first.", "o1")
		7:
			title = "Crack the safe"
			hint = "Hold E at the safe. Your squad keeps them off you."
			aim = _safe()
			_check = _centre("Headquarters") + Vector3(0, 0.2, 0)
			tasks = [["Crack the safe", false, "hold E there for ten seconds"], ["Get the file to the boats", false, ""]]
			game.uses.append({"id": "safe", "pos": _safe(), "r": 2.4, "text": "Hold E: crack the safe", "secs": 10.0, "mark": "Safe", "job": "hold E there"})
			say("engineer", "There's the safe. Ten seconds. Keep them off me. Keep them off you, I mean.", "s1", _safe())
	_last_n = -1
	game.hud.banner(title, hint)


func _skip_to(n: int) -> void:
	_radar_up = true
	for u in [game.me] + game.squad():
		u.set_physics_process(true)
	if n >= 6:
		level.open_gate("back_gate")
		_gate_shut = false
	_begin(clampi(n, 1, 7))
	var i := 0
	for u in [game.me] + game.squad():
		u.global_position = _check + Vector3((i % 3) * 1.3 - 1.3, 0.2, (i / 3) * 1.4)
		i += 1


func _physics_process(dt: float) -> void:
	if step == 0 or done:
		if done:
			_end_t += dt
		return
	_t += dt
	_strike(dt)
	_walk_donkey(dt)
	if not _coming.is_empty() and game.foes().size() < ALIVE:
		var w: Array = _coming.pop_front()
		_one(w[0], w[1], w[2])
	if game.me.downed and game.me.bleed <= 0.0:
		give_up()
	var n := _left()
	var me: Vector3 = game.me.global_position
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
			var inside: int = _mine.filter(func(u): return u.global_position.distance_to(me) < 40.0).size()
			counter = "%d m to the square" % int(me.distance_to(sq))
			if me.distance_to(sq) < 17.0:
				say("medic", "That's the square!", "l3", sq)
				_begin(4)
			var _u := inside
		4:
			_square(dt, me)
		5:
			_donkey_step(me)
		6:
			_fort_step(dt, me)
		7:
			_safe_step(dt, me)
	if step in [1, 2, 7] and _left() != _last_n:
		_last_n = _left()
		counter = "%d enem%s left" % [_last_n, "y" if _last_n == 1 else "ies"] if _last_n > 0 else ""


func _nearest_foe(fallback: Vector3) -> Vector3:
	var best := fallback
	var bd := 1e9
	for u in _mine:
		if is_instance_valid(u) and u.alive and not (u.kit_id == "e_truck" and u.cargo == 0):
			var d: float = u.global_position.distance_to(game.me.global_position)
			if d < bd:
				bd = d
				best = u.global_position + Vector3(0, 1.0, 0)
	return best


# ---- 4: the square
func _square(dt: float, me: Vector3) -> void:
	var c := at(131, 128)
	var near: int = game.foes().filter(func(u): return u.global_position.distance_to(c) < 17.0).size()
	var ours: bool = game.fighters.any(func(u): return u.team == 1 and u.active() and u.global_position.distance_to(c) < 15.0)
	match _phase:
		0:
			if near == 0 and me.distance_to(c) < 15.0:
				_hold += dt
			progress = clampf(_hold / 5.0, 0.0, 1.0)
			progress_text = "Taking the square" if near == 0 else "%d enem%s still here" % [near, "y" if near == 1 else "ies"]
			if _hold >= 5.0:
				_phase = 1
				_t = 0.0
				game.hud.banner("The square is yours!", "Now hold it. They come from the north, the east and the west.")
				_check = at(124, 118)
				title = "Hold the square"
				hint = "Get behind the sandbags. They come from the north, the east, and over the roofs in the west."
				say("hq", "They want that square back. Company's coming from the north and the east. Dig in.", "q1", at(131, 160), 0.7)
				game.hud.tip("hold", "Stay near the fountain. If they push you all out of the square, they take it back.", 9.0)
		1:
			var wait := 14.0 if _lost else 24.0
			progress = clampf(_t / wait, 0.0, 1.0)
			progress_text = "They're coming"
			if _t > wait:
				_phase = 2
				_hold = 5.0
				_wave = maxi(1, _wave)
				if not _lost or _left() < 4:
					_send_wave()
				_lost = false
		2:
			var n := _left()
			counter = "Wave %d of 3: %d left" % [_wave, n]
			if near > 0 and not ours:
				_hold = maxf(0.0, _hold - dt * 0.45)
			else:
				_hold = minf(5.0, _hold + dt)
			progress = _hold / 5.0
			progress_text = "The square is ours" if ours else "They're taking it!"
			aim = c if n > 3 else _nearest_foe(c)          # the last few: show where they are
			_flush(dt, n)
			if _hold <= 0.0:
				say("medic", "We've lost the square! Fall back to the school!", "", at(118, 100), 0.9)
				_phase = 0
				_lost = true
				title = "Take the square back"
				hint = "Clear everybody out from round the fountain."
				_hold = 0.0
				return
			if n <= (1 if _wave < 3 else 0):
				if _wave < 3:
					_wave += 1
					_t = 0.0
					game.hud.banner("Wave %d is beaten!" % (_wave - 1), "Reload. A crate with ammo and armour is coming down by parachute.")
					var spot: Vector3 = level.near(at(125.0 + _wave * 3.0, 121.0)) if level.has_method("near") else at(131, 121)
					game.finds.drop(spot)
					game.calls.say(HQ, "Supply drop on its way down to you. Ammo, grenades, plates.", 3, "drop%d" % _wave, 30.0, spot)
					_phase = 3
					say("heavy", ["", "", "That's one lot. Reload!", "One more. Here comes the big one."][_wave], "q_w%d" % _wave)
				else:
					say("hq", "The square is ours! Dig in, fishermen are on their way up to help you hold it.", "q9")
					_begin(5)
		3:
			progress = clampf(_t / 18.0, 0.0, 1.0)
			progress_text = "Next wave"
			counter = "Reload. Get your people up"
			if _t > 18.0:
				_phase = 2
				_send_wave()


## The car can't sit there for ever because everybody has run out: the gunner digs up another rocket now and then.
func _more_rockets(dt: float) -> void:
	if not game.hulls.any(func(h): return is_instance_valid(h) and h.alive):
		return
	for s in game.squad():
		if s.kit_id == "heavy" and s.active() and int(s.guns[1]["ammo"]) + int(s.guns[1]["spare"]) == 0:
			_rocket_t += dt
			if _rocket_t > 13.0:
				_rocket_t = 0.0
				s.guns[1]["spare"] = 1
				game.calls.say(s.call_sign, ["Found another rocket!", "One more rocket! Cover me!", "Last one, I promise!"][randi() % 3], 3, "rocket", 10.0)


## The last few of a wave don't sit somewhere for ever: after a while they come at you.
func _flush(dt: float, n: int) -> void:
	_more_rockets(dt)
	if n == 0 or n > 3:
		_flush_t = 0.0
		return
	_flush_t += dt
	if _flush_t < 22.0:
		return
	_flush_t = 0.0
	for u in _mine:
		if is_instance_valid(u) and u.alive and u.brain:
			u.brain.mode = "wave"
			u.brain.goal = game.me.global_position
			u.brain._leave_cover()
			u.brain.alert(game.me.global_position, true)


## The big one: down Fort Road, round the corner, to the top of the steps.
func _car() -> void:
	var road := PackedVector3Array()
	for p in plan["car"]:
		road.append(at(float(p[0]), float(p[1])))
	road[road.size() - 1] = at(128.2, 156.0)
	road.append(at(127.8, 149.6))                          # the left edge of the steps: it sees the square, others can pass
	var c := Car.new()
	game.add_child(c)
	c.setup(game, game.next_uid(), road)
	c.start()
	game.fighters.append(c)
	game.hulls.append(c)
	_mine.append(c)


func _send_wave() -> void:
	var c := at(131, 130)
	var kits := ["e_rifle", "e_storm", "e_rifle", "e_rifle"]
	match _wave:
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
			if not game.hulls.any(func(h): return is_instance_valid(h) and h.kit_id == "e_car"):      # one is enough, also when you have to take the square twice
				_car()
			say("sniper", "All of them, all sides! And there's an armoured car on Fort Road!", "w3", at(160, 170), 1.0)
			say("engineer", "Bullets won't touch it. Rockets, grenades, or lure it past a red drum!", "w3b", at(131, 160), 0.8)


# ---- 5: Barnaby
func _put_donkey() -> void:
	if _donkey:
		return
	_donkey = Animals.build("donkey", 1)
	game.add_child(_donkey)
	_donkey.global_position = at(33, 167)
	_donkey.rotation.y = -PI / 2
	_donkey_state = "waiting"
	for sx in [-1.0, 1.0]:
		var bag := BoxMesh.new()
		bag.size = Vector3(0.2, 0.34, 0.46)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.25, 0.16)
		_donkey.add_child(_part(bag, mat, Vector3(sx * 0.33, 0.92, 0.0), Vector3.ZERO))


func _donkey_step(me: Vector3) -> void:
	match _phase:
		0:
			counter = "%d m to the stables" % int(me.distance_to(aim))
			if me.distance_to(_donkey.global_position) < 9.0:
				_phase = 1
				title = "Send Barnaby up the steps"
				hint = "Press F. He carries two charges to the gate and comes back."
				game.hud.banner(title, hint)
				counter = ""
				say("engineer", "I'm trusting a donkey with my best explosives. Write that down.", "d2", _donkey.global_position)
				game.hud.tip("animal", "Press F to send Barnaby. Nobody shoots a donkey.", 9.0)
		2:
			counter = "Barnaby is on his way" if _donkey_state == "going" else "Wait until he's clear"
			if _donkey_state == "clear":
				_phase = 3
				title = "Blow the gate"
				hint = "Barnaby is safe. Press B."
				game.hud.banner(title, hint)
				counter = ""
				aim = at(80, 206)
				say("engineer", "Barnaby's clear! Light it up!", "d3", at(80, 206), 0.9)
				game.hud.tip("boom", "Press B to set off the charges.", 8.0)


func on_animal_key() -> void:
	if step == 5 and _phase == 1 and _donkey_state == "waiting":
		_phase = 2
		_donkey_state = "going"
		_donkey_i = 0
		_donkey_path = PackedVector3Array()
		for q in plan["streets"]:
			if str(q["name"]) == "Donkey Steps":
				for p in q["pts"]:
					_donkey_path.append(at(float(p[0]), float(p[1])))
		say("medic", "Barnaby's going in. Nobody shoot the donkey!", "d4", _donkey.global_position)
		aim = at(80, 206)


func _walk_donkey(dt: float) -> void:
	if _donkey == null:
		return
	_donkey_t += dt
	var speed := 0.0
	if _donkey_state == "going" or _donkey_state == "back":
		var to: Vector3 = _donkey_path[_donkey_i]
		var d := to - _donkey.global_position
		d.y = 0.0
		if d.length() < 0.6:
			_donkey_i += 1 if _donkey_state == "going" else -1
			if _donkey_i >= _donkey_path.size():
				_charges = true
				_donkey_state = "back"
				_donkey_i = _donkey_path.size() - 2
			elif _donkey_i < 1 or (_donkey_state == "back" and _donkey.global_position.distance_to(at(80, 206)) > 26.0):
				_donkey_state = "clear"
		else:
			speed = 3.1
			var step_v := d.normalized() * speed * dt
			_donkey.global_position += step_v
			var y: float = level.ground_at(_donkey.global_position.x, _donkey.global_position.z)
			_donkey.global_position.y = lerpf(_donkey.global_position.y, y, minf(1.0, dt * 10.0))
			_donkey.rotation.y = lerp_angle(_donkey.rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 6.0))
	Animals.animate(_donkey, {"speed": speed}, dt)


## B: Barnaby's charges, once he's clear. Your own packs go off from game.gd.
func blow_gate() -> bool:
	if not _charges or not _gate_shut or _donkey_state != "clear":
		return false
	_gate_shut = false
	_charges = false
	var g := at(80, 206) + Vector3(0, 0.6, 0)
	game.shots.explode(g, 500.0, 8.0, game.me, 1, true)
	level.open_gate("back_gate")
	say("sniper", "Whoa! There goes the gate!", "d5", g, 0.9)
	_begin(6)
	return true


# ---- 6: the fort
func _task_uses() -> void:
	game.uses.append({"id": "radar", "pos": _radar(), "r": 3.4, "text": "Hold E: put a bomb pack on the radar", "secs": 2.5, "mark": "Radar", "job": "blow it up: hold E there"})
	game.uses.append({"id": "guns", "pos": _battery(), "r": 4.0, "text": "Hold E: put a bomb pack in the gun battery", "secs": 2.5, "mark": "Guns", "job": "blow them up: hold E there"})


## A see-through gold bomb pack blinks where the real one goes, as long as the job is there to do.
func _ghosts() -> void:
	for id in ["radar", "guns"]:
		var job: Array = game.uses.filter(func(u): return u["id"] == id)
		if job.is_empty():
			if _ghost.has(id):
				_ghost[id].queue_free()
				_ghost.erase(id)
			continue
		if not _ghost.has(id):
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.46, 0.2, 0.34)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.material = mat
			m.mesh = bm
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			game.add_child(m)
			m.global_position = job[0]["pos"] + Vector3(0, 0.12, 0)
			_ghost[id] = m
		((_ghost[id].mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Color(1.0, 0.82, 0.38, 0.45 + 0.35 * sin(game.clock * 5.0))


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


## A green box on the ground: hold E and your pockets are full again.
func _ammo_box(p: Vector3) -> void:
	if level.has_method("near"):
		p = level.near(p)
	var n := Node3D.new()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.17, 0.27, 0.13)
	green.roughness = 0.75
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.93, 0.8, 0.28)
	band.emission_enabled = true
	band.emission = Color(0.93, 0.8, 0.28)
	band.emission_energy_multiplier = 0.35
	var b := BoxMesh.new()
	b.size = Vector3(0.85, 0.36, 0.42)
	var s := BoxMesh.new()
	s.size = Vector3(0.87, 0.07, 0.44)
	n.add_child(_part(b, green, Vector3(0, 0.18, 0), Vector3.ZERO))
	n.add_child(_part(s, band, Vector3(0, 0.2, 0), Vector3.ZERO))
	game.add_child(n)
	n.global_position = p
	n.rotation.y = randf() * TAU
	crates.append(p)
	game.uses.append({"id": "ammo", "pos": p + Vector3(0, 0.5, 0), "r": 2.0, "text": "Hold E: ammo, grenades and armour", "secs": 0.8})


func refill(u: Node, full := true) -> void:
	for s in u.guns:
		var g: Dictionary = s["g"]
		var most := int(g["mag"]) * int(g["spare"])
		s["spare"] = most if full else mini(most, int(s["spare"]) + int(g["mag"]) * 2)
	if full:
		u.armor = u.max_armor
		u.grenades = maxi(u.grenades, int(u.kit.get("grenades", 0)))
		u.satchels = maxi(u.satchels, int(u.kit.get("satchels", 0)))


func on_use(u: Dictionary) -> void:
	match str(u["id"]):
		"ammo":
			refill(game.me)
			game.bank.play_flat("reload/rifle_b", 2.0)
			game.hud.note("Pockets full, new armour plates")
		"radar", "guns":
			game.uses.erase(u)
			var pack: Dictionary = game.shots.plant(game.me, u["pos"], Vector3.UP)
			pack["task"] = u["id"]
			game.hud.tip("packs", "Get well back, then press B.", 7.0)
			say("engineer", "Pack's on. Get back and light it up!", "o_%s" % u["id"], u["pos"], 0.7)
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


func on_blast(p: Vector3, r: float, who: Node) -> void:
	if step < 6 or who == null or int(who.team) != 1:
		return
	if _radar_up and p.distance_to(_radar()) < r:
		_radar_up = false
		if level.has_method("wreck"):
			level.wreck("radar")
		game.uses = game.uses.filter(func(u): return u["id"] != "radar")
		if game.fx:
			game.fx.wreck_fire(_radar(), 2.0, 60.0)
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
			if level.has_method("wreck"):
				level.wreck("gun", i)
			if game.fx:
				game.fx.wreck_fire(at(float(g[0]), float(g[1])), 1.6, 60.0)
	if not _guns_up.has(true) and not _said.has("o3"):
		game.uses = game.uses.filter(func(u): return u["id"] != "guns")
		say("hq", "The guns are gone! That's what we came for. Now the man who gave the orders.", "o3")
		game.hud.banner("The guns are gone!", "Next: into the headquarters, the big house with three floors.")


func _fort_step(dt: float, me: Vector3) -> void:
	_ghosts()
	var guns: bool = _guns_up.has(true)
	tasks = [["Blow up the guns", not guns, "hold E at the gold bomb pack, get back, press B"], ["Blow up the radar", not _radar_up, "on the hill in the east; with it gone they shell you blind" if guns else "a bonus now: the guns are gone"],
		["Get into the headquarters", false, "the big house with three floors; the safe is inside"]]
	if not guns:
		tasks.append(tasks.pop_at(1))              # the radar is only a bonus now: the headquarters comes first
		title = "Take the headquarters"
		hint = "The guns are gone. Go in and find the safe."
	var hq := _centre("Headquarters")
	aim = hq + Vector3(0, 1.5, 0)
	if _guns_up.has(true) and me.distance_to(_battery()) < me.distance_to(hq):
		aim = _battery() + Vector3(0, 1.2, 0)
	# while the guns stand they shell you in the open; with the radar gone they mostly miss
	if _guns_up.has(true) and level.floor_of(me) < 0:
		_shell_t -= dt
		if _shell_t <= 0.0:
			_shell_t = randf_range(17.0, 26.0)
			var miss := 4.5 if _radar_up else 16.0
			for i in 3:
				var q := me + Vector3(randf_range(-miss, miss), 0, randf_range(-miss, miss))
				q.y = level.ground_at(q.x, q.z)
				strikes.append({"pos": q, "r": 6.5, "t": 3.2 + i * 0.7, "all": 3.2 + i * 0.7})
			game.bank.play("big/howitzer", _battery(), 0.0)
			game.calls.say(_who("sniper"), ["Shells in the air! Get inside!", "Incoming! Get indoors!", "Shells! Move, move!"][randi() % 3], 4, "shells", 24.0, Vector3.INF, Callable(), 1.0)
			game.hud.tip("shells", "Red circles are where shells will land. Get out of them, or get indoors.", 8.0)
			if _radar_up:
				say("hq", "They can see you! Kill that radar or keep moving!", "o4", _radar(), 0.8)
	if level.place_name(me) == "Headquarters" and level.floor_of(me) >= 0:
		_begin(7)


func _strike(dt: float) -> void:
	for l in _later.duplicate():
		l[0] = float(l[0]) - dt
		if float(l[0]) <= 0.0:
			_later.erase(l)
			game.shots.explode(l[1], 150.0, 6.0, null, 1, true)
	for s in strikes.duplicate():
		s["t"] = float(s["t"]) - dt
		if float(s["t"]) <= 0.0:
			strikes.erase(s)
			game.shots.explode(s["pos"] + Vector3(0, 0.2, 0), 170.0, float(s["r"]), null, 0)


# ---- 7: the safe, and out
func _safe_step(_dt: float, me: Vector3) -> void:
	_ghosts()
	if _phase == 0:
		if game.use_t > 1.0:
			_phase = 1
			_come(9, at(136, 190), _safe(), ["e_storm", "e_rifle", "e_storm", "e_armor"])
			say("heavy", "They're coming up the stairs!", "s6", Vector3.INF, 1.0)
	elif _phase == 2:
		counter = "%d m to the boats" % int(me.distance_to(aim))
		if me.distance_to(at(22, 47)) < 9.0:
			_finish()


func _finish() -> void:
	done = true
	game.playing = false
	title = ""
	hint = ""
	counter = ""
	aim = Vector3.INF
	print("MISSION DONE t=%.0f %s" % [game.clock, str(game.stats)])
	Sfx.music_sting("victory")
	Profile.data["line_level1"] = true
	if Profile.has_method("save"):
		Profile.save()
	game.hud.show_end()
	if game.auto and Settings.has_arg("probe"):          # a test: no need to go on
		await get_tree().create_timer(2.0).timeout
		Settings.quit_game()


# ---------------------------------------------------------------- checkpoints
func give_up() -> void:
	if not game.me.downed:
		return
	var i := 0
	for u in [game.me] + game.squad():
		if u.downed:
			u.get_up(1.0)
		u.hp = u.max_hp
		refill(u)
		u.global_position = _check + Vector3((i % 3) * 1.2 - 1.2, 0.25, (i / 3) * 1.3)
		u.velocity = Vector3.ZERO
		if u.brain:
			u.brain.helping = null
			u.brain.recall()
			u.brain._leave_cover()
		i += 1
	_replace_lost()
	game.hud.fade()
	# nobody is waiting where you come back, and whoever was chasing you loses you for a moment
	for u in game.foes():
		if u.brain == null:
			continue
		if u.global_position.distance_to(_check) < 26.0:
			game.fighters.erase(u)
			u.brain._leave_cover()
			u.queue_free()
			continue
		u.brain.sees = false
		u.brain.target = null
		u.brain.seen_t = -99.0
	if step == 4 and _phase == 2:
		_hold = 5.0


## A squadmate who was lost is replaced at the next checkpoint: the same job, a new call sign.
func _replace_lost() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in ["sniper", "medic", "engineer", "heavy"]:
		if not game.squad().any(func(s): return s.kit_id == k):
			var f: Node = game.add_fighter(1, k, str(G.call_signs(1, rng)[0]), _check + Vector3(1.0, 0.2, 1.5), 0.0)
			f.role = k
			game.add_brain(f, "squad")


# ---------------------------------------------------------------- the test player's plans
func auto_goal() -> Vector3:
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


func _ground(p: Vector3) -> Vector3:
	return p - Vector3(0, 1.0, 0)


func auto_keys() -> void:
	_auto_t += 1.0 / 60.0
	if _auto_t < 1.0:
		return
	_auto_t = 0.0
	if int(game.me.guns[0]["spare"]) < 20:
		refill(game.me)
	if step == 5 and _phase == 1:
		on_animal_key()
	if step == 5 and _phase == 3:
		blow_gate()
	var packs: Array = game.shots.packs_of(game.me)
	if not packs.is_empty() and game.me.global_position.distance_to(packs[0]["pos"]) > 11.0:
		game.shots.set_off(game.me)
	if game.me.downed and game.me.bleed < 8.0:
		give_up()
