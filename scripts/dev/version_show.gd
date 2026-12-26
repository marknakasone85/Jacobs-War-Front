extends SceneTree
## The question at the start: REALISTIC or FAMILY. Presses real keys and checks what happens.
##   -s res://scripts/dev/version_show.gd -- --profile=test [--looks=<folder>]
var Version: GDScript          # loaded late: it needs the autoloads
var bad := 0
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	bad += 0 if good else 1


func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await process_frame


func look(n: String) -> void:
	for i in 20:
		await process_frame
	if out != "":
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


func open() -> Node:
	change_scene_to_file("res://scenes/line_start.tscn")
	for i in 12:
		await process_frame
	return current_scene


func _run() -> void:
	await process_frame
	Version = load("res://scripts/line/version.gd")
	var st: Node = root.get_node("Settings")
	out = st.arg("looks")
	for real in [false, true]:
		Version.asked = false
		st.version_chosen = false
		st.blood = true
		var s: Node = await open()
		ok("it asks at the beginning", s.has_node("VersionPopup") and s._about == null)
		await look("v_popup_%s" % ("r" if real else "f"))
		var at := root.gui_get_focus_owner()
		ok("the first time FAMILY has the focus", at != null and at.name == "Pick_FAMILY", str(at))
		if real:
			await key(KEY_RIGHT)
		await key(KEY_ENTER)
		for i in 10:
			await process_frame
		ok("one key press picks %s" % Version.NAMES[real], st.blood == real and Version.asked and not s.has_node("VersionPopup"))
		ok("then the start screen comes", s._about != null and s._buttons.text.contains("knife") == real)
		ok("only pictures that fit", s._back._pics.size() == (13 if real else 10), str(s._back._pics.size()))
		await look("v_start_%s" % ("r" if real else "f"))
		s = await open()
		ok("it doesn't ask again the same evening", not s.has_node("VersionPopup") and s._about != null)
		var other: Array = get_nodes_in_group("version_pick").filter(func(b): return b.get_meta("real") != real)
		other[0].pressed.emit()
		await process_frame
		ok("the buttons on the start screen change it", st.blood != real and s._buttons.text.contains("knife") != real)
	print("VERSION %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
