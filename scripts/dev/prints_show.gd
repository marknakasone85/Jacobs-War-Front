extends SceneTree
## Walks you a few metres, turns round and looks at your boot prints: -s res://scripts/dev/prints_show.gd -- --line-hands --profile=test
##   --line-level=N --looks=<folder> [--from=x,y --to=x,y]       (hidden window is fine)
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
	g.mission._skip_to(int(st.arg("line-step", "1")))
	for i in 20:
		await physics_frame
	g.mission.set_physics_process(false)
	g.mission.done = true
	for u in g.fighters.duplicate():
		if u != g.me:
			g.fighters.erase(u)
			u.queue_free()
	for c in g.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	g.set_process(false)
	g.playing = false
	g.view.visible = false
	var me: Node3D = g.me
	if st.has_arg("from"):
		var f: PackedFloat64Array = st.arg("from").split_floats(",")
		var p: Vector3 = g.mission.at(f[0], f[1])
		p.y = g.level.ground_at(p.x, p.z) + 0.1
		me.global_position = p
		me.velocity = Vector3.ZERO
	me.set_physics_process(false)
	var ok := func(p: Vector3) -> bool:
		for k in 8:
			var h: Dictionary = g.ground_under(p + Vector3(0, 0, -4.0).rotated(Vector3.UP, TAU * k / 8.0) + Vector3(0, 1.5, 0))
			if h.is_empty() or not g.prints.LOOK.has(h["surface"]):
				return false
		return true
	if not st.has_arg("from") and not ok.call(me.global_position):
		for c in g.level.covers:
			if ok.call(c["pos"]):
				me.global_position = c["pos"]
				break
	var from := me.global_position
	# the best way to go: where the ground takes a print
	var best := -1
	var to := from
	for k in 16:
		var w := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * k / 16.0)
		var got := 0
		for m in range(1, 13):
			var h: Dictionary = g.ground_under(from + w * (m * 0.75) + Vector3(0, 1.0, 0))
			if not h.is_empty() and g.prints.LOOK.has(h["surface"]) and absf(h["position"].y - from.y) < 0.25 * m:
				got += 1
		if got > best:
			best = got
			to = from + w * 9.0
	if st.has_arg("to"):
		var t: PackedFloat64Array = st.arg("to").split_floats(",")
		to = g.mission.at(t[0], t[1])
	var d := to - from
	d.y = 0.0
	var n := int(d.length() / 0.06)
	me.set_physics_process(false)
	for i in n:                            # walks by itself: the steps are made exactly as in the game
		me.velocity = d.normalized() * 3.6
		me.speed = 3.6
		me.move_and_slide()
		me._footsteps(1.0 / 60.0, true)
		g.cam.global_position = me.global_position + Vector3(0, 1.7, 0)
		g.clock += 1.0 / 60.0
		await physics_frame
	var at := me.global_position
	print("PRINTS laid %d, ground %s, walked %.1f m, at %s, water %.1f" % [g.prints.laid, me._surface, at.distance_to(from), at, g.water_at])
	me.visible = false
	for k in 2:
		g.cam.global_position = at + d.normalized() * (0.4 if k == 0 else 1.0) + Vector3(0, 1.25 if k == 0 else 1.7, 0)
		g.cam.look_at(at - d.normalized() * (1.6 if k == 0 else 4.5), Vector3.UP)
		g.cam.fov = 55
		for i in 20:
			await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/p_%s_%d.jpg" % [st.arg("looks"), g.level_info["id"], k], 0.92)
	root.get_node("Settings").quit_game()
