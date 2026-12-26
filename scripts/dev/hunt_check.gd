extends SceneTree
## Monster Hunt with the real keys and the corner cases the test player never sees:
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/hunt_check.gd -- --line-hands --line-mode=hunt --hunt=1 --profile=test_hunt_check --difficulty=normal --no-fx
## Space skips the film. It wakes when you're ready for it and when you shoot it. You can't walk through it, and it never pushes you into a
## wall or off the map. Everybody down = this phase again. Its trick works. It stays where people can reach it.

var g: Node
var m: Node
var b: Node
var bad := 0


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	if not good:
		bad += 1


func wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func press(action: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	Input.parse_input_event(e)
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func tap(action: String) -> void:
	press(action, true)
	await wait(0.08)
	press(action, false)
	await wait(0.05)


func stand(p: Vector3, look: Vector3) -> void:
	g.me.global_position = m.level.near(p) + Vector3(0, 0.1, 0)
	g.me.velocity = Vector3.ZERO
	face(look)


func face(look: Vector3) -> void:
	var d: Vector3 = look - g.me.eye()
	g._yaw = atan2(-d.x, -d.z)
	g._pitch = atan2(d.y, Vector2(d.x, d.z).length())


## Inside a wall, under the ground or off the map?
func lost(u: Node) -> String:
	var p: Vector3 = u.global_position
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "in a wall at %s" % str(g.plan_of(p).snappedf(0.1))
	if p.y < g.too_deep or p.y < m.level.ground_at(p.x, p.z) - 0.6 and g.ground_under(p + Vector3(0, 0.3, 0)).is_empty():          # (a room can lie lower than the street)
		return "under the ground at %s" % str(g.plan_of(p).snappedf(0.1))
	var home: Vector3 = m.level.near(m.checkpoint())
	var f = m.level.spots.get("fountain")                  # (into the fountain and out again: that's a jump)
	if f is Vector3 and p.distance_to(f) < 6.0:
		return ""
	var way: PackedVector3Array = m.level.path(p, home)
	if way.is_empty() or way[-1].distance_to(home) > 2.5:
		return "no way home from %s" % str(g.plan_of(p).snappedf(0.1))
	return ""


func _run() -> void:
	var set_: Node = root.get_node("Settings")
	create_timer(float(set_.arg("limit", "400"))).timeout.connect(func() -> void:
		print("FAIL ran out of time")
		set_.quit_game(1))
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	b = m.beast
	await wait(1.2)
	ok("it starts with a film", m.filming())
	await tap("up")
	ok("Space skips it", not m.filming() and g.playing)
	await call("_" + str(m.row["id"]))
	print("HUNTCHECK %s" % ("all good" if bad == 0 else "%d wrong" % bad))
	set_.quit_game(0 if bad == 0 else 1)


func _lizard() -> void:
	ok("he's asleep, and nobody shoots at him", b.mood == "sleep" and b.downed)
	stand(m.at(124, 132), b.eye())
	await wait(2.0)
	ok("the beeper can be stuck on", g.uses.any(func(u): return str(u["id"]) == "beeper"))
	stand(m._nose + Vector3(1.0, 0, -1.6), b.eye())
	await wait(0.4)
	press("use", true)
	await wait(1.1)
	ok("he opens an eye while you're at it", float(b._pose.get("lid", 1.0)) < 0.5, "lid %.2f" % float(b._pose.get("lid", 1.0)))
	await wait(1.2)
	press("use", false)
	await wait(1.6)
	ok("then he wakes up", m.filming() and b.mood == "film")
	await tap("up")
	await wait(0.2)
	ok("Space: the fight begins", m.step == 2 and b.mood == "fight" and not b.downed)
	ok("you're not right in front of him", g.me.global_position.distance_to(b.global_position) > 14.0, "%.0f m" % g.me.global_position.distance_to(b.global_position))
	# walk at him from all sides, and let him walk over you
	var worst := 99.0
	var gone := ""
	for i in 12:
		b._stop_act()
		b.mood = "own"
		b.put(b.ways.near(m.at(121 if i % 2 == 0 else 131, 120)), i * 0.7)
		var a := TAU * i / 12.0
		stand(b.global_position + Vector3(cos(a), 0, sin(a)) * 9.0, b.global_position)
		g.me.hp = 1e6
		press("forward", true)
		for k in 180:
			await physics_frame
			face(b.global_position + Vector3(0, 1.4, 0))
			if k > 20:
				worst = minf(worst, _depth())
			var l := lost(g.me) if k % 30 == 0 else ""
			if l != "":
				gone = l
		press("forward", false)
	ok("you can't walk through his legs", worst > -0.30, "%.2f m deep at most" % -worst)
	ok("and you come out nowhere strange", gone == "", gone)
	gone = ""
	for q in [[103, 116], [150, 116], [131, 112], [131, 90], [128, 70], [70, 60], [200, 60], [112, 131]]:      # squeezed between him and a wall
		var p: Vector3 = m.level.near(m.at(q[0], q[1]))
		for side in 4:
			var d := Vector3(cos(side * PI * 0.5), 0, sin(side * PI * 0.5))
			b.put(b.ways.ground(p + d * 6.0), atan2(d.x, d.z))
			stand(p, b.global_position)
			for k in 90:
				b.global_position -= d * 0.09
				await physics_frame
			var l := lost(g.me)
			if l != "":
				gone += l + "; "
	ok("he can't push you into a wall or off the map", gone == "", gone)
	# the trick
	b.put(m.at(121, 119), 0.0)
	b.mood = "fight"
	g.me.hp = g.me.max_hp
	stand(m.at(124, 136), b.eye())
	b._hold(b._tank_in_jaws())
	b.eating = "chew"
	b.eat_t = 5.0
	b.held_hp = b.TANK_HP
	b.target = g.me
	await wait(0.3)
	var hp0: float = b.hp
	for i in 60:
		face(b.chest())
		press("fire", true)
		await physics_frame
	press("fire", false)
	ok("a tank in his mouth goes off when you shoot it", b.mood == "stun" and b.tricked, "%s, %.0f less" % [b.mood, hp0 - b.hp])
	await wait(0.8)
	hp0 = b.hp
	for i in 60:
		face(b.chest())
		press("fire", true)
		await physics_frame
	press("fire", false)
	ok("and then his throat counts", hp0 - b.hp > 150.0, "%.0f less in a second" % (hp0 - b.hp))
	# a phase can't be finished without it
	b.again(0.0)
	b.stun_t = 0.0
	b.open_t = 5.0
	b._lose(1e6, "me")
	ok("without the trick a phase doesn't end", b.phase == 1 and b.hp > b.max_hp * 2.0 / 3.0 + 1.0)
	# everybody down
	b.hp = b.max_hp * 0.8
	for u in [g.me] + g.squad():
		u.hp = 1.0
		u.armor = 0.0
		g.safe_until.clear()
		u.take_hit(500.0, b.global_position, b.uid, u.chest(), "beast")
	ok("everybody's down", g.me.downed)
	await wait(1.7)
	await tap("up")
	await wait(0.3)
	ok("Space: this phase again, not the whole hunt", m.step == 2 and g.me.active() and b.mood == "fight", "step %d, %s, hp %.0f of %.0f" % [m.step, b.mood, b.hp, b.max_hp])
	ok("he leaves you alone for a moment", b.calm_t > 3.0)
	# the whole way to the quay, and into the harbour
	for n in 2:
		b._stop_act()
		b.mood = "fight"
		b.calm_t = 0.0
		b.trick(0.1, 3.0)
		b._lose(1e6, "me")
		var t := 0.0
		while m.step < 3 + n and t < 70.0:
			await wait(0.5)
			t += 0.5
			g.me.hp = g.me.max_hp
		ok("phase %d follows" % (n + 2), m.step == 3 + n and b.phase == 2 + n, "after %.0f s" % t)
		t = 0.0
		while b.mood != "fight" and t < 40.0:
			await wait(0.5)
			t += 0.5
		ok("and he's ready for you", b.mood == "fight", "%s after %.0f s at %s" % [b.mood, t, str(g.plan_of(b.global_position))])
	stand(m.at(118, 58), b.eye())
	var seen := 0
	for i in 120:
		await wait(0.25)
		g.me.hp = g.me.max_hp
		seen += 1 if g.can_see(g.me, b) or b._sea_do == "swim" else 0
		stand(m.at(clampf(g.plan_of(b.global_position).x, 60, 228), 58), b.eye())
	ok("from the quay you can nearly always see him", seen > 90, "%d of 120" % seen)
	b.calm_t = 0.0
	b.trick(0.1, 3.0)
	b._lose(1e6, "me")
	await wait(0.6)
	ok("and then he's had enough", m.step == 5 and m.filming(), "step %d" % m.step)
	await wait(0.6)
	await tap("up")
	await wait(0.5)
	ok("he goes home and the numbers come", m.done and g.hud._end != null)
	ok("coins", int(m.coins[0][1]) > 0, str(m.coins))


# ---------------------------------------------------------------- the same for all of them
## Out in the open, on the ground.
func _here() -> void:
	b._stop_act()
	if m.row["id"] == "moth":
		m.dangers.clear()
		b._swoop = {}
		b.plan_ = ""
		b.come_down()
	elif m.row["id"] == "worm":
		m.dangers.clear()
		b._switch(true)
		b.rise = 1.0
		b.doing = "up"
	elif m.row["id"] == "ape":
		b._hop = {}


## Walk at it from all sides, and let it be pushed over you against walls. `spots`: open places, `tight`: by a wall (plan).
func _solid(spots: Array, tight: Array) -> void:
	var worst := 99.0
	var gone := ""
	_here()
	if m.row["id"] == "ape":
		b.high = false
	for i in 10:
		b._stop_act()
		b.mood = "own"
		var c: Array = spots[i % spots.size()]
		b.put(b.ways.near(m.at(c[0], c[1])), i * 0.7)
		var a := TAU * i / 10.0
		stand(b.global_position + Vector3(cos(a), 0, sin(a)) * 9.0, b.global_position)
		g.me.hp = 1e6
		press("forward", true)
		for k in 170:
			await physics_frame
			face(b.global_position + Vector3(0, 1.4, 0))
			if k > 20:
				worst = minf(worst, _depth())
			var l := lost(g.me) if k % 30 == 0 else ""
			if l != "":
				gone = l
		press("forward", false)
	ok("you can't walk through it", worst > -0.30, "%.2f m deep at most" % -worst)
	ok("and you come out nowhere strange", gone == "", gone)
	gone = ""
	for q in tight:
		var p: Vector3 = m.level.near(m.at(q[0], q[1]))
		for side in 4:
			var d := Vector3(cos(side * PI * 0.5), 0, sin(side * PI * 0.5))
			b.put(b.ways.ground(p + d * 6.0), atan2(d.x, d.z))
			stand(p, b.global_position)
			for k in 90:
				b.global_position -= d * 0.09
				await physics_frame
			var l := lost(g.me)
			if l != "":
				gone += l + "; "
	ok("it can't push you into a wall or off the map", gone == "", gone)
	g.me.hp = g.me.max_hp


## A wave runs along the ground: jump and it goes under you, don't and it hurts. Your team jumps by itself.
func _waves(x: float, y: float) -> void:
	b._stop_act()
	b.mood = "own"
	var c: Vector3 = m.level.near(m.at(x, y))
	var hurt := [0.0, 0.0]
	var jumped := 0
	for k in 2:
		m.dangers.clear()
		stand(c + Vector3(9.0, 0, 0), c)
		var i := 0
		for u in g.squad():
			if u.downed:
				u.get_up(1.0)
			u.global_position = m.level.near(c + Vector3(-8.0 + i * 1.3, 0, 1.5 if i % 2 else -1.0)) + Vector3(0, 0.1, 0)
			u.hp = u.max_hp
			i += 1
		g.me.hp = g.me.max_hp
		g.me.armor = 0.0
		await wait(0.5)
		var was := {}
		for u in g.squad():
			was[u.uid] = u.hp + u.armor
		b.wave(c, 16.0, 1.6, 50.0, 3.0)
		var d: Dictionary = m.dangers[-1]
		for f in 110:
			await physics_frame
			if k == 1 and float(d["r"]) > 7.4 and float(d["r"]) < 8.2:
				press("up", true)
			elif k == 1:
				press("up", false)
		hurt[k] = g.me.max_hp - g.me.hp
		for u in g.squad():
			jumped += 1 if u.hp + u.armor >= float(was[u.uid]) - 1.0 else 0
	press("up", false)
	ok("a wave hurts if you stand there", hurt[0] > 10.0, "%.0f" % hurt[0])
	ok("jump, and it goes under you", hurt[1] < 1.0, "%.0f" % hurt[1])
	ok("your team jumps", jumped >= 3, "%d of 8" % jumped)          # (each of them does it 7 times out of 10)
	g.me.hp = g.me.max_hp


func fire(secs: float, at: Callable) -> void:
	for i in int(secs * 60.0):
		face(at.call())
		press("fire", true)
		await physics_frame
	press("fire", false)


## A phase needs the trick; everybody down = this phase again; the phases follow each other; then it has had enough, and there are coins.
func _phases() -> void:
	b.again(0.0)
	b.stun_t = 0.0
	b.tricked = false
	b.open_t = 5.0
	b._lose(1e6, "me")
	ok("without the trick a phase doesn't end", b.phase == 1 and b.hp > b.max_hp * 2.0 / 3.0 + 1.0)
	b.hp = b.max_hp * 0.8
	for u in [g.me] + g.squad():
		u.hp = 1.0
		u.armor = 0.0
		g.safe_until.clear()
		u.take_hit(500.0, b.global_position, b.uid, u.chest(), "beast")
	ok("everybody's down", g.me.downed)
	await wait(1.7)
	await tap("up")
	await wait(0.3)
	ok("Space: this phase again, not the whole hunt", m.step == 2 and g.me.active() and b.mood == "fight", "step %d, %s, hp %.0f of %.0f" % [m.step, b.mood, b.hp, b.max_hp])
	ok("it leaves you alone for a moment", b.calm_t > 3.0)
	for n in 2:
		_here()
		b.mood = "fight"
		b.calm_t = 0.0
		b.trick(0.1, 3.0)
		await _in_the_middle(n)
		b._lose(1e6, "me")
		var t := 0.0
		while m.step < 3 + n and t < 70.0:
			await wait(0.5)
			t += 0.5
			g.me.hp = g.me.max_hp
		ok("phase %d follows" % (n + 2), m.step == 3 + n and b.phase == 2 + n, "after %.0f s" % t)
		t = 0.0
		while b.mood != "fight" and t < 60.0:
			await wait(0.5)
			t += 0.5
			g.me.hp = g.me.max_hp
		var there: Array = {"ape": [[156, 108], [108, 33]], "golem": [[137, 47], [137, 47]], "worm": [[216, 104], [168, 52]], "snake": [[82, 146], [118, 70]], "moth": [[105, 168], [36, 96]], "lizard": [[0, 0], [0, 0]], "crane": [[112, 116], [122, 38]]}[m.row["id"]][n]
		ok("it went where it should", b.ways.near(m.at(there[0], there[1])).distance_to(b.global_position) < 26.0, "%s" % str(g.plan_of(b.global_position).snappedf(1.0)))
		ok("and it's ready for you", b.mood == "fight", "%s after %.0f s at %s" % [b.mood, t, str(g.plan_of(b.global_position))])
		var c: Vector3 = m.checkpoint()
		var way: PackedVector3Array = m.level.path(m.level.near(c), m.level.near(b.ways.near(b.global_position)))
		ok("and you can walk there", not way.is_empty() and way[-1].distance_to(b.ways.near(b.global_position)) < 6.0, "%.0f m from its place" % (way[-1].distance_to(b.ways.near(b.global_position)) if not way.is_empty() else 999.0))


## The phase ends in the middle of something: 5 the ring closes, he strikes; 6 it dives, it's on its way to a lamp.
func _in_the_middle(n: int) -> void:
	if not m.row["id"] in ["snake", "moth"]:
		return
	b.mood = "fight"
	b.stun_t = 0.0
	b.tricked = true
	b.target = g.me
	b._stop_act()
	g.me.hp = 1e6
	stand(b.global_position + b.look() * 11.0, b.global_position)
	if m.row["id"] == "snake":
		if n == 0:
			b._coil_round()
			await wait(0.8)
		else:
			b.begin("strike")
			while b._lunge.is_empty():
				await physics_frame
			await wait(0.1)
		print("     (in the middle: %s%s)" % [b.action, b.state_line()])
		return
	b.take_off(9.0)
	await wait(1.2)
	if n == 0:
		b.begin("dive")
		while not b.swooping():
			await physics_frame
		await wait(0.4)
	else:
		b.wary_t = 0.0
		for l in m.lamps:
			if l.get_meta("zone") == 2 and l.state == "off":
				l.switch_on()
		var t := 0.0
		while b.plan_ != "lamp" and t < 5.0:
			await wait(0.1)
			t += 0.1
		await wait(0.2)
	print("     (in the middle: %s%s)" % [b.action, b.state_line()])


func _the_end() -> void:
	_here()
	b.mood = "fight"
	b.calm_t = 0.0
	b.trick(0.1, 3.0)
	b._lose(1e6, "me")
	var t := 0.0
	while m.step < 5 and t < 12.0:
		await wait(0.25)
		t += 0.25
	await wait(0.4)
	ok("and then it's had enough", m.step == 5 and m.filming(), "step %d" % m.step)
	await wait(0.6)
	await tap("up")
	await wait(0.5)
	ok("it's over and the numbers come", m.done and g.hud._end != null)
	ok("coins", int(m.coins[0][1]) > 0, str(m.coins))


## The way in: `spots` one after the other, until its film starts; then Space.
func _walk_in(spots: Array) -> void:
	for q in spots:
		stand(m.at(q[0], q[1]), b.global_position)
		var t := 0.0
		while not m.filming() and t < (7.0 if q == spots[-1] else 1.0):
			await wait(0.25)
			t += 0.25
	ok("you find it", m.filming() and b.mood == "film", b.mood)
	await wait(0.8)
	await tap("up")
	await wait(0.2)
	ok("Space: the fight begins", m.step == 2 and b.mood == "fight" and not m.filming(), "step %d %s" % [m.step, b.mood])
	ok("you're not right in front of it", g.me.global_position.distance_to(b.global_position) > 13.0, "%.0f m" % g.me.global_position.distance_to(b.global_position))
	ok("and you're somewhere you can walk", lost(g.me) == "", lost(g.me))


func _ape() -> void:
	ok("he's on a high roof with the tram in his lap", b.high and b.global_position.y - m.level.ground_at(b.global_position.x, b.global_position.z) > 9.0 and m._tram.visible, "%.1f m up" % (b.global_position.y - m.level.ground_at(b.global_position.x, b.global_position.z)))
	await _walk_in([[78, 118], [79, 99], [66, 84.5]])
	ok("the tram has come down", m._tram_is == "down" and absf(m._tram.global_position.y - m.level.ground_at(m._tram.global_position.x, m._tram.global_position.z)) < 2.5)
	ok("he stands up", float(b._want.get("sit", 1.0)) == 0.0)
	# his roofs, the bells
	for n in m.PERCHES:
		var l := ""
		var i := 0
		for p: Vector3 in m._roofs(n):
			var up: float = p.y - m.level.ground_at(p.x, p.z)
			var seen := false
			for z in m.BELLS[n]:                     # from one of the bells you see him up there
				var e: Vector3 = m.level.near(m.at(z[0], z[1])) + Vector3(0, 1.6, 0)
				seen = seen or g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(e, p + Vector3(0, 5.5, 0), 1)).is_empty()
			if up < 5.0 or not seen:
				l += "%s %.0f m %s; " % [str(m.PERCHES[n][i]), up, "seen" if seen else "hidden"]
			i += 1
		ok("roofs of phase %d: high, and you see him there" % n, l == "", l)
	var home: Vector3 = m.level.near(m.checkpoint())
	for bell in m.bells:
		var p: Vector3 = bell.global_position
		var q: Vector3 = m.level.near(p + Vector3(1.2, 0, 0.8))
		var way: PackedVector3Array = m.level.path(home, q)
		if q.distance_to(p) > 2.4 or way.is_empty() or way[-1].distance_to(q) > 1.5:
			ok("you can get to %s" % bell.id, false, "%.1f m, at %s" % [q.distance_to(p), str(g.plan_of(p))])
	ok("all bells looked at", m.bells.size() == 13)
	var bell: Node = m.bells[1]
	b.sit_on(m._roofs(1)[2], PI)
	b.calm_t = 0.0
	b.deaf_t = 0.0
	b._stop_act()
	stand(bell.global_position + Vector3(-9.0, 0, -1.0), bell.where())
	g.me.hp = 1e6
	await wait(0.3)
	await fire(0.6, func() -> Vector3: return bell.where())
	ok("a shot rings the bell and he covers his ears", bell.ringing > 0.0 and b.mood == "stun" and float(b._want.get("ears", 0.0)) == 1.0, "%.1f %s" % [bell.ringing, b.mood])
	stand(m.at(86.5, 89.5), b.weak_point())
	await wait(0.7)
	var hp0: float = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	var ray: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g.me.eye(), g.me.eye() + (b.weak_point() - g.me.eye()) * 1.2, 1 | 4 | 512, [g.me.get_rid()]))
	ok("then his scar counts, from the street too", hp0 - b.hp > 150.0, "%.0f less in a second, from %s, he's at %s, his scar %.1f m up, in the way: %s, %s, stun %.1f" % [hp0 - b.hp, str(g.plan_of(g.me.global_position).snappedf(0.1)), str(g.plan_of(b.global_position).snappedf(0.1)), b.weak_point().y - g.me.global_position.y, str(ray.get("collider", null)), b.mood, b.stun_t])
	stand(m.at(98, 92), b.eye())
	var t := 0.0
	while not bell.broken and t < 20.0:
		await wait(0.25)
		t += 0.25
	ok("he comes down and smashes the bell", bell.broken and not b.high, "after %.0f s, %s" % [t, b.mood])
	t = 0.0
	while bell.broken and t < 60.0:
		await wait(0.5)
		t += 0.5
	ok("and somebody puts it up again", not bell.broken, "after %.0f s" % t)
	t = 0.0
	while not b.high and t < 40.0:
		await wait(0.5)
		t += 0.5
	ok("he goes up again", b.high, "after %.0f s" % t)
	var other: Node = m.bells[2]
	b._stop_act()
	b._hop = {}
	b.mood = "fight"
	b.deaf_t = 0.0
	stand(other.global_position + Vector3(1.0, 0, 0.6), other.where())
	await wait(0.3)
	press("use", true)
	await wait(0.9)
	press("use", false)
	await wait(2.0)                            # (he may be in the air just now)
	ok("holding E rings it, too", other.ringing > 0.0 and b.mood == "stun", "%.1f %s" % [other.ringing, b.mood])
	b.high = false
	b.put(m.at(120, 92.5), 0.0)
	await _waves(94, 92.5)
	await _solid([[84, 92.5], [98, 92.5]], [[60, 97], [93, 88.5], [110, 97], [56, 80], [128, 92], [170, 92], [120, 24], [95, 18]])
	await _phases()
	await _the_end()


func _golem() -> void:
	ok("he's a rock", float(b._pose.get("ball", 0.0)) > 0.9 and b.mood == "sleep")
	await _walk_in([[107, 41], [92, 48], [84, 48.6], [67, 44.5]])
	ok("he has stood up", float(b._want.get("ball", 1.0)) == 0.0)
	b.put(m.at(66, 22), 0.0)
	await _waves(100, 49.6)
	await _solid([[82, 48], [66, 22]], [[90, 40], [88, 20], [60, 52], [146, 47], [126, 40], [128, 20]])
	b._stop_act()
	var pond: Node = m.ponds[0]
	b.mood = "own"
	b.put(pond.global_position, PI)
	b.calm_t = 0.0
	stand(pond.global_position + Vector3(0, 0, 16.0), b.global_position)
	await wait(0.6)
	b.mood = "fight"
	b.target = g.me
	b._wait = 9.0
	await wait(0.4)
	ok("on the pond: the ice cracks", b.on_ice() == pond and pond._crack > 0.3, "%.2f" % pond._crack)
	var hp0: float = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("bullets don't do much to him", hp0 - b.hp < 150.0, "%.0f less in a second" % (hp0 - b.hp))
	g.me.grenades = 2
	b._stop_act()
	b.goal = Vector3.INF
	b._path = PackedVector3Array()
	b.put(pond.global_position, PI)
	b._wait = 9.0
	face(b.global_position + Vector3(0, 2.0, 0))
	await tap("grenade")
	await wait(0.2)
	var t := 0.0
	while not pond.broken and t < 6.0:
		await wait(0.1)
		t += 0.1
	ok("a grenade breaks the ice", pond.broken and b.mood == "stun" and b.in_pond == pond, "after %.1f s, %s" % [t, b.mood])
	await wait(1.4)
	ok("he's in it up to his chest", b._sink > 4.5 and float(b._want.get("stuck", 0.0)) == 1.0, "%.1f m" % b._sink)
	ok("his crystal is above the ice, and low enough", b.weak_point().y - pond.global_position.y > 0.6 and b.weak_point().y - pond.global_position.y < 6.5, "%.1f m" % (b.weak_point().y - pond.global_position.y))
	hp0 = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("and it counts", hp0 - b.hp > 150.0, "%.0f less in a second" % (hp0 - b.hp))
	t = 0.0
	while b.in_pond != null and t < 16.0:
		await wait(0.25)
		t += 0.25
		g.me.hp = g.me.max_hp
	ok("he climbs out", b.in_pond == null and b.mood == "fight" and b.ways.stands(b.global_position), "after %.0f s at %s" % [t, str(g.plan_of(b.global_position))])
	t = 0.0
	while pond.broken and t < 60.0:
		await wait(0.5)
		t += 0.5
		g.me.hp = g.me.max_hp
	ok("and the pond freezes over again", not pond.broken, "after %.0f s" % t)
	await _phases()
	ok("he's in one piece again", b.model.visible and not b.downed and b._bits.is_empty() and b.heart == null)
	await _the_end()


func _worm() -> void:
	ok("nothing to see", b.under and b.downed)
	await _walk_in([[264, 12.5], [255, 25]])
	ok("no truck any more", m._truck_ == null)
	ok("everybody has bomb packs", g.me.satchels >= 4, str(g.me.satchels))
	b._switch(true)
	b.rise = 1.0
	b.doing = "up"
	await _solid([[246, 44], [252, 29]], [[266, 6], [262, 26], [240, 52], [222, 100], [205, 112], [150, 45], [175, 60], [130, 52]])
	# its ears
	b._stop_act()
	b.mood = "fight"
	b.calm_t = 0.0
	b._switch(false)
	b.rise = 0.0
	for u in g.squad():
		g.me.hp = 1e6
	b.put(b.ways.near(m.at(240, 56)), 0.0)
	b._go_under()
	var slab: Dictionary = b.slabs[1]
	stand(slab["pos"], b.global_position)
	await wait(2.5)
	ok("still on a stone: it doesn't hear you", b.hears != "you", b.hears)
	ok("nothing comes up through a stone", not m.inside({"kind": "circle", "pos": g.me.global_position, "r": 5.0, "what": "burst"}, g.me.global_position) and not b.soft(g.me.global_position))
	b._go_under()
	b.put(b.ways.near(m.at(240, 56)), 0.0)
	stand(m.at(251, 36), m.at(262, 12))
	press("forward", true)
	press("sprint", true)
	var heard := false
	for i in 90:
		await physics_frame
		heard = heard or b.hears == "you"
	press("forward", false)
	press("sprint", false)
	ok("running: it hears you", heard)
	# a pack for it
	b._stop_act()
	m.dangers.clear()
	b._switch(false)
	b.rise = 0.0
	b.put(b.ways.near(m.at(243, 50)), 0.0)
	b._go_under()
	stand(m.at(253, 30), m.at(253, 20))
	g.me.satchels = 3
	await wait(0.4)
	await tap("boom")
	await wait(0.2)
	ok("B puts a pack down", g.shots.packs_of(g.me).size() == 1 and not b.belly, str(g.shots.packs_of(g.me).size()))
	stand(m.at(262, 11), b.global_position)
	var t := 0.0
	while not b.belly and t < 25.0:
		await wait(0.1)
		t += 0.1
	ok("it swallows it", b.belly and g.shots.packs_of(g.me).is_empty(), "after %.0f s, %s" % [t, b.doing])
	await wait(0.9)
	await tap("boom")
	await wait(0.2)
	ok("B again: boom", b.mood == "stun" and not b.belly, b.mood)
	stand(m.at(256.0, 13.5), b.weak_point())          # (it turns towards you, wherever you are)
	await wait(1.6)
	var hp0: float = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("then its mouth counts", hp0 - b.hp > 150.0, "%.0f less in a second" % (hp0 - b.hp))
	# it lands where it's red
	b._stop_act()
	b.stun_t = 0.0
	b.mood = "own"
	b.belly = false
	b._switch(true)
	b.rise = 1.0
	b.doing = "up"
	b.ask("hang", 0.0, 0.05)
	b.put(b.ways.near(m.at(250, 36)), 0.0)
	stand(m.at(254, 24), b.global_position)
	b.target = g.me
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	g.me.hp = 1e6
	await wait(0.5)
	b.begin("slam")
	var lane: Dictionary = b._danger
	var low := Vector3(0, 99, 0)
	for i in 150:
		await physics_frame
		var w: Vector3 = b.weak_point()
		if w.y < low.y:
			low = w
	var o: Vector3 = low - (lane["pos"] as Vector3)
	var dir: Vector3 = lane["dir"]
	var along := o.dot(dir)
	var side := absf(o.dot(Vector3(-dir.z, 0, dir.x)))
	ok("it lands where it's red", along > 4.0 and along < float(lane["r"]) + 1.0 and side < 1.5, "%.1f m out, %.1f m beside the middle, %.1f m up" % [along, side, o.y])
	# however close you stand: its head comes down in front of you
	var bad_ := ""
	for q in [[250.5, 28.0], [252.0, 24.0], [247.0, 41.0], [256.0, 16.5]]:
		b._stop_act()
		b.stun_t = 0.0
		b.mood = "own"
		b.belly = false
		b._switch(true)
		b.rise = 1.0
		b.doing = "up"
		b.put(b.ways.near(m.at(250, 34)), 0.0)
		b.phase = 1
		b.hp = b.max_hp
		stand(m.at(q[0], q[1]), b.global_position)
		g.me.hp = 1e6
		await wait(0.2)
		b.mood = "fight"
		b.calm_t = 0.0
		b.trick(0.01, 8.0)
		await wait(2.4)
		face(b.weak_point())
		var ray2: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g.me.eye(), b.weak_point(), 1 | 4, [g.me.get_rid()]))
		var hp1: float = b.hp
		await fire(0.8, func() -> Vector3: return b.weak_point())
		if hp1 - b.hp < 100.0:
			bad_ += "%s: %.0f m away, %.0f less, %s; " % [str(q), g.me.global_position.distance_to(b.global_position), hp1 - b.hp, str(ray2.get("collider", ""))]
	ok("however close you stand, you can shoot its mouth", bad_ == "", bad_)
	# packs beside rocks and stones: it gets them, too
	var got := 0
	var where_ := ""
	for q in [[253.5, 26.5], [247.0, 20.5], [246.5, 27.5], [252.5, 36.0], [259.5, 25.0]]:
		b.belly = false
		b.wary_t = 0.0
		b._stop_act()
		b.mood = "fight"
		b.stun_t = 0.0
		b.tricked = false
		b.hp = b.max_hp
		b.phase = 1
		m.dangers.clear()
		b._switch(false)
		b.rise = 0.0
		b.put(b.ways.near(m.at(243, 50)), 0.0)
		b._go_under()
		stand(m.at(262, 8), b.global_position)
		var p: Vector3 = m.level.near(m.at(q[0], q[1]))
		if not b.soft(p):
			got += 1
			continue
		g.shots._packs.clear()
		g.shots.plant(g.me, p, Vector3.UP)
		t = 0.0
		while not b.belly and t < 30.0:
			await wait(0.1)
			t += 0.1
			g.me.hp = g.me.max_hp
		got += 1 if b.belly else 0
		where_ += "" if b.belly else str(q)
	ok("a pack close to a rock: it gets that, too", got == 5, "%d of 5 %s" % [got, where_])
	b.belly = false
	b._stop_act()
	t = 0.0
	while not b.under and t < 25.0:
		await wait(0.25)
		t += 0.25
		g.me.hp = g.me.max_hp
	ok("and it goes under again", b.under, "after %.0f s" % t)
	await _phases()
	await _the_end()


func _snake() -> void:
	ok("he's a trunk", b.mood == "sleep" and b.sunk > 0.8 and float(b._pose.get("lid", 0.0)) > 0.9)
	await _walk_in([[52, 74], [57.0, 86.0]])
	ok("he has got up", b.sunk == 0.0 and not b.downed)
	ok("45 metres of him", b._track.size() > 80, "%d points" % b._track.size())
	for n in m.TREES:
		var l := ""
		for q in m.TREES[n]:
			var p: Vector3 = m.level.near(m.at(q[0], q[1]) + Vector3(2.6, 0, 0))
			var way: PackedVector3Array = m.level.path(m.level.near(m.at(m.CHECKS[n - 1][0], m.CHECKS[n - 1][1])), p)
			if way.is_empty() or way[-1].distance_to(p) > 1.5 or p.distance_to(m.at(q[0], q[1])) > 6.5:
				l += "%s; " % str(q)
		ok("you can get to all the trees of phase %d" % n, l == "", l)
	await _solid([[55, 92], [46, 94]], [[58, 97], [66, 87], [81, 132], [85, 122], [83, 149], [100, 70], [106, 66]])
	# a tree behind you
	b._stop_act()
	m.dangers.clear()
	var tree: Dictionary = b.trees[1]
	b.put(b.ways.near(m.at(57.0, 86.0)), PI)
	b.target = g.me
	b.mood = "own"
	stand((tree["pos"] as Vector3) + Vector3(0, 0, 2.6), b.global_position)
	g.me.hp = 1e6
	await wait(0.6)
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	b.mood = "fight"
	b.calm_t = 0.0
	b.shy_t = 0.0
	b._wait = 0.0
	b._acts = 0
	b._cds["sweep"] = 99.0
	b._cds["coil"] = 99.0
	var left := int(tree["left"])
	var t := 0.0
	while b.mood != "stun" and t < 9.0:
		await wait(0.05)
		t += 0.05
		b.target = g.me
		if b.action == "strike" and b.act_t > b.act_wind * 0.8 and b._lunge.is_empty():          # at the last moment: aside
			stand((tree["pos"] as Vector3) + Vector3(5.5, 0, 3.0), b.global_position)
			b.target = null
	ok("stand in front of a tree, jump aside: his teeth are stuck", b.mood == "stun" and int(tree["left"]) == left - 1, "after %.1f s, %s, bites left %d" % [t, b.mood, int(tree["left"])])
	await wait(0.8)
	var hp0: float = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("then his throat counts", hp0 - b.hp > 150.0, "%.0f less in a second" % (hp0 - b.hp))
	t = 0.0
	while b.mood == "stun" and t < 12.0:
		await wait(0.25)
		t += 0.25
	ok("he pulls them out again", b.mood == "fight", "after %.0f s" % t)
	# the ring
	b._stop_act()
	b.put(b.ways.near(m.at(55.0, 95.0)), 0.0)
	stand(m.at(57.0, 87.0), b.global_position)
	b.target = g.me
	b._coil_round()
	await wait(1.2)
	var c: Vector3 = b._coil.get("c", Vector3.ZERO)
	face(c + Vector3(0, 1.5, -40.0))
	press("forward", true)
	press("sprint", true)
	await wait(3.4)
	press("forward", false)
	press("sprint", false)
	ok("you can climb out of the ring", Vector2(g.me.global_position.x - c.x, g.me.global_position.z - c.z).length() > 7.0, "%.1f m out" % Vector2(g.me.global_position.x - c.x, g.me.global_position.z - c.z).length())
	# a phase that ends while he closes the ring: it doesn't go on closing (it did, and there was an error every step)
	b._coil_round()
	await wait(0.4)
	b._stop_act()
	await wait(0.2)
	ok("when he's stopped, his ring stops too", b._coil.is_empty() and m.dangers.filter(func(d): return str(d.get("what", "")) == "coil").is_empty())
	# nobody is shut in: his body lies in a ring round you, closed, and he doesn't move
	var held := ""
	for k in 6:
		b._coil = {}
		b._stop_act()
		b._glide = []
		b.goal = Vector3.INF
		b.mood = "own"
		var mid: Vector3 = m.at(56.0, 90.0)
		var ring := []
		for i in 30:
			var a := -TAU * i / 13.0
			ring.append(mid + Vector3(cos(a), 0, sin(a)) * (4.6 + (1.9 if i > 13 else 0.0) + (1.9 if i > 26 else 0.0)))
		b.lay(ring)
		b._lift_to = 0.4
		stand(mid, mid + Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * 20.0)
		await wait(0.4)
		var secs := 0.0
		press("forward", true)
		while Vector2(g.me.global_position.x - mid.x, g.me.global_position.z - mid.z).length() < 8.4 and secs < 7.0:
			await wait(0.1)
			secs += 0.1
		press("forward", false)
		if secs > 4.5:
			held += "%.0f degrees: %.1f s; " % [rad_to_deg(k * 1.05), secs]
		await wait(0.5)
		if lost(g.me) != "":
			held += lost(g.me) + "; "
	ok("his body never shuts anybody in", held == "", held)
	b.put(b.ways.near(m.at(55.0, 95.0)), 0.0)
	b.mood = "fight"
	b._coil = {}
	b._stop_act()
	g.me.hp = g.me.max_hp
	await _phases()
	ok("he's in the river, where you can shoot him", b.wet)
	stand(m.at(108.0, 73.0), b.eye())
	var seen := 0
	for i in 60:
		await wait(0.25)
		g.me.hp = g.me.max_hp
		seen += 1 if g.can_see(g.me, b) else 0
		face(b.eye())
	ok("from the bank you mostly see him", seen > 40, "%d of 60" % seen)
	# whoever keeps well away from the river: he comes out
	b._stop_act()
	b.shy_t = 0.0
	b.calm_t = 0.0
	var struck := int(b.seen_acts.get("strike", 0))
	var dry := 0.0
	while int(b.seen_acts.get("strike", 0)) == struck and dry < 45.0:
		g.me.hp = 1e6
		stand(m.at(96.0, 72.0), b.eye())
		for u in g.squad():
			u.global_position = g.me.global_position + Vector3(-1.5, 0.1, 0)
		await wait(0.5)
		dry += 0.5
	ok("keep away from the river, and he comes out", int(b.seen_acts.get("strike", 0)) > struck, "after %.0f s, at %s" % [dry, str(g.plan_of(b.global_position).round())])
	g.me.hp = g.me.max_hp
	await _the_end()


func _moth() -> void:
	ok("nothing to see, and dark", b.mood == "sleep" and not b.visible and m.lamps.all(func(l): return l.state == "off"))
	var home: Vector3 = m.level.near(m.checkpoint())
	for n in m.LAMPS:
		var l := ""
		var from: Vector3 = m.level.near(m.at(m.CHECKS[n - 1][0], m.CHECKS[n - 1][1]))
		for lamp in m.lamps:
			if lamp.get_meta("zone") != n:
				continue
			var p: Vector3 = m.level.near(lamp.global_position + Vector3(1.6, 0, 0))
			var way: PackedVector3Array = m.level.path(from, p)
			if way.is_empty() or way[-1].distance_to(p) > 1.5 or p.distance_to(lamp.global_position) > 2.5:
				l += "%s; " % lamp.id
		ok("you can get to all the lamps of phase %d" % n, l == "", l)
	var lamp: Node = m.lamps[0]
	stand(lamp.global_position + Vector3(1.7, 0, 0), lamp.global_position + Vector3(0, 1, 0))
	await wait(0.4)
	press("use", true)
	await wait(1.1)
	press("use", false)
	ok("hold E: the lamp is on", lamp.state == "on" and home != Vector3.INF, lamp.state)
	var t := 0.0
	while not m.filming() and t < 6.0:
		await wait(0.25)
		t += 0.25
	ok("and somebody comes", m.filming() and b.mood == "film")
	await wait(0.9)
	await tap("up")
	await wait(0.3)
	ok("Space: the fight begins", m.step == 2 and b.mood == "fight" and b.up and b.visible)
	ok("and you're somewhere you can walk", lost(g.me) == "", lost(g.me))
	# the dark and the light
	b.calm_t = 99.0
	stand(m.at(108.0, 214.0), b.global_position)
	await wait(1.0)
	ok("in the dark it can't see you", not b.sees(g.me))
	face(Vector3(0, 60, 0))
	press("fire", true)
	await wait(0.3)
	press("fire", false)
	ok("your gun gives you away", b.sees(g.me))
	# what it does
	g.me.hp = 1e6
	b.calm_t = 0.0
	b.wary_t = 60.0
	t = 0.0
	var lowest := 99.0
	var highest := 0.0
	var out := ""
	while t < 70.0 and (not b.seen_acts.has("dive") or not b.seen_acts.has("gust") or not b.seen_acts.has("dust") or t < 45.0):
		await wait(0.1)
		t += 0.1
		g.me.hp = 1e6
		g.me.fired_t = 0.3
		b.target = g.me
		var h: float = b.global_position.y - m.level.ground_at(b.global_position.x, b.global_position.z)
		if b.up:
			lowest = minf(lowest, h)
		highest = maxf(highest, h)
		var q: Vector2 = g.plan_of(b.global_position)
		if q.x < -25.0 or q.y < -25.0 or q.x > 265.0 or q.y > 265.0:
			out = str(q)
	ok("it dives, blows and lets dust fall", b.seen_acts.has("dive") and b.seen_acts.has("gust") and b.seen_acts.has("dust"), str(b.seen_acts))
	ok("never into the ground, never out of reach", lowest > 0.4 and highest < 45.0 and out == "", "%.1f to %.1f m up %s" % [lowest, highest, out])
	b._stop_act()
	b._swoop = {}
	b.plan_ = ""
	b.mood = "own"
	g.me.hp = 1e6
	stand(m.at(128.0, 200.0), m.at(128.0, 222.0))
	b.global_position = m.at(128.0, 224.0) + Vector3(0, 11, 0)
	b.air_goal = Vector3.INF
	b.air_vel = Vector3.ZERO
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	b.target = g.me
	await wait(0.1)
	var h0: float = g.me.hp
	b.begin("dive")
	var close := 99.0
	for i in 260:
		await physics_frame
		close = minf(close, b.global_position.distance_to(g.me.global_position))
	ok("a dive hits you if you just stand there", h0 - g.me.hp > 30.0, "%.0f, it came as near as %.1f m" % [h0 - g.me.hp, close])
	b.mood = "fight"
	b._stop_act()
	b._swoop = {}
	m.dusts.clear()
	m.dangers.clear()
	await wait(0.2)
	var was := float(g.me.kit["speed"])
	m.add_dust(g.me.global_position, 6.0, 1.5)
	await wait(0.5)
	var slow := float(g.me.kit["speed"])
	await wait(2.0)
	ok("the dust makes you slow, and then not any more", slow < was * 0.7 and is_equal_approx(float(g.me.kit["speed"]), was), "%.2f, %.2f, %.2f" % [was, slow, float(g.me.kit["speed"])])
	# the lamp
	b.wary_t = 0.0
	b.plan_ = ""
	b._wait = 3.0
	var l2: Node = m.lamps[1]
	stand(l2.global_position + Vector3(1.7, 0, 0), l2.global_position + Vector3(0, 1, 0))
	await wait(0.4)
	press("use", true)
	await wait(1.1)
	press("use", false)
	stand(l2.global_position + Vector3(8.0, 0, 6.0), l2.wires())
	t = 0.0
	while b.mood != "stun" and t < 25.0:
		await wait(0.1)
		t += 0.1
		g.me.hp = 1e6
	ok("it flies into the wires", b.mood == "stun" and l2.state == "dead", "after %.1f s, %s, the lamp is %s" % [t, b.mood, l2.state])
	await wait(2.0)
	ok("it's on the ground", not b.up and b.global_position.y - m.level.ground_at(b.global_position.x, b.global_position.z) < 0.3)
	face(b.weak_point())
	var hp0: float = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("then its head counts", hp0 - b.hp > 150.0, "%.0f less in a second" % (hp0 - b.hp))
	t = 0.0
	while not b.up and t < 14.0:
		await wait(0.25)
		t += 0.25
	ok("and up it goes again", b.up and b.mood == "fight", "after %.0f s" % t)
	t = 0.0
	while l2.state != "off" and t < 40.0:
		await wait(0.5)
		t += 0.5
		g.me.hp = 1e6
	await wait(0.3)
	ok("the lamp gets a new fuse, and you can switch it on again", l2.state == "off" and m.has_job(l2.id), "after %.0f s" % t)
	# it comes down on top of you
	b._stop_act()
	b.mood = "fight"
	b.calm_t = 0.0
	stand(m.at(126.0, 199.0), b.global_position)
	b.up = true
	b.global_position = g.me.global_position + Vector3(0.5, 8.0, 0.5)
	b.trick(0.01, 8.0)
	await wait(2.6)
	ok("it falls on you: you're not inside it", _depth() > -0.35 and lost(g.me) == "", "%.2f m, %s" % [_depth(), lost(g.me)])
	await _solid([[128, 199], [124, 212]], [[100, 200], [120, 186], [104, 172], [96, 160]])
	await _phases()
	await _the_end()


## How far you are inside one of his legs (negative = inside).
func _depth() -> float:
	var w := 99.0
	var p: Vector3 = g.me.global_position
	for h in b._hits:
		if h["off"]:
			continue
		var t: Transform3D = (h["node"] as Node3D).global_transform
		var ax: Vector3 = t.basis.y.normalized() * float(h["h"])
		var c := Geometry3D.get_closest_points_between_segments(p + Vector3(0, 0.35, 0), p + Vector3(0, 1.45, 0), t.origin - ax, t.origin + ax)
		w = minf(w, (c[0] as Vector3).distance_to(c[1]) - float(h["r"]) - 0.35)
	return w


# ---------------------------------------------------------------- 7 the Stacker
## All four lamps out with real shots, or (quick) just like that.
func _lamps_out(quick := false) -> void:
	for i in 4:
		if quick:
			b.lamp_hp[i] = 0.0
			b._lamp[i] = 0.0
	if quick:
		b._go_blind()
		return
	var t := 0.0
	while not b.blind() and b.mood == "fight" and t < 60.0:
		g.me.guns[0]["ammo"] = 30
		await fire(0.5, func() -> Vector3: return b._lamp_at(b._look_lamp))
		t += 0.5


func _crane() -> void:
	ok("it stands there like any crane, with its lamps out", b.mood == "sleep" and b.downed and b._lamp == [0.0, 0.0, 0.0, 0.0])
	stand(b.global_position + Vector3(0, 0, 0.5), b.eye())
	await wait(0.6)
	ok("you can walk right underneath it", lost(g.me) == "" and _depth() > 0.0, lost(g.me))
	await _walk_in([[234, 189], [214, 189], [203, 188]])
	ok("the van is on the pile", m._van.global_position.distance_to(m._pile_top) < 0.1, str(m._van.global_position))
	ok("its lamps are on", b.lit() == 4)
	await _solid([[215, 185], [165, 183]], [[232, 178], [192, 180], [170, 199], [205, 178], [127, 120], [96, 120], [120, 54], [98, 34]])
	# lamps, one after the other, with the gun in your hands
	b._stop_act()
	b.put(b.ways.near(m.at(206, 184)), PI * 0.5)
	b.mood = "fight"
	b.calm_t = 0.0
	b._wait = 1e6
	b.lamps_on(true)
	stand(m.at(188, 184), b.eye())
	g.me.hp = 1e6
	await wait(0.6)
	var hp0: float = b.hp
	await _lamps_out()
	ok("four lamps out, and it's blind", b.blind() and b.lit() == 0, "dark %.1f, %.0f less" % [b.dark_t, hp0 - b.hp])
	await wait(0.4)
	ok("then all four buttons can be pressed", range(4).all(func(i): return m.has_job("button%d" % i)))
	ok("one of them is marked", g.uses.filter(func(u): return u.has("button") and u.has("mark")).size() == 1)
	# nobody presses one: it sees again, and nothing counts
	var t := 0.0
	while b.blind() and t < 30.0:
		await wait(0.5)
		t += 0.5
	ok("after a while it has new bulbs", b.lit() == 4 and not b.tricked and not m.has_job("button0"), "after %.0f s" % t)
	_lamps_out(true)
	await wait(0.4)
	for i in [3]:
		var p: Vector3 = b.button_at(i)
		var in_: Vector3 = (b.global_position - p) * Vector3(1, 0, 1)
		stand(p + in_.normalized() * 1.1, p)
		await wait(0.4)
		ok("you can stand at a button", lost(g.me) == "" and str(g.use_now.get("id", "")) == "button%d" % i, "%s %s" % [lost(g.me), str(g.use_now.get("id", ""))])
		press("use", true)
		await wait(1.4)
		press("use", false)
		ok("hold E: that leg is off", b.off[i] and b.tricks_seen() == 1, str(b.off))
	ok("its belly opens, and it can't move", b.core_open and b.mood == "stun", b.mood)
	await wait(1.2)
	var most := 0.0
	for side: Vector3 in [Vector3(7.5, 0, 6.0), Vector3(-7.5, 0, 6.0), Vector3(1.0, 0, 9.0), Vector3(7.5, 0, -6.0)]:          # (a leg may stand in the way)
		if most > 150.0 or not b.core_open:
			break
		stand(b.global_position + side, b.core())
		await wait(0.5)
		hp0 = b.hp
		g.me.guns[0]["ammo"] = 30
		await fire(1.0, func() -> Vector3: return b.core())
		most = maxf(most, hp0 - b.hp)
	ok("and its core counts", most > 150.0, "%.0f less in a second" % most)
	# a box
	b._stop_act()
	b.stun_t = 0.0
	b._shut_core()
	b.mood = "own"
	var c: Vector3 = m.level.near(m.at(178, 183))
	for k in 2:
		stand(c + Vector3(0.0 if k == 0 else 6.5, 0, 0), c)
		g.me.hp = g.me.max_hp
		g.me.armor = 0.0
		g.safe_until.clear()
		b.drop_box(c, PI * 0.5, 1.2)
		await wait(1.6)
		if k == 0:
			ok("a container on your head hurts", g.me.hp < g.me.max_hp - 20.0, "%.0f" % (g.me.max_hp - g.me.hp))
		else:
			ok("beside it nothing happens", g.me.hp > g.me.max_hp - 1.0, "%.0f" % (g.me.max_hp - g.me.hp))
		if g.me.downed:
			g.me.get_up(1.0)
		ok("and you come out nowhere strange", lost(g.me) == "", lost(g.me))
	# the claw: who stands still is cargo, who runs isn't
	for k in 2:
		b._stop_act()
		b.let_go()
		b.put(b.ways.near(m.at(206, 183)), PI * 0.5)
		b.mood = "fight"
		b.calm_t = 0.0
		b._wait = 1e6
		b._stroll_t = 0.0
		b.lamps_on(true)
		stand(m.at(190, 183), m.at(150, 180))
		g.me.hp = 1e6
		b.target = g.me
		b._pick_t = 1e6
		await wait(0.4)
		b.begin("claw")
		var got := false
		for f in 420:
			await physics_frame
			g.me.armor = 1e6
			if k == 1:
				g._yaw = PI * 0.5
				press("forward", true)
				press("sprint", true)
			got = got or b.cargo == g.me
			if got and f % 60 == 0 and g.me.riding == null:
				break
		press("forward", false)
		press("sprint", false)
		if k == 0:
			ok("stand still, and the claw picks you up", got)
			ok("up there you can still shoot", g.me.riding != null, str(g.me.riding))
			t = 0.0
			while g.me.riding != null and t < 12.0:
				await wait(0.25)
				t += 0.25
			await wait(0.6)
			ok("it puts you down again, on the ground", g.me.riding == null and lost(g.me) == "" and absf(g.me.global_position.y - m.level.ground_at(g.me.global_position.x, g.me.global_position.z)) < 0.5, "after %.1f s %s" % [t, lost(g.me)])
			var back: Vector3 = g.me.global_position
			var bad := {"the walking map": 0, "with a look round": 0}          # wherever it lets go of you, there's room (150 places round it)
			for i in 150:
				var at: Vector3 = b.global_position + Vector3(randf_range(-26, 26), 0, randf_range(-26, 26))
				g.me.global_position = m._by(at) + Vector3(0, 0.1, 0)
				bad["the walking map"] += 0 if lost(g.me) == "" else 1
				g.me.global_position = b._room_by(at) + Vector3(0, 0.1, 0)
				bad["with a look round"] += 0 if lost(g.me) == "" else 1
			g.me.global_position = back
			ok("wherever it lets go of you, there's room", bad["with a look round"] == 0, str(bad))
		else:
			ok("run, and it doesn't get you", not got)
	# down while it holds you: you start again on the ground
	b.cargo = g.me
	g.me.riding = b.seat
	g.me.seat = Vector3(0, -2.9, 0)
	b._claw_do = "look"
	b._claw_t = 9.0
	await wait(0.3)
	g.me.armor = 0.0
	g.me.hp = 1.0
	g.safe_until.clear()
	g.me.take_hit(500.0, b.global_position, b.uid, g.me.chest(), "beast")
	await wait(1.7)
	await tap("up")
	await wait(0.4)
	ok("down while you hang there: you start again on your feet", g.me.active() and g.me.riding == null and lost(g.me) == "", "%s %s" % [str(g.me.riding), lost(g.me)])
	b.off = [false, false, false, false]
	m._buttons()
	await _phases()
	for i in 4:
		b.off[i] = i < 2
	b.mood = "fight"
	b.calm_t = 0.0
	g.me.hp = 1e6
	for n in 2:
		_lamps_out(true)
		await wait(0.1)
		ok("phase 3, button %d can be pressed" % (3 + n), b.can_press(2 + n))
		b.press(2 + n, g.me)
		await wait(0.2)
		if n == 0:
			ok("three legs off isn't the end", m.step == 4 and b.core_open)
			b.stun_t = 0.05
			await wait(3.6)
			ok("it gets going again", b.mood == "fight" and b.lit() == 4, "%s %d" % [b.mood, b.lit()])
			b._stop_act()
	t = 0.0
	while m.step < 5 and t < 12.0:
		await wait(0.25)
		t += 0.25
	await wait(0.4)
	ok("four legs off: that's it", m.step == 5 and m.filming(), "step %d" % m.step)
	await wait(0.6)
	await tap("up")
	await wait(0.5)
	ok("it's over and the numbers come", m.done and g.hud._end != null)
	ok("coins", int(m.coins[0][1]) > 0, str(m.coins))


# ---------------------------------------------------------------- 8 the Ember Queen
## She stands at a tank of this phase, and nothing happens by itself.
func _at_tank(i := 0) -> Node:
	b.let_go()
	b._stop_act()
	b._legs = []
	b.stun_t = 0.0
	b.open_t = 0.0
	b.ask("sit", 0.0, 0.1)
	b.mood = "fight"
	b.calm_t = 0.0
	b._wait = 1e6
	b.air = true
	var t: Node = b.tanks[i % b.tanks.size()]
	t.fill = 1.0
	t.hurt = 0.0
	t._fall_t = -1.0
	stand(t.global_position + Vector3(9.0, 0, 12.0), t.where())
	b.target = g.me
	b._pick_t = 1e6
	var l: Array = b._spot_by_tank()
	b.by_tank = l[0]
	b.global_position = l[1]
	b.yaw = 0.0
	b._touch_down(l[1])
	b.stay = 1e6
	b._wait = 1e6
	return l[0]


## In the air, and she does only what she's told.
func _up_there(where: Vector3, v := Vector3(0, 0, -13)) -> void:
	b.let_go()
	b._stop_act()
	b.stun_t = 0.0
	b.ask("sit", 0.0, 0.1)
	b.mood = "fight"
	b.calm_t = 0.0
	b.put_air(where, v)
	b._wait = 1e6
	b.tired = 0.0
	b._air_n = 0
	b.target = g.me
	b._pick_t = 1e6


func _dragon() -> void:
	ok("she isn't there yet, and nobody shoots at her", not b.visible and b.downed and b.mood == "sleep")
	await _walk_in([[160, 15.5], [160, 23], [160, 30]])
	ok("she's in the air", b.air and b.visible and b.global_position.y > 2.0, "%.1f m" % b.global_position.y)
	# the tanks: she can land beside every one of them, and people get there, too
	for n in 3:
		m._zone(n + 1)
		var bad_ := ""
		var home: Vector3 = m.level.near(m.at(m.CHECKS[n][0], m.CHECKS[n][1]))
		for t in b.tanks:
			var spots := 0
			for i in 8:
				var q: Vector3 = t.global_position + Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * 5.0
				if b.ways.stands(q) and absf(b.floor_at(q) - t.global_position.y) < 0.8:
					spots += 1
			var foot: Vector3 = m.level.near(t.global_position + Vector3(3.4, 0, 3.4))
			var way: PackedVector3Array = m.level.path(home, foot)
			if spots < 2 or way.is_empty() or way[-1].distance_to(foot) > 1.5:
				bad_ += "%s: %d places to land, %s; " % [str(g.plan_of(t.global_position)), spots, "no way there" if way.is_empty() else "%.1f m short" % way[-1].distance_to(foot)]
		ok("phase %d: she can land beside every tank, and you can walk there" % (n + 1), bad_ == "", bad_)
		m._check = home
		var lost_ := 0
		var where_ := ""
		var back: Vector3 = g.me.global_position
		for i in 120:                          # wherever she lets go of somebody, there's room, and a way home
			var p: Vector3 = b.roost + Vector3(randf_range(-28, 28), 0, randf_range(-24, 24))
			p.y = b.floor_at(p)
			b.carried = g.me
			g.me.riding = b.seat
			g.me.global_position = p + Vector3(0, 9.0, 0)
			b.let_go()
			var l := lost(g.me)
			if l != "" or absf(g.me.global_position.y - b.roost.y) > 7.0:
				lost_ += 1
				where_ = "%s at %s" % [l, str(g.plan_of(g.me.global_position))]
		ok("phase %d: wherever she lets go of you, there's room and a way home" % (n + 1), lost_ == 0, "%d of 120 %s" % [lost_, where_])
		var thrown := ""                       # her wings and her tail blow you off your feet: over a wall, perhaps, but never out of the world
		for i in 14:
			var p: Vector3 = b.room_by(b.roost + Vector3(randf_range(-26, 26), 0, randf_range(-20, 20)))
			g.me.global_position = p + Vector3(0, 0.1, 0)
			g.me.hp = 1e6
			var a := TAU * i / 14.0
			b.hurt(g.me, 1.0, p - Vector3(cos(a), 0, sin(a)) * 3.0, 14.0, "wings")
			await wait(2.6)
			var l := lost(g.me)
			if l.begins_with("in a wall"):          # pressed against something: can he walk off?
				for q in 4:
					g._yaw = q * PI * 0.5
					press("forward", true)
					await wait(0.7)
					press("forward", false)
					if lost(g.me) == "":
						l = ""
						break
			if l != "":
				thrown += l + "; "
		ok("phase %d: thrown about by her wings you still find your way home" % (n + 1), thrown == "", thrown)
		g.me.global_position = back
	m._zone(1)
	m._check = m.at(m.CHECKS[0][0], m.CHECKS[0][1])
	# with a gun, while she flies
	_up_there(b.roost + Vector3(18, 11, 0))
	stand(m.at(160, 11), b.chest())
	g.me.hp = 1e6
	await wait(0.4)
	var hp0: float = b.hp
	var secs := 0.0
	while b.tired < 0.5 and secs < 12.0:
		g.me.guns[g.me.slot]["ammo"] = 30
		await fire(0.5, func() -> Vector3: return b._hit_at("Body") + b._vel * 0.02)
		secs += 0.5
	ok("in the air every gun counts", hp0 - b.hp > 80.0 and b.tired > 0.3, "%s: %.0f less and %.2f tired in %.1f s" % [str(g.me.gun()["id"]), hp0 - b.hp, b.tired, secs])
	b._wait = 0.5
	secs = 0.0
	while b.air and secs < 40.0:
		await wait(0.25)
		secs += 0.25
		g.me.hp = 1e6
	ok("and she comes down soon", not b.air and b.by_tank != null, "after %.0f s, %.1f m from the tank" % [secs, b.global_position.distance_to(b.by_tank.global_position) if b.by_tank else 999.0])
	# nobody does anything: she takes off again, and that counts for nothing
	var t: Node = _at_tank(1)
	b.stay = 2.0
	b._ground_n = 1
	await wait(3.0)
	ok("dry, she's up again after a while", b.air and not b.tricked)
	# water over nobody
	t.fill = 1.0
	m._spilled(t, g.me)
	await wait(1.0)
	ok("water that misses her does nothing", b.mood == "fight" and not b.tricked)
	var t0 := 0.0
	while not t.full() and t0 < 60.0:
		await wait(1.0)
		t0 += 1.0
	ok("the tank fills up again", t.full(), "after %.0f s" % t0)
	# her tank, with the gun
	t = _at_tank(1)
	await wait(1.4)
	ok("you're told to shoot the tank", b.aim_spot.distance_to(t.where()) < 0.1)
	secs = 0.0
	while t.full() and secs < 8.0:
		g.me.guns[g.me.slot]["ammo"] = 30
		await fire(0.25, func() -> Vector3: return t.where())
		secs += 0.25
	await wait(0.8)
	ok("shoot it, and she's soaked", b.mood == "stun" and b.tricked and b.doing == "wet", "%s after %.1f s" % [b.mood, secs])
	await wait(1.3)
	stand(b.global_position + b.look() * 13.0 + Vector3(2.0, 0, 0), b.weak_point())
	await wait(0.4)
	hp0 = b.hp
	await fire(1.0, func() -> Vector3: return b.weak_point())
	ok("then the cracks in her chest count", hp0 - b.hp > 120.0, "%.0f less in a second" % (hp0 - b.hp))
	b._stop_act()
	b.tricked = false
	# a line of fire: on it, and in a house beside it
	for k in 2:
		_up_there(b.roost + Vector3(26, 11, 12), Vector3(-13, 0, 0))
		stand(m.at(158, 14) if k == 0 else m.at(145.5, 39.5), m.at(160, 40))
		await wait(0.3)
		g.me.hp = g.me.max_hp
		g.me.armor = 0.0
		g.safe_until.clear()
		b._begin_strafe()
		await wait(4.6)
		if k == 0:
			ok("her line of fire hurts", g.me.hp < g.me.max_hp - 15.0, "%.0f" % (g.me.max_hp - g.me.hp))
		else:
			ok("not in a house", g.me.hp > g.me.max_hp - 1.0, "%.0f" % (g.me.max_hp - g.me.hp))
		if g.me.downed:
			g.me.get_up(1.0)
	# she dives: who stands still flies along
	for k in 3:
		m.fires.clear()
		_up_there(b.roost + Vector3(20, 11, 14), Vector3(-10, 0, -8))
		stand(m.at(206, 29.5) if k == 1 else m.at(172, 10), m.at(140, 29.5) if k == 1 else m.at(140, 10))          # (there's room to run)
		await wait(0.3)
		g.me.hp = 1e6
		g.safe_until.clear()
		b._begin_grab()
		var got := false
		for f in 200:
			await physics_frame
			if k == 1:
				g._yaw = PI * 0.5
				press("forward", true)
				press("sprint", true)
			if b.carried == g.me:
				got = true
				break
		press("forward", false)
		press("sprint", false)
		if k == 1:
			ok("run, and she doesn't get you", not got)
			continue
		ok("stand still, and she takes you along", got)
		await wait(1.6)
		if k == 2:                              # shoot her: she lets go sooner
			for i in 30:
				b.take_hit(60.0, g.me.eye(), g.me.uid, b.weak_point(), "bullet")
		t0 = 0.0
		while g.me.riding != null and t0 < 14.0:
			await wait(0.25)
			t0 += 0.25
		await wait(0.5)
		ok("she puts you down again" + (", sooner when you shoot her" if k == 2 else ""), g.me.riding == null and lost(g.me) == "" and (k == 0 or t0 < 2.6), "after %.1f s %s" % [t0, lost(g.me)])
	b.carried = g.me
	g.me.riding = b.seat
	g.me.seat = Vector3(0, -2.7, 0)
	b._held_t = 0.0
	b._held_hurt = 0.0
	await wait(0.2)
	g.me.armor = 0.0
	g.me.hp = 1.0
	g.safe_until.clear()
	g.me.take_hit(900.0, b.global_position, b.uid, g.me.chest(), "beast")
	await wait(1.7)
	await tap("up")
	await wait(0.4)
	ok("down while she has you: you start again on your feet", g.me.active() and g.me.riding == null and lost(g.me) == "", lost(g.me))
	b.air = false
	b._legs = []
	b.doing = "ground"
	await _solid([[166, 28], [178, 14]], [[137, 38], [170, 40], [208, 31], [112, 31], [99, 45], [224, 40]])
	# the phases
	b.again(0.0)
	b.stun_t = 0.0
	b.tricked = false
	b._lose(1e6, "me")
	ok("without the trick a phase doesn't end", b.phase == 1 and b.hp > b.max_hp * 2.0 / 3.0 + 1.0)
	for u in [g.me] + g.squad():
		u.hp = 1.0
		u.armor = 0.0
		g.safe_until.clear()
		u.take_hit(500.0, b.global_position, b.uid, u.chest(), "beast")
	ok("everybody's down", g.me.downed)
	await wait(1.7)
	await tap("up")
	await wait(0.3)
	ok("Space: this phase again, not the whole hunt", m.step == 2 and g.me.active() and b.mood == "fight" and b.air, "step %d, %s" % [m.step, b.mood])
	ok("she leaves you alone for a moment", b.calm_t > 3.0)
	for n in 2:
		b._stop_act()
		b.calm_t = 0.0
		b.mood = "fight"
		b.trick(0.1, 3.0)
		b._lose(1e6, "me")
		t0 = 0.0
		while (m.step < 3 + n or m.filming()) and t0 < 40.0:
			await wait(0.5)
			t0 += 0.5
			g.me.hp = g.me.max_hp
		ok("phase %d follows" % (n + 2), m.step == 3 + n and b.phase == 2 + n and b.mood == "fight", "after %.0f s, %s" % [t0, b.mood])
		ok("you're up there with her", lost(g.me) == "" and absf(g.me.global_position.y - b.roost.y) < 2.0 and Vector2(g.me.global_position.x - b.roost.x, g.me.global_position.z - b.roost.z).length() < 34.0, "%s %s" % [str(g.plan_of(g.me.global_position).snappedf(1.0)), lost(g.me)])
	# the last bucket
	b.calm_t = 0.0
	g.me.hp = 1e6
	b._lose(1e6, "me")
	await wait(0.5)
	ok("in the end there's no water left", m.fin == "dry" and m._tanks.all(func(q): return not q.full()), m.fin)
	t0 = 0.0
	while not m.has_job("lotus") and t0 < 60.0:
		await wait(0.5)
		t0 += 0.5
		g.me.hp = 1e6
	ok("Lotus comes up the stairs", m.has_job("lotus"), "after %.0f s, at %s" % [t0, str(g.plan_of(m._lotus.global_position).snappedf(0.1)) if m._lotus else "nowhere"])
	ok("and the Queen sits between you and nothing you need", not b.air and b.global_position.distance_to(m._lotus.global_position) > 12.0, "%.0f m" % b.global_position.distance_to(m._lotus.global_position))
	for u in [g.me] + g.squad():                 # down so near the end: that part goes on, Lotus doesn't go away
		u.hp = 1.0
		u.armor = 0.0
		g.safe_until.clear()
		u.take_hit(500.0, b.global_position, b.uid, u.chest(), "beast")
	await wait(1.7)
	await tap("up")
	await wait(4.5)
	ok("down before the last bucket: she lands again, and Lotus is still there", g.me.active() and m.fin == "dry" and m.has_job("lotus") and not b.air and b.mood == "fight", "%s %s %s" % [m.fin, b.mood, "air" if b.air else "ground"])
	g.me.hp = 1e6
	stand(m._lotus.global_position + Vector3(-1.5, 0, 3.0), m._lotus.global_position)
	await wait(0.4)
	press("use", true)
	await wait(1.0)
	press("use", false)
	await wait(1.6)
	ok("hold E, and that was the last bucket", m.fin == "egg" and b.downed and b.mood == "own", "%s %s" % [m.fin, b.mood])
	await wait(4.0)
	ok("now the egg", m.has_job("egg") and not m.tasks.is_empty())
	var home2: Vector3 = m.level.near(m.checkpoint())
	var way2: PackedVector3Array = m.level.path(home2, m.level.near(m._egg_home))
	ok("you can walk to it", not way2.is_empty() and way2[-1].distance_to(m._egg_home) < 2.6, "%.1f m short" % (way2[-1].distance_to(m._egg_home) if not way2.is_empty() else 99.0))
	for k in 2:
		stand(m._egg.global_position + Vector3(0.9, 0, 1.3), m._egg.global_position)
		await wait(0.4)
		press("use", true)
		await wait(1.4)
		press("use", false)
		await wait(0.2)
		ok("hold E: you have it in your arms", m.fin == "carry" and m.egg_with == g.me, m.fin)
		if k == 0:
			var shots: int = g.me.shot_count
			await fire(0.6, func() -> Vector3: return b.eye())
			ok("both hands full: no shooting", g.me.shot_count == shots, "%d shots" % (g.me.shot_count - shots))
			stand(m.at(160, 163), b.eye())
			await wait(0.3)
			g.me.armor = 0.0
			g.me.hp = 1.0
			g.safe_until.clear()
			g.me.take_hit(500.0, b.global_position, 0, g.me.chest(), "fire")
			await wait(0.4)
			ok("you go down: the egg is all right, and somebody can fetch it", m.fin == "egg" and m.has_job("egg") and m._egg.global_position.distance_to(g.me.global_position) < 6.0, m.fin)
			await wait(1.4)
			await tap("up")
			await wait(0.5)
			ok("and it goes on from there", g.me.active() and m.fin == "egg" and b.downed, "%s %s" % [m.fin, b.mood])
	var hurt_ := 0.0
	stand(m.at(163, 161), b.eye())
	g.me.hp = g.me.max_hp
	for i in 60:
		await wait(0.1)
		hurt_ = maxf(hurt_, g.me.max_hp - g.me.hp)
	ok("she sees it and does nothing to you", hurt_ < 1.0 and float(b._want.get("bow", 0.0)) == 1.0, "%.0f" % hurt_)
	var gv: Dictionary = g.uses.filter(func(u): return str(u["id"]) == "give")[0]
	stand(gv["pos"], b.eye())
	await wait(0.4)
	ok("you can stand in front of her", lost(g.me) == "", lost(g.me))
	press("use", true)
	await wait(2.0)
	press("use", false)
	await wait(0.4)
	ok("hold E, and she has it back", m.step == 5 and m.filming() and m.fin == "given", "step %d %s" % [m.step, m.fin])
	await wait(0.6)
	await tap("up")
	await wait(0.6)
	ok("it's over and the numbers come", m.done and g.hud._end != null)
	ok("coins", int(m.coins[0][1]) > 0, str(m.coins))
