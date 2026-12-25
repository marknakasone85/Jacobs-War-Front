extends SceneTree
## Looks at the posters, stains, leaves and tyre marks a level got: -s res://scripts/dev/details_show.gd -- --line-hands --profile=test
##   --line-level=N --looks=<folder> [--n=8]      one picture of each kind first, then others (hidden window is fine)
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var st: Node = root.get_node("Settings")
	var out: String = st.arg("looks")
	var want := int(st.arg("n", "8"))
	for i in 90:
		await physics_frame
	g.mission.set_physics_process(false)
	g.mission.done = true
	g.playing = false
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	g.set_process(false)
	g.view.visible = false
	for c in g.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var by := {}
	for d in g.details.get_children():
		if d is Decal:
			for k in g.details._tex:
				if g.details._tex[k] == d.texture_albedo:
					if not by.has(k):
						by[k] = []
					by[k].append(d)
	for k in by:
		print("DETAIL %s x%d" % [k, by[k].size()])
	var shots := []
	var round := 0
	while shots.size() < want and round < 6:
		for k in by:
			if round < by[k].size() and shots.size() < want:
				shots.append([k, by[k][round]])
		round += 1
	var i := 0
	for s in shots:
		var d: Decal = s[1]
		var n: Vector3 = d.global_transform.basis.y.normalized()
		var p := d.global_position
		if absf(n.y) > 0.8:
			g.cam.global_position = p + Vector3(2.6, 1.7, 2.6)
		else:
			g.cam.global_position = p + n * 3.2 + n.cross(Vector3.UP) * 1.3 + Vector3(0, 0.1, 0)
		g.cam.look_at(p, Vector3.UP)
		g.cam.fov = 60
		for f in 12:
			await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/d%02d_%s.jpg" % [out, i, s[0]], 0.9)
		i += 1
	root.get_node("Settings").quit_game()
