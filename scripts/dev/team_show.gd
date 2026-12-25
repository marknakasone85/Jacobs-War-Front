extends SceneTree
## The team room, its shop, the heartbeat sensor and Pixel: -s res://scripts/dev/team_show.gd -- --line-hands --profile=test_team
##   [--looks=<folder>] [--done=12]        (always with a --profile of its own: it changes the medals)
var out := ""
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	bad += 0 if good else 1


func snap(n: String) -> void:
	if out != "":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


func _run() -> void:
	await process_frame
	var st: Node = root.get_node("Settings")
	var pr: Node = root.get_node("Profile")
	if not st.has_arg("profile"):
		print("FAIL needs --profile")
		quit(1)
		return
	out = st.arg("looks")
	var Gear: GDScript = load("res://scripts/line/gear.gd")
	var V: GDScript = load("res://scripts/line/version.gd")
	V.asked = true
	pr.data["line_done"] = int(st.arg("done", "12"))
	pr.data["line_best"] = {"1": 3, "2": 3, "3": 2}
	pr.data["line_gear"] = {}
	change_scene_to_file("res://scenes/line_start.tscn")
	for i in 20:
		await process_frame
	current_scene._team_room()
	for i in 90:
		await process_frame
	await snap("team_1")
	var room: Control = current_scene.get_child(current_scene.get_child_count() - 1)
	ok("the team room opens", room.has_signal("closed"))
	ok("eight medals to spend", Gear.free_() == 8, str(Gear.free_()))
	for q in [["sensor", 6], ["drone", 3], ["boots", 1]]:
		var b: Button = room.find_child("Buy_" + q[0], true, false)
		ok("%s can be bought" % q[0], b != null and not b.disabled)
		if b:
			b.pressed.emit()
		await process_frame
		await process_frame
		ok("then %d are left" % q[1], Gear.free_() == q[1], str(Gear.free_()))
	var c: Button = room.find_child("Buy_plates", true, false)
	ok("what's too dear can't be bought", c != null and c.disabled and not Gear.buy("plates"))
	await snap("team_2")
	room._close()
	for i in 4:
		await process_frame
	ok("back to the start screen", current_scene._page.visible)
	# and now they work
	change_scene_to_file("res://scenes/line.tscn")
	await process_frame
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	for i in 30:
		await physics_frame
	m._skip_to(4)
	m.set_physics_process(false)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	g.calm = true
	g.playing = true
	g.me.global_position = m.at(131, 112) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = -0.1
	ok("you're faster in good boots", absf(float(g.me.kit["speed"]) - 1.1 * float(g.G.KIT[g.me.kit_id]["speed"])) < 0.01, str(g.me.kit["speed"]))
	var behind: Node = m._put("e_rifle", "guard", g.level.near(m.at(131, 100)), Vector3(0, 0, 1))
	var far: Node = m._put("e_rifle", "guard", g.level.near(m.at(131, 150)), Vector3(0, 0, 1))
	for i in 150:
		await physics_frame
	ok("the sensor finds the one behind you", g.pixel.dots.size() == 1 and g.hud.map.seen.has(behind.uid), "%d dots" % g.pixel.dots.size())
	g._pitch = 0.05
	ok("Pixel answers", g.pixel.call_() == "")
	for i in 60 * 8:
		await physics_frame
	await snap("team_3")
	ok("and marks them where you look", g.is_marked(far), "over %s" % str(g.plan_of(g.pixel._over).snappedf(0.1)))
	ok("not twice at once", g.pixel.call_() != "")
	print("TEAM %d failed" % bad)
	quit(bad)
