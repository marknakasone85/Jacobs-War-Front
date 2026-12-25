extends SceneTree
## The app's icon, made from the game's own soldiers: three riflemen in front of a rising sun.
##   -s res://scripts/dev/icon_shot.gd -- --profile=test --out=<file.png>        (1024 x 1024, needs a window)
const N := 1024
const Soldiers := "res://scripts/line/soldier_model.gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var out := "icon.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var S: GDScript = load(Soldiers)
	var vp := SubViewport.new()
	vp.size = Vector2i(N, N)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.58, 0.70)
	e.ambient_light_energy = 0.62
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()          # warm, from the front left
	key.light_color = Color(1.0, 0.92, 0.80)
	key.light_energy = 1.55
	key.rotation = Vector3(-0.50, PI + 0.65, 0)
	key.shadow_enabled = true
	vp.add_child(key)
	for s in [-1.0, 1.0]:                          # and the sun behind them on their edges
		var rim := DirectionalLight3D.new()
		rim.light_color = Color(1.0, 0.68, 0.30)
		rim.light_energy = 2.0
		rim.rotation = Vector3(-0.35, s * 0.75, 0)
		vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 16.5
	vp.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0.0, 1.42, -4.6), Vector3(0.0, 1.40, 0), Vector3.UP)
	# [class, look, face, where, turned, aiming, crouching]
	for q in [["assault", "desert", 0, Vector3(0.0, 0, 0.0), 0.42, 1.0], ["engineer", "desert", 0, Vector3(0.60, 0.0, 0.95), 0.75, 0.0], ["heavy", "desert", 0, Vector3(-0.60, 0.0, 0.95), -0.45, 0.0]]:
		var man: Node3D = S.build(q[0], 1, q[1], q[2])
		vp.add_child(man)
		man.position = q[3]
		man.rotation.y = q[4]
		for i in 40:
			S.animate(man, {"speed": 0.0, "aim": q[5], "weapon": "rifle" if q[0] != "heavy" else "lmg", "aim_pitch": 0.02}, 1.0 / 30.0)
	for i in 6:
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	RenderingServer.force_draw(false)
	var men := vp.get_texture().get_image()
	men.convert(Image.FORMAT_RGBA8)
	# the background: night blue above, the sun coming up behind them, a gold line on the horizon
	var im := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var pad := 100.0
	var r := 186.0
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5)
			var d2 := (p - Vector2(N, N) * 0.5).abs() - Vector2.ONE * (N * 0.5 - pad - r)
			var edge := Vector2(maxf(d2.x, 0), maxf(d2.y, 0)).length() + minf(maxf(d2.x, d2.y), 0.0) - r          # < 0 inside the rounded square
			var a := smoothstep(0.7, -0.7, edge)
			if a <= 0.0:
				continue
			var v := (p.y - pad) / (N - 2.0 * pad)
			var sky := Color(0.045, 0.085, 0.19).lerp(Color(0.86, 0.36, 0.16), smoothstep(0.05, 0.72, v))
			var s := p.distance_to(Vector2(N * 0.5, N * 0.42))
			sky = sky.lerp(Color(1.0, 0.62, 0.20), 0.75 * smoothstep(470.0, 250.0, s))
			var ang := atan2(p.y - N * 0.42, p.x - N * 0.5)
			sky = sky.lerp(Color(1.0, 0.74, 0.32), 0.24 * smoothstep(0.0, 0.25, sin(ang * 14.0)) * smoothstep(560.0, 260.0, s))          # its rays
			sky = sky.lerp(Color(1.0, 0.90, 0.56), smoothstep(292.0, 285.0, s))
			var ground := smoothstep(0.835, 0.842, v + 0.012 * sin(p.x * 0.013) + 0.006 * sin(p.x * 0.041))
			sky = sky.lerp(Color(0.13, 0.085, 0.075), ground)
			var m := men.get_pixel(x, y)
			var col := sky.lerp(Color(m.r, m.g, m.b), m.a)
			var rim := smoothstep(-26.0, -20.0, edge)
			col = col.lerp(Color(1.0, 0.80, 0.36), rim)          # a gold frame
			col.a = a
			im.set_pixel(x, y, col)
	im.save_png(out)
	print("ICON saved ", out)
	root.get_node("Settings").quit_game()
