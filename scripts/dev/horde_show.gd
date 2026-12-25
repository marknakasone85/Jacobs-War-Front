extends SceneTree
## The army of hundreds and the air strike, on the harbour's hills: -s res://scripts/dev/horde_show.gd -- --line-hands --profile=test
##   [--looks=<folder>] [--each=100]
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var set_: Node = root.get_node("Settings")
	var out: String = set_.arg("looks")
	for i in 30:
		await physics_frame
	m._skip_to(4)
	m.set_physics_process(false)
	m.done = true
	g.playing = false
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var t0 := Time.get_ticks_msec()
	var h: Node3D = (load("res://scripts/line/horde.gd") as GDScript).new()
	g.add_child(h)
	var a: Vector3 = m.at(131, 78)
	var ways := [[m.at(131, 52), a, m.at(131, 118)], [m.at(200, 122), m.at(160, 122), m.at(136, 122)], [m.at(60, 122), m.at(100, 122), m.at(126, 122)]]
	h.setup(g, ways, int(set_.arg("each", "100")))
	print("HORDE made in %d ms: %d soldiers, %d trucks, %d triangles each" % [Time.get_ticks_msec() - t0, h.left(), h.trucks.size(), h._poses[0][0].surface_get_array_index_len(0) / 3])
	g.set_process(false)
	var cam: Camera3D = g.cam
	cam.global_position = m.at(133, 124) + Vector3(0, 9, 0)
	cam.look_at(m.at(131, 84) + Vector3(0, 1, 0), Vector3.UP)
	cam.fov = 60
	if g.view:
		g.view.visible = false
	for i in 60 * 9:
		await physics_frame
	var snap := func(n: String) -> void:
		if out != "":
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9)
	snap.call("horde_1")
	var before: int = h.left()
	var s: Node3D = (load("res://scripts/line/airstrike.gd") as GDScript).new()
	g.add_child(s)
	var sum := [0]
	s.run(g, m.at(131, 58), m.at(131, 112), 10, func(p: Vector3, r: float) -> void: sum[0] += h.fall(p, r))
	for k in 12:
		for i in 30:
			await physics_frame
		snap.call("horde_s%02d" % k)
	print("%s the strike takes them: %d of %d, now %d left" % ["PASS" if sum[0] > 20 else "FAIL", sum[0], before, h.left()])
	root.get_node("Settings").quit_game()
