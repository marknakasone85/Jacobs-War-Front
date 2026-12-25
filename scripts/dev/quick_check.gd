extends SceneTree
## Where a quick battle puts its bases and flags on a map:  -s res://scripts/dev/quick_check.gd -- --line-hands --line-level=N --line-mode=flags --profile=test
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	for i in 20:
		await physics_frame
	var bad := 0
	var say := func(good: bool, what: String) -> void:
		print("%s %s" % ["PASS" if good else "FAIL", what])
		bad += 0 if good else 1
	var plan_of := func(p: Vector3) -> String: return str(g.plan_of(p).round())
	print("QUICK level %d: %d places in the open, we start at %s, they come from %s" % [int(g.level_info["n"]), m._cands.size(), plan_of.call(m._ours), plan_of.call(m._theirs)])
	say.call(m._cands.size() >= 12, "enough room (%d)" % m._cands.size())
	var w: float = m._way_long(m._ours, m._theirs)
	say.call(w > 60.0, "a way from us to them: %.0f m" % w)
	say.call(m.flags.size() >= 3, "%d flags" % m.flags.size())
	for i in m.flags.size():
		var f: Dictionary = m.flags[i]
		var a: float = m._way_long(m._ours, f["pos"])
		var b: float = m._way_long(m._theirs, f["pos"])
		var near := 1e9
		for q in m.flags:
			if q != f:
				near = minf(near, (q["pos"] as Vector3).distance_to(f["pos"]))
		say.call(a > 0.0 and b > 0.0 and near > 20.0, "%s at %s, %s: %.0f m from us, %.0f m from them, the next flag %.0f m" % [m.LETTERS[i], plan_of.call(f["pos"]), f["name"], a, b, near])
	var gate: Vector3 = m._gate()
	say.call(gate.distance_to(g.me.global_position) >= 50.0, "they come from %.0f m away" % gate.distance_to(g.me.global_position))
	print("QUICKCHECK level %d: %d failed" % [int(g.level_info["n"]), bad])
	root.get_node("Settings").quit_game(bad)
