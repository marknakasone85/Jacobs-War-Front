extends SceneTree
## A few pictures one after another of anything that should move: -s res://scripts/dev/wind_show.gd -- --line-hands --profile=test --line-level=N
##   --looks=<folder> --at=x,y,h,tox,toy,toh [--n=6] [--gap=0.3]    and it says how much of the picture changed (hidden window is fine)
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var st: Node = root.get_node("Settings")
	for i in 60:
		await physics_frame
	g.mission.set_physics_process(false)
	g.mission.done = true
	g.playing = false
	g.set_process(false)
	g.view.visible = false
	for c in g.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for u in g.fighters.duplicate():
		u.visible = false
	var a: PackedFloat64Array = st.arg("at").split_floats(",")
	g.cam.global_position = Vector3(g.mission.at(a[0], a[1]).x, a[2], g.mission.at(a[0], a[1]).z)
	g.cam.look_at(Vector3(g.mission.at(a[3], a[4]).x, a[5], g.mission.at(a[3], a[4]).z), Vector3.UP)
	g.cam.fov = float(st.arg("fov", "50"))
	for i in 30:
		await process_frame
	var last: Image = null
	for i in int(st.arg("n", "6")):
		await create_timer(float(st.arg("gap", "0.3"))).timeout
		RenderingServer.force_draw(false)
		var im := root.get_texture().get_image()
		if last:
			var n := 0
			for y in range(0, im.get_height(), 6):
				for x in range(0, im.get_width(), 6):
					var p := im.get_pixel(x, y)
					var q := last.get_pixel(x, y)
					if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.05:
						n += 1
			print("MOVED %.1f%%" % (100.0 * n / (im.get_height() / 6.0 * im.get_width() / 6.0)))
		last = im
		im.save_jpg("%s/w%d.jpg" % [st.arg("looks"), i], 0.92)
	root.get_node("Settings").quit_game()
