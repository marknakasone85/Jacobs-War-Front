extends "res://scripts/line/mission_hunt.gd"
## Hunt 2: Thunderback on the roofs of the old city. A tram has gone missing, somebody is drumming, and a wheel comes rolling down the
## street. He's on the highest roof with the tram in his lap, until its bell goes ding-ding: he can't stand bells. Three phases: the
## viewpoint and the west of Tram Street, the tram stop, the quay in front of the customs hall. Then he's out of breath, borrows a
## helmet for a hat and falls asleep.

const Bell := preload("res://scripts/line/bell.gd")
const Monsters := preload("res://scripts/battle/models_monster.gd")
const THRONE := [69.5, 100.6]                    # where he sits with his tram: Lemon House
## roofs by the street, near their edge (plan)
const PERCHES := {1: [[58, 100.6], [69.5, 100.6], [86.5, 100.6], [97.5, 100.6], [86.5, 84.8], [97.5, 84.8]],
	2: [[134.4, 100.6], [156, 117.2], [173.5, 117.2], [134, 84.8], [150.5, 84.8], [162, 81.5]],
	3: [[91, 33.0], [99.5, 33.0], [108, 33.0], [116.5, 33.0], [125, 33.0], [160, 43.0]]}
const BELLS := {1: [[58.5, 87.6], [76.5, 90.2], [89.0, 96.8], [101.5, 88.6]], 2: [[125.0, 96.8], [147.6, 97.6], [160.0, 88.6], [175.5, 96.4], [139.6, 96.6]],
	3: [[90.5, 21.5], [107.5, 18.0], [126.5, 21.0], [143.0, 26.5]]}
const CHECKS := [[64, 84.5], [142.5, 93], [140, 27]]

var bells: Array = []
var _tram: Node3D
var _tram_v := Vector3.ZERO
var _tram_is := "lap"              # lap falls down
var _wheel: Node3D
var _wheel_t := -1.0
var _drum_t := 2.0
var _told := {}
var _mend := {}
var _hint_t := 9.0
var _after := []                   # [seconds, what]
var _hat: Node3D


func more_shows() -> Array:
	return ["_bell", "_send_wheel", "_tram_goes", "_drop_tram", "_no_tram", "_ding", "_put_hat", "_bells_away"]


func more_shared() -> Array:
	return ["_tram_is"]


## Something happens to a bell, for everybody: "ring" (so many seconds), "smash", "mend".
func _bell(i: int, what: String, secs := 0.0) -> void:
	if i < 0 or i >= bells.size():
		return
	match what:
		"ring":
			bells[i].ring(secs)
		"smash":
			bells[i].smash()
		"mend":
			bells[i].mend()


## (beast_ape.gd, when he comes down on one)
func smash_bell(b: Node) -> void:
	all_do("_bell", [bells.find(b), "smash"])


func _place() -> void:
	_check = at(78, 128.6)
	for d in [[60.5, 88.4], [104.5, 97.0], [168.5, 89.0], [146.8, 57.7], [131.6, 31.5]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[75.6, 128.4], [54, 79], [82.5, 97.2], [112, 89], [143.6, 100.6], [170, 104], [142, 72.6], [137, 24], [92, 25]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	var p := roof(THRONE[0], THRONE[1])
	beast.sit_on(p, PI)
	for q in [["sit", 1.0], ["lid", 0.35], ["shake", 0.0]]:
		beast.ask(q[0], q[1], 0.01)
	beast.look_at_me = false
	for n in BELLS:
		for i in BELLS[n].size():
			var b: Node = Bell.new()
			game.add_child(b)
			b.setup(game, "bell_%d_%d" % [n, i])
			b.global_position = level.near(at(BELLS[n][i][0], BELLS[n][i][1]))
			b.rotation.y = fposmod(i * 2.4 + n, TAU)          # (not by chance: you can shoot at it)
			b.set_meta("zone", n)
			b.rung.connect(_rung)
			bells.append(b)
	_tram = _make_tram()
	game.add_child(_tram)
	_in_his_lap()


## The roof here: the height of most of it (not of a chimney).
func roof(x: float, y: float) -> Vector3:
	var c := at(x, y)
	var hs := []
	for i in 5:
		for k in 5:
			var q := c + Vector3((i - 2) * 0.9, 0, (k - 2) * 0.9)
			var h: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 60, 0), q - Vector3(0, 4, 0), 1))
			if not h.is_empty():
				hs.append((h["position"] as Vector3).y)
	hs.sort()
	return Vector3(c.x, hs[hs.size() / 3] if not hs.is_empty() else c.y, c.z)


func _roofs(n: int) -> Array:
	return PERCHES[n].map(func(q): return roof(q[0], q[1]))


# ---------------------------------------------------------------- his toy
func _make_tram() -> Node3D:
	var b := Monsters.SB.new()
	b.use("horn")
	var yellow := Color(0.92, 0.66, 0.10)
	b.raw(yellow, 0.35)
	b.bbox(Vector3(0, 1.05, 0), Vector3(2.3, 1.0, 7.6), 0.10)
	b.raw(Color(0.90, 0.88, 0.80), 0.4)
	b.bbox(Vector3(0, 1.62, 0), Vector3(2.34, 0.16, 7.64), 0.04)
	for sx: float in [-1.0, 1.0]:
		for i in 7:
			b.box(Vector3(sx * 1.12, 2.15, -3.3 + i * 1.1), Vector3(0.10, 0.95, 0.16))
	b.raw(Color(0.10, 0.14, 0.17), 0.12)
	b.box(Vector3(0, 2.15, 0), Vector3(2.12, 0.92, 7.3))
	b.raw(Color(0.90, 0.88, 0.80), 0.45)
	b.bbox(Vector3(0, 2.78, 0), Vector3(2.45, 0.34, 7.9), 0.12)
	b.raw(Color(0.16, 0.15, 0.14), 0.7)
	b.box(Vector3(0, 0.45, 0), Vector3(1.9, 0.30, 6.6))
	b.box(Vector3(0, 3.05, 0), Vector3(0.9, 0.22, 2.2))
	for z: float in [-1.7, 1.7]:
		for sx: float in [-1.0, 1.0]:
			b.cyl(Vector3(sx * 0.72, 0.42, z), Vector3(sx * 0.90, 0.42, z), 0.42, 16, true, 0.42, true)
	b.raw(Color(1.0, 0.93, 0.70), 0.2, 0.0, 0.3)
	for z: float in [-3.86, 3.86]:
		b.cyl(Vector3(0, 1.25, z - 0.03 * signf(z)), Vector3(0, 1.25, z + 0.05 * signf(z)), 0.2, 12, true, 0.2, true)
	var m := MeshInstance3D.new()
	m.mesh = b.commit("tram")
	Monsters.dress_mesh(m, "ape", false)
	return m


func _in_his_lap() -> void:
	var p := beast.global_position + beast.look() * 2.9 + Vector3(0, 2.1 + 0.25 * float(beast._pose.get("shake", 0.0)) * sin(game.clock * 17.0), 0)
	_tram.global_position = p
	_tram.rotation = Vector3(0.10 * sin(game.clock * 0.8), beast.yaw + PI * 0.5, 0.12)


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, PI)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(78, 128.6) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		_ready_to_fight()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
		all_do("_no_tram")
		var l := _roofs(mini(3, n - 1))
		beast.sit_on(l[1], PI)


func _ready_to_fight() -> void:
	beast.ask("sit", 0.0, 0.4)
	beast.ask("shake", 0.0)
	beast.ask("ears", 0.0, 0.3)
	beast.ask("lid", 0.1, 0.2)
	beast.look_at_me = true
	beast.downed = false
	game.calm = false


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Find the missing tram"
			hint = "Down the steps, to the viewpoint."
			aim = at(66, 84) + Vector3(0, 1.4, 0)
			aim_name = "The viewpoint"
			tasks = [["Find the tram", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.4, "from": at(78, 60) + Vector3(-26, 62, 34), "to": at(78, 60) + Vector3(-22, 52, 24), "at": at(84, 104) + Vector3(0, 10, 0), "fov": 52.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The yellow tram left its stop this morning and never arrived. Go and find it.", "s1")
			say("medic", "How do you lose a tram?", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Beat Thunderback"
			hint = "He leaps, and he throws chimneys. Get out of the red. Shoot the scar on his chest when he shows it."
			aim_name = ""
			tasks = []
			beast.perches = _roofs(1)
			beast.mood = "fight"
			beast.calm_t = 2.0
			_open_bells(1)
			game.hud.tip("hunt2", "Red on the ground is where he comes down. When he hits the ground with both fists, a wave runs outwards: jump over it (Space).", 9.0)
			say("sniper", "That's no friend of Tumbo's.", "w1", Vector3.INF, 0.7)
			say("medic", "Did you see that? The bell! He can't stand the bell!", "w2", Vector3.INF, 0.8)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "After him!"
			hint = "Along Tram Street to the tram stop. There are bells there, too."
			beast.phase = 2
			beast.waits = true
			beast.perches = _roofs(2)
			_open_bells(2)
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "Down to the river"
			hint = "He's on the customs hall. Down the steps to the quay."
			beast.phase = 3
			beast.waits = true
			beast.perches = _roofs(3)
			_open_bells(3)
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
	if beast.mood == "sleep" or step == 1 and not filming():
		_drum_t -= dt
		if _drum_t <= 0.0:                 # you hear him long before you see him
			_drum_t = randf_range(3.2, 5.0)
			for i in 4:
				_soon(i * 0.27, func() -> void: game.bank.play("ape/drum", beast.global_position + Vector3(0, 6, 0), 11.0, 0.5))
	for b in _mend.keys():
		_mend[b] = float(_mend[b]) - dt
		if float(_mend[b]) <= 0.0:
			_mend.erase(b)
			all_do("_bell", [bells.find(b), "mend"])
			_bell_job(b)
	_hint_t -= dt


func _each_seen(dt: float) -> void:
	_roll(dt)
	if _tram_is == "lap" and _tram.visible:
		_in_his_lap()
	elif _tram_is == "falls":
		_tram_falls(dt)


func _hunting(_dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	if step == 1:
		if q.y < 121.0 and not _told.has("drum"):
			_told["drum"] = true
			say("heavy", "Somebody's having a party.", "d1")
			say("sniper", "That's not a drum. That's a chest.", "d2")
		if q.y < 101.0 and not _told.has("wheel"):
			_told["wheel"] = true
			all_do("_send_wheel", [], false)
			say("engineer", "That was a wheel. A tram wheel.", "d3", at(84, 92))
			say("heavy", "So we've found some of it.", "d4")
		if q.y < 90.5 and q.x < 76.0 or q.y < 88.0 and me.distance_to(at(66, 84)) < 14.0:
			_meet_him()
		return
	aim = beast.global_position + Vector3(0, 5, 0) if me.distance_to(beast.global_position) > 48.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "HIS SCAR"
	if beast.waits:                         # he starts when you've got to the bells, or when he's tired of waiting
		var near := bells.any(func(b): return b.get_meta("zone") == step - 1 and b.global_position.distance_to(me) < 17.0)
		if near or beast.phase_t > 50.0:
			beast.waits = false
			_hint_t = 0.0
	if step >= 2 and step <= 4 and beast.mood == "fight" and _hint_t <= 0.0:
		_hint_t = 16.0
		if beast.deaf_t <= 0.0 and bells.any(func(b): return b.get_meta("zone") == step - 1 and not b.broken):
			now("HE HATES BELLS. SHOOT ONE, OR HOLD E BESIDE IT", 5.0)
			if not _told.has("b%d" % step):
				_told["b%d" % step] = true
				shout("medic", ["Ring a bell! Any bell!", "There are bells here too! Ring one!", "The bells on the quay! Ring them!"][step - 2])


# ---- a wheel comes down the street, all by itself
func _send_wheel() -> void:
	var b := Monsters.SB.new()
	b.use("horn")
	b.raw(Color(0.20, 0.19, 0.18), 0.5)
	b.cyl(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.42, 20, true, 0.42, true)
	b.raw(Color(0.45, 0.42, 0.38), 0.35)
	b.cyl(Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), 0.13, 12, true, 0.13, true)
	for i in 6:
		var a := TAU * i / 6.0
		b.box(Vector3(0.0, sin(a) * 0.26, cos(a) * 0.26), Vector3(0.22, 0.07, 0.07))
	_wheel = MeshInstance3D.new()
	(_wheel as MeshInstance3D).mesh = b.commit("wheel")
	Monsters.dress_mesh(_wheel as MeshInstance3D, "ape", false)
	game.add_child(_wheel)
	_wheel_t = 0.0


func _roll(dt: float) -> void:
	if _wheel_t < 0.0:
		return
	_wheel_t += dt
	var x := 62.0 + minf(_wheel_t, 5.0) * 7.5 - maxf(0.0, _wheel_t - 4.0) * 0.0
	var p := at(x, 92.0 + sin(_wheel_t * 1.3) * 0.7)
	var fall := smoothstep(4.6, 5.4, _wheel_t)
	_wheel.global_position = p + Vector3(0, lerpf(0.42, 0.12, fall), 0)
	_wheel.rotation = Vector3(0, PI * 0.5, 0)
	_wheel.rotate_object_local(Vector3.FORWARD, fall * PI * 0.5 * 0.96)
	_wheel.rotate_object_local(Vector3.RIGHT, -minf(_wheel_t, 5.0) * 18.0)
	if int(_wheel_t * 4.0) != int((_wheel_t - dt) * 4.0) and _wheel_t < 5.0:
		game.bank.play("hit/metal", _wheel.global_position, -8.0, 0.7)
	if _wheel_t > 6.0:
		_wheel_t = -1.0


# ---------------------------------------------------------------- there he is
func _meet_him() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	game.calls._queue.clear()
	var b := beast.global_position
	var front := beast.look()
	var side := Vector3(-front.z, 0, front.x)
	play_film([
		{"secs": 3.4, "from": at(63, 82) + Vector3(0, 1.3, 0), "to": at(64.5, 83.5) + Vector3(0, 1.4, 0), "at": b + Vector3(0, 3.4, 0), "fov": 50.0, "text": "There's the tram.", "run": func() -> void:
			beast.ask("shake", 1.0, 0.3)
			for i in 6:
				_soon(0.7 + i * 0.36, func() -> void: all_do("_ding", [1.2], false))},
		{"secs": 3.0, "from": b + front * 11.0 + side * 3.5 + Vector3(0, 3.0, 0), "to": b + front * 9.8 + side * 2.6 + Vector3(0, 4.0, 0), "at": func() -> Vector3: return b + Vector3(0, 5.2, 0), "fov": 58.0, "text": "The bell. He can't stand the bell.", "run": func() -> void:
			beast.ask("shake", 0.0, 0.1)
			beast.ask("sit", 0.0, 0.8)
			beast.ask("ears", 1.0, 0.5)
			beast.ask("lid", 0.8, 0.3)
			game.bank.play("ape/hoot", b + Vector3(0, 6, 0), 8.0, 0.6)
			for i in 5:
				_soon(i * 0.34, func() -> void: all_do("_ding", [1.2], false))
			all_do("_tram_goes", [front * 6.5 + Vector3(0, 5.0, 0)], false)},
		{"secs": 4.3, "from": b + front * 9.5 - side * 3.0 + Vector3(0, 0.4, 0), "to": b + front * 8.2 - side * 2.2 + Vector3(0, 0.7, 0), "at": func() -> Vector3: return b + Vector3(0, 5.6, 0), "fov": 66.0, "name": true, "run": func() -> void:
			put_us(at(CHECKS[0][0], CHECKS[0][1]), 0.0)
			beast.ask("ears", 0.0, 0.3)
			beast.ask("lid", 0.05, 0.2)
			beast.ask("sit", 0.0, 0.1)
			all_do("_drop_tram")
			beast.roar()}],
		func() -> void:
			_ready_to_fight()
			beast.target = lead
			_begin(2))


var _dinger: AudioStreamPlayer3D

func _ding(pitch: float) -> void:
	if _dinger == null:
		_dinger = AudioStreamPlayer3D.new()
		_dinger.stream = Bell._make_ding()
		_dinger.unit_size = 34.0
		_dinger.max_db = 6.0
		if AudioServer.get_bus_index(&"SFX") >= 0:
			_dinger.bus = &"SFX"
		game.add_child(_dinger)
	_dinger.global_position = beast.global_position + Vector3(0, 2, 0)
	_dinger.pitch_scale = pitch
	_dinger.play()


func _tram_goes(v: Vector3) -> void:
	_tram_v = v
	_tram_is = "falls"


func _no_tram() -> void:
	_tram.visible = false


func _tram_falls(dt: float) -> void:
	_tram_v.y -= 11.0 * dt
	_tram.global_position += _tram_v * dt
	_tram.rotation += Vector3(0.5, 0.2, 0.8) * dt
	var p := _tram.global_position
	if p.y < level.ground_at(p.x, p.z) + 1.4:
		if not _only_seen():
			all_do("_drop_tram")


## It comes down in Tram Street, on its side.
func _drop_tram() -> void:
	if _told.has("tram"):
		return
	_told["tram"] = true
	_tram_is = "down"
	var p := at(70.0, 95.6)
	_tram.global_position = p + Vector3(0, 1.15, 0)
	_tram.rotation = Vector3(0.0, PI * 0.5 + 0.16, 1.48)
	game.big_sound("monster_slam", p, 4.0)
	game.bank.play("break/metal", p, 9.0, 0.6)
	game.shake(p, 10.0)
	if game.fx:
		beast.dust(p, 5.0, 20)
	var body := StaticBody3D.new()                 # you can hide behind it
	body.collision_layer = 1
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(2.4, 2.9, 7.7)
	cs.shape = s
	cs.position = Vector3(0, 1.6, 0)
	body.add_child(cs)
	_tram.add_child(body)
	game.blocks.append([_tram, 1.7, 3.9])
	beast.ways.shut(p, 5.6)                        # he goes round it, too


# ---------------------------------------------------------------- bells
func _open_bells(zone: int) -> void:
	for b in bells:
		job_gone(b.id)
		if b.get_meta("zone") == zone and not b.broken:
			_bell_job(b)


func _bell_job(b: Node) -> void:
	if step < 2 or b.get_meta("zone") != step - 1 or has_job(b.id):
		return
	game.uses.append({"id": b.id, "pos": b.global_position + Vector3(0, 1.0, 0), "r": 2.6, "text": "Hold E: ring the bell", "secs": 0.5, "mark": "Bell", "job": "shoot it, or hold E", "bell": b})


func _used(u: Dictionary) -> void:
	if u.has("bell"):
		u["bell"].strike()


func _rung(b: Node) -> void:
	if step < 2 or step > 4:
		return
	if beast.hear(b):
		all_do("_bell", [bells.find(b), "ring", beast.stun_t], false)
		job_gone(b.id)
		tricks += 1
		for u in game.people():
			game.reward(u.uid, 25, "ding!")
		now("HE CAN'T STAND IT! SHOOT THE SCAR ON HIS CHEST!", beast.stun_t, true)
		shout("heavy", ["Ha! Does that hurt? Good! Shoot the scar!", "Ding dong! Give him everything!", "His hands are full! Now! The scar!", "That's music to MY ears! Fire!"][randi() % 4], beast.chest(), func() -> bool: return beast.mood == "stun")
	elif beast.later == b:
		all_do("_bell", [bells.find(b), "ring", 5.0], false)
	elif beast.deaf_t > 0.0 and beast.mood == "fight":
		now("HE'S TOO ANGRY TO HEAR IT. IN A MOMENT AGAIN", 3.0)


func on_going_for(b: Node) -> void:
	now("HE'S GOING TO SMASH THE BELL. GET AWAY FROM IT!", 3.5, true)
	shout("sniper", ["He's going for the bell! Get away from it!", "He's really angry with that bell now!"][randi() % 2], b.global_position)
	_mend[b] = {"easy": 26.0, "normal": 32.0, "hard": 40.0}[game.difficulty]


func on_chest() -> void:
	if step < 2:
		return
	now("HE'S BEATING HIS CHEST. SHOOT THE SCAR!", 3.2, true)
	if not _told.has("chest"):
		_told["chest"] = true
		shout("sniper", "He's beating his chest! That scar! Shoot the scar!", beast.chest(), func() -> bool: return beast.open_t > 0.8)


# ---------------------------------------------------------------- over the roofs
func _phase_over(n: int) -> void:
	beast.roar()
	beast.open_t = 0.0
	if n == 1:
		game.hud.banner("He's off over the roofs", "East, to the tram stop. After him!")
		shout("sniper", "He's going east! Over the roofs!", at(150, 95))
		_soon(3.6, func() -> void:
			beast.travel([roof(108, 100.6), roof(119, 100.6), roof(134.4, 100.6), roof(156, 117.2)])
			beast.there.connect(func() -> void: beast.mood = "fight", CONNECT_ONE_SHOT)
			_begin(3))
	else:
		game.hud.banner("Now he's going down", "To the river! After him!")
		shout("sniper", "He's jumping down to the river!", at(120, 40))
		_soon(3.6, func() -> void:
			beast.travel([roof(150.5, 84.8), roof(163.5, 66), roof(150.5, 66), roof(134.4, 65), roof(121, 42), roof(108, 33)])
			beast.there.connect(func() -> void: beast.mood = "fight", CONNECT_ONE_SHOT)
			_begin(4))


func _beaten() -> void:
	game.hud.banner("He's out of breath!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- a hat, and a nap
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	all_do("_bells_away")
	beast._stop_act()
	beast._hop = {}
	beast.mood = "film"
	beast.downed = true
	beast.look_at_me = false
	beast.glow = 0.25
	beast.ask("ears", 0.0, 0.2)
	var q := at(108, 22.5)
	beast.high = false
	beast.put(beast.ways.near(q), PI)
	beast.ask("sit", 1.0, 0.9)
	beast.ask("lid", 0.45, 0.6)
	var b := beast.global_position
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var line_up := func() -> void:
		_stand_round(b + f * 7.6, side, b + Vector3(0, 4, 0))
	play_film([
		{"secs": 4.4, "from": b + f * 12.5 + side * 5.5 + Vector3(0, 1.8, 0), "to": b + f * 11.5 + side * 4.5 + Vector3(0, 2.0, 0), "at": b + Vector3(0, 3.6, 0), "fov": 56.0, "text": "He's not angry any more. He's tired.", "run": func() -> void:
			line_up.call()
			game.big_sound("monster_slam", b, 1.0)
			game.shake(b, 6.0)
			game.bank.play("ape/grunt", b + Vector3(0, 5, 0), 8.0, 0.55)},
		{"secs": 4.2, "from": b + f * 7.0 - side * 3.2 + Vector3(0, 5.2, 0), "to": b + f * 6.2 - side * 2.6 + Vector3(0, 5.4, 0), "at": func() -> Vector3: return beast._hit_at("Head") + Vector3(0, 0.3, 0), "fov": 50.0, "text": "He borrowed a helmet. He isn't giving it back.", "run": func() -> void:
			all_do("_put_hat")
			game.bank.play("ape/grunt", b + Vector3(0, 5, 0), 6.0, 0.8)},
		{"secs": 5.2, "from": b + f * 10.0 + side * 6.0 + Vector3(0, 2.6, 0), "to": b + f * 14.0 + side * 8.0 + Vector3(0, 5.0, 0), "at": b + Vector3(0, 3.2, 0), "fov": 52.0, "text": "Shhh.", "run": func() -> void:
			beast.ask("sleepy", 1.0, 2.0)
			beast.ask("lid", 1.0, 1.6)
			beast.glow = 0.1}],
		func() -> void:
			beast.mood = "gone"
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "Look at him. He's worn out.", "g1", Vector3.INF, 0.2)
	say("heavy", "Hey. HEY. That's my spare helmet!", "g2", Vector3.INF, 0.8)
	say("sniper", "You want to go and ask him for it?", "g3", Vector3.INF, 0.1)
	say("heavy", "...No.", "g4", Vector3.INF, 0.0)


## The gunner's helmet: on him it's a very small hat.
func _bells_away() -> void:
	for b in bells:
		b.ringing = 0.0
		b.visible = b.global_position.distance_to(at(108, 14)) > 13.0          # (not in the picture, and he's had enough of them)


func _put_hat() -> void:
	if _hat:
		return
	_hat = Node3D.new()
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.36, 0.38, 0.23)
	olive.roughness = 0.75
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.10, 0.28, 0.80)
	blue.roughness = 0.8
	var dome := SphereMesh.new()
	dome.is_hemisphere = true
	dome.radius = 1.22
	dome.height = 1.15
	dome.material = olive
	var rim := CylinderMesh.new()
	rim.top_radius = 1.24
	rim.bottom_radius = 1.42
	rim.height = 0.20
	rim.material = olive
	var band := CylinderMesh.new()
	band.top_radius = 1.22
	band.bottom_radius = 1.26
	band.height = 0.26
	band.material = blue
	for q in [[dome, 0.0], [rim, -0.05], [band, 0.18]]:
		var m := MeshInstance3D.new()
		m.mesh = q[0]
		m.position.y = q[1]
		m.layers = 4
		_hat.add_child(m)
	for h in beast._hits:
		if h["part"] == "Head":
			(h["node"] as Node3D).add_child(_hat)
	_hat.position = Vector3(0.15, 2.15, -0.75)
	_hat.rotation = Vector3(-0.16, 0, -0.14)


# ---------------------------------------------------------------- the test player rings bells
func _auto_fight(me: Vector3) -> Vector3:
	if beast.mood == "fight" and beast.deaf_t <= 0.0 and not beast.hopping():
		var best: Node = null
		for b in bells:
			if has_job(b.id) and (best == null or b.global_position.distance_to(me) < best.global_position.distance_to(me)):
				best = b
		if best:
			auto_runs = best.global_position.distance_to(me) < 6.0
			return _by(best.global_position, Vector3(1.0, 0, 0.6))
	var p := beast.global_position
	var away := me - p
	away.y = 0.0
	if away.length() > 34.0 or not game.can_see(game.me, beast) and beast.mood != "stun":
		var z: Array = BELLS[step - 1][randi() % 4]
		return _by(at(z[0], z[1])) if me.distance_to(at(z[0], z[1])) > 12.0 else me
	if not game.can_see(game.me, beast):
		return _by(p + away.normalized() * 17.0)
	return me
