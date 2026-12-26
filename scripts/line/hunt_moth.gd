extends "res://scripts/line/mission_hunt.gd"
## Hunt 6: Duskwing at Lights Out. One lamp after the other has gone out on the ice, and the northern lights are dark in one place, and the
## place has wings. It comes to the light. Big floodlights stand under the high-voltage line: hold E, it flies into the wires. In the dark it
## can't find you. Three phases: the ice by the submarine, the shore by the gate, the ice in the west. At the end you fire a flare over the
## ice, it follows it up, and then it has seen the biggest lamp there is.

const Lamp := preload("res://scripts/line/moth_lamp.gd")
const LAMPS := {1: [[118.0, 197.0, 20], [134.0, 207.0, 75], [131.0, 188.5, -30]], 2: [[96.0, 172.5, 10], [113.5, 168.0, 80], [102.0, 160.5, -20]], 3: [[33.0, 104.0, 15], [44.5, 92.0, 80], [33.0, 82.0, -25]]}
const CHECKS := [[113.0, 202.0], [107.0, 176.0], [40.0, 110.0]]

var lamps: Array = []
var dusts: Array = []              # {pos, r, t}
var _slow := {}                    # uid -> how fast he was
var _told := {}
var _after := []
var _hint_t := 9.0
var _seen_me := false
var _flare: Node3D
var _flare_l: OmniLight3D
var _flare_t := -1.0
var _flare_from := Vector3.ZERO
var _flare_dir := Vector3.UP


func more_shows() -> Array:
	return ["_lamp", "add_dust", "_no_dust", "_fire_flare", "_all_dark"]


## Something happens to a lamp, for everybody: "on", "out" (a gust), "zap" (so many seconds without a fuse).
func lamp_does(l: Node, what: String, secs := 0.0) -> void:
	all_do("_lamp", [lamps.find(l), what, secs])


func _lamp(i: int, what: String, secs: float) -> void:
	if i < 0 or i >= lamps.size():
		return
	match what:
		"on":
			lamps[i].switch_on()
		"out":
			lamps[i].blow_out()
		"zap":
			lamps[i].zap(secs)


func _no_dust() -> void:
	dusts.clear()


func _all_dark() -> void:
	dusts.clear()
	for l in lamps:
		l.blow_out()


func _place() -> void:
	_check = at(103.0, 205.0)
	for c in [[106.4, 203.4], [122.0, 202.0], [127.0, 194.0], [104.0, 174.0], [118.0, 176.0], [92.0, 166.0], [40.0, 104.0], [36.0, 90.0], [28.0, 96.0]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	for n in LAMPS:
		for i in LAMPS[n].size():
			var l: Node3D = Lamp.new()
			game.add_child(l)
			l.setup(game, "lamp_%d_%d" % [n, i])
			l.global_position = at(LAMPS[n][i][0], LAMPS[n][i][1])
			l.rotation.y = deg_to_rad(LAMPS[n][i][2])
			l.set_meta("zone", n)
			lamps.append(l)
	beast.lamps = lamps
	beast.up = true
	beast.global_position = at(150, 214) + Vector3(0, 40, 0)
	beast.look_at_me = false
	beast.visible = false


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, -0.9)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(103.0, 205.0) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		_awake()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
		var l: Array = LAMPS[mini(3, n - 1)][1]
		beast.global_position = at(l[0], l[1]) + Vector3(0, 16, 0)


func _awake() -> void:
	beast.visible = true
	beast.look_at_me = true
	beast.downed = false
	beast.glow = -1.0
	game.calm = false


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Switch the lamp on again"
			hint = "On the ice every lamp has gone out. The big ones have a switch."
			aim = lamps[0].global_position + Vector3(0, 1.4, 0)
			aim_name = "Big lamp"
			tasks = [["Switch a big lamp on", false, ""]]
			game.calm = true
			_lamp_jobs(1)
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.8, "from": at(88, 218) + Vector3(0, 8, 0), "to": at(91, 214) + Vector3(0, 7, 0), "at": at(120, 196) + Vector3(0, 12, 0), "fov": 58.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The lamps on the ice went out one after the other. And somebody has eaten eleven woolly jumpers.", "s1")
			say("heavy", "Eaten?", "s2")
			say("hq", "Eaten.", "s3")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Beat Duskwing"
			hint = "In the dark it can't find you. It comes to the light."
			aim_name = ""
			tasks = []
			beast.mood = "fight"
			beast.calm_t = 2.0
			_lamp_jobs(1)
			game.hud.tip("hunt6", "It only sees what's in the light, or a gun that fires. Switch a big lamp on with E: it flies to it, and into the wires.", 9.0)
			say("medic", "It ate my jumper. It's THAT that ate my jumper.", "w1", Vector3.INF, 0.6)
			say("engineer", "It comes to the light, and there are wires over every lamp. I like that.", "w2", Vector3.INF, 0.5)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "It's by the gate"
			hint = "Off the ice, to the shore. There are big lamps there, too."
			beast.phase = 2
			_lamp_jobs(2)
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "To the ice in the west"
			hint = "Round the base, past the boat house."
			beast.phase = 3
			_lamp_jobs(3)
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
	_hint_t -= dt
	for l in lamps:                             # a lamp that works again is something to do again
		if l.get_meta("zone") == maxi(1, step - 1) and l.state == "off" and step <= 4 and not has_job(l.id):
			_lamp_job(l)
		elif l.state != "off" and has_job(l.id):
			job_gone(l.id)


func _each_seen(dt: float) -> void:
	_dusty(dt)
	_burns(dt)
	_seen_me = beast.mood == "fight" and game.me.active() and beast.sees(game.me)


func _hunting(_dt: float, me: Vector3) -> void:
	if step == 1:
		return
	aim = beast.global_position if me.distance_to(beast.global_position) > 60.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "ITS HEAD"
	if beast.mood == "fight" and _hint_t <= 0.0:
		_hint_t = 16.0
		if beast.wary_t > 4.0:
			_hint_t = beast.wary_t
			now("IT'S HAD ENOUGH OF LAMPS FOR A MOMENT. STAY IN THE DARK", 4.5)
		elif lamps.any(func(l): return has_job(l.id)):
			now("IT COMES TO THE LIGHT. HOLD E AT A BIG LAMP", 5.5)
			if not _told.has("l%d" % step):
				_told["l%d" % step] = true
				shout("engineer", ["Switch a big lamp on! Look at the wires over it!", "More big lamps, by the gate! Switch one on!", "Lamps, on the ice in the west! Same again!"][step - 2])


# ---------------------------------------------------------------- lamps
func _lamp_jobs(zone: int) -> void:
	for l in lamps:
		job_gone(l.id)
		if l.get_meta("zone") == zone and l.state == "off":
			_lamp_job(l)


func _lamp_job(l: Node) -> void:
	game.uses.append({"id": l.id, "pos": l.global_position + Vector3(0, 1.1, 0), "r": 2.6, "text": "Hold E: switch the lamp on", "secs": 0.7, "mark": "Big lamp", "job": "hold E there", "lamp": l})


func _used(u: Dictionary) -> void:
	if not u.has("lamp"):
		return
	lamp_does(u["lamp"], "on")
	job_gone(u["lamp"].id)
	if step == 1:
		_soon(1.3, _meet_it.bind(u["lamp"]))
	else:
		now("GET AWAY FROM THE LAMP! IT'S COMING!", 4.0, true)


func on_lured(l: Node) -> void:
	shout("sniper", ["It's turning! It's going for the lamp!", "Here it comes! It can't help itself!", "It's seen the lamp! Get away from there!"][randi() % 3], l.global_position, func() -> bool: return beast.plan_ == "lamp")


func on_zapped(_l: Node) -> void:
	tricks += 1
	for u in game.people():
		game.reward(u.uid, 25, "zzzap!")
	now("IT'S DOWN! SHOOT ITS HEAD!", beast.stun_t, true)
	shout("heavy", ["Zzzap! Shoot its head!", "It's down! Everybody, the head!", "Lights out, big moth! Fire!", "Toast! Shoot the bright bit!"][randi() % 4], beast.weak_point(), func() -> bool: return beast.mood == "stun")


# ---------------------------------------------------------------- glittering dust
func on_dust() -> void:
	now("GLITTERING DUST. IT MAKES YOU SLOW: GET OUT OF IT! ITS HEAD IS OPEN", 3.2, true)


func add_dust(p: Vector3, r: float, secs: float) -> void:
	dusts.append({"pos": p, "r": r, "t": secs})
	if not _only_seen():                    # (the red comes from the host)
		dangers.append({"kind": "circle", "pos": p, "r": r, "t": 0.0, "all": 1.0, "stay": secs, "what": "dust"})


func _dusty(dt: float) -> void:
	for d in dusts.duplicate():
		d["t"] = float(d["t"]) - dt
		if float(d["t"]) <= 0.0:
			dusts.erase(d)
			continue
		if game.fx and game.near_camera(d["pos"], 90.0):
			for i in 3:
				var a := randf() * TAU
				var p: Vector3 = (d["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * float(d["r"]) + Vector3(0, randf_range(0.3, 7.0), 0)
				game.fx._spark(p, Vector3(randf_range(-0.4, 0.4), randf_range(-1.6, -0.5), randf_range(-0.4, 0.4)), randf_range(0.9, 1.8), 0.035, 0.4, Color(1.0, 0.88, 0.5) if i % 2 else Color(0.7, 0.85, 1.0), 0.95, 0.1)
			if randf() < dt * 9.0:
				var a := randf() * TAU
				game.fx._puff((d["pos"] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(d["r"]) * randf() + Vector3(0, 1.4, 0), Vector3(0, 0.2, 0), Color(0.95, 0.85, 0.6, 0.16), 1.2, 3.4, 2.2, 0.0, 0.6, 0.0, 1.0)
	for u in game.people() + game.squad():
		if _only_seen() and u != game.me:
			continue
		var inside_: bool = u.active() and dusts.any(func(d): return Vector2(u.global_position.x - d["pos"].x, u.global_position.z - d["pos"].z).length() < float(d["r"]))
		if inside_ and not _slow.has(u.uid):
			_slow[u.uid] = float(u.kit["speed"])
			u.kit = u.kit.duplicate()
			u.kit["speed"] = float(u.kit["speed"]) * 0.55
			if u == game.me:
				game.hud.note("So... sleepy...")
		elif not inside_ and _slow.has(u.uid):
			u.kit["speed"] = _slow[u.uid]
			_slow.erase(u.uid)
		if inside_ and not _only_seen() and randf() < dt * 1.2:
			u.take_hit(9.0, u.global_position, 0, u.chest(), "dust")


# ---------------------------------------------------------------- the northern lights go dark in one place
func _meet_it(l: Node) -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	beast.visible = true
	beast.look_at_me = false
	game.calls._queue.clear()
	var p: Vector3 = l.global_position
	var from := p + Vector3(58, 34, -34)
	var way := (p - from) * Vector3(1, 0, 1)
	way = way.normalized()
	var side := Vector3(-way.z, 0, way.x)
	beast.global_position = from
	beast.yaw = atan2(-way.x, -way.z)
	put_us(_by(p + way * 9.0 + side * 3.0), atan2(way.x, way.z))
	play_film([
		{"secs": 3.6, "from": p + way * 14.0 - side * 2.0 + Vector3(0, 1.2, 0), "to": p + way * 13.0 - side * 1.5 + Vector3(0, 1.3, 0), "at": func() -> Vector3: return beast.global_position, "fov": 62.0, "text": "The northern lights have gone out. Just there.", "run": func() -> void:
			beast.air_to(p - way * 22.0 + Vector3(0, 13, 0), 13.0)},
		{"secs": 3.0, "from": p + way * 12.5 + side * 5.0 + Vector3(0, 1.7, 0), "to": p + way * 11.5 + side * 4.4 + Vector3(0, 1.8, 0), "at": p + Vector3(0, 5.0, 0), "fov": 68.0, "text": "It comes to the light.", "run": func() -> void:
			beast.lure = l
			beast.air_vel = way * 9.0
			beast.air_to(l.wires() - Vector3(0, beast.hang, 0), 15.0, beast._in_the_wires)},
		{"secs": 4.2, "from": p + way * 13.0 - side * 4.0 + Vector3(0, 0.9, 0), "to": p + way * 12.0 - side * 3.2 + Vector3(0, 1.2, 0), "at": func() -> Vector3: return beast.global_position + Vector3(0, 3.0, 0), "fov": 66.0, "name": true, "run": func() -> void:
			if l.state == "on":
				lamp_does(l, "zap", 9.0)
			beast.ask("daze", 0.0, 0.8)
			if not beast.up:
				beast.take_off(6.5)
			beast.voice(str(row["roar"]), 6.0)
			game.shake(p, 8.0)}],
		func() -> void:
			beast.ask("daze", 0.0, 0.2)
			if not beast.up:
				beast.take_off(9.0)
			_awake()
			_begin(2))


# ---------------------------------------------------------------- does it see you?
func paint_over(hud: Node, sz: Vector2) -> void:
	super.paint_over(hud, sz)
	if step < 2 or step > 4 or not game.me.active() or beast.mood != "fight" or beast.dives:
		return
	if _seen_me:
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.60), "IT SEES YOU!  You're in the light, or your gun is", 22, RED, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		hud._txt(Vector2(sz.x * 0.5, sz.y * 0.60), "It can't see you: you're in the dark", 22, Color(0.55, 0.9, 0.55), HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- between the phases
func _phase_over(n: int) -> void:
	beast.open_t = 0.0
	all_do("_no_dust", [], false)
	beast.ask("daze", 0.0, 0.6)
	beast.glow = -1.0
	beast.take_off(14.0)
	beast.voice(str(row["roar"]), 5.0)
	var to: Vector3 = beast.over(at(105.0, 168.0) if n == 1 else at(36.0, 96.0), 14.0)
	game.hud.banner("It's flying off", "To the shore, by the gate!" if n == 1 else "To the west, over the boat house!")
	shout("sniper", "It's going for the gate!" if n == 1 else "It's flying west! Round the base!", to)
	_soon(2.4, func() -> void:
		beast.mood = "own"
		beast.air_to(to, 13.0, func() -> void:
			if beast.mood == "own":
				beast.mood = "fight")
		_begin(2 + n))


func _beaten() -> void:
	game.hud.banner("It can't go on!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- the biggest lamp there is
func _moonwards() -> Vector3:
	for c in level.find_children("*", "DirectionalLight3D", true, false):
		return (c as Node3D).global_basis.z.normalized()
	return Vector3(-0.62, 0.56, 0.55)


func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	all_do("_all_dark")
	beast._stop_act()
	beast._swoop = {}
	beast.mood = "film"
	beast.downed = true
	beast.look_at_me = false
	beast.glow = 0.7
	beast.come_down()
	var b := at(33.0, 94.0)
	var moon := _moonwards()
	var out := Vector3(moon.x, 0, moon.z).normalized()          # that's where the moon is
	var side := Vector3(-out.z, 0, out.x)
	beast.put(b, atan2(out.x, out.z))                           # it looks at us; the moon is behind it
	beast.ask("daze", 1.0, 0.1)
	var us := b - out * 11.0
	play_film([
		{"secs": 4.0, "from": us - out * 6.0 + side * 5.0 + Vector3(0, 1.8, 0), "to": us - out * 5.0 + side * 4.4 + Vector3(0, 1.9, 0), "at": b + Vector3(0, 1.8, 0), "fov": 60.0, "text": "It only wanted some light.", "run": func() -> void:
			_stand_round(us, side, b)
			beast.voice(str(row["roar"]), -6.0, 1.5)},
		{"secs": 4.6, "from": us - out * 7.0 - side * 3.0 + Vector3(0, 1.5, 0), "to": us - out * 7.5 - side * 3.4 + Vector3(0, 1.6, 0), "at": b + Vector3(0, 2.0, 0), "at_to": b + out * 30.0 + Vector3(0, 27.0, 0), "fov": 66.0, "text": "So give it some.", "run": func() -> void:
			all_do("_fire_flare", [us + Vector3(0, 2.2, 0), (out * 0.75 + Vector3(0, 1.0, 0)).normalized()], false)
			beast.ask("daze", 0.0, 1.2)
			_soon(1.3, func() -> void:
				beast.take_off(6.0)
				beast.air_to(b + out * 34.0 + Vector3(0, 26.0, 0), 12.0))},
		{"secs": 6.2, "from": us - out * 3.0 + Vector3(0, 1.7, 0), "to": us - out * 2.0 + Vector3(0, 1.9, 0), "at": us + moon * 100.0, "fov": 26.0, "text": "And then it saw the biggest lamp there is.", "run": func() -> void:
			beast.up = true
			beast._swoop = {}
			beast.ask("daze", 0.0, 0.1)
			beast.global_position = us + moon * 120.0 - side * 14.0 - Vector3(0, 12, 0)
			beast.air_vel = moon * 9.0 + side * 2.0
			beast.air_to(us + moon * 330.0, 14.0)}],
		func() -> void:
			beast.mood = "gone"
			beast.visible = false
			game.fighters.erase(beast)
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "It's not angry. It's only... looking for a lamp.", "g1", Vector3.INF, 0.1)
	say("sniper", "Has anybody got a flare?", "g2", Vector3.INF, 0.1)
	say("heavy", "Bye-bye, big moth. You owe me a jumper.", "g3", Vector3.INF, 0.1)


## A red light goes up and up.
func _fire_flare(from: Vector3, dir: Vector3) -> void:
	_flare_from = from
	_flare_dir = dir
	_flare_t = 0.0
	_flare = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.44
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.4, 0.3)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.35, 0.22)
	m.emission_energy_multiplier = 14.0
	s.material = m
	(_flare as MeshInstance3D).mesh = s
	game.add_child(_flare)
	_flare.global_position = from
	_flare_l = OmniLight3D.new()
	_flare_l.light_color = Color(1.0, 0.45, 0.32)
	_flare_l.omni_range = 40.0
	_flare_l.light_energy = 5.0
	_flare.add_child(_flare_l)
	game.bank.play("boom/bang", from, -2.0, 2.0)


func _burns(dt: float) -> void:
	if _flare_t < 0.0 or not is_instance_valid(_flare):
		return
	_flare_t += dt
	if _flare_t > 14.0:
		_flare.queue_free()
		return
	_flare.global_position = _flare_from + _flare_dir * (24.0 * _flare_t * exp(-_flare_t * 0.22))
	_flare_l.light_energy = 5.0 * (0.85 + 0.15 * sin(game.clock * 31.0))
	if game.fx and randf() < dt * 50.0:
		game.fx._spark(_flare.global_position, Vector3(randf_range(-1, 1), randf_range(-2.5, 0), randf_range(-1, 1)), 0.9, 0.05, 3.0, Color(1.0, 0.5, 0.3), 0.9, 0.2)


# ---------------------------------------------------------------- the test player switches lamps on
func _auto_fight(me: Vector3) -> Vector3:
	if step < 2 or step > 4:
		return me
	if beast.mood == "fight" and beast.wary_t <= 0.0 and beast.plan_ != "lamp":
		var best: Node = null
		for l in lamps:
			if has_job(l.id) and (best == null or l.global_position.distance_to(me) < best.global_position.distance_to(me)):
				best = l
		if best:
			auto_runs = best.global_position.distance_to(me) > 6.0
			return _by(best.global_position + (me - best.global_position).normalized() * 1.7)
	for l in lamps:                              # away from a lamp that's on
		if l.state == "on" and l.global_position.distance_to(me) < 9.0:
			auto_runs = true
			return _by(l.global_position + (me - l.global_position).normalized() * 14.0)
	var c: Array = CHECKS[step - 2]
	return _by(at(c[0], c[1])) if me.distance_to(at(c[0], c[1])) > 26.0 else me
