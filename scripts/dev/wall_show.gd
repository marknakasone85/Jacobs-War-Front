extends SceneTree
## Pictures of the wall map (needs a window): -s res://scripts/dev/wall_show.gd -- --out=<folder>
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var w: Control = (load("res://scripts/line/wall_map.gd") as GDScript).new()
	root.add_child(w)
	w.credits = ["# HOLD THE LINE", "Smokey 211", "Death Stalker 55"]
	await process_frame
	for s in [[1, 3.9, false], [1, 7.2, false], [3, 7.4, false], [10, 10.5, false], [12, 7.4, true], [12, 14.0, true]]:
		if s[2]:
			w.play_all()
			w._n = s[0]
		else:
			w.play(s[0])
		w._t = s[1]
		await process_frame
		w._t = s[1]
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/wall_%d_%d.png" % [out, s[0], int(s[1] * 10)])
	root.get_node("Settings").quit_game()
