extends SceneTree
## The gorilla troop in the harbour square (no walls to break there): follows you, throws soldiers, turns a truck over, rests,
## takes a banana. -s res://scripts/dev/troop_show.gd -- --line-hands --profile=test [--looks=<folder>]
const Troop := "res://scripts/line/troop.gd"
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
	await process_frame
	root.get_node("Settings").set("blood", true)          # (whoever is out stays, so they can be counted)
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	out = root.get_node("Settings").arg("looks")
	await wait(0.4)
	m._skip_to(4)
	m.set_physics_process(false)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var me: Node = g.me
	me.global_position = m.at(131, 112) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = -0.08
	var t: Node3D = (load(Troop) as GDScript).new()
	g.add_child(t)
	t.setup(g, [m.at(128, 118), m.at(133, 119), m.at(130, 120), m.at(126, 116), m.at(135, 116), m.at(133, 118)])
	await wait(1.0)
	await snap("1_home")
	ok("six of them", t.apes.size() == 6)
	g.view.calm = true
	await wait(0.7)
	g.view.offer()
	await wait(0.9)
	await snap("2_banana")
	g.view.calm = false
	await wait(1.4)
	t.friends = true
	for a in t.apes:
		if a["job"] != "ride":
			a["job"] = "follow"
	var from: Vector3 = me.global_position
	me.global_position = m.at(131, 100) + Vector3(0, 0.3, 0)
	await wait(6.0)
	var far: int = t.apes.filter(func(a): return (a["pos"] as Vector3).distance_to(me.global_position) > 11.0).size()
	ok("they follow you", far == 0, "%d far away, %s" % [far, str(t.apes.map(func(a): return snappedf((a["pos"] as Vector3).distance_to(me.global_position), 0.1)))])
	me.global_position = from
	await wait(5.0)
	g.calm = true                      # nobody of ours shoots: only the gorillas count
	g.playing = true
	var thrown := []
	var foes := []
	for i in 6:
		foes.append(m._put("e_rifle" if i != 2 else "e_armor", "guard", m.at(124 + i * 2.6, 131 + (i % 2) * 2.0), Vector3(0, 0, 1)))
	await wait(0.5)
	g._yaw = 0.0
	await wait(0.2)
	var w: Dictionary = t.look()
	ok("looking at soldiers works", w.get("kind", "") == "soldier", str(w.get("kind", "nothing")))
	if w.is_empty():
		w = {"kind": "soldier", "ref": foes[2], "pos": foes[2].global_position, "name": ""}
	ok("F sends them", t.order(w) == "" and t.wild_t > 0.0)
	for i in 8:
		await wait(0.55)
		await snap("3_wild_%d" % i)
	await wait(5.0)
	for u in foes:
		if is_instance_valid(u) and u.last_how == "gorilla":
			thrown.append(u)
	ok("soldiers thrown into the bushes", thrown.size() >= 5, "%d of 6 thrown" % thrown.size())
	ok("then they rest", t.wild_t <= 0.0 and t.rest_t > 0.0, "wild %.1f rest %.1f" % [t.wild_t, t.rest_t])
	ok("tired without a banana: no", t.order({}) != "")
	# a truck
	var roads: Array = (g.level_plan["trucks"] as Dictionary).keys()
	var h: Node = m._truck(roads[0], 4, m.at(131, 117))
	await wait(4.5)
	var had: int = t.bananas
	t.order({"kind": "truck", "ref": h, "pos": h.global_position, "name": ""})
	ok("a banana gets them going again", t.bananas == had - 1 and t.wild_t > 0.0)
	me.global_position = m.level.near(h.global_position + h.global_basis.x * 8.0 - h.global_basis.z * 9.0) + Vector3(0, 0.2, 0)
	var k := 0
	while is_instance_valid(h) and h.alive and k < 40:
		await wait(0.4)
		k += 1
		if is_instance_valid(h):
			var d: Vector3 = h.global_position - me.global_position
			g._yaw = atan2(-d.x, -d.z)
	await wait(0.5)
	await snap("4_tipping")
	await wait(1.2)
	await snap("5_tipped")
	ok("the truck lies on its side", is_instance_valid(h) and not h.alive and absf(h.global_basis.y.y) < 0.35, "after %.1f s" % (k * 0.4))
	print("TROOP %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
