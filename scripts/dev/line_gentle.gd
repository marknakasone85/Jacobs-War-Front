extends SceneTree
## 9-year-olds play this: checks that nothing violent is on the screen, and takes pictures of the moments that could be.
##   -s res://scripts/dev/line_gentle.gd -- --line-hands --profile=test --difficulty=easy [--looks=<folder>]

var g: Node
var out := ""
var bad := 0


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	bad += 0 if good else 1


func wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func snap(n: String) -> void:
	if out != "":
		for i in 3:
			await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	var st: Node = root.get_node("Settings")
	out = st.arg("looks")
	var m: Node = g.mission
	await wait(0.4)
	m._skip_to(4)
	m.set_physics_process(false)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	st.set("blood", true)
	var z: Node = m._put("e_rifle", "guard", m.at(131.0, 121.5), Vector3(0, 0, 1))
	await wait(0.3)
	z.take_hit(9999.0, g.me.global_position, g.me.uid, z.chest(), "bullet")
	await wait(3.0)
	ok("REALISTIC: he's still there, and it left a mark", is_instance_valid(z) and g.shots._pools.any(func(d): return d.visible))
	g.hud.toggle_pause()
	await process_frame
	await snap("0_esc_menu")
	var fam: Array = get_nodes_in_group("version_pick").filter(func(b): return b.is_visible_in_tree() and not b.get_meta("real"))
	ok("the Esc menu has the FAMILY button", fam.size() == 1)
	fam[0].pressed.emit()
	ok("it's lit up now, and the other isn't", fam[0].button_pressed and get_nodes_in_group("version_pick").filter(func(b): return b.is_visible_in_tree() and b.button_pressed).size() == 1)
	g.hud.toggle_pause()
	await wait(0.3)
	ok("FAMILY: switched in the middle of a game, everything on the ground is gone", st.blood == false and not is_instance_valid(z) and not g.shots._pools.any(func(d): return d.visible))
	g.playing = false
	var me: Node = g.me
	me.global_position = m.at(131, 117) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = -0.05
	for u in g.squad():
		u.global_position = m.at(121 + randf() * 3.0, 112) + Vector3(0, 0.3, 0)
	var a: Node = m._put("e_rifle", "guard", m.at(130.0, 121.5), Vector3(0, 0, 1))
	var b: Node = m._put("e_armor", "guard", m.at(132.4, 122.5), Vector3(0, 0, 1))
	await wait(0.6)
	await snap("1_before")
	a.take_hit(9999.0, me.global_position, me.uid, a.global_position + Vector3(0, 1.6, 0), "bullet")
	b.take_hit(9999.0, b.global_position + Vector3(1, 0, 1), me.uid, b.chest(), "blast")
	await wait(0.25)
	await snap("2_hit")
	await wait(0.5)
	await snap("3_out")
	await wait(0.6)
	await snap("4_puff")
	await wait(0.8)
	ok("nobody lies about", not is_instance_valid(a) and not is_instance_valid(b) and g.fighters.filter(func(u): return not u.alive).is_empty())
	ok("no stains", not g.shots._pools.any(func(d): return d.visible))
	await snap("5_gone")
	# one of ours needs a hand
	var s: Node = g.squad()[0]
	s.global_position = m.at(130.4, 120.4) + Vector3(0, 0.2, 0)
	s.rotation.y = PI
	await wait(0.2)
	s._go_down()
	await wait(1.2)
	await snap("6_needs_a_hand")
	s.get_up(1.0)
	# you're hit, and down
	g.playing = true
	me.take_hit(60.0, me.global_position + Vector3(6, 0, -6), 0, me.chest(), "bullet")
	await wait(0.15)
	await snap("7_you_hit")
	me._go_down()
	await wait(0.8)
	await snap("8_you_down")
	me.get_up(1.0)
	await wait(0.4)
	# the quiet tag
	var c: Node = m._put("e_rifle", "guard", me.global_position + Vector3(0.1, 0, -1.7), Vector3(0, 0, -1))
	await wait(0.2)
	g.stab()
	await wait(0.13)
	await snap("9_tag")
	await wait(0.2)
	ok("the tag works, without a blade", not c.alive and not g.view._blade.visible)
	# words nobody should read or hear
	var words := ["blood", "bleed", "kill", "dead", "die ", "died", "knife", "wound", "corpse", " stab "]
	var found := []
	for f in ["calls", "hud", "keys", "map", "start", "levels", "truck", "finds", "mission_harbour", "mission_rooftops", "mission_avalanche", "mission_airfield", "mission_base"]:
		for l in FileAccess.get_file_as_string("res://scripts/line/%s.gd" % f).split("\n"):
			if l.strip_edges().begins_with("#"):
				continue
			if l.contains("Settings.blood"):          # has a gentle twin
				continue
			for t in l.split("\"").slice(1):
				if t.contains(" ") and not t.contains("("):
					for w in words:
						if t.to_lower().contains(w):
							found.append(f + ": " + t.left(60))
	ok("no harsh words", found.is_empty(), str(found.slice(0, 6)))
	print("GENTLE %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
