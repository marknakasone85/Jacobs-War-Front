extends SceneTree
## Pictures of the goodbye scenes, four for each animal: -s res://scripts/dev/farewell_show.gd -- --line-hands --profile=test
##   --looks=<folder> [--kinds=donkey,gorilla] [--line-level=N]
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
	m._skip_to(1 if set_.arg("line-level", "1") != "1" else 4)
	m.set_physics_process(false)
	g.playing = false
	m.done = true                      # (the game's own display is off then)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var kinds: PackedStringArray = set_.arg("kinds", "donkey,pigeon,saint_bernard,giant_rat,gorilla,camel,sloth,llama,kangaroo,elephant,snow_monkey,polar_bear").split(",")
	for k in kinds:
		var f: Node3D = (load("res://scripts/line/farewell.gd") as GDScript).new()
		g.add_child(f)
		m.farewell = f
		g.set_process(false)
		f.play(g, k, k)
		for c in 4:
			var long: float = f.CUTS[c]
			for i in int((long * (0.62 if c < 3 else 0.55)) * 30.0):
				f.camera(1.0 / 30.0)
			await process_frame
			await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/bye_%s_%d.jpg" % [out, k, c], 0.9)
			if c < 3:
				f._next()
		f._end()
		m.farewell = null
		g.set_process(true)
		await process_frame
		print("SHOWN %s" % k)
	root.get_node("Settings").quit_game()
