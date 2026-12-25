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
	if p.y < g.too_deep or p.y < m.level.ground_at(p.x, p.z) - 0.6:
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
