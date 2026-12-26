extends SceneTree
## Every wall of a level that can break is broken, one after the other. A hole becomes a way on the walking map; does somebody fit through every
## one of them? (Behind one on the ship's bridge of level 9 stood a cupboard, and the fire team walked against it for ten minutes.)
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/holes_check.gd -- --line-hands --profile=test --no-fx --line-level=9


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	var g: Node = null
	while g == null or not is_instance_valid(g.get("mission")) or g.get("me") == null:
		await physics_frame
		g = current_scene
	for i in 60:
		await physics_frame
	var lv: Node = g.level
	if not lv.has_method("_break_wall") or not "_houses" in lv:
		print("PASS nothing here breaks that way")
		root.get_node("Settings").quit_game()
		return
	var n := 0
	var blocked := 0
	var ways := 0
	var wrong := []
	for h in lv._houses:
		for pd: Dictionary in h.panels:
			if pd["broken"] or not pd.has("ranges") or lv._earth_behind(h, pd):
				continue
			var was: int = lv._links.size()
			lv._break_wall(h, pd, h.fp(pd["f"], (float(pd["a0"]) + float(pd["a1"])) * 0.5, float(pd["h0"]) + 1.0, -0.6))
			for i in 120:
				await physics_frame
				if lv._todo.is_empty():
					break
			n += 1
			var c := (float(pd["a0"]) + float(pd["a1"])) * 0.5
			var a: Vector3 = h.fp(pd["f"], c, pd["h0"], -0.95)
			var b: Vector3 = h.fp(pd["f"], c, pd["h0"], float(pd["th"]) + 0.95)
			if pd["side"] != "":
				a.y = lv.ground_at(a.x, a.z)
			if absf(a.y - b.y) < 0.3 and not lv._fits_through(a, b):
				blocked += 1
			if lv._links.size() > was:
				ways += 1
				var l: RID = lv._links[-1]
				if not lv._fits_through(NavigationServer3D.link_get_start_position(l), NavigationServer3D.link_get_end_position(l)):
					wrong.append(str(g.plan_of(a).snappedf(0.1)))
	print("HOLES level: %d walls broken, %d of them are ways now; in %d something stands in the middle" % [n, ways, blocked])
	print("%s somebody fits through every way %s" % ["PASS" if wrong.is_empty() else "FAIL", str(wrong)])
	root.get_node("Settings").quit_game()
