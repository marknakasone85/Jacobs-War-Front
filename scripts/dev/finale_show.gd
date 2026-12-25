extends SceneTree
## The last scene (finale.gd) by itself, with pictures:  -s res://scripts/dev/finale_show.gd -- --line-hands --line-level=13 --profile=test
##   [--looks=<folder>]        and without a folder: does it run to its end, and is everything back where it was?
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	var set_: Node = root.get_node("Settings")
	var out: String = set_.arg("looks", "")
	for i in 30:
		await physics_frame
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	m._skip_to(6)
	for i in 20:
		await physics_frame
	m.set_physics_process(false)
	if g.level.has_method("dawn"):
		g.level.dawn(1.0, 0.05)
	for i in 40:
		await physics_frame
	var p: Vector3 = g.level.spots["pickup"]
	m._bird = m.carrier("heli", p + Vector3(0, 0.9, 0))
	g.playing = false
	var hidden := 0
	for u in g.fighters:
		hidden += 1 if u.visible else 0
	var f: Node3D = (load("res://scripts/line/finale.gd") as GDScript).new()
	g.add_child(f)
	m.farewell = f
	var over := [false]
	f.finished.connect(func() -> void: over[0] = true)
	f.play(g, "", "")
	var f_sun: Vector3 = f._sun
	var f_front: Vector3 = f._front
	var at := [[0, 2.0], [0, 6.6], [1, 0.8], [1, 2.2], [2, 1.2], [2, 3.7], [2, 6.0], [3, 3.0], [3, 5.2], [4, 2.5]]
	var n := 0
	var spent := 0.0                     # game time, so that a busy computer can't fail it
	while not over[0] and spent < 60.0:
		await process_frame
		spent += root.get_process_delta_time()
		if out != "" and n < at.size() and is_instance_valid(f) and f._cut == at[n][0] and f._t >= at[n][1]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/end_%02d.jpg" % [out, n], 0.9)
			n += 1
	m.farewell = null
	var back := 0
	for u in g.fighters:
		back += 1 if u.visible else 0
	print("SUN %s front %s" % [f_sun, f_front])
	print("%s the last scene ends by itself" % ("PASS" if over[0] else "FAIL"))
	print("%s everybody is back (%d of %d)" % ["PASS" if back == hidden else "FAIL", back, hidden])
	print("%s the helicopter is back" % ("PASS" if m._bird.global_position.distance_to(p + Vector3(0, 0.9, 0)) < 1.0 else "FAIL"))
	# and then the wall: this level, the whole campaign, everybody's names, the numbers
	m.done = true
	g.hud.show_end()
	await process_frame
	var wall: Node = null
	for c in g.hud.get_children():
		if c.has_method("play_all"):
			wall = c
	print("%s the wall comes" % ("PASS" if wall else "FAIL"))
	wall._t = 7.0
	await _pic(out, "wall_a", 0.6)
	wall.skip()
	await create_timer(0.3).timeout
	print("%s then the whole campaign, from the first place" % ("PASS" if wall._all and wall._n == 1 and wall.credits.size() > 30 else "FAIL"))
	await _pic(out, "wall_b", 3.0)
	for i in 12:
		wall.skip()
	print("%s twelve presses of Space bring you to the last place" % ("PASS" if wall._n == 13 and not wall._done else "FAIL"))
	for q in [["wall_c", 8.0], ["wall_d", 16.0], ["wall_e", 26.0], ["wall_f", 40.0]]:
		wall._t = q[1]
		await _pic(out, q[0], 0.4)
	var end := 0.0
	while is_instance_valid(wall) and not wall._done and end < 90.0:
		wall._t += 0.5
		end += 0.5
		await process_frame
	print("%s the names end by themselves (%.0f s)" % ["PASS" if end < 80.0 else "FAIL", 40.0 + end])
	await create_timer(0.5).timeout
	print("%s and the numbers come" % ("PASS" if g.hud._end != null else "FAIL"))
	await _pic(out, "wall_g", 0.4)
	root.get_node("Settings").quit_game()


func _pic(out: String, name: String, secs: float) -> void:
	await create_timer(secs).timeout
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.9)
