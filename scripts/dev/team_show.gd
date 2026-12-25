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


## The gun that turns in the shop: is it there, and how long did it take?
func turned(what: String) -> void:
	var t := Time.get_ticks_msec()
	var room: Node = current_scene.find_child("TeamRoom", true, false)
	for c in current_scene.find_children("*", "Control", true, false):
		if c.has_method("_turn_out"):
			room = c
	while room and (not is_instance_valid(room._show) or not room._show.has_meta("size")) and Time.get_ticks_msec() - t < 15000:
		await process_frame
	ok("the gun in the shop: " + what, room != null and is_instance_valid(room._show) and room._show.has_meta("size"), "%d ms, %s" % [Time.get_ticks_msec() - t, str(room._show.get_meta("size")) if room and is_instance_valid(room._show) and room._show.has_meta("size") else "nothing"])
	await create_timer(0.4).timeout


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
		root.get_node("Settings").quit_game(1)
		return
	out = st.arg("looks")
	var Gear: GDScript = load("res://scripts/line/gear.gd")
	var V: GDScript = load("res://scripts/line/version.gd")
	V.asked = true
	pr.data["line_done"] = int(st.arg("done", "12"))
	pr.data["line_best"] = {"1": 3, "2": 3, "3": 2}
	pr.data["line_gear"] = {}
	pr.data["line_cash"] = 1200
	pr.data.erase("line_arms")
	change_scene_to_file("res://scenes/line_start.tscn")
	for i in 20:
		await process_frame
	current_scene._team_room()
	for i in 90:
		await process_frame
	await snap("team_1")
	var room: Control = current_scene.get_child(current_scene.get_child_count() - 1)
	ok("the team room opens", room.has_signal("closed"))
	ok("1200 coins to spend", Gear.cash() == 1200, str(Gear.cash()))
	for q in [["sensor", 900], ["drone", 450], ["boots", 150]]:
		var b: Button = room.find_child("Buy_" + q[0], true, false)
		ok("%s can be bought" % q[0], b != null and not b.disabled)
		if b:
			b.pressed.emit()
		await process_frame
		await process_frame
		ok("then %d are left" % q[1], Gear.cash() == q[1], str(Gear.cash()))
	var c: Button = room.find_child("Buy_plates", true, false)
	ok("what's too dear can't be bought", c != null and c.disabled and not Gear.buy("plates"))
	await snap("team_2")
	# the armoury
	var Arms: GDScript = load("res://scripts/line/arms.gd")
	pr.data["line_cash"] = 3000
	(room.find_child("Tab_arms", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	var press := func(n: String) -> bool:
		for x in room.find_children(n, "Button", true, false):
			if not x.is_queued_for_deletion() and not x.disabled:
				x.pressed.emit()
				return true
		return false
	ok("a suppressor can be bought", press.call("Part_suppressor") and Arms.owns("rifle", "suppressor") and Arms.fitted("rifle").get("muzzle", "") == "suppressor" and Gear.cash() == 2600, str(Gear.cash()))
	for i in 3:
		await process_frame
	ok("and taken off again, for nothing", press.call("Part_suppressor") and Arms.fitted("rifle").is_empty() and Gear.cash() == 2600)
	for i in 3:
		await process_frame
	press.call("Part_suppressor")
	for i in 3:
		await process_frame
	ok("a muzzle brake takes its place", press.call("Part_brake") and Arms.fitted("rifle")["muzzle"] == "brake" and Arms.owns("rifle", "suppressor") and Gear.cash() == 2350, str(Gear.cash()))
	for i in 3:
		await process_frame
	ok("the launcher goes under the rifle", press.call("Part_gl40") and Arms.fitted("rifle")["under"] == "gl40", str(Gear.cash()))
	for i in 20:
		await process_frame
	await turned("rifle with everything")
	await snap("team_0")
	press.call("Gun_side")
	for i in 3:
		await process_frame
	ok("a revolver", press.call("Side_wheel") and Arms.side() == "wheel" and Gear.cash() == 450, str(Gear.cash()))
	for i in 3:
		await process_frame
	ok("too dear is too dear", not Arms.buy_side("p57") and Gear.cash() == 450)
	await turned("pistols")
	await snap("team_4")
	for g2 in ["rifle", "sniper", "mg"]:
		room._gun = g2
		room._fill()
		room._turn_out()
		await turned(g2)
		await snap("gun_" + g2)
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
	root.get_node("Settings").quit_game(bad)
