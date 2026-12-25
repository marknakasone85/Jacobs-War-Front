extends SceneTree
## Flash and the giant sloth slap, in the harbour square: -s res://scripts/dev/slap_show.gd -- --line-hands --profile=test
##   [--looks=<folder>] [--family]
var g: Node
var m: Node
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
		await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9)


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	var set_: Node = root.get_node("Settings")
	set_.set("blood", not set_.has_arg("family"))
	out = set_.arg("looks")
	await wait(0.4)
	m._skip_to(4)
	m.set_physics_process(false)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var me: Node = g.me
	me.global_position = m.at(131, 116) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = -0.06
	g.calm = true
	var f: Node3D = (load("res://scripts/line/sloth.gd") as GDScript).new()
	g.add_child(f)
	f.setup(g, m.at(129.5, 114))
	var foe: Node = m._put("e_armor", "guard", m.at(131, 121.5), Vector3(0.6, 0, 1))
	var other: Node = m._put("e_rifle", "guard", m.at(135, 125), Vector3(0, 0, 1))
	await wait(0.6)
	var w: Dictionary = f.look()
	ok("looking at him works", w.get("kind", "") == "soldier", f.hint())
	ok("one leaf, off he goes", f.order(w if not w.is_empty() else {"kind": "soldier", "ref": foe, "pos": foe.global_position}) == "" and f.leaves == 4)
	var t := 0.0
	while f.job != "slap" and t < 14.0:
		await wait(0.1)
		t += 0.1
		if f.job == "tiptoe" and absf(t - 1.6) < 0.06:
			await snap("slap_0_tiptoe")
	ok("he tiptoes up to him", f.job == "slap", "after %.1f s" % t)
	for i in 6:
		await wait([0.5, 0.6, 0.55, 0.19, 0.12, 0.35][i])
		await snap("slap_%d" % (i + 1))
	ok("SLAP", not foe.alive and foe.last_how == "sloth")
	ok("stars", f._stars.size() == 1)
	await wait(1.4)
	await snap("slap_7_stars")
	ok("the other one runs", not other.alive or g.clock < other.brain._scared_until + 2.0)
	await wait(4.5)
	ok("he's back with you", f.job == "idle", f.job)
	f.leaves = 0
	ok("no leaf, no slap", f.order({}) != "")
	print("SLAP %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
