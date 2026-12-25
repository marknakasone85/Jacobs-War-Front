extends SceneTree
## The fuel drums and their warning sign, near and far: -s res://scripts/dev/drum_show.gd -- --line-hands --profile=test --looks=<folder>
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var out: String = root.get_node("Settings").arg("looks")
	for i in 30:
		await physics_frame
	m._skip_to(4)
	m.set_physics_process(false)
	g.playing = false
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	g.me.global_position = m.at(131, 112) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = -0.12
	for p in [[130.2, 115.2], [131.6, 115.6], [132.6, 118.5], [129.0, 122.0], [133.0, 128.0], [130.0, 136.0]]:
		g.shots.add_drum(m.at(p[0], p[1]))
	for i in 40:
		await physics_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(out + "/drums.jpg", 0.93)
	root.get_node("Settings").quit_game()
