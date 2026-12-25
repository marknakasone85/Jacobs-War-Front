extends SceneTree
## Pictures of a monster hunt: seen first, attacking, its weak spot open, beaten, next to a soldier.
##   open -g -j -n -W -a /Applications/Godot.app --args --audio-driver Dummy --path <repo> --resolution 1600x900 -s res://scripts/dev/hunt_show.gd -- \
##       --line-hands --line-mode=hunt --hunt=1 --profile=test_hunt --tts-volume=0 --looks=<folder> [--only=nose,breath]
## A new monster needs a function _<id>() here: put things where you want them, then pic("name").

var g: Node
var m: Node
var b: Node
var out := ""
var only: Array = []
var _t0 := 0


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	var set_: Node = root.get_node("Settings")
	create_timer(float(set_.arg("limit", "150"))).timeout.connect(func() -> void:
		print("SHOW ran out of time")
		set_.quit_game())
	_t0 = Time.get_ticks_msec()
	out = set_.arg("looks", "")
	only = Array(set_.arg("only", "").split(",", false))
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	b = m.beast
	await film(1.6)
	if set_.has_arg("perf"):
		await _perf()
		set_.quit_game()
		return
	await call("_" + str(m.row["id"]))
	print("SHOW done in %.0f s, %d frames a second" % [(Time.get_ticks_msec() - _t0) / 1000.0, Engine.get_frames_per_second()])
	set_.quit_game()


## What it costs: with and without it, taking turns, so other programs on the computer don't spoil it. (--perf --resolution 1920x1080)
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	m._film_all = 9.0
	m.skip_film()
	m._skip_to(2)
	await film(0.5)
	b.mood = "own"
	b.target = g.me
	b.open_t = 1e9
	b.ways.near(b.global_position)
	me_at(127, 137, b.global_position + Vector3(0, 5, 0))
	await film(1.0)
	var ms := [[], []]
	var draws := [0, 0]
	var tris := [0, 0]
	for round in 24:
		var on := round % 2
		b.visible = on == 1
		b.set_physics_process(on == 1)
		for i in 5:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 14:
			face(b.global_position + Vector3(0, 5, 0))
			await process_frame
		ms[on].append((Time.get_ticks_usec() - t0) / 14000.0)
		draws[on] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		tris[on] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	ms[0].sort()
	ms[1].sort()
	print("PERF without %.1f ms, with %.1f ms: costs %.1f ms a frame (best %.1f / %.1f); draw calls %d -> %d, triangles %dk -> %dk (shadows counted)" % [ms[0][6], ms[1][6], ms[1][6] - ms[0][6], ms[0][0], ms[1][0], draws[0], draws[1], tris[0] / 1000, tris[1] / 1000])
	b.visible = true
	var t1 := Time.get_ticks_usec()
	for i in 200:
		b._physics_process(1.0 / 60.0)
	print("PERF its brain, shapes and animation: %.2f ms a step" % ((Time.get_ticks_usec() - t1) / 200000.0))


## Time passes and everything is really drawn, even in a hidden window: smoke needs that.
func film(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame
		RenderingServer.force_draw(false)


func want(nm: String) -> bool:
	return only.is_empty() or nm in only


func pic(nm: String) -> void:
	if out == "" or not want(nm):
		return
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, nm], 0.92)


## You stand here and look at that.
func me_at(x: float, y: float, look: Vector3) -> void:
	var u: Node = g.me
	u.global_position = m.level.near(m.at(x, y)) + Vector3(0, 0.1, 0)
	u.velocity = Vector3.ZERO
	u.hp = u.max_hp
	g.cam.global_position = u.eye()
	face(look)


func face(look: Vector3) -> void:
	var d: Vector3 = look - g.me.eye()
	g._yaw = atan2(-d.x, -d.z)
	g._pitch = atan2(d.y, Vector2(d.x, d.z).length())


## One of your team, somewhere, looking at something.
func man(i: int, x: float, y: float, look: Vector3) -> void:
	var u: Node = g.squad()[i]
	u.global_position = m.level.near(m.at(x, y)) + Vector3(0, 0.1, 0)
	u.velocity = Vector3.ZERO
	u.brain.holding = u.global_position
	var d: Vector3 = look - u.eye()
	u.ctl["yaw"] = atan2(-d.x, -d.z)


## The monster keeps still until it's told: no brain.
func still() -> void:
	b._stop_act()
	b.mood = "own"
	b.goal = Vector3.INF
	b.open_t = 0.0
	b.target = g.me


# ---------------------------------------------------------------- 1 Scorchjaw
func _lizard() -> void:
	await film(1.6)
	await pic("a_smoke")
	m._film_all = 9.0
	m.skip_film()
	m._told["run"] = true
	me_at(127, 144.6, b.eye())
	await film(2.4)
	face(b.global_position + Vector3(0, 1, 0))
	await film(0.8)
	await pic("b_rocks")
	me_at(124, 130.5, b.eye())
	man(0, 121.5, 131, b.eye())
	await film(0.8)
	face(b.eye() + Vector3(0, 0.6, 1.4))
	await film(0.4)
	await pic("c_nose")
	b.ask("lid", 0.1, 0.1)
	await film(0.5)
	await pic("d_eye")
	m._wake()
	for q in [["e_wake1", 1.1], ["e_wake2", 2.6], ["e_wake3", 2.9]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.3)
	# his fire, from where you stand and from the side
	still()
	b.put(m.at(121, 119), 0.0)
	me_at(130, 137, b.eye())
	man(0, 121, 134, b.eye())
	man(1, 127, 138, b.eye())
	b.act_point = m.at(121, 137)
	await film(0.6)
	b.target = g.squad()[0]
	b.begin("breath")
	await film(1.5)
	await pic("f_red")
	b.target = g.squad()[0]
	await film(1.4)
	await pic("g_fire")
	await film(1.7)
	me_at(124, 138.5, b.weak_point())
	await film(1.1)
	face(b.weak_point())
	await film(0.4)
	await pic("h_cough")
	still()
	b.cough_t = 0.0
	b.ask("cough", 0.0, 0.1)
	b.put(m.at(121, 119), 0.0)
	b.mood = "fight"
	b._hold(b._tank_in_jaws())
	b.eating = "chew"
	b.eat_t = 20.0
	b.held_hp = 1e9
	b.ask("chew", 1.0, 0.1)
	m.on_chew()
	me_at(124, 137, b.eye())
	await film(1.2)
	face(b.eye())
	await film(0.3)
	await pic("i_tank")
	b._goes_off(true)
	await film(0.35)
	await pic("j_bang")
	await film(1.6)
	me_at(124.5, 131.5, b.eye())
	await film(0.8)
	face(b.eye() + Vector3(0, 0.8, 0))
	await film(0.3)
	await pic("k_stunned")
	still()
	b.ask("stun", 0.0, 0.2)
	b.put(m.at(121, 124), PI)
	me_at(121, 137.5, b.global_position + Vector3(0, 3, 0))
	await film(0.8)
	b.begin("tail")
	await film(1.0)
	await pic("l_tail")
	await film(0.35)
	await pic("m_tail2")
	# in Main Street, over the roofs
	still()
	b.put(m.at(131, 92), PI)
	b.fast = true
	b.mood = "film"
	b.goal = m.at(131, 60)
	me_at(131, 108, b.global_position + Vector3(0, 5, 0))
	await film(1.6)
	await pic("n_street")
	# in the harbour
	m._begin(4)
	still()
	b.sea = true
	b._sea_do = "own"
	b.put(Vector3(-22, b.SWIM, 75), PI * 0.5)
	b.ask("swim", 1.0, 0.05)
	b.open_t = 9.0
	m.on_swim()
	me_at(112, 55, b.global_position)
	await film(1.4)
	face(b.global_position + Vector3(0, 3, 0))
	await film(0.4)
	await pic("o_swim")
	b.ask("swim", 0.0, 0.05)
	b.open_t = 0.0
	b.yaw = 0.0
	b.put(Vector3(-10, b.DEEP, 75), 0.0)
	me_at(116, 58.5, b.eye())
	await film(0.8)
	face(b.eye())
	await film(0.4)
	await pic("p_harbour")
	b.put(Vector3(-10, b.DEEP, 70.6), 0.0)
	b.trick(0.1, 30.0)
	m.on_bang(true)
	await film(1.6)
	me_at(117.5, 57.5, b.eye())
	await film(0.5)
	face(b.eye() + Vector3(0, 1.0, 0))
	await film(0.3)
	await pic("q_chin")
	# and he goes home
	b.mood = "own"
	b.stun_t = 0.0
	m._begin(5)
	for q in [["r_home1", 2.6], ["r_home2", 5.4], ["r_home3", 5.0]]:
		await film(q[1])
		await pic(q[0])
	await film(4.5)
	await pic("s_end")
