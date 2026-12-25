extends SceneTree
## Pictures of the map, the button list and the orders (needs a window; a hidden one will do):
##   open -g -j -n -W -a /Applications/Godot.app --args --path <repo> --resolution 1600x900 -s res://scripts/dev/line_looks.gd -- --line-hands --profile=test --tts-volume=0 --looks=<folder>

var g: Node
var out := ""


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s).timeout


func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await process_frame
	g = current_scene
	var st: Node = root.get_node("Settings")
	out = st.arg("looks")
	var m: Node = g.mission
	await wait(0.6)
	m._skip_to(3)
	for u in g.foes().slice(0, 6):
		g.fighters.erase(u)
		u.queue_free()
	var me: Node = g.me
	me.max_hp = 9000.0
	me.hp = 9000.0
	me.global_position = m.at(100, 110) + Vector3(0, 0.3, 0)
	var i := 0
	for s in g.squad():
		s.global_position = m.at(94 + i * 2.5, 109 + i % 2 * 2) + Vector3(0, 0.3, 0)
		i += 1
	for q in [[116, 112], [122, 121], [128, 124]]:
		m._put("e_rifle", "guard", m.at(q[0], q[1]), Vector3(1, 0, 0))
	g._yaw = -PI * 0.5
	st.line_keys = true
	await wait(2.6)
	await snap("1_small_keys")
	st.line_keys = false
	g._yaw = 0.35
	g._pitch = 0.12
	g.orders.toggle()
	await wait(0.6)
	await snap("2_order_window")
	g._yaw = PI * 0.5
	g._pitch = -0.12
	await wait(0.5)
	await snap("3_order_street")
	g.orders.choose(1)
	await wait(2.0)
	g.hud.map._stay = true
	g.hud.map.big = true
	await wait(0.8)
	await snap("4_big")
	g.orders.toggle()
	g.hud.map.cursor = Vector2(131, 118)
	await wait(0.4)
	await snap("5_big_order")
	g.orders.choose(0)
	g.hud.map._stay = false
	g.hud.map.big = false
	g._yaw = -PI * 0.5
	await wait(1.5)
	await snap("6_sent")
	# the pause menu, the knife, the fort, a truck
	if not paused:
		g.hud.toggle_pause()
	for _n in 20:
		await process_frame
	await snap("7_pause")
	if paused:
		g.hud.toggle_pause()
	me.global_position = m.at(60, 110) + Vector3(0, 0.3, 0)
	g._pitch = 0.0
	m._put("e_rifle", "guard", m.at(61.9, 110.3), Vector3(1, 0, 0))
	await wait(0.4)
	g.stab()
	await wait(0.10)
	await snap("8_knife_a")
	await wait(0.02)
	await snap("8_knife_b")
	m._begin(6)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	me.global_position = m.at(92, 206) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5 + 0.9
	await wait(1.0)
	await snap("9_fort")
	me.global_position = m._battery() + Vector3(-3.4, 0.3, -1.0)
	g._yaw = -PI * 0.5
	g._pitch = -0.25
	await wait(0.6)
	await snap("9_guns")
	# the armoured soldier, close
	me.global_position = m.at(100, 110) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5
	g._pitch = 0.0
	g.playing = false
	m._put("e_armor", "guard", m.at(104.2, 110.8), Vector3(-1, 0, 0.25))
	m._put("e_rifle", "guard", m.at(104.6, 109.0), Vector3(-1, 0, 0))
	me.armor = me.max_armor * 0.6
	await wait(0.8)
	await snap("9_plates")
	g.playing = true
	m._begin(4)
	me.global_position = m.at(131, 141) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5 + 0.25
	g._pitch = 0.0
	var t: Node = m._truck("east", 8, m.at(131, 128))
	await wait(10.0)
	await snap("a_truck")
	await wait(3.0)
	await snap("b_truck_out")
	t.take_hit(9999.0, me.global_position, me.uid, t.chest(), "blast")
	await wait(3.5)
	await snap("c_truck_burns")
	me.global_position = m.at(131, 118) + Vector3(0, 0.3, 0)
	g._yaw = 0.25
	g._pitch = 0.12
	g.finds.drop(m.at(128, 129))
	for q in [["ammo", -0.7], ["grenade", 0.1], ["armor", 0.9]]:
		g.finds.add(q[0], m.at(131.0 + q[1], 120.6))
	await wait(5.2)
	await snap("d_drop")
	g._pitch = -0.5
	g._yaw = 0.0
	await wait(0.4)
	await snap("e_finds")
	m._begin(6)
	me.global_position = m.at(112, 206) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5
	g._pitch = 0.0
	m._t = 0.0
	await wait(0.3)
	m.on_blast(m._battery(), 9.0, me)
	await wait(1.4)
	await snap("f_fort_list")
	g.hud.map._stay = true
	g.hud.map.big = true
	await wait(0.8)
	await snap("g_fort_map")
	root.get_node("Settings").quit_game()
