extends "res://scripts/line/mission_hunt.gd"
## Hunt 1: Scorchjaw in the harbour. Smoke puffs over the roofs, soldiers who run past you, bitten fuel drums, and then the red
## rocks in the square turn out to be asleep. You stick a beeper on his nose; he opens an eye. Three phases: the square, the quay
## (that's where the fuel is), the harbour itself. Then he has no fire left, only hiccups, and swims home.

const BED := [121.0, 118.0]                      # where he sleeps (plan)
const SQUARE := Rect2(101, 114, 49, 16.5)
const QUAY := Rect2(64, 52.5, 158, 7.0)
const TANKS := {1: [[103.5, 116], [149.5, 115.5], [105, 128.5], [148, 128.5], [127, 114.5]],
	2: [[78, 57], [104, 58.5], [143, 57.5], [163, 58], [190, 57], [215, 57.5]],
	3: [[82, 51.8], [112, 51.8], [128, 51.8], [168, 51.8], [184, 51.8], [212, 51.8]]}
const SEA := [80.0, 120.0, 172.0, 213.0]          # between the piers, where he can jump in

var _snore_t := 1.0
var _runners: Array = []
var _birds: Array = []
var _nose := Vector3.ZERO
var _eye_open := false
var _tank_t := 6.0
var _chutes: Array = []
var _beep_t := 0.0
var _beeper: Node3D
var _then_t := -1.0                # a moment later...
var _then := Callable()
var _far_t := 0.0
var _told := {}


func more_shows() -> Array:
	return ["_tank", "_chute", "_stick_beeper", "_let_birds_go"]


func _place() -> void:
	_check = at(94, 146.2)
	for d in [[78, 63.5], [171, 80], [172, 138], [57, 131], [157, 169]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[101, 145.2], [126, 141.5], [152, 141], [131, 107], [134, 74], [88, 60.5], [156, 60.5], [196, 60.5]]:
		_ammo_box(at(c[0], c[1]))
	beast = _own_beast()
	beast.put(at(BED[0], BED[1]), 0.0)
	if level.get("breakables") != null:              # he lay down on a café
		level.breakables.quiet = true
		for h in beast._hits:
			var p: Vector3 = (h["node"] as Node3D).global_position
			level.breakables.trample(Vector3(p.x, level.ground_at(p.x, p.z) + 0.5, p.z), float(h["r"]) + 0.6)
		level.breakables.quiet = false
	beast.ask("lid", 1.0, 0.01)
	beast.ask("lie", 1.0, 0.01)
	beast.ask("curl", 1.0, 0.01)
	beast.look_at_me = false
	for p in plan["piers"]:
		beast.piers.append([float(p[0]) - 130.0, float(p[0]) + float(p[2]) - 130.0])
	beast.sea_from = 72.0 - 130.0
	beast.sea_end = 222.0 - 130.0
	beast.sea_z = 116.0 - 41.0
	_leftovers()


# ---------------------------------------------------------------- fuel tanks
## As big as a man, red, with the yellow sign on it: he can hold one in his jaws and you can hit it there.
func _tank(p: Vector3) -> void:
	game.shots.add_drum(p)
	var d: Dictionary = game.shots.drums[-1]
	var body: StaticBody3D = d["node"]
	for c in body.get_children():
		if c is CollisionShape3D:
			var s := CylinderShape3D.new()
			s.radius = 0.62
			s.height = 1.88
			c.shape = s
			c.position.y = 0.94
		else:
			(c as Node3D).scale = Vector3.ONE * 2.1
	d["pos"] = p + Vector3(0, 0.95, 0)
	d["hp"] = 70.0
	beast.tanks.append(d)


func _tanks_for(n: int) -> void:
	for t in beast.tanks.duplicate():          # the ones he can't reach any more are only drums now
		beast.tanks.erase(t)
	for q in TANKS[n]:
		all_do("_tank", [at(q[0], q[1])])


func _tanks_left() -> int:
	return beast.tanks.filter(func(t): return game.shots.drums.has(t)).size()


## Never without: Home Plate sends more by parachute.
func _tanks_fall(dt: float) -> void:
	for c in _chutes.duplicate():
		var n: Node3D = c["node"]
		var to: Vector3 = c["to"]
		n.global_position.y -= dt * 9.0
		n.rotation.z = sin(game.clock * 1.7) * 0.08
		if n.global_position.y <= to.y:
			_chutes.erase(c)
			n.queue_free()
			if not _only_seen():
				all_do("_tank", [to])
			game.bank.play("break/metal", to, 0.0, 0.8)


func _more_tanks(dt: float) -> void:
	var none: bool = beast.starving > 6.0 and _chutes.is_empty()
	if step < 2 or step > 4 or _tanks_left() + _chutes.size() >= 2 and not none:
		_tank_t = 5.0
		return
	_tank_t -= dt
	if _tank_t > 0.0 and not none:
		return
	_tank_t = 7.0
	if none:                           # nothing he can get at: right in front of him, then
		beast.starving = 0.0
		all_do("_chute", [_by_the_quay() if beast.sea else beast.ways.near(beast.global_position + beast.look() * 11.0)], false)
		return
	var list: Array = TANKS[step - 1].duplicate()
	list.shuffle()
	for q in list:
		var p := at(q[0], q[1])
		if game.shots.drums.any(func(o): return (o["pos"] as Vector3).distance_to(p) < 3.0) or p.distance_to(beast.global_position) < 9.0:
			continue
		all_do("_chute", [p], false)
		return


func _by_the_quay() -> Vector3:
	return at(game.plan_of(beast.global_position).x, 51.8)


func _chute(p: Vector3) -> void:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = game.shots._drum()
	m.scale = Vector3.ONE * 2.1
	n.add_child(m)
	var top := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.is_hemisphere = true
	s.radius = 2.6
	s.height = 2.1
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.9, 0.55, 0.2)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.material = cloth
	top.mesh = s
	top.position.y = 5.0
	n.add_child(top)
	game.add_child(n)
	n.global_position = p + Vector3(0, 42, 0)
	_chutes.append({"node": n, "to": p})
	if not _told.has("bait") and not _only_seen():
		_told["bait"] = true
		say("hq", "He's run out of tanks. I'm sending you some more. Yes, it's bait.", "bait", p)


## What he left of his supper: drums with a bite out of them, on the way to the square. (Not red and without the sign: they do nothing.)
func _leftovers() -> void:
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.36, 0.25, 0.19)
	rust.roughness = 0.85
	rust.metallic = 0.4
	rust.cull_mode = BaseMaterial3D.CULL_DISABLED
	for q in [[113.5, 147.4, 0.4], [117.0, 144.8, 1.9], [122.5, 147.0, 2.8], [119.5, 145.6, 0.9]]:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.30
		c.bottom_radius = 0.26
		c.height = randf_range(0.42, 0.62)
		c.cap_top = false
		c.material = rust
		m.mesh = c
		m.rotation = Vector3(PI * 0.5 + randf_range(-0.2, 0.2), float(q[2]), 0.3)
		m.scale = Vector3(1.0, 1.0, 0.62)
		game.add_child(m)
		m.global_position = at(q[0], q[1]) + Vector3(0, 0.17, 0)


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, -PI * 0.5)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(94, 146.2) if n <= 1 else (_checks(n - 1))
	if n >= 2:
		_wake_quietly()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
	if n >= 3:
		beast.put(at(131, 57) if n == 3 else at(120, 41), PI * 0.5 if n == 3 else 0.0)
	if n == 4 or n == 5:
		beast.sea = true
		beast.global_position.y = beast.SWIM


func _checks(p: int) -> Vector3:
	return [at(122, 141.5), at(131, 78), at(131, 61)][p - 1]


func _wake_quietly() -> void:
	for k in ["lie", "curl"]:
		beast.ask(k, 0.0, 0.01)
	beast.ask("lid", 0.12, 0.01)
	beast.look_at_me = true
	beast.downed = false
	job_gone("beeper")
	game.calm = false


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Find out what's in the square"
			hint = "Follow the smoke."
			aim = at(126, 145.5) + Vector3(0, 1.2, 0)
			aim_name = "The smoke"
			tasks = [["Go to the square", false, ""], ["Stick the beeper on it", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				var sq := at(121, 120)
				play_film([{"secs": 4.6, "from": sq + Vector3(-52, 30, 74), "to": sq + Vector3(-44, 26, 62), "at": sq + Vector3(0, 8, 0), "fov": 50.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The fishermen say there's something asleep in the square. Go and have a look. Quietly.", "s1")
			say("heavy", "It'll be a cat. It's always a cat.", "s3")
		2:
			_check = _checks(1)
			_tanks_for(1)
			title = "Beat Scorchjaw"
			hint = "Get behind walls when he breathes in. Watch what he does when his fire runs out."
			aim_name = ""
			tasks = []
			beast.keep = SQUARE
			beast.mood = "fight"
			beast.calm_t = 2.5
			game.hud.tip("hunt1", "Red on the ground is where it's going to hurt. Get out of it, or behind a wall if it's fire.", 8.0)
			say("heavy", "That's not a cat.", "w1", Vector3.INF, 0.9)
		3:
			_check = _checks(2)
			_tanks_for(2)
			title = "After him!"
			hint = "He's going down Main Street to the quay. That's where the fuel is."
			beast.phase = 2
			beast.fuel = 3
			beast.keep = QUAY
			beast.look_at_me = true
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = _checks(3)
			_tanks_for(3)
			title = "He's in the harbour"
			hint = "Shoot his spikes while he swims. Get off the edge and behind the houses when he comes up."
			beast.phase = 3
			if beast.sea:
				beast.fight_in_sea()
		5:
			title = ""
			hint = ""
			aim = Vector3.INF
			_goodbye()


func _later_on(secs: float, what: Callable) -> void:
	_then_t = secs
	_then = what


func _each(dt: float) -> void:
	if _then_t >= 0.0:
		_then_t -= dt
		if _then_t < 0.0:
			var c := _then
			_then = Callable()
			c.call()
	_more_tanks(dt)
	_run_away(dt)


func _each_seen(dt: float) -> void:
	_snore(dt)
	_fly_birds(dt)
	_tanks_fall(dt)
	_beep(dt)


## You hear him, you feel him, and his breath comes up over the roofs.
func _snore(dt: float) -> void:
	if beast.mood != "sleep":
		return
	_snore_t -= dt
	if _snore_t > 0.0:
		return
	_snore_t = 4.2
	var p := beast.eye()
	Sfx.play3d("monster_whoosh", p, 2.0, 0.42)          # (every computer hears its own)
	var d: float = game.me.global_position.distance_to(p)
	game._shake = maxf(game._shake, clampf(0.34 - d * 0.004, 0.0, 0.3))
	if game.fx:
		for i in 9:
			game.fx._puff(p + Vector3(randf_range(-0.4, 0.4), 0.4, randf_range(-0.8, 0.0)), Vector3(randf_range(-0.5, 0.5), randf_range(5.0, 9.0), -randf_range(0.5, 2.0)), Color(0.86, 0.80, 0.78, 0.55), 0.9, randf_range(4.0, 6.5), randf_range(4.5, 7.0), 1.6, 0.35, 0.0, 1.4)


func _hunting(dt: float, me: Vector3) -> void:
	var q: Vector2 = game.plan_of(me)
	match step:
		1:
			_way_in(dt, me, q)
		2, 3, 4:
			_fight_news(dt, me)


func _way_in(_dt: float, me: Vector3, q: Vector2) -> void:
	if q.x > 97.0 and not _told.has("run"):
		_told["run"] = true
		for i in 5:
			var p := at(127.0 + (i % 2) * 1.6, 145.0 + i * 0.6)
			var f := _put("e_rifle", "guard", p, Vector3(-1, 0, 0))
			f.brain._side = 0.12 * (1.0 if i % 2 == 0 else -1.0)
			_runners.append(f)
		_mine = []
		say("sniper", "Contact, straight ahead! They're... they're running. Past us.", "r1", at(120, 146), 0.8)
		say("medic", "What are they running FROM?", "r2")
	if q.x > 110.0 and not _told.has("drums"):
		_told["drums"] = true
		say("engineer", "Scorn filled this place up with fuel. But look at these drums: somebody's taken a bite out of them.", "d1", at(118, 146))
		say("heavy", "All right. A big cat.", "d2")
	if q.x > 120.0 and _nose == Vector3.ZERO or me.distance_to(beast.global_position) < 24.0 and _nose == Vector3.ZERO:
		_nose = beast.eye()
		tasks[0][1] = true
		title = "Shhh"
		hint = "Put the beeper on his nose, so we always know where he is."
		game.hud.banner("Those aren't rocks", "He's asleep. Keep it that way.")
		var stand := _by(_nose + (_nose - beast.global_position).normalized() * 1.2)
		aim = stand + Vector3(0, 1.4, 0)
		aim_name = "His nose"
		game.uses.append({"id": "beeper", "pos": Vector3(_nose.x, stand.y + 0.9, _nose.z), "r": 3.4, "text": "Hold E: stick the beeper on his nose", "secs": 1.8, "mark": "His nose", "job": "hold E there"})
		say("sniper", "Those red rocks down there. They weren't here last time.", "n1", _nose, 0.1)
		say("medic", "Rocks don't snore.", "n2", Vector3.INF, 0.1)
		say("hq", "Stick a beeper on it, then we can't lose it. On the nose would be best.", "n3")
		say("engineer", "Not me.", "n4")
		say("heavy", "Not me. Sorry, %s. You were too slow." % game.me.call_sign, "n5")
	if _nose != Vector3.ZERO:
		if me.distance_to(_nose) < 8.0:
			say("medic", "Nobody sneeze.", "n6", Vector3.INF, 0.0)
		if not _eye_open and game.held("beeper") > 0.7:
			_eye_open = true
			beast.ask("lid", 0.12, 0.35)
			game.hud.map.shrink()
		elif _eye_open and beast.mood == "sleep" and game.held("beeper") < 0.1:
			_wake()                                   # you ran for it: too late


func _run_away(dt: float) -> void:
	for f in _runners.duplicate():
		if not is_instance_valid(f) or not f.alive:
			_runners.erase(f)
			continue
		if f.brain:
			f.brain.scare(f.global_position + Vector3(16, 0, 0), 2.0)
		var x: float = game.plan_of(f.global_position).x
		if x < 50.0 or x < 84.0 and not game.near_camera(f.global_position, 30.0):
			_runners.erase(f)
			game.fighters.erase(f)
			f.brain._leave_cover()
			f.queue_free()
	_far_t += dt


func _used(u: Dictionary) -> void:
	if str(u["id"]) == "beeper":
		game.uses.erase(u)
		tasks[1][1] = true
		all_do("_stick_beeper")
		beast.ask("lid", 0.1, 0.2)
		game.bank.play_flat("hit/metal", -4.0, 1.6)
		game.playing = false
		_later_on(0.9, _wake)


func _stick_beeper() -> void:
	_beeper = Node3D.new()
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.36
	s.height = 0.5
	var c := StandardMaterial3D.new()
	c.albedo_color = Color(0.1, 0.7, 0.9)
	c.emission_enabled = true
	c.emission = Color(0.1, 0.8, 1.0)
	s.material = c
	m.mesh = s
	_beeper.add_child(m)
	beast._mouth.add_child(_beeper)
	_beeper.position = Vector3(0.0, 0.95, 0.9)


func _beep(dt: float) -> void:
	if not is_instance_valid(_beeper):
		return
	_beep_t -= dt
	var m := (_beeper.get_child(0) as MeshInstance3D).mesh as SphereMesh
	(m.material as StandardMaterial3D).emission_energy_multiplier = 0.4 + 5.0 * maxf(0.0, _beep_t - 1.0) * 5.0
	if _beep_t <= 0.0:
		_beep_t = 1.2
		game.marked[beast.uid] = game.clock + 3.0          # on the map wherever he goes


## He was asleep and somebody shot at him.
func on_woken(_by: int) -> void:
	if beast.mood == "sleep" and step == 1:
		_wake()


func _wake() -> void:
	if beast.mood != "sleep":
		return
	_then_t = -1.0
	job_gone("beeper")
	beast.mood = "film"
	game.calm = false
	game.calls._queue.clear()
	var h := beast.eye()
	var b := beast.global_position
	var ball: Vector3 = beast.eyeball(1.0)
	if ball.distance_to(lead.global_position) > beast.eyeball(-1.0).distance_to(lead.global_position):
		ball = beast.eyeball(-1.0)
	var away: Vector3 = (ball - (beast.eyeball(1.0) + beast.eyeball(-1.0)) * 0.5).normalized()
	away = (away + (h - ball).normalized() * 0.55).normalized()
	play_film([
		{"secs": 1.9, "from": ball + away * 2.6 + Vector3(0, 0.35, 0), "to": ball + away * 1.9 + Vector3(0, 0.25, 0), "at": ball, "fov": 44.0, "run": func() -> void:
			beast.ask("lid", 0.1, 0.5)
			beast.look_at_me = false},
		{"secs": 3.6, "from": at(124, 139.5) + Vector3(0, 1.4, 0), "to": at(125, 141.5) + Vector3(0, 1.2, 0), "at": func() -> Vector3: return beast.eye().lerp(b + Vector3(0, 6, 0), 0.55), "fov": 66.0, "run": func() -> void:
			put_us(_checks(1), PI)
			beast.ask("lie", 0.0, 2.6)
			beast.ask("curl", 0.0, 2.0)
			all_do("_let_birds_go", [b, 9], false)
			game.big_sound("monster_emerge", b, 2.0, 0.9)},
		{"secs": 3.7, "from": b + Vector3(7.0, 1.4, -17.5), "to": b + Vector3(5.5, 1.2, -16.0), "at": func() -> Vector3: return beast.eye() - Vector3(0, 2.6, 0), "fov": 62.0, "name": true, "run": func() -> void:
			beast.ask("lie", 0.0, 0.3)
			beast.roar()}],
		func() -> void:
			_wake_quietly()
			beast.target = lead
			_begin(2))


# ---------------------------------------------------------------- the birds in the square
func _let_birds_go(p: Vector3, n: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in n:
		var b: Node3D = Animals.build("pigeon", i)
		game.add_child(b)
		b.scale = Vector3.ONE * 1.7
		var a := TAU * i / n + randf()
		b.global_position = p + Vector3(cos(a) * randf_range(5, 13), randf_range(0.2, 6.0), sin(a) * randf_range(4, 9))
		_birds.append({"node": b, "v": Vector3(cos(a) * randf_range(3, 6), randf_range(4, 7), sin(a) * randf_range(3, 6)), "t": 0.0})


func _fly_birds(dt: float) -> void:
	for b in _birds.duplicate():
		var n: Node3D = b["node"]
		b["t"] = float(b["t"]) + dt
		var v: Vector3 = b["v"]
		n.global_position += v * dt
		n.rotation.y = atan2(-v.x, -v.z)
		Animals.animate(n, {"speed": 6.0, "fly": true}, dt)
		if float(b["t"]) > 8.0:
			_birds.erase(b)
			n.queue_free()


# ---------------------------------------------------------------- what he does, said out loud
func on_hungry(p: Vector3) -> void:
	now("NO FIRE LEFT. HE'S LOOKING FOR A FUEL TANK", 5.0)
	shout("engineer", "He's out of fire. He's going for the fuel! He DRINKS that stuff!" if not _told.has("h") else ["He's hungry again!", "He's going for a tank!", "There he goes, breakfast time."][randi() % 3], p, func() -> bool: return beast.eating in ["go", "bite"], 0.7)
	_told["h"] = true
	hint = "When he has a fuel tank in his mouth: shoot the tank."


func on_chew() -> void:
	now("SHOOT THE TANK IN HIS MOUTH!", beast.hold_all, true)
	shout(["sniper", "heavy", "engineer"][randi() % 3], ["Now! Shoot the tank! In his mouth!", "He's got one! Shoot it, shoot it!", "The tank! Between his teeth! NOW!"][randi() % 3], beast.eye(), func() -> bool: return beast.eating == "chew")


func on_gulp() -> void:
	now("HE SWALLOWED IT. BIG FIRE COMING: GET BEHIND A WALL!", 5.0, true)
	shout("medic", ["He swallowed it! That's going to be a big one! Hide!", "Too late! He's full! Get behind something!"][randi() % 2])


func on_bang(mine: bool) -> void:
	now("HE'S STUNNED! SHOOT HIS THROAT!", 7.0, true)
	shout("heavy", (["Ha! Did that taste good?", "BOOM! What a shot!", "Right in the kisser! Give him everything!", "That's what you get for eating with your mouth open!"] if mine else ["Got it! Now give him everything!", "Down he goes! Shoot!"])[randi() % (4 if mine else 2)], Vector3.INF, func() -> bool: return beast.mood == "stun")


func on_open() -> void:
	now("HE HAS TO COUGH. SHOOT THE SPIKES ON HIS BACK!", beast.open_t, true)
	if not _told.has("open%d" % beast.phase):
		_told["open%d" % beast.phase] = true
		shout("sniper", ["His spikes are open! Shoot them while he's coughing!", "He's coughing! Go for the spikes!", "Spikes! Now!"][beast.phase - 1], beast.weak_point(), func() -> bool: return beast.open_t > 0.8)


func on_swim() -> void:
	now("SPIKES IN THE WATER. SHOOT!", 5.0, true)
	if not _told.has("swim"):
		_told["swim"] = true
		shout("sniper", "There! Spikes in the water! He's swimming along the quay!", beast.global_position)


func _blast(p: Vector3, _r: float, _who: Node) -> void:
	if is_instance_valid(beast):
		beast.on_blast_near(p)


func _fight_news(_dt: float, me: Vector3) -> void:
	_tag = "HIS THROAT" if beast.mood == "stun" else ("SHOOT THE TANK" if beast.held else ("HIS SPIKES" if beast.open_t > 0.0 else ""))
	aim = beast.global_position + Vector3(0, 5, 0) if me.distance_to(beast.global_position) > 45.0 else Vector3.INF
	aim_name = str(row["name"])


func _phase_over(n: int) -> void:
	beast.roar()
	if n == 1:
		game.hud.banner("He's had enough of the square", "He's going down to the quay, to the big tanks. After him!")
		shout("sniper", "He's leaving! He's going down Main Street!", at(131, 100))
		say("engineer", "There's a whole row of fuel tanks on the quay. That's not good.", "p1b")
		_later_on(2.8, func() -> void:
			beast.go_to(at(131, 56))
			beast.there.connect(func() -> void:
				if beast.mood == "own":
					beast.mood = "fight", CONNECT_ONE_SHOT)
			_begin(3))
	else:
		var x := _wet_place()
		game.hud.banner("He's too hot", "He's going into the water!")
		shout("medic", "He's steaming! He's going for the water!")
		_later_on(2.8, func() -> void:
			beast.go_to(at(x, 55.5))
			beast.there.connect(func() -> void:
				beast.into_sea(Vector3(x - 130.0, 0, 116.0 - 41.0))
				beast.there.connect(func() -> void: _begin(4), CONNECT_ONE_SHOT), CONNECT_ONE_SHOT))


## Between two piers, as near as possible.
func _wet_place() -> float:
	var x: float = game.plan_of(beast.global_position).x
	var best := 120.0
	for q in SEA:
		if absf(q - x) < absf(best - x):
			best = q
	return best


func _beaten() -> void:
	game.hud.banner("He's had enough!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- he goes home
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	fires.clear()
	beast.mood = "film"
	beast.downed = true
	beast._sea_do = "stand"
	for k in ["swim", "chew", "stun"]:
		beast.ask(k, 0.0, 0.8)
	beast.ask("droop", 1.0, 1.0)
	beast.ask("lid", 0.62, 0.8)
	beast.look_at_me = false
	beast.glow = 0.5
	var x := clampf(game.plan_of(beast.global_position).x, 72.0, 220.0)
	var s := Vector3(x - 130.0, 0, 116.0 - 41.0)
	beast.global_position = Vector3(s.x, beast.DEEP, s.z)
	beast.yaw = 0.0
	var line_up := func() -> void:
		_stand_round(at(x, 53.4), Vector3(1, 0, 0), at(x, 40))
	var q := at(x, 53.4)
	play_film([
		{"secs": 4.6, "from": q + Vector3(3.6, 1.5, -3.0), "to": q + Vector3(2.6, 1.6, -2.2), "at": func() -> Vector3: return beast.eye() + Vector3(0, 0.4, 0), "fov": 58.0, "run": func() -> void:
			line_up.call()
			_hiccups = 3
			_hic_t = 1.0, "text": "No fire left. Only hiccups."},
		{"secs": 5.0, "from": q + Vector3(-1.2, 2.3, -5.6), "to": q + Vector3(-0.6, 2.6, -6.4), "at": func() -> Vector3: return beast.global_position + Vector3(0, 4.5, 0), "fov": 60.0, "run": func() -> void:
			beast.ask("droop", 0.0, 1.4)
			beast.ask("lid", 0.35)
			beast.leave(Vector3(s.x + 26.0, 0, s.z + 140.0))
			beast.glow = 0.3},
		{"secs": 5.6, "from": q + Vector3(-3.4, 3.0, -8.6), "to": q + Vector3(-4.6, 7.0, -11.5), "at": func() -> Vector3: return beast.global_position.lerp(q, 0.12) + Vector3(0, 1.0, 0), "fov": 46.0, "run": func() -> void:
			beast.glow = 0.12, "text": "He only ever wanted his breakfast."}],
		func() -> void:
			beast.mood = "gone"
			game.fighters.erase(beast)
			beast.visible = false
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("medic", "He's got the hiccups!", "g1", Vector3.INF, 0.3)
	say("heavy", "Go home, big fella. Go on.", "g2", Vector3.INF, 0.1)
	say("sniper", "Somebody tell the fish.", "g3", Vector3.INF, 0.1)


var _hiccups := 0
var _hic_t := 0.0


func camera(dt: float) -> bool:
	if _hiccups > 0 and filming():
		_hic_t -= dt
		if _hic_t <= 0.0:
			_hic_t = randf_range(1.0, 1.5)
			_hiccups -= 1
			beast._hurt_t = 0.0
			beast.voice("monster_hurt", -4.0, 2.1)
			if game.fx:                    # a smoke ring
				var p := beast.eye()
				for i in 14:
					var a := TAU * i / 14.0
					var o := Vector3(cos(a), sin(a), 0)
					game.fx._puff(p + o * 0.5, o * 0.9 + Vector3(0, 0.5, -2.6), Color(0.88, 0.86, 0.86, 0.6), 0.35, 1.0, 1.9, 0.2, 0.8, 0.0, 1.5)
	return super.camera(dt)


func _auto() -> Vector3:
	if step == 1:
		return _by(aim)
	return super._auto()


func _auto_fight(me: Vector3) -> Vector3:
	if step == 4:                        # from the quay, off its edge
		var x: float = game.plan_of(beast.global_position).x
		var q := at(clampf(x + 6.0, 62.0, 226.0), 58.5)
		return _by(q) if me.distance_to(q) > 14.0 or not game.can_see(game.me, beast) else me
	return super._auto_fight(me)
