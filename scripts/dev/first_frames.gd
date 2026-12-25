extends SceneTree
## What you see in the first moments of a level: the first frames one by one.  -- --line-hands --line-level=N --looks=<folder>
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	var out: String = root.get_node("Settings").arg("looks")
	while current_scene == null:
		await process_frame
	var t0 := Time.get_ticks_msec()
	for i in 90:
		await RenderingServer.frame_post_draw
		if i < 8 or i in [12, 20, 40, 80]:
			root.get_texture().get_image().save_jpg("%s/f_%02d.jpg" % [out, i], 0.8)
			var g := current_scene
			print("FRAME %d %d ms view=%s cam=%s" % [i, Time.get_ticks_msec() - t0, str(g.view.visible) if g and g.get("view") else "-", str(g.cam.global_position) if g and g.get("cam") else "-"])
	root.get_node("Settings").quit_game()
