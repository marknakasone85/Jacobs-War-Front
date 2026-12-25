extends SceneTree
## The same view, twice: for comparing two versions of the settings. -- --line-hands --line-level=N --line-step=K --view=<one of the plan's
## views> --out=<file.png> --profile=test      (needs a window, hidden is fine; --maximized for the real size)
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var st: Node = root.get_node("Settings")
	create_timer(100.0, true, false, true).timeout.connect(func() -> void: st.quit_game())
	for i in 30:
		await physics_frame
	m.set_physics_process(false)
	m.done = true
	g.playing = false
	for u in g.fighters:
		u.set_physics_process(false)
		u.visible = false
	var c := Camera3D.new()
	c.far = 4000.0
	g.add_child(c)
	var v: Array = m.plan.get("views", {}).get(st.arg("view"), [])
	if v.is_empty():
		c.global_transform = g.cam.global_transform
		c.fov = 75.0
	else:
		var eye: Vector3 = m.at(v[0], v[1]) + Vector3(0, float(v[2]), 0) if not v.has("abs") else Vector3(m.at(v[0], v[1]).x, float(v[2]), m.at(v[0], v[1]).z)
		c.look_at_from_position(eye, Vector3(m.at(v[3], v[4]).x, float(v[5]), m.at(v[3], v[4]).z), Vector3.UP)
		c.fov = float(v[6])
	c.current = true
	g.view.visible = false
	g.set_process(false)
	await create_timer(3.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(st.arg("out"))
	print("SAME scale %.2f msaa %d size %s" % [root.scaling_3d_scale, root.msaa_3d, str(root.size)])
	st.quit_game()
