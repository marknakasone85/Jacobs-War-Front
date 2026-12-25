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
	if m.row["id"] == "worm":
		b._switch(true)
		b.rise = 1.0
	elif m.row["id"] == "ape":
		b.high = false
		b.put(m.at(86, 92.5), -PI * 0.5)
	var q: Vector2 = g.plan_of(b.global_position + b.look() * 16.0)
	if m.row["id"] == "lizard":
		q = Vector2(127, 137)
	me_at(q.x, q.y, b.global_position + Vector3(0, 5, 0))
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


# ---------------------------------------------------------------- 2 Thunderback
func _ape() -> void:
	await film(1.6)
	await pic("a_city")
	m._film_all = 9.0
	m.skip_film()
	me_at(79, 97, m.at(70, 92))
	m._told["wheel"] = true
	m._send_wheel()
	await film(2.6)
	await pic("b_wheel")
	me_at(64.5, 83, b.global_position + Vector3(0, 3, 0))
	await film(0.5)
	face(b.global_position + Vector3(0, 3, 0))
	await film(0.3)
	await pic("c_throne")
	m._meet_him()
	for q in [["d_meet1", 1.6], ["e_meet2", 2.9], ["f_meet3", 1.9], ["g_meet4", 1.9]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.3)
	still()
	b.sit_on(m.roof(86.5, 100.6), PI)
	me_at(84, 89, b.global_position + Vector3(0, 5, 0))
	b.target = g.me
	b.begin("throw")
	await film(1.35)
	face(b.eye())
	await pic("h_throw")
	await film(0.9)
	await pic("i_coming")
	still()
	b._lobs.clear()
	m.dangers.clear()
	m.bells[2].strike()
	b.mood = "fight"
	b.deaf_t = 0.0
	b.hear(m.bells[2])
	m._rung(m.bells[2])
	m.bells[2].ring(8.0)
	m.now("HE CAN'T STAND IT! SHOOT THE SCAR ON HIS CHEST!", 8.0, true)
	await film(1.4)
	face(b.global_position + Vector3(0, 5, 0))
	await film(0.4)
	await pic("j_ears")
	me_at(86.5, 91.5, m.bells[2].where())
	await film(0.5)
	face(m.bells[2].where())
	await film(0.3)
	await pic("k_bell")
	still()
	b.ask("ears", 0.0, 0.1)
	b.high = false
	b.put(m.at(76, 92.5), -PI * 0.5)
	me_at(88, 92.8, b.eye())
	man(0, 86, 95, b.eye())
	await film(0.8)
	b.begin("pound", g.me.global_position)
	await film(1.2)
	face(b.eye())
	await pic("l_pound")
	await film(0.75)
	face(b.global_position)
	await pic("m_wave")
	await film(1.0)
	still()
	b.roar()
	b.open_up(5.0)
	m.on_chest()
	await film(1.7)
	face(b.weak_point())
	await film(0.2)
	await pic("n_chest")
	b.mood = "own"
	m._begin(5)
	for q in [["r_home1", 2.8], ["r_home2", 3.8], ["r_home3", 5.0]]:
		await film(q[1])
		await pic(q[0])
	await film(3.0)
	await pic("s_end")


# ---------------------------------------------------------------- 3 Old Granite
func _golem() -> void:
	await film(2.6)
	await pic("a_station")
	m._film_all = 9.0
	m.skip_film()
	m._told["tracks"] = true
	me_at(92, 47.5, m.at(76, 47))
	await film(0.8)
	face(m.at(76, 46.5))
	await film(0.3)
	await pic("b_tracks")
	me_at(72, 47.5, b.global_position + Vector3(0, 2, 0))
	man(0, 67, 47, b.global_position)
	m._told["stop"] = true
	await film(0.8)
	face(b.global_position + Vector3(0, 2, 0))
	await film(0.3)
	await pic("c_rock")
	m._meet_him()
	for q in [["d_eyes", 1.9], ["e_up1", 1.9], ["f_up2", 1.7], ["g_name", 3.0]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.3)
	still()
	b.put(m.at(72, 45), PI * 0.9)
	me_at(74, 33, b.eye())
	man(0, 77, 35, b.eye())
	await film(0.5)
	b.begin("quake")
	await film(1.9)
	face(b.weak_point())
	await pic("h_foot")
	await film(1.35)
	face(b.global_position)
	await pic("i_wave")
	await film(1.6)
	still()
	b.open_t = 0.0
	b.put(m.at(66.5, 31.5), PI)
	me_at(67.5, 20.8, b.eye())
	man(0, 63, 21.4, b.eye())
	m.ponds[0].crack(0.9)
	m.on_the_ice(m.ponds[0])
	await film(0.5)
	m.ponds[0].crack(0.9)
	face(b.global_position + Vector3(0, 4.0, 0))
	await film(0.4)
	await pic("j_ice")
	b.mood = "fight"
	b.calm_t = 0.0
	b.ice_goes()
	await film(0.5)
	await pic("k_breaks")
	await film(1.8)
	me_at(67.5, 20.8, b.weak_point())
	await film(0.5)
	face(b.weak_point())
	await film(0.3)
	await pic("l_stuck")
	b.stun_t = 0.0
	b.in_pond = null
	b._sink = 0.0
	still()
	b.ask("stuck", 0.0, 0.1)
	b.put(m.at(76, 49.5), -PI * 0.5)
	me_at(106, 49.6, b.eye())
	await film(0.6)
	b.phase = 2
	b.begin("roll")
	await film(1.5)
	face(b.global_position + Vector3(0, 3, 0))
	await pic("m_lane")
	await film(1.1)
	await pic("n_rolling")
	await film(1.6)
	m._begin(5)
	for q in [["r_end1", 1.5], ["r_end2", 1.3], ["r_end3", 2.6], ["r_end4", 3.6]]:
		await film(q[1])
		await pic(q[0])
	await film(4.0)
	await pic("s_end")


# ---------------------------------------------------------------- 4 the Burrower
func _worm() -> void:
	await film(2.6)
	await pic("a_valley")
	m._film_all = 9.0
	m.skip_film()
	me_at(259.0, 11.5, m.at(262, 20))
	await film(1.2)
	face(m.at(262, 20))
	await film(0.3)
	await pic("b_half")
	m._meet_it()
	for q in [["c_truck", 2.4], ["d_burst", 1.6], ["e_eaten", 1.0], ["f_name", 3.2]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(1.5)
	# under the sand, and a pack for it
	b.mood = "fight"
	b.rise = 0.0
	b._switch(false)
	b._go_under()
	b.calm_t = 0.0
	b.put(b.ways.near(m.at(247, 42)), 0.0)
	me_at(251.5, 20.5, m.at(249, 33))
	man(0, 252.6, 21.4, m.at(250, 33))
	g.shots.plant(g.me, m.at(253.5, 26.5), Vector3.UP)
	await film(0.75)
	face(b.global_position)
	await pic("g_ripple")
	for i in 90:
		if b.doing == "burst":
			break
		await film(0.1)
	face(b.global_position)
	await film(0.7)
	await pic("h_red")
	for i in 90:
		if b.belly:
			break
		await film(0.05)
	me_at(258, 15, b.eye())
	await film(0.8)
	face(b.eye())
	await film(0.2)
	await pic("i_gulp")
	b.boom(true)
	await film(0.4)
	await pic("j_boom")
	await film(1.6)
	face(b.weak_point())
	await film(0.3)
	await pic("k_silly")
	still()
	b.ask("hang", 0.0, 0.1)
	b.stun_t = 0.0
	b.doing = "up"
	b.rise = 1.0
	b._switch(true)
	b.put(b.ways.near(m.at(250, 38)), 0.0)
	me_at(254, 24.5, b.eye())
	await film(0.8)
	b._stop_act()
	b.mood = "own"
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	b.begin("slam")
	await film(1.2)
	face(b.eye())
	await pic("l_rears")
	me_at(260.5, 27.0, b.global_position)
	await film(0.35)
	face(b.global_position + (m.at(254, 24.5) - b.global_position) * 0.5)
	await film(0.3)
	await pic("m_slam")
	b.mood = "own"
	m._begin(5)
	for q in [["r_burp", 2.4], ["r_sulk", 3.0], ["r_dive", 2.0], ["r_ripple", 3.2]]:
		await film(q[1])
		await pic(q[0])
	await film(5.0)
	await pic("s_end")


# ---------------------------------------------------------------- 7 the Stacker
func _crane() -> void:
	await film(1.6)
	await pic("a_port")
	m._film_all = 9.0
	m.skip_film()
	await film(0.8)
	await pic("b_start")
	me_at(222, 189.5, b.global_position + Vector3(0, 8, 0))
	man(0, 226, 190, b.global_position + Vector3(0, 9, 0))
	await film(0.6)
	face(b.global_position + Vector3(0, 7.5, 0))
	await film(0.3)
	await pic("c_crane")
	me_at(207, 187, m._pile_top)
	await film(0.5)
	face(m._pile_top - Vector3(0, 3, 0))
	await film(0.3)
	await pic("d_pile")
	m._told["pile"] = true
	m._meet_it()
	for q in [["e_wakes", 2.6], ["f_van", 3.0], ["g_up", 1.2], ["h_neatly", 3.6], ["i_name", 3.6]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.3)
	# a box on its way
	still()
	b.put(m.at(190, 184), -PI * 0.5)
	me_at(211, 184, b.eye())
	man(0, 208, 187, b.eye())
	man(1, 213, 181, b.eye())
	await film(0.8)
	b.target = g.squad()[0]
	b.begin("drop")
	await film(1.0)
	face(b.eye())
	await pic("j_takes_box")
	await film(1.1)
	face(m.at(208, 187) + Vector3(0, 6, 0))
	await pic("k_shadow")
	await film(1.35)
	await pic("l_bang")
	await film(1.3)
	face(m.at(208, 187))
	await film(0.2)
	await pic("m_ducks")
	# the claw
	still()
	b.target = g.squad()[0]
	b.begin("claw")
	await film(2.6)
	face(b.claw.global_position - Vector3(0, 3.0, 0))
	await film(0.2)
	await pic("n_claw")
	still()
	b.mood = "fight"
	b.calm_t = 1e6
	b._stop_act()
	b.target = g.me
	b._claw_to = g.me.global_position
	g.me.hp = 1e6
	b._claw_d = {"kind": "circle", "pos": g.me.global_position, "r": 2.3, "t": 0.1, "all": 1.0, "stay": 0.2, "what": "claw"}
	b._claw_do = "fall"
	b._claw_t = 0.05
	await film(3.4)
	face(b.eye())
	await film(0.3)
	await pic("o_cargo")
	b.let_go()
	still()
	me_at(203, 185, b.global_position)
	man(0, 205, 188, b.eye())
	await film(0.6)
	b.target = g.me
	b.begin("steam")
	await film(1.9)
	face(b.global_position + Vector3(0, 3, 0))
	await pic("p_steam")
	await film(1.6)
	still()
	b.phase = 2
	me_at(208, 182, b.global_position)
	await film(0.5)
	b.begin("swing")
	await film(1.35)
	face(b.global_position + Vector3(0, 5, 0))
	await pic("q_swing")
	await film(1.6)
	b.phase = 1
	# lamps out, the button, the core
	still()
	b.mood = "fight"
	b.calm_t = 0.0
	for i in 4:
		b.lamp_hp[i] = 0.0
		b._lamp[i] = 0.0
	b._go_blind()
	b.dark_t = 60.0
	me_at(204, 185.5, b.global_position)
	man(0, 196, 186, b.eye())
	await film(1.6)
	face(b.global_position + Vector3(0, 5.5, 0))
	await film(0.3)
	await pic("r_blind")
	var p: Vector3 = b.button_at(3)
	var q2: Vector2 = g.plan_of(p.lerp(b.global_position, 0.45))
	me_at(q2.x, q2.y, p)
	await film(0.6)
	face(p)
	await film(0.3)
	await pic("s_button")
	b.press(3, g.me)
	b.stun_t = 60.0
	me_at(199, 189, b.core())
	await film(1.8)
	face(b.core())
	await film(0.3)
	await pic("t_core")
	b.mood = "own"
	b.off = [true, true, true, true]
	b._shut_core()
	g.uses = g.uses.filter(func(u): return not u.has("button"))
	m._begin(5)
	for q in [["u_end1", 2.6], ["v_end2", 3.6], ["w_end3", 1.6], ["x_end4", 2.2], ["y_end5", 2.6]]:
		await film(q[1])
		await pic(q[0])
	await film(4.0)
	await pic("z_end")


# ---------------------------------------------------------------- 8 the Ember Queen
func _dragon() -> void:
	await film(2.4)
	await pic("a_island")
	m._film_all = 9.0
	m.skip_film()
	me_at(172, 11, m.at(164, 40))
	m._told["sh1"] = true
	m._told["sh2"] = true
	await film(0.6)
	face(m.at(164, 40))
	m._send_shadow(m.at(120, 12), m.at(214, 40), 3.0)
	await film(1.35)
	await pic("b_shadow")
	m._meet_her()
	for q in [["c_eyes", 3.0], ["d_comes", 3.6], ["e_lands", 1.6], ["f_name", 2.4]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.4)
	b.calm_t = 1e6
	b.tired = 0.5
	b._legs = []
	b.put_air(m.at(150, 44) + Vector3(0, 11, 0), Vector3(12, 0, 3))
	me_at(172, 9, b.global_position + Vector3(0, 4, 0))
	man(0, 170, 14, b.eye())
	man(1, 175, 13, b.eye())
	await film(0.9)
	face(b.global_position + Vector3(0, 4, 0))
	await film(0.2)
	await pic("g_flies")
	# a line of fire
	b.calm_t = 0.0
	b.target = g.squad()[0]
	b._pick_t = 1e6
	b._legs = []
	b.put_air(m.at(196, 46) + Vector3(0, 12, 0), Vector3(-12, 0, -3))
	me_at(174, 8, m.at(170, 26))
	g.me.hp = 1e6
	b._begin_strafe()
	await film(2.0)
	face(b.eye())
	await pic("h_lane")
	await film(1.35)
	face(b.global_position + Vector3(0, -1, 0))
	await pic("i_strafe")
	await film(1.6)
	# she dives
	b._stop_act()
	b._legs = []
	b.put_air(m.at(176, 48) + Vector3(0, 13, 0), Vector3(-6, 0, 10))
	me_at(170, 9, b.global_position)
	b.target = g.me
	b._begin_grab()
	await film(1.9)
	face(b.eye())
	await pic("j_dive")
	await film(2.2)
	if b.carried == null:
		print("SHOW she missed me")
	face(b.weak_point())
	await film(0.2)
	await pic("k_carried")
	b.let_go()
	b._stop_act()
	b._legs = []
	# she lands beside the tank, breathes fire, and gets wet
	me_at(174, 9.5, b.global_position)
	man(0, 171, 12, m.at(160, 24))
	man(1, 176, 13, m.at(160, 24))
	b.target = g.me
	b.put_air(m.at(150, 40) + Vector3(0, 13, 0), Vector3(6, 0, 8))
	b.mood = "fight"
	b._wait = 1e6
	b.tired = 1.0
	b._air_n = 3
	b._come_down()
	await film(2.2)
	face(b.global_position + Vector3(0, 5, 0))
	await pic("l_landing")
	b.stay = 1e6
	await film(2.4)
	b._wait = 1e6
	b._stop_act()
	face(b.global_position.lerp(b.by_tank.global_position, 0.5) + Vector3(0, 5, 0))
	await film(0.3)
	await pic("m_tank")
	b.target = g.squad()[0]
	man(0, 160, 6, b.eye())
	b.begin("breath")
	await film(3.3)
	face(b.global_position + Vector3(0, 4, 0))
	await pic("n_breath")
	await film(1.8)
	b._stop_act()
	m._spilled(b.by_tank, g.me)
	face(b.global_position.lerp(b.by_tank.global_position, 0.6) + Vector3(0, 3.5, 0))
	await film(0.62)
	await pic("o_splash")
	await film(1.4)
	b.stun_t = 60.0
	face(b.weak_point() - Vector3(0, 0.6, 0))
	await film(0.4)
	await pic("p_soaked")
	b.stun_t = 0.0
	b.mood = "own"
	b.ask("sit", 0.0, 0.2)
	b._stop_act()
	b.put(m.at(160, 26), PI)
	me_at(171, 12, b.eye())
	await film(0.8)
	b.target = g.me
	b.begin("wings")
	await film(1.35)
	face(b.global_position + Vector3(0, 5, 0))
	await pic("q_wings")
	await film(1.8)
	# at the Keep: Lotus, the egg
	m._begin(4)
	b._stop_act()
	b.calm_t = 1e6
	b.mood = "fight"
	b.waits = false
	m.fin = "dry"
	for t in m._tanks:
		t.fill = 0.0
		t.refill = 1e6
	b.tanks = []
	b.air = true
	b._legs = []
	b.global_position = m.at(170, 160) + Vector3(0, 8, 0)
	m._sit_down_there()
	m._call_lotus()
	m._lotus.global_position = m.at(162, 159)
	m._lotus_i = m._lotus_way.size() - 1
	me_at(158, 157.5, b.global_position)
	await film(3.4)
	face(b.global_position.lerp(m._lotus.global_position, 0.55) + Vector3(0, 3, 0))
	await film(0.3)
	await pic("r_lotus")
	m._used({"id": "lotus"})
	await film(1.05)
	await pic("s_bucket")
	await film(2.4)
	face(b.eye())
	await pic("t_sits")
	me_at(160, 173.4, m._egg.global_position)
	await film(0.8)
	face(m._egg.global_position + Vector3(0, 0.4, 0))
	await film(0.3)
	await pic("u_egg")
	m._egg_job()
	m._used({"id": "egg"})
	me_at(168, 160.5, b.eye())
	await film(3.2)
	face(b.eye())
	await film(0.4)
	await pic("v_give")
	m._used({"id": "give"})
	for q in [["w_home1", 3.4], ["x_home2", 4.4], ["y_home3", 3.6], ["y_home4", 1.3], ["y_quiet", 4.6]]:
		await film(q[1])
		await pic(q[0])
	await film(6.0)
	await pic("z_end")



# ---------------------------------------------------------------- 5 Riverlong
func _snake() -> void:
	await film(2.6)
	await pic("a_village")
	m._film_all = 9.0
	m.skip_film()
	me_at(54.0, 79.0, m.at(58, 90))
	man(0, 56.5, 84.0, m.at(58, 90))
	await film(1.0)
	face(m.at(57.0, 89.5))
	await film(0.3)
	await pic("b_trunk")
	m._meet_him()
	for q in [["c_nice", 2.4], ["d_tongue1", 2.3], ["e_tongue2", 0.75], ["f_up", 1.6], ["g_name", 1.9]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.4)
	still()
	b.put(b.ways.near(m.at(58, 97)), 0.0)
	me_at(57.0, 81.4, b.eye())
	man(0, 62.0, 83.0, b.eye())
	await film(1.2)
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	b.target = g.me
	b.begin("strike")
	await film(1.7)
	face(b.eye())
	await pic("h_lane")
	me_at(63.0, 83.0, b.eye())
	await film(1.4)
	face(b._hit_at("Head"))
	await film(0.2)
	await pic("i_stuck")
	me_at(62.0, 86.0, b.weak_point())
	await film(0.6)
	face(b.weak_point())
	await film(0.3)
	await pic("j_throat")
	still()
	b.stuck_in = {}
	b.stun_t = 0.0
	b._lunge = {}
	b.put(b.ways.near(m.at(82, 137)), 0.0)
	me_at(82.0, 128.5, b.eye())
	b.mood = "fight"
	b.target = g.me
	b._coil_round()
	await film(1.6)
	face(b._hit_at("Head"))
	await film(0.3)
	await pic("k_ring")
	still()
	b._coil = {}
	b.wet = true
	b.phase = 3
	b.lay([m.at(125, 70), m.at(126, 78), m.at(126.5, 86), m.at(127, 95), m.at(127, 106), m.at(127, 117)])
	me_at(108.5, 73.0, b.eye())
	man(0, 110.5, 70.5, b.eye())
	b.mood = "own"
	b._lift_to = 5.4
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	await film(1.4)
	b._lift_to = 5.4
	face(b.eye())
	await film(0.4)
	await pic("l_river")
	b.mood = "own"
	m._begin(5)
	for q in [["r_flash1", 2.4], ["r_flash2", 2.6], ["r_slap", 0.75], ["r_stars", 0.5], ["r_log1", 2.6], ["r_log2", 2.6]]:
		await film(q[1])
		await pic(q[0])
	await film(5.0)
	await pic("s_end")


# ---------------------------------------------------------------- 6 Duskwing
func _moth() -> void:
	await film(2.8)
	await pic("a_ice")
	m._film_all = 9.0
	m.skip_film()
	var l: Node3D = m.lamps[0]
	var lp: Vector2 = g.plan_of(l.global_position)
	me_at(lp.x - 7.0, lp.y + 5.0, l.global_position + Vector3(0, 4, 0))
	await film(0.8)
	face(l.global_position + Vector3(0, 3.6, 0))
	await film(0.3)
	await pic("b_lamp_off")
	l.switch_on()
	await film(0.9)
	face(l.global_position + Vector3(0, 3.6, 0))
	await film(0.2)
	await pic("c_lamp_on")
	m._meet_it(l)
	for q in [["d_sky1", 1.8], ["d_sky2", 1.3], ["e_comes1", 1.2], ["e_comes2", 0.9], ["e_comes3", 0.7], ["f_name1", 1.8], ["f_name2", 1.7]]:
		await film(q[1])
		await pic(q[0])
	m._film_all = 9.0
	m.skip_film()
	await film(0.5)
	still()
	b.mood = "fight"
	b.target = g.me
	b.up = true
	b.air_goal = Vector3.INF
	b._swoop = {}
	me_at(128, 199, m.at(128, 222))
	man(0, 132, 197, m.at(128, 222))
	b.global_position = m.at(128, 224) + Vector3(0, 11, 0)
	b.air_vel = Vector3.ZERO
	b.yaw = atan2(-(g.me.global_position - b.global_position).x, -(g.me.global_position - b.global_position).z)
	b.begin("dive")
	await film(1.3)
	face(b.eye())
	await pic("g_lane")
	await film(1.05)
	face(b.eye())
	await film(0.05)
	await pic("h_dive")
	await film(1.6)
	still()
	b._swoop = {}
	b._stop_act()
	b.up = true
	b.global_position = m.at(128, 209) + Vector3(0, 10.5, 0)
	b.air_vel = Vector3.ZERO
	b.target = g.me
	b.begin("dust")
	await film(2.4)
	face(b.eye())
	await film(0.2)
	await pic("i_dust")
	b._stop_act()
	m.dusts.clear()
	m.dangers.clear()
	var l2: Node3D = m.lamps[1]
	var q2: Vector2 = g.plan_of(l2.global_position)
	l2.state = "on"
	b.global_position = l2.global_position + Vector3(-10, 6, 8)
	b.lure = l2
	b.mood = "fight"
	b.wary_t = 0.0
	b.calm_t = 0.0
	me_at(q2.x - 10.0, q2.y - 9.0, l2.global_position + Vector3(0, 4, 0))
	b._in_the_wires()
	await film(0.35)
	face(l2.global_position + Vector3(0, 4.5, 0))
	await film(0.1)
	await pic("j_zap")
	await film(1.7)
	face(b.weak_point())
	await film(0.3)
	await pic("k_down")
	me_at(g.plan_of(b.global_position + b.look() * 8.0).x, g.plan_of(b.global_position + b.look() * 8.0).y, b.weak_point())
	await film(0.8)
	face(b.weak_point())
	await film(0.2)
	await pic("l_head")
	b.mood = "own"
	m._begin(5)
	for q in [["r_sad", 2.4], ["r_flare1", 2.7], ["r_flare2", 1.4], ["r_flare3", 1.2], ["r_moon1", 2.6], ["r_moon2", 2.4]]:
		await film(q[1])
		await pic(q[0])
	await film(5.0)
	await pic("s_end")
