extends SceneTree
## Checks and pictures of Scorn's troop truck (scripts/line/truck_model.gd). Dev only.
##   nice -n 10 godot --headless --path . -s res://scripts/dev/truck_show.gd -- --check --profile=test
##   (needs a window) ... -s res://scripts/dev/truck_show.gd -- --shots=<folder> [--only=front,back] --profile=test

var bad := 0


func _arg(n: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
		if a == "--" + n:
			return "1"
	return ""


func _initialize() -> void:
	if _arg("shots") != "":
		_pictures.call_deferred(_arg("shots"))
	else:
		_check.call_deferred()


func _say(what: String, ok: bool, more := "") -> void:
	if not ok:
		bad += 1
	print("%s  %s  %s" % ["OK  " if ok else "FAIL", what, more])


func _box_of(n: Node, only_visible := true) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if only_visible and not mi.is_visible_in_tree():
			continue
		var bb := (mi.global_transform) * mi.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out


func _tris(n: Node) -> int:
	var c := 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.is_visible_in_tree():
			c += int(mi.mesh.get_meta("tris", 0))
	return c


func _check() -> void:
	var Truck: GDScript = load("res://scripts/line/truck_model.gd")
	var t0 := Time.get_ticks_usec()
	var t: Node3D = Truck.build()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_say("builds", t != null and t.get_child_count() > 0, "%.1f ms" % ms)
	# on a busy Mac one timing says little: forget the meshes, build again a few times, take the quickest
	var best := ms
	for k in 5:
		Truck.set("_mesh", {})
		t0 = Time.get_ticks_usec()
		var again: Node3D = Truck.build()
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
		again.free()
	t.free()
	t = Truck.build()
	root.add_child(t)
	var Models: GDScript = load("res://scripts/battle/models.gd")
	t0 = Time.get_ticks_usec()
	var car: Node3D = Models.build_vehicle("apc", 0, "black")
	var car_ms := (Time.get_ticks_usec() - t0) / 1000.0
	car.free()
	_say("first build under 150 ms", best < 150.0, "%.1f ms at best (the armoured car just now: %.1f ms)" % [best, car_ms])
	var bb := _box_of(t)
	_say("size (about 2.45 x 2.9 x 7.0)", bb.size.x < 2.75 and bb.size.x > 2.3 and bb.size.y > 2.7 and bb.size.y < 3.6 and bb.size.z > 6.7 and bb.size.z < 7.2, "%.2f x %.2f x %.2f" % [bb.size.x, bb.size.y, bb.size.z])
	var cloth := _box_of(t.get_node("Body")) if t.has_node("Body") else AABB()
	var cv: MeshInstance3D = t.get_node("Body/Canvas")
	_say("canvas top at 2.9", absf(cv.mesh.get_aabb().end.y - 2.9) < 0.08, "%.2f" % cv.mesh.get_aabb().end.y)
	_say("stands on the ground", absf(bb.position.y) < 0.03 and cloth.position.y > 0.2, "lowest %.3f, body from %.2f" % [bb.position.y, cloth.position.y])
	_say("origin under the middle", absf(bb.get_center().x) < 0.08 and absf(bb.get_center().z) < 0.12, "centre %.2f, %.2f" % [bb.get_center().x, bb.get_center().z])
	var wheels := 0
	while t.has_node("Wheel%d" % wheels):
		wheels += 1
	_say("6 wheels", wheels == 6, str(wheels))
	var tris := _tris(t)
	_say("under 20000 triangles", tris < 20000, str(tris))
	t0 = Time.get_ticks_usec()
	var u: Node3D = Truck.build()
	var ms2 := (Time.get_ticks_usec() - t0) / 1000.0
	root.add_child(u)
	_say("second build is quick", ms2 < 3.0, "%.2f ms" % ms2)
	_say("meshes shared", (u.get_node("Body/Hull") as MeshInstance3D).mesh == (t.get_node("Body/Hull") as MeshInstance3D).mesh)
	# rolling forward: the top of a wheel moves forward (-Z), left and right alike
	var ok := true
	for i in 6:
		var w: Node3D = t.get_node("Wheel%d" % i)
		var top := w.basis.inverse() * Vector3.UP
		w.set_meta("top", top)
	Truck.animate(t, 5.0, 0.016)
	for i in 6:
		var w: Node3D = t.get_node("Wheel%d" % i)
		if (w.basis * (w.get_meta("top") as Vector3)).z >= -0.05:
			ok = false
	_say("wheels roll the right way", ok)
	var worst := 0.0
	for k in 600:
		Truck.animate(t, 9.0 * sin(k * 0.01), 0.016)
		worst = maxf(worst, absf((t.get_node("Body") as Node3D).position.y))
	_say("animate: the body rocks a little", worst > 0.004 and worst < 0.04, "up to %.3f m" % worst)
	Truck.set_wrecked(t)
	Truck.set_wrecked(t)
	Truck.animate(t, 5.0, 0.016)
	bb = _box_of(t)
	_say("set_wrecked: canvas gone, rags shown, lower", not (t.get_node("Body/Canvas") as Node3D).visible and (t.get_node("Body/Rags") as Node3D).visible and (t.get_node("Body") as Node3D).position.y < -0.05, "%d triangles, lowest %.3f" % [_tris(t), bb.position.y])
	_say("the other truck is untouched", (u.get_node("Body/Canvas") as Node3D).visible)
	print("TRUCK %s" % ("all OK" if bad == 0 else "%d FAILED" % bad))
	t.free()
	u.free()
	_leave()


func _leave() -> void:
	var s := root.get_node_or_null("Settings")
	if s and s.has_method("quit_game"):
		s.call("quit_game")
	else:
		root.get_node("Settings").quit_game(bad)


func _pictures(dir: String) -> void:
	var Truck: GDScript = load("res://scripts/line/truck_model.gd")
	var Models: GDScript = load("res://scripts/battle/models.gd")
	DirAccess.make_dir_recursive_absolute(dir)
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.30, 0.42, 0.60)
	psm.sky_horizon_color = Color(0.72, 0.73, 0.74)
	psm.ground_horizon_color = Color(0.5, 0.48, 0.45)
	psm.ground_bottom_color = Color(0.25, 0.24, 0.22)
	sky.sky_material = psm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 145, 0)
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.46, 0.43, 0.38)
	gm.roughness = 0.95
	ground.material_override = gm
	world.add_child(ground)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	root.msaa_3d = Viewport.MSAA_4X
	var truck: Node3D = Truck.build()
	world.add_child(truck)
	var wreck: Node3D = Truck.build()
	world.add_child(wreck)
	Truck.set_wrecked(wreck)
	wreck.position = Vector3(60, 0, 0)
	var apc: Node3D = Models.build_vehicle("apc", 0, "black")
	world.add_child(apc)
	apc.position = Vector3(-4.2, 0, 0.3)
	apc.visible = false
	var man: Node3D = Models.build_soldier("assault", 0, "scorn")
	world.add_child(man)
	man.visible = false
	var m := Vector3(0, 1.35, 0)
	var x := Vector3(60, 0, 0)
	# name: [camera, looks at, field of view, armoured car, sun's direction]
	var views := {
		"front": [Vector3(-5.6, 2.3, -7.2), m + Vector3(0, 0, -0.3), 42.0, false, 145.0],
		"side": [Vector3(-11.5, 1.7, 0), m + Vector3(0, 0.1, 0), 38.0, false, 235.0],
		"back": [Vector3(4.2, 2.35, 8.0), m + Vector3(0, 0, 0.3), 42.0, false, 30.0],
		"inside": [Vector3(0.25, 2.2, 6.0), Vector3(0, 1.7, 0), 50.0, false, 20.0],
		"door": [Vector3(-3.6, 1.7, -3.6), Vector3(-0.8, 1.4, -1.5), 45.0, false, 220.0],
		"nose": [Vector3(0.9, 1.6, -6.6), Vector3(0, 1.3, -2), 42.0, false, 165.0],
		"right": [Vector3(6.4, 2.6, -6.2), m, 42.0, false, 120.0],
		"apc": [Vector3(4.6, 2.7, -10.0), Vector3(-2.0, 1.2, 0), 44.0, true, 165.0],
		"wreck": [x + Vector3(-5.6, 2.4, -7.0), x + m + Vector3(0, -0.1, 0), 42.0, false, 145.0],
		"wreck_back": [x + Vector3(5.0, 2.6, 7.6), x + m, 42.0, false, 30.0],
	}
	var only := _arg("only")
	for k in 20:
		await process_frame
	for n: String in views:
		if only != "" and not n in only.split(","):
			continue
		var v: Array = views[n]
		cam.look_at_from_position(v[0], v[1])
		cam.fov = v[2]
		apc.visible = v[3]
		man.visible = v[3]
		man.position = Vector3(2.2, 0, -2.6)
		sun.rotation_degrees.y = v[4]
		for k in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(dir.path_join(n + ".png"))
		print("SHOT %s %s" % [n, img.get_size()])
	_leave()
