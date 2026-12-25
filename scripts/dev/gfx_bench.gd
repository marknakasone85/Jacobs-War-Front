extends SceneTree
## What a graphics extra really costs: takes turns (off, on, off, on...) in short rounds and compares the middle values, so other
## programs on the computer don't spoil it. -s res://scripts/dev/gfx_bench.gd -- --line-hands --profile=test --line-level=N --line-step=K
##   --what=ssr,puddles,ssao,ssil,volfog,glow,shadows,msaa,scale   [--at=x,y,h,tox,toy,toh] [--quality=2]      (hidden window is fine)
var g: Node
var env: Environment


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func put(what: String, on: bool) -> void:
	var K: GDScript = load("res://scripts/line/town_kit.gd")
	match what:
		"puddles":
			K.wet(0.6 if on else 0.0, 1.0 if on else 0.0)
		"ssr":
			K.wet(0.6, 0.0)
			env.ssr_enabled = on
			env.ssr_max_steps = 40
		"ssao":
			env.ssao_enabled = on
		"ssil":
			env.ssil_enabled = on
		"volfog":
			env.volumetric_fog_enabled = on
		"glow":
			env.glow_enabled = on
		"shadows":
			for l in g.find_children("*", "DirectionalLight3D", true, false):
				l.shadow_enabled = on
		"msaa":
			root.msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED
		"scale":
			root.scaling_3d_scale = 1.0 if on else 0.67
		"prints":
			g.prints.visible = on
			if g.prints.laid < 500:
				for i in 700:
					var p: Vector3 = g.cam.global_position - g.cam.global_basis.z * randf_range(1.0, 22.0) + g.cam.global_basis.x * randf_range(-8.0, 8.0)
					var h: Dictionary = g.ground_under(p)
					if not h.is_empty():
						g.prints._lay(h["position"], h["normal"], Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU), 0.1, 0.9, 900.0, 0.0)
		"details":
			g.details.visible = on
		"grass":
			for n in g.find_children("*", "MultiMeshInstance3D", true, false):
				n.visible = on


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	var m: Node = g.mission
	var st: Node = root.get_node("Settings")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 30:
		await physics_frame
	m._skip_to(int(st.arg("line-step", "4")))
	m.set_physics_process(false)
	m.done = true
	g.playing = false
	g.set_process(false)
	for u in g.fighters.duplicate():
		u.set_physics_process(false)
	env = root.find_world_3d().environment
	if env == null:
		for n in g.find_children("*", "WorldEnvironment", true, false):
			env = (n as WorldEnvironment).environment
	if st.has_arg("at"):
		var a: PackedFloat64Array = st.arg("at").split_floats(",")
		g.cam.global_position = m.at(a[0], a[1]) + Vector3(0, a[2], 0)
		g.cam.look_at(m.at(a[3], a[4]) + Vector3(0, a[5], 0), Vector3.UP)
	for i in 60:
		await process_frame
	var ws: PackedStringArray = st.arg("what", "ssr").split(",")
	for what in ws:
		var ms := [[], []]
		for round in 24:
			var on := round % 2
			put(what, on == 1)
			for i in 5:
				await process_frame
			var t0 := Time.get_ticks_usec()
			for i in 14:
				await process_frame
			ms[on].append((Time.get_ticks_usec() - t0) / 14000.0)
		ms[0].sort()
		ms[1].sort()
		print("BENCH %-8s off %.1f ms, on %.1f ms: costs %.1f ms a frame   (best: %.1f / %.1f)" % [what, ms[0][6], ms[1][6], ms[1][6] - ms[0][6], ms[0][0], ms[1][0]])
	root.get_node("Settings").quit_game()
