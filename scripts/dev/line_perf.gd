extends SceneTree
## How fast a level is where it's hardest: -s res://scripts/dev/line_perf.gd -- --line-hands --profile=test --line-level=N --line-step=K
##   [--quality=2] [--secs=12]      Needs a window (hidden is fine) and a quiet Mac. Prints what each part of a frame costs.
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var set_: Node = root.get_node("Settings")
	var secs := float(set_.arg("secs", "12"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await create_timer(6.0).timeout
	var n := 0
	var cpu := 0.0
	var gpu := 0.0
	var ph := 0.0
	var pr := 0.0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await process_frame          # (the hidden window draws by itself: no force_draw here, or everything is drawn twice)
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		n += 1
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var foes: int = g.foes().size()
	print("PERF level %d step %d: %.1f frames a second (worst %.0f ms) | drawing: cpu %.1f ms gpu %.1f ms | physics step %.1f ms | process %.1f ms | %d draws, %.2f million triangles | %d enemies | window %s scale %.2f" % [int(g.level_info["n"]), g.mission.step, n / secs, worst,
		cpu / n, gpu / n, ph / n, pr / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, foes, str(root.size), root.scaling_3d_scale])
	var out: String = set_.arg("looks")
	if out != "":
		g.set_process(false)          # hold still, let the picture settle
		for i in 40:
			await process_frame
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out)
	root.get_node("Settings").quit_game()
