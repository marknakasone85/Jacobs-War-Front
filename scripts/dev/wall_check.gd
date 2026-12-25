extends SceneTree
## Can somebody get through a wall, under the ground, or into a place with no way out? Children don't walk along paths: they
## run into corners, jump at windows and squeeze behind crates. This does the same with real soldiers and the real controls:
## many of them start all over the map (every room and roof, windows, streets), run, jump and lean against things for some
## seconds, and then have to be able to get back to the start.
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/wall_check.gd -- --line-hands --profile=test --no-fx
##       --line-level=N [--part=1/4] [--starts=240] [--secs=9]
## Part 1 also drops people into deep water all over the map (DROWNED = they don't get out).
## Prints THROUGH (a wall between two moments), BELOW (under the ground), INSIDE (stuck in something solid) and TRAPPED (no
## way back) with the plan's coordinates. WALLS n problems. Run the parts side by side.

const RUNNERS := 24
const SOLID := 1 | 256
const TALL := 1.0                  # height of the ray that must not cross a wall
var g: Node
var m: Node
var rng := RandomNumberGenerator.new()
var bad := {}
var extra := 0


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func arg(n: String, d: String) -> String:
	return root.get_node("Settings").arg(n, d)


func note(kind: String, p: Vector3, more := "") -> void:
	var q: Vector2 = g.plan_of(p)
	var key := "%s %d,%d,%d" % [kind, roundi(q.x / 2.0), roundi(q.y / 2.0), roundi(p.y / 2.0)]          # the same spot counts once
	if bad.has(key):
		return
	bad[key] = true
	print("%s plan %.1f, %.1f height %.1f  %s  %s" % [kind, q.x, q.y, p.y, g.level.place_name(p), more])


func ray(a: Vector3, b: Vector3, mask := SOLID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask | extra)
	q.hit_from_inside = false
	q.hit_back_faces = true
	return g.get_world_3d().direct_space_state.intersect_ray(q)


## Something solid all round the middle of the body? (A small ball at the chest touches the inside of a wall.)
func inside(p: Vector3) -> bool:
	var s := SphereShape3D.new()
	s.radius = 0.12
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	return not g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## --selftest: a pen nobody can climb out of, a wall with nothing solid in it, and a hole in the ground. All three must be found.
func _faults(home: Vector3) -> Array:
	var spots := []
	for i in 400:
		var p: Vector3 = NavigationServer3D.map_get_random_point(g.level.get("_map"), 1, true)
		if ray(p + Vector3(0, 0.5, 0), p + Vector3(0, 30, 0)).is_empty() and way(p, home) and spots.all(func(q): return q.distance_to(p) > 12.0) and p.distance_to(home) > 8.0:
			spots.append(p)
		if spots.size() == 2:
			break
	for k in 4:                           # the pen
		var b := StaticBody3D.new()
		b.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(5.0, 3.0, 0.3)
		cs.shape = bs
		b.add_child(cs)
		g.add_child(b)
		b.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * k), spots[0] + Vector3(0, 1.5, 0) + Basis(Vector3.UP, PI * 0.5 * k) * Vector3(0, 0, 2.2))
	for k in 4:                           # walls a body goes through but the ray sees (layer 1 for the ray; the runners don't collide with bit 1024)
		var b2 := StaticBody3D.new()
		b2.collision_layer = 1024
		var cs2 := CollisionShape3D.new()
		var bs2 := BoxShape3D.new()
		bs2.size = Vector3(5.0, 3.0, 0.3)
		cs2.shape = bs2
		b2.add_child(cs2)
		g.add_child(b2)
		b2.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * k), spots[1] + Vector3(0, 1.5, 0) + Basis(Vector3.UP, PI * 0.5 * k) * Vector3(0, 0, 2.2))
	extra = 1024
	print("SELFTEST a pen at %s, a ghost wall at %s: expect TRAPPED and THROUGH" % [str(g.plan_of(spots[0]).snappedf(0.1)), str(g.plan_of(spots[1]).snappedf(0.1))])
	return [spots[0], spots[0], spots[1], spots[1]]


## Can you walk from here to there?
func way(from: Vector3, to: Vector3) -> bool:
	var p: PackedVector3Array = g.level.path(from, to)
	return not p.is_empty() and p[0].distance_to(from) < 1.7 and p[-1].distance_to(to) < 2.0


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	for i in 20:
		await physics_frame
	m._skip_to(1)
	await physics_frame
	m.set_physics_process(false)
	g.playing = false
	for u in g.fighters.duplicate():
		if u != g.me:
			g.fighters.erase(u)
			u.queue_free()
	if g.me.riding:
		g.me.riding = null
	g.me.set_physics_process(false)
	var level: Node = g.level
	var home: Vector3 = level.near(m._check)
	g.me.global_position = home + Vector3(0, 0.2, 0)
	var part := arg("part", "1/1").split("/")
	rng.seed = 100 + int(part[0])
	# where they start: windows and roofs (posts), behind things (covers), and anywhere on the walking map
	var starts: Array = []
	for p in level.posts:
		starts.append(p["pos"])
	for c in level.covers:
		if rng.randf() < 0.25:
			starts.append(c["pos"])
	for i in 700:
		starts.append(NavigationServer3D.map_get_random_point(level.get("_map"), 1, true))
	seed(7)
	starts.shuffle()
	var mine := []
	for i in starts.size():
		if i % int(part[1]) == int(part[0]) - 1:
			mine.append(starts[i])
	mine.resize(mini(mine.size(), int(arg("starts", "240"))))
	if root.get_node("Settings").has_arg("selftest"):
		mine = _faults(home)
	var secs := float(arg("secs", "9"))
	var runners := []
	for i in RUNNERS:
		var f: Node = g.add_fighter(1, "rifleman", "Runner %d" % i, home + Vector3(0, 0.2, 0), 0.0)
		f.collision_layer = 0
		f.collision_mask = f.collision_mask & ~4
		g.fighters.erase(f)
		f.model.visible = false
		runners.append(f)
	if int(part[0]) == 1:
		await _swim(runners, home)
	var tried := 0
	var walked := 0.0
	while tried < mine.size():
		var now := []
		for f in runners:
			if tried >= mine.size():
				break
			var p: Vector3 = mine[tried]
			tried += 1
			if not way(p, home):               # nobody can walk there: not a place somebody starts from
				continue
			f.global_position = p + Vector3(0, 0.15, 0)
			f.velocity = Vector3.ZERO
			f._fall = 0.0
			f.hp = 1e9
			now.append({"f": f, "from": p, "last": p + Vector3(0, TALL, 0), "t": 0.0, "yaw": rng.randf() * TAU, "dir": Vector2(0, 1), "still": 0.0})
		for step in int(secs * 60.0):
			for r in now:
				var f: Node = r["f"]
				r["t"] = float(r["t"]) - 1.0 / 60.0
				if float(r["t"]) <= 0.0:                # another idea: straight on, along the wall, back, a jump
					r["t"] = rng.randf_range(0.25, 1.5)
					r["yaw"] = float(r["yaw"]) + rng.randf_range(-1.9, 1.9)
					r["dir"] = [Vector2(0, 1), Vector2(0, 1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)][rng.randi() % 4]
					r["jump"] = rng.randf() < 0.55
					r["low"] = rng.randf() < 0.12
				f.ctl["yaw"] = r["yaw"]
				f.ctl["move"] = r["dir"]
				f.ctl["sprint"] = r["dir"].x == 0.0
				f.ctl["jump"] = r["jump"] and step % 9 == 0
				f.ctl["crouch"] = r["low"]
				f.ctl["fire"] = false
			await physics_frame
			for r in now:
				var f: Node = r["f"]
				f.hp = 1e9
				var p: Vector3 = f.global_position + Vector3(0, minf(TALL, f._cap.height * 0.6), 0)
				var a: Vector3 = r["last"]
				var d := p - a
				if d.length() > 0.02:
					walked += d.length()
					if d.length() < 1.0:
						var h := ray(a, p)
						if not h.is_empty():
							note("THROUGH", h["position"], "from %s" % str(g.plan_of(r["from"]).snappedf(0.1)))
					r["last"] = p
				if f.global_position.y < level.ground_at(f.global_position.x, f.global_position.z) - 1.2 and ray(p, p + Vector3(0, 40, 0), 1).is_empty() == false and ray(p, p - Vector3(0, 6, 0), 1).is_empty():
					note("BELOW", f.global_position, "from %s" % str(g.plan_of(r["from"]).snappedf(0.1)))
					f.global_position = home + Vector3(0, 0.2, 0)
					r["last"] = f.global_position + Vector3(0, TALL, 0)
		# and back: from where they are now, is there a way home?
		for r in now:
			var f: Node = r["f"]
			f.ctl["move"] = Vector2.ZERO
			f.ctl["jump"] = false
			f.ctl["crouch"] = false
		for i in 45:
			await physics_frame
		var lost := []
		for r in now:
			var f: Node = r["f"]
			if inside(f.global_position):
				note("INSIDE", f.global_position, "from %s" % str(g.plan_of(r["from"]).snappedf(0.1)))
			r["at"] = f.global_position
			lost.append(r)
		# really walk the first metres home; whoever can't tries to jump off whatever it is, eight ways, and then again
		lost = await _walk_home(lost, home, 4.0)
		for k in 8:
			if lost.is_empty():
				break
			for i in 80:
				for r in lost:
					var f: Node = r["f"]
					f.ctl["yaw"] = TAU * k / 8.0
					f.ctl["move"] = Vector2(0, 1)
					f.ctl["sprint"] = true
					f.ctl["jump"] = i % 30 == 12
				await physics_frame
			lost = await _walk_home(lost, home, 3.0)
		for r in lost:
			note("TRAPPED", r["at"], "now %s, from %s" % [str(g.plan_of(r["f"].global_position).snappedf(0.1)), str(g.plan_of(r["from"]).snappedf(0.1))])
	print("WALLS %d problems, part %s, %d starts, %.0f m run" % [bad.size(), arg("part", "1/1"), tried, walked])
	root.get_node("Settings").quit_game(mini(bad.size(), 100))


## Whoever falls into deep water, anywhere on the map, is back on dry land a moment later, and can walk home.
func _swim(runners: Array, home: Vector3) -> void:
	if not g.level._has_water():
		return
	var w := float(g.level_plan.get("water", 0.0))
	var size: Array = g.level_plan.get("size", [260, 232])
	var deep := []
	for x in range(3, int(size[0]) - 2, 5):
		for y in range(3, int(size[1]) - 2, 5):
			var q: Vector3 = m.at(x, y)
			if g.level.ground_at(q.x, q.z) < w - 2.0 and ray(Vector3(q.x, w + 30.0, q.z), Vector3(q.x, w - 1.0, q.z), 1).is_empty():
				deep.append(Vector3(q.x, w + 0.5, q.z))
	deep.shuffle()
	deep = deep.slice(0, 144)
	var i := 0
	while i < deep.size():
		var now := []
		for f in runners:
			if i < deep.size():
				f.global_position = deep[i]
				f.velocity = Vector3.ZERO
				f._fall = 0.0
				now.append([f, deep[i]])
				i += 1
		for k in 130:
			for r in now:
				r[0].hp = 1e9
				r[0].ctl["move"] = Vector2.ZERO
				r[0].ctl["jump"] = false
			await physics_frame
		for r in now:
			if r[0].global_position.y < w - 1.75 or not way(r[0].global_position, home):
				note("DROWNED", r[1], "now %s at height %.1f" % [str(g.plan_of(r[0].global_position).snappedf(0.1)), r[0].global_position.y])
	print("SWIM %d places in deep water tried" % deep.size())


## Everybody here walks along the way home, jumping when something stops them. Returns those who didn't get anywhere.
func _walk_home(who: Array, home: Vector3, secs: float) -> Array:
	var left := []
	for r in who:
		var f: Node = r["f"]
		f.hp = 1e9
		r["path"] = g.level.path(f.global_position, home) if way(f.global_position, home) else PackedVector3Array()
		r["pi"] = 1
		r["start"] = f.global_position
		r["ok"] = false
		if r["path"].is_empty():
			f.ctl["move"] = Vector2.ZERO
			left.append(r)
	for i in int(secs * 60.0):
		for r in who:
			var path: PackedVector3Array = r["path"]
			if path.is_empty():
				continue
			var f: Node = r["f"]
			f.hp = 1e9
			var pi := int(r["pi"])
			while pi < path.size() and Vector2(path[pi].x - f.global_position.x, path[pi].z - f.global_position.z).length() < 0.45:
				pi += 1
			r["pi"] = pi
			if pi >= path.size() or f.global_position.distance_to(r["start"]) > 5.5:
				r["ok"] = true
				f.ctl["move"] = Vector2.ZERO
				continue
			f.ctl["yaw"] = atan2(f.global_position.x - path[pi].x, f.global_position.z - path[pi].z)
			f.ctl["move"] = Vector2(0, 1)
			f.ctl["sprint"] = false
			f.ctl["crouch"] = false
			f.ctl["jump"] = i % 50 == 40 and f.speed < 0.8
		await physics_frame
	for r in who:
		var f: Node = r["f"]
		f.ctl["move"] = Vector2.ZERO
		f.ctl["jump"] = false
		if not r["path"].is_empty() and not r["ok"]:
			left.append(r)
	return left
