extends "res://scripts/line/mission_hunt.gd"
## Hunt 3: Old Granite at Avalanche Station. Huge tracks in the snow that stop at a big rock by the pond; a storm; "everybody behind that
## rock!" And then the rock stands up. Three phases: the west pond, the east pond, and, when he has fallen apart and everybody is
## already packing up, he puts himself together again. At the end he's only rocks, and a marmot sits down on top.

const Pond := preload("res://scripts/line/pond.gd")
const Monsters := preload("res://scripts/battle/models_monster.gd")
const ROCK := [61.0, 43.6]                       # where the rock is that isn't one
const PONDS := [[66.5, 30.5, 7.3], [148.5, 30.2, 7.6]]
const CHECKS := [[84.0, 48.5], [131.0, 49.0], [112.0, 49.5]]

var ponds: Array = []
var _told := {}
var _after := []
var _frozen := {}                  # pond -> seconds until it's frozen over again
var _behind := 0.0
var _hint_t := 10.0
var _marmot: Node3D


func more_shows() -> Array:
	return ["_pond", "_snow_off", "_marmot_sits", "_dims"]


func _pond(i: int, what: String) -> void:
	if i >= 0 and i < ponds.size() and what in ["break_up", "freeze"]:
		ponds[i].call(what)


## One of the ponds breaks up or freezes over, for everybody.
func pond(p: Node, what: String) -> void:
	all_do("_pond", [ponds.find(p), what])


func _place() -> void:
	_check = at(107, 22)
	for d in [[66.6, 50.6], [139.2, 49.6], [60.2, 33.0], [72.6, 27.0], [142.0, 27.4], [154.6, 32.6], [97, 47.4]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[102.4, 29.2], [88.6, 50.6], [78.5, 33.5], [57.0, 27.5], [130.5, 47.6], [160.0, 33.0], [140.5, 20.8], [112, 51.5]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	beast.put(at(ROCK[0], ROCK[1]), -PI * 0.5)
	beast.ask("ball", 1.0, 0.01)
	beast.glow = 0.0
	beast._ember = 0.0
	beast.look_at_me = false
	for q in PONDS:
		var p: Node3D = Pond.new()
		game.add_child(p)
		p.setup(game, q[2])
		p.global_position = at(q[0], q[1]) + Vector3(0, 0.05, 0)
		ponds.append(p)
	beast.ponds = ponds
	game.weather.start("snow", 0.35, Vector3(2.2, 0, 1.0))
	_tracks()


## His feet are as big as a car door. They go past the station, to the rock, and stop there.
func _tracks() -> void:
	var im := Image.create_empty(64, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 64:
			var q := Vector2(absf(x - 31.5) / 27.0, absf(y - 47.5) / 43.0)
			var d := pow(pow(q.x, 5.0) + pow(q.y, 5.0), 0.2)
			var toes := 0.35 if y < 26 and (x % 21 < 4) else 0.0
			im.set_pixel(x, y, Color(0.20, 0.27, 0.38, clampf(smoothstep(1.0, 0.86, d) - toes, 0.0, 1.0) * 0.62))
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var way := [Vector2(96, 49.4), Vector2(91, 49.0), Vector2(86, 48.6), Vector2(81, 48.0), Vector2(76, 47.2), Vector2(71.4, 46.0), Vector2(67.2, 44.8)]
	for i in way.size():
		var a: Vector2 = way[i]
		var b: Vector2 = way[mini(i + 1, way.size() - 1)] if i < way.size() - 1 else a + (a - way[i - 1])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x) * (1.7 if i % 2 == 0 else -1.7)
		var p := at(a.x + side.x, a.y + side.y)
		var d := Decal.new()
		d.texture_albedo = tex
		d.size = Vector3(2.3, 2.0, 3.5)
		d.cull_mask = 1
		game.add_child(d)
		d.global_position = p
		d.rotation.y = atan2(-dir.x, dir.y)
	for f in game.shots.drums:
		pass


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, 0.0)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(107, 22) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		_up_now()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
	if n == 3:
		beast.put(at(136, 48), PI)
	if n >= 4:
		beast.put(at(104, 49.5), PI * 0.5)


func _up_now() -> void:
	beast.ask("ball", 0.0, 0.01)
	beast.glow = -1.0
	beast.look_at_me = true
	beast.downed = false
	game.calm = false


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Follow the tracks"
			hint = "Something very heavy walked past the station."
			aim = at(83, 49) + Vector3(0, 1.4, 0)
			aim_name = "The tracks"
			tasks = [["See where the tracks go", false, ""], ["Get behind something: a storm is coming", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.6, "from": at(100, -40) + Vector3(0, 48, 0), "to": at(96, -24) + Vector3(0, 38, 0), "at": at(86, 44) + Vector3(0, 3, 0), "fov": 50.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The snowplough driver counts the rocks here every morning. Today there's one too many.", "s1")
			say("heavy", "They sent us up a mountain because of a rock?", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Beat Old Granite"
			hint = "Bullets bounce off him. When he lifts his foot, get ready to jump."
			aim_name = ""
			tasks = []
			beast.mood = "fight"
			beast.calm_t = 2.5
			game.hud.tip("hunt3", "When he stamps, a wave runs through the ground. Jump over it with Space when it says JUMP!", 9.0)
			say("heavy", "I'm sorry I said that about the rock.", "w1", Vector3.INF, 0.7)
			say("sniper", "Bullets just bounce off! Except that blue thing in his chest!", "w2", beast.weak_point(), 0.8)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "After him!"
			hint = "Past the station, to the other pond."
			beast.phase = 2
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "He's back"
			hint = "Both ponds are frozen over again."
			beast.phase = 3
			for p in ponds:
				pond(p, "freeze")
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
	for p in _frozen.keys():
		_frozen[p] = float(_frozen[p]) - dt
		if float(_frozen[p]) <= 0.0 and beast.in_pond != p:
			_frozen.erase(p)
			pond(p, "freeze")
	_hint_t -= dt


func _hunting(dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	if step == 1:
		_way_in(dt, me, q)
		return
	aim = beast.global_position + Vector3(0, 6, 0) if me.distance_to(beast.global_position) > 45.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "THE CRYSTAL"
	if beast.mood != "fight":
		return
	if _hint_t <= 0.0:
		_hint_t = 17.0
		if beast.on_ice() == null:
			now("LURE HIM ONTO THE ICE: STAND ON THE OTHER SIDE OF THE POND", 5.5)
			if not _told.has("lure%d" % step):
				_told["lure%d" % step] = true
				shout("engineer", ["He weighs a hundred tonnes. That ice doesn't look so strong. Get him onto the pond!", "Another pond! Same trick!", "Come on, you big pebble! Onto the ice!"][step - 2], _pond_for().global_position)
	for u in [game.me] + game.squad():          # a cold bath
		for p in ponds:
			if p.broken and p.has(u.global_position, -1.0) and u.active() and randf() < dt * 1.4 and u.hp > 25.0:
				u.take_hit(14.0, u.global_position, 0, u.chest(), "cold")
				game.note_for(u.uid, "Brrr! Get out of the water")


func _pond_for() -> Node:
	var best: Node = ponds[0]
	for p in ponds:
		if not p.broken and (best.broken or p.global_position.distance_to(beast.global_position) < best.global_position.distance_to(beast.global_position)):
			best = p
	return best


func _way_in(dt: float, me: Vector3, q: Vector2) -> void:
	if q.y > 38.0 and not _told.has("tracks"):
		_told["tracks"] = true
		say("sniper", "Tracks. Look at the size of them.", "t1", at(86, 49))
		say("medic", "A bear?", "t2")
		say("sniper", "One foot is as big as you are.", "t3")
	if q.y > 45.0 and q.x < 90.0 and not _told.has("stop"):
		_told["stop"] = true
		tasks[0][1] = true
		var r := beast.global_position
		title = "Get behind the big rock!"
		hint = "A storm is coming. That rock is the only shelter."
		aim = _by(r + Vector3(5.6, 0, 1.5)) + Vector3(0, 1.3, 0)
		aim_name = "Behind the rock"
		game.weather.change(1.0, 5.0)
		say("engineer", "The tracks go up to that big rock, and then they stop.", "t4", r)
		say("hq", "Storm coming in, ten seconds! Everybody behind that rock!", "t5", r)
		say("heavy", "Good rock. I like this rock.", "t6")
	if _told.has("stop") and me.distance_to(beast.global_position) < 8.2:
		_behind += dt
		if _behind > 1.2 and not _told.has("warm"):
			_told["warm"] = true
			game.shake(beast.global_position, 3.0)
			beast.rumble(2.0, 0.0)
			say("medic", "Is it me, or is this rock warm?", "t7", Vector3.INF, 0.3)
		if _behind > 3.2:
			tasks[1][1] = true
			_meet_him()


func _meet_him() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	beast.mood = "film"
	game.calls._queue.clear()
	var b := beast.global_position
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	beast.target = null
	play_film([
		{"secs": 2.8, "from": b + f * 10.5 - side * 1.8 + Vector3(0, 1.3, 0), "to": b + f * 8.6 - side * 1.0 + Vector3(0, 1.4, 0), "at": func() -> Vector3: return beast._hit_at("Crystal") + Vector3(0, 0.6, 0), "fov": 48.0, "run": func() -> void:
			beast.glow = 2.6
			beast.ask("ball", 0.72, 2.6)
			game.shake(b, 5.0)
			beast.rumble(5.0, 6.0)
			all_do("_snow_off", [b, 26], false)},
		{"secs": 3.8, "from": b + f * 17.0 - side * 3.4 + Vector3(0, 1.6, 0), "to": b + f * 18.5 - side * 3.0 + Vector3(0, 1.8, 0), "at": b + Vector3(0, 5.4, 0), "fov": 58.0, "run": func() -> void:
			put_us(at(CHECKS[0][0], CHECKS[0][1]), PI * 0.5)
			beast.ask("ball", 0.0, 2.7)
			game.big_sound("monster_emerge", b, 4.0, 0.7)
			all_do("_snow_off", [b + Vector3(0, 4, 0), 40], false)
			for i in 3:
				_soon(0.4 + i * 0.7, func() -> void: game.shake(b, 5.0))},
		{"secs": 3.9, "from": b + f * 12.0 - side * 4.0 + Vector3(0, 1.2, 0), "to": b + f * 11.0 - side * 3.4 + Vector3(0, 1.3, 0), "at": b + Vector3(0, 8.0, 0), "fov": 68.0, "name": true, "run": func() -> void:
			beast.ask("ball", 0.0, 0.2)
			game.weather.change(0.30, 4.0)
			beast.roar()}],
		func() -> void:
			_up_now()
			beast.target = lead
			_begin(2))


func _snow_off(p: Vector3, n: int) -> void:
	if game.fx == null:
		return
	for i in n:
		var d := Vector3(randf_range(-1, 1), randf_range(0.0, 0.6), randf_range(-1, 1))
		game.fx._puff(p + d * 3.0 + Vector3(0, 2.5, 0), d * 2.5 + Vector3(0, -1.0, 0), Color(0.95, 0.97, 1.0, 0.6), 0.6, randf_range(1.8, 3.2), randf_range(1.0, 2.2), -0.3, 1.0, 0.0, 2.0)


# ---------------------------------------------------------------- the ice
func on_the_ice(p: Node) -> void:
	if step < 2:
		return
	now("HE'S ON THE ICE! BLOW IT UP: GRENADES, ROCKETS, RED DRUMS!", 1.6, true)
	if not _told.has("ice%d" % step) and game.calls._queue.size() < 3:
		_told["ice%d" % step] = true
		shout("engineer", ["It's cracking! Grenades! On the ice! NOW!", "He's on it again! Blow it up!", "Hear that? One good bang and he's in!"][step - 2], p.global_position, func() -> bool: return beast.on_ice() != null)


func on_ice_broke(p: Node) -> void:
	_frozen[p] = {"easy": 26.0, "normal": 32.0, "hard": 38.0}[game.difficulty]
	tricks += 1
	for u in game.people():
		game.reward(u.uid, 25, "splash!")
	now("HE'S STUCK! SHOOT THE CRYSTAL!", beast.stun_t, true)
	shout("heavy", ["He's in! Get the crystal!", "Ha! Too much breakfast! Shoot the crystal!", "Sinks like a stone! Now, everybody!"][randi() % 3], beast.weak_point(), func() -> bool: return beast.mood == "stun")


func on_out(_p: Node) -> void:
	pass


func on_foot_up() -> void:
	if step >= 2:
		now("HIS FOOT IS UP: SHOOT THE CRYSTAL, THEN JUMP!", 2.6, true)


func _blast(p: Vector3, _r: float, who: Node) -> void:
	if step < 2 or step > 4 or not is_instance_valid(beast) or who != null and int(who.team) != 1:
		return
	var ice: Node = beast.on_ice()
	if ice and ice.has(p, 1.0):
		beast.ice_goes.call_deferred()


# ---------------------------------------------------------------- between the phases
func _phase_over(n: int) -> void:
	if n == 1:
		game.hud.banner("He's had enough of this pond", "He's going round the station. After him!")
		shout("sniper", "He's walking off! Round the station, to the east!", at(130, 49))
		beast.get_out(func() -> void:
			beast.march(at(137, 47.5))
			beast.marched.connect(func() -> void:
				if beast.mood == "own":
					beast.mood = "fight", CONNECT_ONE_SHOT))
		_begin.call_deferred(3)
	else:
		beast.get_out(func() -> void:
			beast.crumble()
			game.hud.banner("He's falling apart!", "")
			_soon(2.2, func() -> void:
				say("heavy", "That's it? That was easy.", "f1")
				say("medic", "Don't say that. Never say that.", "f2"))
			_soon(7.5, func() -> void:
				shout("sniper", "The rocks. They're MOVING.", beast.global_position)
				beast.gather(func() -> void:
					beast.mood = "fight"
					beast.calm_t = 2.0
					beast._hits.map(func(h): h["last"] = (h["node"] as Node3D).global_position)
					beast.roar()
					_begin(4))))


func _beaten() -> void:
	game.hud.banner("His light is going out!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- only rocks, and a marmot
func _make_marmot() -> Node3D:
	var b := Monsters.SB.new()
	b.use("fur")
	b.paint(1.0, 0.9)
	var fur := Color(0.62, 0.45, 0.28)
	b.col = fur
	Monsters.blob(b, Vector3(0, 0.24, 0.02), Vector3(0.17, 0.24, 0.17), Basis.IDENTITY, 16, 10)
	b.col = fur.lightened(0.18)
	Monsters.blob(b, Vector3(0, 0.22, -0.06), Vector3(0.12, 0.18, 0.12), Basis.IDENTITY, 14, 8)
	b.col = fur
	Monsters.blob(b, Vector3(0, 0.52, -0.03), Vector3(0.105, 0.10, 0.12), Basis.IDENTITY, 14, 8)
	b.col = fur.darkened(0.25)
	Monsters.blob(b, Vector3(0, 0.05, 0.22), Vector3(0.055, 0.05, 0.20), Basis.IDENTITY, 10, 6)
	for sx: float in [-1.0, 1.0]:
		Monsters.blob(b, Vector3(sx * 0.075, 0.60, 0.02), Vector3(0.028, 0.03, 0.018), Basis.IDENTITY, 8, 5)
		b.col = fur
		Monsters.blob(b, Vector3(sx * 0.10, 0.30, -0.13), Vector3(0.035, 0.10, 0.035), Basis(Vector3.RIGHT, 0.7), 8, 5)
		Monsters.blob(b, Vector3(sx * 0.09, 0.03, -0.10), Vector3(0.05, 0.035, 0.09), Basis.IDENTITY, 8, 5)
	b.use("horn")
	b.raw(Color(0.03, 0.03, 0.03), 0.1)
	for sx: float in [-1.0, 1.0]:
		Monsters.blob(b, Vector3(sx * 0.055, 0.545, -0.125), Vector3(0.016, 0.018, 0.012), Basis.IDENTITY, 8, 5)
	Monsters.blob(b, Vector3(0, 0.505, -0.155), Vector3(0.018, 0.013, 0.012), Basis.IDENTITY, 8, 5)
	b.raw(Color(0.95, 0.90, 0.78), 0.4)
	b.box(Vector3(0, 0.462, -0.142), Vector3(0.026, 0.035, 0.010))
	var m := MeshInstance3D.new()
	m.mesh = b.commit("marmot")
	Monsters.dress_mesh(m, "ape", false)
	return m


## His light goes out.
func _dims() -> void:
	var tw := create_tween()
	tw.tween_method(beast.dim, 1.0, 0.04, 2.8)


## On top of what's left of him (every computer has its own heap).
func _marmot_sits(b: Vector3, turn: float) -> void:
	_marmot = _make_marmot()
	game.add_child(_marmot)
	var top := b
	var best: Node3D = null
	for q in beast._bits:
		var h: Vector3 = q["home"]
		if h.y + float(q["r"]) > top.y:
			top = h + Vector3(0, float(q["r"]), 0)
			best = q["node"]
	if best:
		top = beast.top_of(best) - Vector3(0, 0.08, 0)
	_marmot.global_position = top
	_marmot.scale = Vector3.ONE * 1.5
	_marmot.rotation.y = turn


func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	beast._stop_act()
	beast._hop = {}
	for r in beast._rolls:
		(r["node"] as Node).queue_free()
	beast._rolls = []
	var b := beast.global_position
	var was: Node = beast.in_pond
	beast.in_pond = null
	beast._sink = 0.0
	beast.ask("stuck", 0.0, 0.05)
	if was:                                     # up on the shore, for the film
		beast.put(beast.ways.near(was.global_position + Vector3(0, 0, -(float(was.r) + 4.5))), beast.yaw)
		b = beast.global_position
	beast.look_at_me = false
	beast.mood = "film"
	beast.downed = true
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var line_up := func() -> void:
		_stand_round(b + f * 9.5, side, b + Vector3(0, 2, 0))
	play_film([
		{"secs": 3.4, "from": b + f * 13.5 + side * 5.5 + Vector3(0, 1.7, 0), "to": b + f * 12.8 + side * 5.0 + Vector3(0, 1.9, 0), "at": b + Vector3(0, 6.2, 0), "fov": 60.0, "run": func() -> void:
			line_up.call()
			beast.glow = 0.25
			_soon(0.9, func() -> void: beast.crumble())},
		{"secs": 3.6, "from": b + f * 9.0 - side * 3.6 + Vector3(0, 2.4, 0), "to": b + f * 7.0 - side * 2.6 + Vector3(0, 2.9, 0), "at": func() -> Vector3: return beast.heart.global_position if is_instance_valid(beast.heart) else b + Vector3(0, 3, 0), "fov": 48.0, "text": "And the light goes out.", "run": func() -> void:
			if beast.heart == null:
				beast.crumble()
			all_do("_dims", [], false)},
		{"secs": 5.0, "from": b + f * 5.4 + side * 1.9 + Vector3(0, 4.0, 0), "to": b + f * 6.4 + side * 2.5 + Vector3(0, 4.4, 0), "at": func() -> Vector3: return _marmot.global_position + Vector3(0, 0.3, 0) if is_instance_valid(_marmot) else b + Vector3(0, 3, 0), "fov": 36.0, "text": "Only rocks. Ask the marmot.", "run": func() -> void:
			if beast.heart == null:
				beast.crumble()
			all_do("_marmot_sits", [b, atan2(-f.x, -f.z) + 0.3], false)}],
		func() -> void:
			beast.mood = "gone"
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("engineer", "He's only rocks now.", "g1", Vector3.INF, 0.2)
	say("heavy", "That was a good rock.", "g2", Vector3.INF, 0.0)
	say("medic", "Look. He's got a new tenant.", "g3", Vector3.INF, 0.1)


# ---------------------------------------------------------------- the test player: across the pond, and grenades onto the ice
func _auto_press() -> void:
	if step < 2 or step > 4 or beast.mood != "fight":
		return
	var ice: Node = beast.on_ice()
	if ice and beast.calm_t <= 0.0 and game.me.active() and game.me.grenades > 0 and game.me.global_position.distance_to(beast.global_position) < 26.0:
		game.shots.lob(game.me, beast.global_position + beast.look() * 2.5)
		if game.me.grenades <= 0:
			game.me.grenades = 2


func _auto_fight(me: Vector3) -> Vector3:
	if beast.mood == "fight":
		var p: Node = _pond_for()
		if not p.broken:
			var c: Vector3 = p.global_position
			var d := c - beast.global_position
			d.y = 0.0
			var q := _by(c + d.normalized() * (float(p.r) + 2.0))
			auto_runs = me.distance_to(q) > 5.0
			return q if me.distance_to(q) > 2.5 else me
	if not game.can_see(game.me, beast) or me.distance_to(beast.global_position) > 40.0:
		var away := me - beast.global_position
		away.y = 0.0
		return _by(beast.global_position + away.normalized() * 15.0)
	return me
