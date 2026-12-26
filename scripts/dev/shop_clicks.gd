extends SceneTree
## The team room with the real mouse: every button that isn't grey must do something when it's clicked, whichever way you came in.
##   godot --headless --path . -s res://scripts/dev/shop_clicks.gd -- --profile=test_shop [--from-level] [--size=1600x900]
## --play-first: really to the end of a level or a hunt, and then with "Spend your coins" (--evening: from the start screen on, as a person would).
## (team_show.gd calls the buttons directly: it would never notice that a click doesn't arrive.)

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	if not good:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## What lies on top at a point of the window (the last one drawn that wants the mouse).
func top(n: Node, at: Vector2) -> Control:
	var best: Control = null
	for c in n.get_children(true):
		if c is Control and not (c as Control).is_visible_in_tree():
			continue
		var x := top(c, at)
		if x:
			best = x
	if best == null and n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE and (n as Control).get_global_rect().has_point(at):
		best = n
	return best


func click(b: Control, where := Vector2(0.5, 0.5)) -> void:
	var at := b.get_global_transform_with_canvas() * (b.size * where)
	at = root.get_final_transform() * at if root.content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED else at
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	await frames(2)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await frames(3)


func _run() -> void:
	await process_frame
	var st: Node = root.get_node("Settings")
	var pr: Node = root.get_node("Profile")
	var Gear: GDScript = load("res://scripts/line/gear.gd")
	var Arms: GDScript = load("res://scripts/line/arms.gd")
	if st.has_arg("size"):
		var s: PackedStringArray = st.arg("size").split("x")
		root.size = Vector2i(int(s[0]), int(s[1]))
	if st.has_arg("play-first"):
		await _after_a_level(st, pr, Gear)
		return
	if st.has_arg("from-level"):
		Engine.set_meta("line_team_room", true)
		load("res://scripts/line/version.gd").asked = true
	change_scene_to_file("res://scenes/line_start.tscn")
	await frames(30)
	var start: Node = current_scene
	print("SHOP window %s, view %s, coins %d" % [root.size, root.get_visible_rect().size, Gear.cash()])
	print("SHOP on the start screen: %s" % str(start.get_children().map(func(c): return "%s(%s)" % [c.name, c.get_class()])))
	if start.has_node("VersionPopup"):
		print("SHOP the question FAMILY or REALISTIC is up")
		if not st.has_arg("popup-stays"):
			await click(start.find_child("Pick_FAMILY", true, false))
			await frames(20)
	if not st.has_arg("from-level"):
		for b in start.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("TEAM ROOM"):
				await click(b)
	await frames(60)
	var room: Node = null
	for c in start.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("team_room.gd"):
			room = c
	ok("the team room is open", room != null)
	if room:
		await _buy(room, pr, Gear)
	print("SHOP done, %d wrong" % bad)
	st.quit_game()


func _find_room(n: Node) -> Node:
	for c in n.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("team_room.gd"):
			return c
		var x := _find_room(c)
		if x:
			return x
	return null


## Really to the end of a level or a hunt, alone or with friends, and from there into the room with the button that's on the screen.
func _after_a_level(st: Node, pr: Node, Gear: GDScript) -> void:
	if st.has_arg("evening"):
		change_scene_to_file("res://scenes/line_start.tscn")
		for i in 200:
			await frames(3)
			if current_scene and current_scene.has_node("VersionPopup"):
				break
		await frames(20)
		await click(current_scene.find_child("Pick_FAMILY", true, false))
		await frames(20)
		print("SHOP the evening begins, asked %s" % str(load("res://scripts/line/version.gd").asked))
	change_scene_to_file("res://scenes/line_start.tscn" if st.has_arg("wifi-host") else "res://scenes/line.tscn")
	var g: Node = null
	while g == null or not is_instance_valid(g.get("mission")) or g.get("me") == null or not g.get("playing"):
		await process_frame
		g = current_scene
		if g and g.get("mission") and is_instance_valid(g.mission) and g.mission.has_method("skip"):
			g.mission.skip()
	await frames(60)
	print("SHOP in the level, step %d, wire %s, coins %d" % [g.mission.step, str(g.wire != null), Gear.cash()])
	g.mission._finish()
	var b: Button = null
	for i in 1200:
		await frames(3)
		if i % 20 == 10:
			for down in [true, false]:
				var e := InputEventKey.new()
				e.keycode = KEY_SPACE
				e.physical_keycode = KEY_SPACE
				e.pressed = down
				Input.parse_input_event(e)
				await frames(2)
		var on: Node = current_scene if is_instance_valid(current_scene) else root
		for x in root.find_children("*", "Button", true, false):
			if (x as Button).text.begins_with("Spend your coins") and (x as Button).is_visible_in_tree():
				b = x
		if b:
			break
	ok("the results are there", b != null)
	if b == null:
		st.quit_game()
		return
	await frames(20)
	print("SHOP results: coins %d, paused %s, mouse %d" % [Gear.cash(), str(paused), Input.mouse_mode])
	var was: Node = current_scene
	await click(b)
	for i in 400:          # (the start screen takes a moment)
		await frames(2)
		if current_scene != was and current_scene != null or _find_room(root):
			break
	await frames(60)
	var room := _find_room(root)
	if room == null:
		print("SHOP instead: %s, asked %s, wish %s" % [str(current_scene.get_children().map(func(c): return "%s(%s)" % [c.name, c.get_class()])) if current_scene else "no scene", str(load("res://scripts/line/version.gd").asked), str(Engine.has_meta("line_team_room"))])
		if current_scene and current_scene.has_node("VersionPopup"):
			await click(current_scene.find_child("Pick_FAMILY", true, false))
			await frames(60)
			room = _find_room(root)
			print("SHOP after picking a version: the room is %s, wish %s" % ["open" if room else "NOT open", str(Engine.has_meta("line_team_room"))])
	ok("the team room is open", room != null, "paused %s" % str(paused))
	if room:
		await _buy(room, pr, Gear)
	print("SHOP done, %d wrong" % bad)
	st.quit_game()


func _buy(room: Node, pr: Node, Gear: GDScript) -> void:
	var state := func() -> String: return str(pr.data["line_gear"]) + str(pr.data["line_arms"]) + str(room._gun)
	for q in [["gear", ["Buy_sensor", "Buy_pockets", "Buy_drone", "Buy_plates"]], ["arms", ["Gun_rifle", "Part_suppressor", "Part_x3", "Part_laser", "Gun_mg", "Gun_side", "Side_p45", "Side_wheel"]]]:
		await click(room.find_child("Tab_" + q[0], true, false))
		await frames(6)
		ok("the page %s opens" % q[0], room._page == q[0], room._page)
		var k := 0
		for n: String in q[1]:
			var b: Button = room.find_child(n, true, false)
			if b == null:
				ok("there's a %s" % n, false)
				continue
			k += 1
			var list: ScrollContainer = room._list.get_parent()
			if not n.begins_with("Gun_") and not list.get_global_rect().encloses(b.get_global_rect()):          # further down: a person turns the wheel first
				list.ensure_control_visible(b)
				await frames(4)
				print("SHOP %s is further down: scrolled to %d" % [n, list.scroll_vertical])
			var c0: int = Gear.cash()
			var before: String = state.call()
			var word := b.text
			var grey := b.disabled
			var cell: Control = b.get_parent().get_parent() if not n.begins_with("Gun_") else null
			var by_name := cell != null and k % 2 == 0          # on the name, not on the button
			if by_name:
				await click(cell, Vector2(0.25, 0.35))
			else:
				await click(b)
			await frames(4)
			if not is_instance_valid(room):
				ok("the room is still open after a click on %s" % n, false)
				return
			var note: String = room._note.text
			if grey:
				ok("%s (%s): it says why not" % [n, word], state.call() == before and Gear.cash() == c0 and ("more coins" in note or "already" in note), note)
			elif not n.begins_with("Gun_") or room._gun != n.trim_prefix("Gun_"):
				ok("a click on %s %s (%s)" % ["the name of" if by_name else "the button", n, word], state.call() != before, "coins %d -> %d. %s" % [c0, Gear.cash(), note])
				ok("and it's paid once", c0 - Gear.cash() == (int(word.get_slice("  ", 1)) if word.begins_with("BUY") else 0), "%d" % (c0 - Gear.cash()))
