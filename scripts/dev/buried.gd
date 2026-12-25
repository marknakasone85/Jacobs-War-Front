extends SceneTree
## Level 3's last run: stand still until the avalanche has you, then try to run. -s ... -- --line-hands --profile=test --line-level=3
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	for i in 30:
		await physics_frame
	m._skip_to(8)
	g.playing = true
	var me: Node = g.me
	var bad := 0
	for round in 3:
		var from: Vector3 = me.global_position
		var t := 0
		var slide: Node = m._snow_slide
		while m._snow_slide == slide and t < 60 * 40:
			t += 1
			await physics_frame
		print("BURIED round %d after %.1f s at %s, now %s (check %s) floor %s riding %s physics %s" % [round, t / 60.0, str(from.snappedf(0.1)), str(me.global_position.snappedf(0.1)), str(m._check.snappedf(0.1)), str(me.is_on_floor()), str(me.riding), str(me.is_physics_processing())])
		for i in 30:
			await physics_frame
		var s: Vector3 = me.global_position
		var best := 0.0
		for k in 8:
			g._yaw = TAU * k / 8.0
			Input.action_press("forward")
			for i in 40:
				await physics_frame
			Input.action_release("forward")
			best = maxf(best, me.global_position.distance_to(s))
		print("%s you can walk again: %.1f m (inside something: %s)" % ["PASS" if best > 2.0 else "FAIL", best, str(me.test_move(me.global_transform, Vector3(0, 0.01, 0)))])
		bad += 0 if best > 2.0 else 1
	root.get_node("Settings").quit_game(bad)
