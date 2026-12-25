extends "res://scripts/line/mission_hunt.gd"
## Hunt 4: the Burrower in the canyon. Trucks drive in and don't come out. One comes towards you, and then the sand opens. It hunts by ear:
## stand still or get up on a flat stone and it loses you; leave it a bomb pack (B), it beeps, it swallows it, and B again. Three
## phases: the wadi, the end of the wadi below the terrace, the village. At the end: a burp, a sulk, and a ripple in the sand going home.

const Bell := preload("res://scripts/line/bell.gd")
const SLABS := {1: [[266.0, 13.5], [251.5, 20.5], [249.0, 31.0], [243.5, 43.0], [256.5, 33.5]], 2: [[227.0, 98.0], [221.5, 106.5], [212.0, 108.0], [203.0, 106.0], [204.5, 94.5]],
	3: [[127.0, 51.0], [141.0, 54.5], [156.0, 50.0], [171.0, 55.0], [184.0, 60.0], [131.0, 64.5]]}
const CHECKS := [[261.0, 15.0], [222.0, 108.0], [168.0, 58.0]]

var _told := {}
var _after := []
var _truck_: Node3D
var _parked := {}
var _beep_t := 0.0
var _dinger: AudioStreamPlayer3D
var _pack_t := 0.0
var _press_b := 0.0


func more_shows() -> Array:
	return ["_truck_comes", "_no_truck", "_sand_up", "_burp_look"]


## A friend's computer: a new step.
func _seen(_n: int) -> void:
	_packs_for_all()


func _place() -> void:
	_check = at(265.5, 5.5)
	for d in [[248.6, 49.4], [207.4, 121], [172.4, 57.4], [123.4, 54.0]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[268.0, 10.0], [252.5, 26.0], [243.0, 46.0], [216.0, 118.6], [201.0, 102.0], [152.4, 71.4], [176.0, 66.0], [134.0, 58.0]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	for n in SLABS:
		for q in SLABS[n]:
			_slab(at(q[0], q[1]), 2.75 + 0.25 * sin(float(q[0]) + float(q[1]) * 1.7))          # (not by chance: you stand on them)
	beast.put(at(249, 36), 0.0)
	beast.look_at_me = false
	# one of the trucks that didn't come out
	var t: Node3D = (load("res://scripts/line/truck_model.gd") as GDScript).build()
	game.add_child(t)
	t.global_position = at(262.6, 20.5) + Vector3(0, -0.9, 0)          # its nose in the sand, its tail in the air
	t.rotation = Vector3(-0.62, 0.9, 0.16)
	var body := StaticBody3D.new()                 # (nobody ends up inside it)
	body.collision_layer = 1
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.4, 2.6, 6.9)
	cs.shape = s
	cs.position = Vector3(0, 1.75, 0)
	body.add_child(cs)
	t.add_child(body)
	game.blocks.append([t, 1.6, 3.2])
	beast.ways.shut(t.global_position, 4.0)


## A big flat stone in the sand: nothing comes up through it.
func _slab(p: Vector3, r: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("surface", "stone")
	var b := Beast.Monsters.SB.new()
	b.use("rock")
	b.paint(1.0, 0.9)
	Beast.Monsters.rock(b, Vector3.ZERO, Vector3(r * 2.1, 0.62, r * 2.0), Basis(Vector3.UP, fposmod(p.x * 1.3 + p.z, TAU)), int(absf(p.x * 7.0 + p.z * 3.0)) % 900, 4, 0.18, 0.05, 0.0, 0.0, Color(0.60, 0.47, 0.38))
	var m := MeshInstance3D.new()
	m.mesh = b.commit("slab")
	Beast.Monsters.dress_mesh(m, "golem", false)
	body.add_child(m)
	var cs := CollisionShape3D.new()
	var c := ConvexPolygonShape3D.new()          # its edge slopes: you walk up onto it, you don't bump into it
	var pts := PackedVector3Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(Vector3(cos(a) * r * 1.22, -0.10, sin(a) * r * 1.22))
		pts.append(Vector3(cos(a) * r * 0.82, 0.27, sin(a) * r * 0.82))
	c.points = pts
	cs.shape = c
	body.add_child(cs)
	game.add_child(body)
	body.global_position = p
	beast.slabs.append({"pos": p, "r": r})


## On a flat stone nothing comes up under you.
func inside(d: Dictionary, p: Vector3, more := 0.0) -> bool:
	return super.inside(d, p, more) and not (str(d.get("what", "")) == "burst" and beast.on_slab(p))


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, 0.35)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(265.5, 5.5) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		game.calm = false
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
		var p: Array = [[247, 40], [208, 100], [150, 48]][mini(n, 4) - 2]
		beast.put(beast.ways.near(at(p[0], p[1])), 0.0)


func _packs_for_all() -> void:
	game.me.kit = game.me.kit.duplicate(true)          # today everybody carries bomb packs
	game.me.kit["satchels"] = maxi(4, int(game.me.kit.get("satchels", 0)))
	game.me.satchels = maxi(4, game.me.satchels)


func _step(n: int) -> void:
	_packs_for_all()
	match n:
		1:
			_start_t = game.clock
			title = "Find the missing trucks"
			hint = "Up the dry river."
			aim = at(254, 26) + Vector3(0, 1.4, 0)
			aim_name = "Up the valley"
			tasks = [["Find out where the trucks went", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.6, "from": at(300, -30) + Vector3(0, 60, 0), "to": at(294, -14) + Vector3(0, 46, 0), "at": at(246, 44) + Vector3(0, 2, 0), "fov": 50.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. Three of Scorn's trucks drove into this valley today. None of them drove out.", "s1")
			say("engineer", "Flat tyre?", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Beat the Burrower"
			hint = "It hears your feet. Stand still, or on a flat stone, and it loses you."
			aim_name = ""
			tasks = []
			_let_it_swim(4.0)
			game.hud.tip("hunt4", "It hunts by ear. Running is loud, walking less, standing still is silent. It can't come up through a flat stone.", 9.0)
			say("sniper", "Nobody move. It's listening.", "w1", Vector3.INF, 0.0)
			say("engineer", "It swallows anything that makes a noise. Let's feed it something. Press B!", "w2", Vector3.INF, 0.5)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "Follow the ripple"
			hint = "It's swimming up the valley, to the terrace."
			beast.phase = 2
			if beast.mood != "own":
				_let_it_swim(2.0)
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "It's under the village"
			hint = "Along the road, to the village."
			beast.phase = 3
			if beast.mood != "own":
				_let_it_swim(2.0)
		5:
			title = ""
			hint = ""
			aim = Vector3.INF
			_goodbye()


func _let_it_swim(calm: float) -> void:
	beast.mood = "fight"
	beast.rise = 0.0
	beast._switch(false)
	beast.calm_t = calm
	beast._go_under()


func _soon(secs: float, what: Callable) -> void:
	_after.append([secs, what])


func _each(dt: float) -> void:
	for q in _after.duplicate():
		q[0] = float(q[0]) - dt
		if float(q[0]) <= 0.0:
			_after.erase(q)
			(q[1] as Callable).call()
	if not game.playing and _parked.size() > 0:
		_team_moves()


func _each_seen(dt: float) -> void:
	_beep_t -= dt
	if _beep_t <= 0.0 and step >= 2:
		_beep_t = 0.5
		for k in game.shots._packs:
			_beep(k["pos"], 2.6)
		if beast.belly:
			_beep(beast.global_position + Vector3(0, 3, 0), 1.7)
	_press_b = maxf(0.0, _press_b - dt)
	if step >= 2 and step <= 4 and game.me.satchels <= 0 and game.shots.packs_of(game.me).is_empty() and not beast.belly:
		_pack_t += dt
		if _pack_t > 9.0:
			_pack_t = 0.0
			game.me.satchels += 1
			game.hud.note("Another bomb pack")


func _beep(p: Vector3, pitch: float) -> void:
	if _dinger == null:
		_dinger = AudioStreamPlayer3D.new()
		_dinger.stream = Bell._make_ding()
		_dinger.unit_size = 9.0
		_dinger.volume_db = -9.0
		if AudioServer.get_bus_index(&"SFX") >= 0:
			_dinger.bus = &"SFX"
		game.add_child(_dinger)
	_dinger.global_position = p
	_dinger.pitch_scale = pitch
	_dinger.play()


func _hunting(_dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	if step == 1:
		if q.y > 11.0 and not _told.has("half"):
			_told["half"] = true
			say("sniper", "There's one of them. Half of one.", "h1", at(262.6, 20.5))
			say("heavy", "Worst parking I've ever seen.", "h2")
			say("medic", "Sand doesn't do that by itself.", "h3")
		if q.y > 22.5:
			_meet_it()
		return
	aim = beast.global_position + Vector3(0, 3, 0) if me.distance_to(beast.global_position) > 45.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "ITS MOUTH"
	if beast.under and beast.mood == "fight":
		for k in our_packs():
			if not beast.soft(k["pos"]):
				now("IT CAN'T GET AT THAT PACK. PUT ONE ON THE SAND", 1.5, true)


# ---------------------------------------------------------------- a truck, and then no truck
func _truck_comes() -> void:
	_truck_ = (load("res://scripts/line/truck_model.gd") as GDScript).build()
	game.add_child(_truck_)
	mover("truck", _truck_)


func _meet_it() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	game.calls._queue.clear()
	all_do("_truck_comes")
	var from := at(244.5, 58.0)
	var there := at(250.0, 37.0)
	var road := there - from
	road.y = 0.0
	var f := road.normalized()
	var side := Vector3(-f.z, 0, f.x)
	_truck_.rotation.y = atan2(-f.x, -f.z)
	_truck_.global_position = from
	beast.put(there, atan2(-f.x, -f.z))
	beast.rise = 0.0
	var drive := func(_dt: float, k: float) -> void:
		_truck_.global_position = from.lerp(there, k)
		_truck_.global_position.y = level.ground_at(_truck_.global_position.x, _truck_.global_position.z)
	play_film([
		{"secs": 3.4, "from": there + f * 9.0 - side * 4.5 + Vector3(0, 1.3, 0), "to": there + f * 8.0 - side * 4.8 + Vector3(0, 1.4, 0), "at": func() -> Vector3: return _truck_.global_position + Vector3(0, 1.4, 0), "fov": 50.0, "each": drive, "run": func() -> void:
			game.calls.say(_who("sniper"), "Truck coming! It's one of theirs!", 4, "", 0.0)
			_soon(2.0, func() -> void: beast.rumble(3.0, 7.0))
			for i in 5:
				_soon(1.6 + i * 0.35, func() -> void: game.shake(there, 5.0))},
		{"secs": 3.6, "from": there + f * 16.0 - side * 4.0 + Vector3(0, 1.7, 0), "to": there + f * 18.0 - side * 4.4 + Vector3(0, 1.9, 0), "at": there + Vector3(0, 6.6, 0), "fov": 68.0, "each": func(dt: float, _k: float) -> void: _swallows_truck(dt), "run": func() -> void:
			beast.look_at_me = false
			game.big_sound("monster_emerge", there, 7.0)
			game.shake(there, 16.0)
			all_do("_sand_up", [there], false)},
		{"secs": 3.8, "from": there + f * 14.5 + side * 2.6 + Vector3(0, 1.4, 0), "to": there + f * 16.0 + side * 3.0 + Vector3(0, 1.6, 0), "at": there + Vector3(0, 7.4, 0), "fov": 70.0, "name": true, "run": func() -> void:
			beast.rise = 1.0
			if _truck_:
				all_do("_no_truck")
			put_us(_by(at(CHECKS[0][0], CHECKS[0][1])), 0.4)
			beast.roar()}],
		func() -> void:
			game.calm = false
			if _truck_:
				all_do("_no_truck")
			beast._stop_act()
			beast.look_at_me = true
			beast.dig()
			beast.mood = "fight"
			_begin(2))


var _lift := 0.0

func _swallows_truck(dt: float) -> void:
	beast.rise = move_toward(beast.rise, 1.0, dt / 0.8)
	_lift += dt
	if _truck_ == null:
		return
	if _lift < 1.9:                       # up it goes, nose first
		var g: float = level.ground_at(_truck_.global_position.x, _truck_.global_position.z)
		var m: Vector3 = beast.eye()
		_truck_.global_position = Vector3(m.x, maxf(g + 0.3 * absf(sin(_lift * 30.0)), m.y + 1.0 - maxf(0.0, _lift - 0.9) * 3.0), m.z).lerp(_truck_.global_position, 0.5)
		_truck_.rotation.x = minf(1.30, maxf(0.0, _lift - 0.25) * 2.0)
		_truck_.scale = Vector3.ONE * lerpf(1.0, 0.66, clampf(_lift - 0.9, 0.0, 1.0))
	else:
		if _truck_:
			all_do("_no_truck")
		if not _told.has("gulp"):
			_told["gulp"] = true
			game.bank.play("break/metal", beast.eye(), 9.0, 0.6)


func _no_truck() -> void:
	if is_instance_valid(_truck_):
		_truck_.queue_free()
	_truck_ = null


func _sand_up(p: Vector3) -> void:
	if game.fx == null:
		return
	for i in 34:
		var d := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		game.fx._puff(p + d * 2.0, d * 6.0 + Vector3(0, randf_range(5, 15), 0), Color(0.80, 0.62, 0.45, 0.6), 1.2, randf_range(3.0, 6.0), randf_range(1.6, 3.2), -0.6, 1.2, 0.0, 3.0)


# ---------------------------------------------------------------- it goes under, it comes up
func on_under() -> void:
	if step < 2 or step > 4:
		return
	_team_waits()
	if beast.wary_t > 2.0:
		now("IT WON'T TOUCH A PACK JUST NOW. STAND STILL, OR GET ON A FLAT STONE", 5.0)
		return
	now("IT HUNTS BY EAR. PRESS B: LEAVE IT A BOMB PACK, THEN GET AWAY", 6.0)
	if not _told.has("u%d" % step):
		_told["u%d" % step] = true
		shout("engineer", ["It's under! Put a pack down with B, and get on a rock!", "It's down there somewhere. A pack, quick!", "Watch your feet! Leave it something to eat!"][step - 2])


func on_hungry() -> void:
	if step >= 2 and step <= 4 and beast.under:
		now("IT'S HUNGRY AGAIN. PRESS B: LEAVE IT A PACK", 5.0)
		shout("engineer", ["I think it's hungry again!", "Dinner time! Put one down!"][randi() % 2], Vector3.INF, func() -> bool: return beast.under)


func on_look() -> void:
	now("IT HEARD NOTHING. IT'S COMING UP TO HAVE A LOOK", 3.5)


func on_mouth() -> void:
	if step >= 2 and beast.mood == "fight":
		now("ITS MOUTH IS OPEN. SHOOT!", 2.6, true)


func on_gulp() -> void:
	_team_moves()
	_press_b = 9.0
	now("IT SWALLOWED THE PACK. PRESS B!", 7.0, true)
	shout("engineer", ["It ate it! It ATE it! Press the button!", "Down in one! Now! B!", "Bon appétit! Light it up!"][randi() % 3], Vector3.INF, func() -> bool: return beast.belly)


func on_boom(mine: bool) -> void:
	_press_b = 0.0
	if mine:
		tricks += 1
		game.reward(by().uid, 25, "burp!")
	now("IT'S KNOCKED SILLY. SHOOT ITS MOUTH!", beast.stun_t, true)
	shout("heavy", ["That's what I call indigestion!", "Ha! Too spicy? Shoot it in the mouth!", "Down it comes! Everybody fire!"][randi() % 3], beast.weak_point(), func() -> bool: return beast.mood == "stun")


## B: when it has a pack in its belly, that one goes off. Otherwise as always: a pack goes down, or the ones that are out go off.
func _b_key() -> bool:
	if beast.belly:
		beast.boom(true)
		return true
	return false


## The screen doesn't ask for B while a pack is only lying there: it has to be eaten first.
func b_waits() -> bool:
	return step >= 2 and step <= 4 and not beast.belly


func b_talks() -> bool:
	return beast.belly


func _blast(p: Vector3, _r: float, who: Node) -> void:
	if step >= 2 and step <= 4 and who != null and int(who.team) == 1:
		beast.startled(p)


## Your team knows how this works: up on the nearest stone, and not a sound.
func _team_waits() -> void:
	for u in game.squad():
		if not u.active() or u.brain == null or u.brain.order != Vector3.INF:
			continue
		var best := {}
		for s in beast.slabs:
			if best.is_empty() or (s["pos"] as Vector3).distance_to(u.global_position) < (best["pos"] as Vector3).distance_to(u.global_position):
				best = s
		if best.is_empty() or (best["pos"] as Vector3).distance_to(near_you(best["pos"]).global_position) > 30.0:
			continue
		var a := float(int(u.uid) % 4) * TAU / 4.0
		var p: Vector3 = (best["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(best["r"]) * 0.5
		u.brain.send(p, (p - (best["pos"] as Vector3)).normalized())
		_parked[u.uid] = u


func _team_moves() -> void:
	for id in _parked:
		var u = _parked[id]
		if is_instance_valid(u) and u.brain:
			u.brain.recall()
	_parked.clear()


# ---------------------------------------------------------------- the screen: what it hears
func paint_over(hud: Node, sz: Vector2) -> void:
	super.paint_over(hud, sz)
	if step < 2 or step > 4 or not game.me.active():
		return
	if beast.belly:
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.50), "PRESS B!", 64, Color(GOLD, 0.72 + 0.28 * sin(game.clock * 16.0)), HORIZONTAL_ALIGNMENT_CENTER)
		return
	if beast.under and beast.mood == "fight" and beast.doing == "swim":
		var q: Array = {"you": ["IT HEARS YOU!  Stand still, or get on a stone", RED], "pack": ["It hears the pack. Get away from it", GOLD], "team": ["It hears one of your team", INK]}.get(beast.hears, ["Silence. It can't hear anybody", Color(0.55, 0.9, 0.55)])
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.60), q[0], 22, q[1], HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- between the phases
func _phase_over(n: int) -> void:
	beast.roar()
	beast.open_t = 0.0
	_team_moves()
	if n == 1:
		game.hud.banner("It's had enough of this place", "It's swimming up the valley. Follow the ripple!")
		_soon(3.0, func() -> void:
			beast.travel(at(216, 104))
			beast.marched.connect(func() -> void: _let_it_swim(1.5), CONNECT_ONE_SHOT)
			_begin(3)
			shout("sniper", "There! The sand's moving! It's going up the valley!", at(228, 88)))
	else:
		game.hud.banner("Off it goes again", "Down the road, to the village!")
		_soon(3.0, func() -> void:
			beast.travel(at(168, 52))
			beast.marched.connect(func() -> void: _let_it_swim(1.5), CONNECT_ONE_SHOT)
			_begin(4)
			shout("sniper", "It's going for the village! Down the road!", at(200, 72)))


func _beaten() -> void:
	game.hud.banner("It's had enough!", "")
	_team_moves()
	_begin.call_deferred(5)


# ---------------------------------------------------------------- a burp, and home
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	beast._stop_act()
	beast.mood = "film"
	beast.downed = true
	beast.look_at_me = false
	beast.glow = 0.3
	beast.rise = 1.0
	beast.ask("hang", 0.0, 1.0)
	beast.ask("sulk", 1.0, 1.6)
	var q: Vector2 = game.plan_of(beast.global_position)
	var b: Vector3 = beast.ways.near(at(clampf(q.x, 128.0, 178.0), 52.0))
	beast.put(b, 0.0)
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var line_up := func() -> void:
		_stand_round(b + f * 9.0, side, b + Vector3(0, 3, 0))
	play_film([
		{"secs": 4.6, "from": b + f * 14.0 + side * 6.0 + Vector3(0, 1.8, 0), "to": b + f * 13.0 + side * 5.4 + Vector3(0, 2.0, 0), "at": b + Vector3(0, 6.0, 0), "fov": 60.0, "text": "Excuse me.", "run": func() -> void:
			line_up.call()
			_soon(1.6, _burp)},
		{"secs": 4.4, "from": b + f * 13.4 - side * 1.6 + Vector3(0, 2.2, 0), "to": b + f * 14.4 - side * 1.0 + Vector3(0, 2.6, 0), "at": b + Vector3(0, 5.4, 0), "fov": 72.0, "each": func(dt: float, k: float) -> void:
			if k > 0.18:
				beast.rise = move_toward(beast.rise, 0.0, dt / 2.2), "run": func() -> void:
			_soon(0.9, func() -> void:
				game.big_sound("monster_emerge", b, 0.0, 1.2)
				all_do("_sand_up", [b], false))},
		{"secs": 5.4, "from": b + f * 13.5 + Vector3(0, 2.6, 0), "to": b + f * 15.5 + Vector3(0, 6.0, 0), "at": func() -> Vector3: return beast.global_position.lerp(b, 0.25) + Vector3(0, 0.6, 0), "fov": 50.0, "text": "It never liked trucks. Too crunchy.", "run": func() -> void:
			beast.rise = 0.0
			beast._switch(false)
			beast.downed = true
			beast.travel(at(clampf(q.x, 128.0, 178.0) - 46.0, 50.0) if q.x > 150.0 else at(196.0, 60.0))}],
		func() -> void:
			beast.mood = "gone"
			beast._mound.visible = false
			beast.visible = false
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "Did it just... burp?", "g1", Vector3.INF, 0.3)
	say("heavy", "Better out than in.", "g2", Vector3.INF, 0.1)
	say("sniper", "It's going home. Let it go.", "g3", Vector3.INF, 0.0)


func _burp() -> void:
	beast._hurt_t = 0.0
	beast.voice("monster_hurt", 4.0, 0.62)
	game.shake(beast.global_position, 6.0)
	all_do("_burp_look", [], false)


func _burp_look() -> void:
	if game.fx:
		var p := beast.eye()
		for i in 20:
			game.fx._puff(p, beast.look() * randf_range(1.0, 4.0) + Vector3(randf_range(-1, 1), randf_range(0.5, 2.5), randf_range(-1, 1)), Color(0.34, 0.31, 0.29, 0.55), 0.8, randf_range(2.0, 3.6), randf_range(1.4, 2.8), 0.9, 1.0, 0.2, 2.0)


# ---------------------------------------------------------------- the test player feeds it
func _pack_out() -> Dictionary:
	var l: Array = game.shots.packs_of(game.me)
	return l[0] if not l.is_empty() else {}


func auto_keys() -> void:
	_auto_t += 1.0 / 60.0
	if _auto_t < 1.0:
		return
	_auto_t = 0.0
	if int(game.me.guns[0]["spare"]) < 20:
		refill(game.me)
	if game.me.downed and game.me.bleed < 8.0:
		give_up()
	if step < 2 or step > 4 or not game.me.active():
		return
	if beast.belly:
		if beast.rise > 0.95:
			beast.boom(true)
	elif beast.under and beast.wary_t <= 0.0 and beast.mood == "fight" and beast.calm_t <= 0.0 and _pack_out().is_empty() and game.me.satchels > 0 and beast.soft(game.me.global_position) and game.me.is_on_floor():
		game.me.satchels -= 1
		game.shots.plant(game.me, game.me.global_position, Vector3.UP)


func _stone_near(p: Vector3) -> Dictionary:
	var best := {}
	for s in beast.slabs:
		if best.is_empty() or (s["pos"] as Vector3).distance_to(p) < (best["pos"] as Vector3).distance_to(p):
			best = s
	return best


func _auto() -> Vector3:
	auto_runs = false
	var me: Vector3 = game.me.global_position
	var d := danger_at(me, 0.8)
	if not d.is_empty():
		var q := way_out(d, me)
		if q != Vector3.INF:
			auto_runs = true
			return q
	if step == 1:
		return _by(aim)
	if step >= 2 and step <= 4:
		if me.distance_to(beast.global_position) > 48.0:
			return _by(beast.global_position)
		var s := _stone_near(me)
		if beast.under or beast.belly:
			if _pack_out().is_empty() and not beast.belly and beast.wary_t <= 0.0:          # off the stone, a pack down
				return _by((s["pos"] as Vector3) + (me - (s["pos"] as Vector3)).normalized() * (float(s["r"]) + 4.5))
			auto_runs = true
			return _by(s["pos"]) if _pack_out().is_empty() or (s["pos"] as Vector3).distance_to(_pack_out()["pos"]) > 7.0 else _by(me + (me - (_pack_out()["pos"] as Vector3)).normalized() * 8.0)
	return me
