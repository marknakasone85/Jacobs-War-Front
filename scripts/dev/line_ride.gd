extends SceneTree
## Pictures of a level's ride in (needs a window): -s res://scripts/dev/line_ride.gd -- --line-hands --line-level=2 --looks=<folder>
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await process_frame
	var g: Node = current_scene
	var out: String = root.get_node("Settings").arg("looks")
	var i := 0
	while g.mission.step == 0 and i < 9:
		g.mission._ride_t = 1.0 + i * 2.8
		for k in 40:
			await process_frame
			g.mission.camera(0.016)
			g.mission._ride_t = 1.0 + i * 2.8
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/ride_%d.jpg" % [out, i], 0.9)
		i += 1
	root.get_node("Settings").quit_game()
