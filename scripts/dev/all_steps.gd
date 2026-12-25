extends SceneTree
## Every step of one level, a few seconds each: does it start, is every place it names there, does anything complain?
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/all_steps.gd -- --line-hands --profile=test --line-level=N --no-fx [--secs=4]
## Prints STEPS lines; the exit code is the number of problems. Not a mission: nobody plays, every step is only started.
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var n := int(g.level_info["n"])
	var bad := 0
	# every place the mission's code asks for by name
	var src := FileAccess.get_file_as_string((m.get_script() as Script).resource_path)
	var re := RegEx.new()
	re.compile("_spot\\(\"([a-z0-9_]+)\"\\)|level\\.spots\\.get\\(\"([a-z0-9_]+)\"")
	var named := {}
	for h in re.search_all(src):
		var k: String = h.get_string(1) if h.get_string(1) != "" else h.get_string(2)
		named[k] = h.get_string(1) != ""
	for k in named:
		var s = g.level.spots.get(k, null)
		if named[k] and not s is Vector3:
			bad += 1
			print("STEPS level %d: no place \"%s\"" % [n, k])
	re.compile("_guards\\(\"([a-z0-9_]+)\"|_from\\(\"([a-z0-9_]+)\"\\)|_houses\\(\"([a-z0-9_]+)\"|_truck\\(\"([a-z0-9_]+)\"")
	for h in re.search_all(src):
		for q in [[1, "guards"], [2, "waves"], [3, "groups"], [4, "trucks"]]:
			var k: String = h.get_string(q[0])
			if k != "" and not (m.plan.get(q[1], {}) as Dictionary).has(k) and not g.level.spots.has(k):
				bad += 1
				print("STEPS level %d: the plan's \"%s\" has no \"%s\"" % [n, q[1], k])
	for i in 30:
		await physics_frame
	var steps := 0
	for s in range(1, 9):
		if m.step >= s:
			continue
		m._skip_to(s)
		if m.step != s:
			break
		steps = s
		g.me.max_hp = 99999.0
		g.me.hp = 99999.0
		var t := title(m)
		for i in int(60.0 * float(root.get_node("Settings").arg("secs", "4"))):
			await physics_frame
			if m.done or m.step > s:
				break
		print("STEPS level %d step %d: \"%s\", %d enemies, goal %s" % [n, s, t, g.foes().size(), "none" if m.aim == Vector3.INF else "%.0f m away" % g.me.global_position.distance_to(m.aim)])
		if m.done:
			break
	print("STEPS level %d: %d steps, %d problems" % [n, steps, bad])
	root.get_node("Settings").quit_game(mini(bad, 99))


func title(m: Node) -> String:
	return str(m.title)
