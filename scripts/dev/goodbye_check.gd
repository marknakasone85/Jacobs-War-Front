extends SceneTree
## Does the goodbye at the end of a level run through by itself, and does the end screen come? (Level 1 stood still for ever, 2026-12-25.)
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/goodbye_check.gd -- --line-hands --farewell --profile=test --line-level=N --no-fx
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var n := int(g.level_info["n"])
	for i in 20:
		await physics_frame
	for s in [2, 5, 6]:                    # the animal joins somewhere on the way
		if m.goodbye() == "" and s > m.step:
			m._skip_to(s)
			for i in 10:
				await physics_frame
	if m.goodbye() == "":
		print("GOODBYE level %d: FAIL no animal" % n)
		root.get_node("Settings").quit_game(1)
		return
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var cuts := {}
	m._finish()
	var t := 0.0
	while t < 60.0 and (m.farewell != null or t < 0.5):
		if is_instance_valid(m.farewell):
			cuts[m.farewell._cut] = true
		await process_frame
		t += 1.0 / 60.0
	for i in 60:
		await process_frame
	var ok: bool = m.farewell == null and cuts.size() >= 4 and t < 26.0
	print("GOODBYE level %d: %s with the %s, %d pictures, over after %.1f s" % [n, "PASS" if ok else "FAIL", m.goodbye(), cuts.size(), t])
	root.get_node("Settings").quit_game(0 if ok else 1)
