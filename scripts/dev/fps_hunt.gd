extends SceneTree
## Where does the time of a frame go, in the running game? It switches one thing off and on again in short rounds and compares, so other
## programs don't spoil it. Needs a window (hidden is fine), full size:  open ... --maximized -s res://scripts/dev/fps_hunt.gd --
##   --line-hands --line-level=1 --line-step=4 --profile=test [--what=hud,map,...]
var g: Node
var env: Environment
var vp: Viewport
const ALL := "nothing,3d,scale,upscale,hud,hudwork,map,view,shadows,ssao,ssil,volfog,glow,msaa,saa,people,brains,town,weather,fogall"


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func put(what: String, on: bool) -> void:
	match what:
		"3d":
			vp.disable_3d = not on
		"scale":
			vp.scaling_3d_scale = 0.67 if on else 0.40
		"upscale":
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if on else Viewport.SCALING_3D_MODE_BILINEAR
		"hud":
			g.hud.visible = on
		"hudwork":
			g.hud.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		"map":
			g.hud.map.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			g.hud.map.visible = on
		"view":
			g.view.visible = on
			g.view.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		"shadows":
			for l in g.find_children("*", "Light3D", true, false):
				if on and l.has_meta("had"):
					l.shadow_enabled = true
				elif not on and l.shadow_enabled:
					l.set_meta("had", true)
					l.shadow_enabled = false
		"ssao":
			env.ssao_enabled = on and env.has_meta("ssao")
		"ssil":
			env.ssil_enabled = on and env.has_meta("ssil")
		"volfog":
			env.volumetric_fog_enabled = on and env.has_meta("volfog")
		"glow":
			env.glow_enabled = on and env.has_meta("glow")
		"fogall":
			env.fog_enabled = on and env.has_meta("fog")
		"msaa":
			vp.msaa_3d = int(vp.get_meta("msaa")) if on else Viewport.MSAA_DISABLED
		"saa":
			vp.screen_space_aa = int(vp.get_meta("saa")) if on else Viewport.SCREEN_SPACE_AA_DISABLED
		"people":
			for u in g.fighters:
				if is_instance_valid(u) and u != g.me:
					u.visible = on
		"brains":
			for u in g.fighters:
				if is_instance_valid(u) and u != g.me:
					u.set_physics_process(on)
		"town":
			g.level.visible = on
		"weather":
			if g.weather:
				g.weather.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
				g.weather.visible = on


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	vp = root
	create_timer(170.0, true, false, true).timeout.connect(func() -> void:
		print("HUNT took too long")
		root.get_node("Settings").quit_game())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 30:
		await physics_frame
	await create_timer(4.0).timeout
	env = root.find_world_3d().environment
	if env == null:
		for n in g.find_children("*", "WorldEnvironment", true, false):
			env = (n as WorldEnvironment).environment
	for q in [["ssao", env.ssao_enabled], ["ssil", env.ssil_enabled], ["volfog", env.volumetric_fog_enabled], ["glow", env.glow_enabled], ["fog", env.fog_enabled]]:
		if q[1]:
			env.set_meta(q[0], true)
	vp.set_meta("msaa", vp.msaa_3d)
	vp.set_meta("saa", vp.screen_space_aa)
	print("HUNT level %d step %d, window %s, on: ssao %s ssil %s volfog %s glow %s ssr %s sdfgi %s msaa %d saa %d taa %s, mode %d scale %.2f, %d fighters" % [int(g.level_info["n"]), g.mission.step, str(vp.size), env.ssao_enabled, env.ssil_enabled, env.volumetric_fog_enabled, env.glow_enabled, env.ssr_enabled, env.sdfgi_enabled, vp.msaa_3d, vp.screen_space_aa, vp.use_taa, vp.scaling_3d_mode, vp.scaling_3d_scale, g.fighters.size()])
	for what in str(root.get_node("Settings").arg("what", ALL)).split(","):
		var ms := [[], []]
		for round in 14:
			var on := round % 2
			vp.scaling_3d_scale = 0.53          # (the game would step down by itself)
			g._slow_t = 0.0
			g.me.hp = g.me.max_hp
			put(what, on == 1)
			for i in 5:
				await process_frame
			var t0 := Time.get_ticks_usec()
			for i in 12:
				await process_frame
			ms[on].append((Time.get_ticks_usec() - t0) / 12000.0)
		put(what, true)
		ms[0].sort()
		ms[1].sort()
		print("HUNT %-8s without %5.1f ms, with %5.1f ms: costs %5.1f ms" % [what, ms[0][3], ms[1][3], ms[1][3] - ms[0][3]])
	root.get_node("Settings").quit_game()
