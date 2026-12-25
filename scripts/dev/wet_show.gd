extends SceneTree
## Dry, damp and pouring, in the harbour: -s res://scripts/dev/wet_show.gd -- --line-hands --profile=test --looks=<folder> [--at=x,y,h,tox,toy,toh]
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var st: Node = root.get_node("Settings")
	var out: String = st.arg("looks")
	for i in 30:
		await physics_frame
	m._skip_to(4 if int(g.level_info["n"]) == 1 else 1)
	m.set_physics_process(false)
	m.done = true
	g.playing = false
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	g.set_process(false)
	g.view.visible = false
	var a: PackedFloat64Array = st.arg("at", "118,108,1.5,140,128,1.0").split_floats(",")
	g.cam.global_position = m.at(a[0], a[1]) + Vector3(0, a[2], 0)
	g.cam.look_at(m.at(a[3], a[4]) + Vector3(0, a[5], 0), Vector3.UP)
	g.cam.fov = 66
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var env: Environment = root.find_world_3d().environment
	if env == null:
		for n in g.find_children("*", "WorldEnvironment", true, false):
			env = (n as WorldEnvironment).environment
	for w in [["dry", 0.0, 0.0], ["damp_plain", 0.34, 0.0], ["damp_half", 0.34, 0.0], ["damp_full", 0.34, 0.0], ["pour_plain", 1.0, 1.0], ["pour_half", 1.0, 1.0]]:
		g.weather._wet = w[1]
		if w[2] > 0.0:
			g.weather.start("rain", 0.8, Vector3(3, 0, 1))
			g.weather.set_process(true)
		else:
			g.weather._soak(w[2])
		env.ssr_enabled = str(w[0]).ends_with("half") or str(w[0]).ends_with("full")
		if RenderingServer.has_method("environment_set_ssr_half_size"):
			RenderingServer.call("environment_set_ssr_half_size", str(w[0]).ends_with("half"))
		env.ssr_max_steps = 32 if str(w[0]).ends_with("half") else 56
		var t0 := Time.get_ticks_usec()
		var n := 0
		while Time.get_ticks_usec() - t0 < 4e6:
			await process_frame
			n += 1
		print("WET %s %.1f frames a second" % [w[0], n / 4.0])
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/wet_%s.jpg" % [out, w[0]], 0.92)
	root.get_node("Settings").quit_game()
