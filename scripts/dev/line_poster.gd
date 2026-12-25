extends SceneTree
## Takes the start screen's pictures (art/start_N.jpg) in the real town. Needs a window; a hidden one will do:
##   open -g -j -n -W -a /Applications/Godot.app --args --path <repo> --resolution 1920x1080 -s res://scripts/dev/line_poster.gd -- --line-hands --profile=test --quality=2 --render-scale=1 --tts-volume=0 --poster=<folder> [--only=1,3]

var Car: GDScript                    # loaded once the game runs: they need its autoloads
var Truck: GDScript

var g: Node
var m: Node
var cam: Camera3D
var out := ""


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s).timeout


## Time passes and everything is really drawn, even in a hidden window: smoke needs that.
func film(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame
		RenderingServer.force_draw(false)


func at(x: float, y: float, up := 0.0) -> Vector3:
	return m.at(x, y) + Vector3(0, up, 0)


## Somebody at a place, facing a compass direction (0 = north, 90 = east), crouching or not.
func man(u: Node, x: float, y: float, deg: float, crouch := false, pitch := 0.0) -> void:
	u.global_position = at(x, y, 0.1)
	u.velocity = Vector3.ZERO
	u.ctl["yaw"] = -deg_to_rad(deg)
	u.ctl["pitch"] = pitch
	u.ctl["crouch"] = crouch
	u.ctl["move"] = Vector2.ZERO
	u.rotation.y = -deg_to_rad(deg)


func wreck(kind: GDScript, x: float, y: float, deg: float) -> void:
	var a := deg_to_rad(deg)
	var c: Node = kind.new()
	g.add_child(c)
	c.setup(g, g.next_uid(), PackedVector3Array([at(x, y), at(x + sin(a) * 5.0, y + cos(a) * 5.0)]))
	c.start()
	c._blow_up("test")


func pet(kind: String, x: float, y: float, deg: float, st: Dictionary) -> void:
	var A: GDScript = load("res://scripts/battle/models_animal.gd")
	var n: Node3D = A.build(kind, 0)
	g.add_child(n)
	n.global_position = at(x, y)
	n.rotation.y = -deg_to_rad(deg)
	for i in 60:
		A.animate(n, st.merged({"speed": 0.0}), 1.0 / 30.0)


func look(from: Vector3, to: Vector3, fov: float) -> void:
	cam.look_at_from_position(from, to, Vector3.UP)
	cam.fov = fov


func snap(n: int) -> void:
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/start_%d.jpg" % [out, n], 0.9)


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await process_frame
	g = current_scene
	m = g.mission
	Car = load("res://scripts/line/car.gd")
	Truck = load("res://scripts/line/truck.gd")
	var st: Node = root.get_node("Settings")
	out = st.arg("poster")
	var only: PackedStringArray = st.arg("only", "1,2,3,4").split(",")
	await wait(0.5)
	m._skip_to(3)
	m.set_physics_process(false)
	g.playing = false
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	g.hud.visible = false
	g.calls.set_process(false)
	cam = Camera3D.new()
	cam.far = 4000.0
	g.add_child(cam)
	cam.current = true
	g.view.visible = false
	g.view.process_mode = Node.PROCESS_MODE_DISABLED
	g.me.model.visible = true
	g.me.is_player = false
	var us: Array = [g.me] + g.squad()
	g.fx.full_detail = true
	if "1" in only:          # down Baker Street into the sunrise: the squad moves up past a burning truck
		wreck(Truck, 118.5, 112.0, 248.0)
		man(us[0], 104.6, 108.7, 88, false)
		man(us[1], 107.2, 111.9, 84, true)
		man(us[2], 102.4, 111.2, 95, false)
		man(us[3], 110.6, 108.5, 80, true)
		man(us[4], 112.4, 114.2, 100, false)
		look(at(98.4, 109.4, 0.75), at(114, 111.6, 2.1), 50)
		await film(6.0)
		await snap(1)
	if "2" in only:          # the square: the armoured car burns at the top of the steps, the fort behind
		wreck(Car, 134.5, 148.6, 215.0)
		g.fx.wreck_fire(at(102, 199, 2.0), 7.0, 200.0)
		man(us[0], 133.2, 133.4, 6, false)
		man(us[1], 136.4, 135.6, 2, true)
		man(us[2], 138.6, 133.0, 352, false)
		man(us[3], 130.2, 136.0, 14, true)
		man(us[4], 141.4, 136.2, 340, false)
		look(at(132.4, 128.8, 0.9), at(134.2, 146, 4.4), 56)
		await film(6.0)
		await snap(2)
	if "3" in only:          # from the fort wall over the whole town to the sea
		for q in [[92, 196], [102, 199], [112, 202]]:
			g.fx.wreck_fire(at(q[0], q[1], 1.0), 2.2, 200.0)
		g.fx.wreck_fire(at(150, 146, 1.0), 6.0, 200.0)
		g.fx.wreck_fire(at(180, 58, 1.0), 6.0, 200.0)
		look(at(70, 214, 13.0), at(168, 100, 2.0), 58)
		await film(7.0)
		await snap(3)
	if "4" in only:          # the landing: the boats, the beach, smoke over the town
		g.fx.wreck_fire(at(131, 150, 1.0), 8.0, 200.0)
		g.fx.wreck_fire(at(102, 199, 1.0), 8.0, 200.0)
		man(us[0], 24.6, 44.6, 34, false)
		man(us[1], 27.4, 45.4, 42, false)
		man(us[2], 22.6, 47.4, 28, true)
		man(us[3], 30.6, 44.8, 50, true)
		man(us[4], 28.6, 41.8, 20, false)
		look(at(20.6, 40.4, 1.0), at(46, 74, 7.0), 54)
		await film(7.0)
		await snap(4)
	if "5" in only:          # level 3 (--line-level=3 --only=5): Bruno and the squad below the hotel, in the snow
		for n in g.find_children("saint_bernard*", "Node3D", true, false):          # (the level has put its own there)
			n.visible = false
		pet("saint_bernard", 99.4, 74.6, 128.0, {"sit": true})
		man(us[0], 97.6, 73.4, 40, false)
		man(us[1], 98.6, 76.6, 20, true)
		man(us[2], 94.6, 74.6, 330, false)
		man(us[3], 101.4, 77.4, 60, false)
		man(us[4], 95.6, 78.6, 350, true)
		look(at(103.4, 71.0, 1.0), at(95.4, 77.6, 2.7), 60)
		await film(5.0)
		await snap(5)
	if "6" in only:          # level 4 (--line-level=4 --only=6): the airfield, two helicopters burn
		g.fx.wreck_fire(at(124, 150, 1.0), 6.0, 200.0)
		g.fx.wreck_fire(at(152, 150, 1.0), 5.0, 200.0)
		pet("giant_rat", 101.3, 128.2, 60.0, {"alert": true})
		man(us[0], 102.6, 129.6, 50, false)
		man(us[1], 100.2, 131.0, 62, true)
		man(us[2], 105.4, 128.4, 45, false)
		man(us[3], 99.0, 127.4, 58, false)
		man(us[4], 107.0, 131.6, 38, true)
		look(at(96.8, 124.6, 0.75), at(120, 146, 4.6), 54)
		await film(7.0)
		await snap(6)
	quit()

