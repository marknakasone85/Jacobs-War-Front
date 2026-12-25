extends SceneTree
## Checks the pieces the later levels share (fixed guns, helicopters, weather, the wire, marking), in the harbour town:
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/line_parts.gd -- --line-hands --profile=test --difficulty=easy --no-fx
## With --looks=<folder> (and a window) it takes pictures instead of checking.

var g: Node
var m: Node
var bad := 0
var out := ""


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	if not good:
		bad += 1


func wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func snap(n: String) -> void:
	if out == "":
		return
	RenderingServer.force_draw(false)          # a hidden window hardly gets any drawing time of its own
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


func tap_(action: String) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.05)


## Switches the sun and the sky down, for pictures of the night eyes.
func dark(on: bool) -> void:
	for l in g.find_children("*", "DirectionalLight3D", true, false):
		if on:
			l.set_meta("was", l.light_energy)
			l.light_energy = 0.012
		else:
			l.light_energy = l.get_meta("was")
	var env: Environment = null
	for w in g.find_children("*", "WorldEnvironment", true, false):
		env = w.environment
	if env:
		if on:
			env.set_meta("was", [env.background_energy_multiplier, env.ambient_light_energy])
			env.background_energy_multiplier = 0.015
			env.ambient_light_energy = 0.03
		else:
			env.background_energy_multiplier = env.get_meta("was")[0]
			env.ambient_light_energy = env.get_meta("was")[1]
	await wait(0.4)


func calm() -> void:
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	out = root.get_node("Settings").arg("looks")
	await wait(0.5)
	m._skip_to(4)
	m.set_physics_process(false)
	calm()
	var me: Node = g.me
	me.max_hp = 100000.0
	me.hp = me.max_hp
	# a fixed gun
	var gun: Node = m.add_mount("aa", m.at(131, 118), 0.0, PI)
	me.global_position = m.at(131, 116.4) + Vector3(0, 0.3, 0)
	await wait(0.4)
	Input.action_press("use")
	await wait(0.6)
	Input.action_release("use")
	ok("E takes the gun", g.mounted == gun and gun.who == me)
	await wait(0.2)
	g._yaw = 0.3
	g._pitch = 0.5
	await wait(0.1)
	ok("the mouse turns it", absf(angle_difference(gun._yaw, 0.3)) < 0.02 and absf(gun._pitch - 0.5) < 0.02)
	Input.action_press("fire")
	await wait(1.0)
	ok("a click fires, and it gets warm", gun.heat > 0.1, "%.2f" % gun.heat)
	var hottest := false
	for i in 420:
		await physics_frame
		hottest = hottest or gun.hot
	ok("too long, and it's too hot", hottest)
	Input.action_release("fire")
	await wait(3.0)
	ok("it cools down again", not gun.hot and gun.heat < 0.4, "%.2f" % gun.heat)
	# a helicopter
	var h: Node = m.add_heli(m.at(131, 128) + Vector3.ZERO, m.at(131, 128) + Vector3(90, 30, -60), 40.0, 22.0)
	await wait(6.0)
	ok("the helicopter comes and stays up", h.alive and h.global_position.y > 20.0 and h.global_position.distance_to(m.at(131, 128)) < 75.0, "%.0f m away, %.0f up" % [h.global_position.distance_to(m.at(131, 128)), h.global_position.y])
	for i in 200:
		var to: Vector3 = h.chest() - gun.eye()
		g._yaw = atan2(-to.x, -to.z)
		g._pitch = atan2(to.y, Vector2(to.x, to.z).length())
		if i == 60:
			await snap("aa_gun")
		Input.action_press("fire") if not gun.hot else Input.action_release("fire")
		await physics_frame
		if not h.alive:
			break
	var left: float = h.hp
	ok("the anti-air gun hurts it", left < h.max_hp * 0.8, "%.0f of %.0f left" % [left, h.max_hp])
	Input.action_release("fire")
	if h.alive:
		h.take_hit(9999.0, me.global_position, me.uid, h.chest(), "blast")
	await wait(1.0)
	await snap("heli_falls")
	await wait(7.0)
	ok("it comes down and burns", h._mode == "down" and h._glow != null and h.global_position.y < 25.0, "%s at %.0f" % [h._mode, h.global_position.y])
	Input.action_press("use")
	await wait(0.2)
	Input.action_release("use")
	await wait(0.3)
	ok("E lets go of the gun", g.mounted == null and me.is_physics_processing())
	# enemies somebody has marked
	var hid: Node = m._put("e_rifle", "guard", m.at(196, 146), Vector3(1, 0, 0))
	await wait(0.3)
	var n: int = g.mark_enemies(m.at(190, 146), 20.0, 3.0)
	await wait(0.6)
	ok("a marked enemy shows on the map through walls", n == 1 and g.is_marked(hid) and g.hud.map.seen.has(hid.uid))
	await wait(3.0)
	ok("and is forgotten again", not g.is_marked(hid))
	calm()
	# bullets do hurt a truck, but only scratch the armoured car
	me.global_position = m.at(131, 130) + Vector3(0, 0.3, 0)
	var tr: Node = m._truck("east", 6, m.at(131, 128))
	await wait(0.3)
	tr._s = tr._len - 1.0
	await wait(1.5)
	tr.hp = tr.max_hp
	var hp1: float = tr.hp
	for i in 30:
		var from: Vector3 = m.at(140, 141) + Vector3(0, 3.0, 0)
		g.shots.fire_from(me, me.guns[0], 0.2, from, (tr.chest() - from).normalized(), null)
	ok("bullets hurt a truck", tr.hp < hp1 - 60.0, "%.0f of %.0f after 30 bullets" % [tr.hp, hp1])
	for i in 90:
		var from2: Vector3 = m.at(140, 141) + Vector3(0, 3.0, 0)
		if tr.alive:
			g.shots.fire_from(me, me.guns[0], 0.2, from2, (tr.chest() - from2).normalized(), null)
	ok("enough of them stop it, and it burns", not tr.alive and tr._glow != null)
	calm()
	# the wire
	var top: Vector3 = m.at(131, 160) + Vector3(0, 6.0, 0)
	var end: Vector3 = m.at(131, 122) + Vector3(0, 2.2, 0)
	m.set_physics_process(true)
	m.add_wire(top, end)
	me.global_position = top - Vector3(0, 2.0, 0)
	me.set_physics_process(false)
	await wait(0.1)
	m._slide_down({"a": top, "b": end})
	await wait(1.2)
	ok("you hang on the wire", m.sliding(me), "%.0f m from the bottom" % me.global_position.distance_to(end))
	await snap("wire")
	await wait(6.0)
	ok("and get off at the bottom", not m.sliding(me) and me.is_physics_processing() and me.global_position.distance_to(end) < 6.0, "%.1f m" % me.global_position.distance_to(end))
	m.set_physics_process(false)
	# drones
	me.global_position = m.at(131, 120) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	g._pitch = 0.35
	calm()
	for u in g.squad():
		u.global_position = m.at(131, 95) + Vector3(randf() * 3.0, 0.3, 0)
		u.set_physics_process(false)
		u.brain.mode = "still"
		g.fighters.erase(u)
	var ds: Node = m.add_drone("scout", m.at(131, 138) + Vector3(0, 12, 0))
	var dg: Node = m.add_drone("gun", m.at(125, 136) + Vector3(0, 8, 0))
	await wait(3.0)
	ok("drones hover near you", ds.alive and dg.alive and ds.global_position.distance_to(me.global_position) < 24.0 and dg.global_position.y > me.global_position.y + 2.0, "%.0f m, %.0f m" % [ds.global_position.distance_to(me.global_position), dg.global_position.distance_to(me.global_position)])
	await snap("drones")
	ds.take_hit(80.0, me.global_position, me.uid, ds.global_position, "bullet")
	ok("two good hits bring one down", not ds.alive)
	dg.take_hit(80.0, me.global_position, me.uid, dg.global_position, "bullet")
	var h0: float = me.hp
	m.add_drone("bomb", m.at(131, 145) + Vector3(0, 12, 0))
	var low := h0
	var took := 0.0
	while took < 14.0 and not g.foes().is_empty():
		await wait(0.1)
		took += 0.1
		low = minf(low, me.hp)
	await wait(0.3)
	low = minf(low, me.hp)
	ok("a bomb drone comes at you", low < h0 and g.foes().is_empty(), "health -%.0f after %.1f s, you at %s, %d left%s" % [h0 - low, took, str(me.global_position.snappedf(0.1)), g.foes().size(),
		"" if g.foes().is_empty() else " at " + str(g.foes()[0].global_position.snappedf(0.1))])
	# mines
	var mi: Node3D = g.mines
	var at_: Vector3 = m.at(131, 124)
	mi.add(at_)
	mi.add(m.at(131, 126))
	ok("a mine isn't on the map until something finds it", mi.known_near(at_, 1.0) == Vector3.INF)
	ok("the rat's nose finds them", mi.mark_near(at_, 8.0) == 2 and mi.known_near(at_, 1.0) != Vector3.INF)
	g._pitch = -0.35
	await wait(0.2)
	await snap("mines")
	h0 = me.hp
	me.global_position = at_ + Vector3(0, 0.1, 0)
	await wait(1.2)
	ok("step on one: click, bang", me.hp < h0 and mi.list.size() <= 1, "health -%.0f" % (h0 - me.hp))
	# night eyes
	g._pitch = 0.05
	g.playing = false
	m._put("e_rifle", "guard", m.at(129, 131), Vector3(0, 0, 1))
	m._put("e_armor", "guard", m.at(133, 134), Vector3(0, 0, 1))
	g.night.next()
	ok("no night eyes unless the level gives them", g.night.mode == 0)
	g.night.have = true
	await tap_("night")
	ok("N: green", g.night.mode == 1)
	await wait(0.3)
	await dark(true)
	await snap("night_green")
	await tap_("night")
	ok("N again: thermal", g.night.mode == 2)
	await wait(0.9)
	await snap("night_thermal")
	await dark(false)
	await tap_("night")
	ok("and back to your own", g.night.mode == 0)
	calm()
	g.playing = true
	# ice
	me.global_position = m.at(131, 118) + Vector3(0, 0.3, 0)
	g._yaw = 0.0
	await wait(0.3)
	Input.action_press("forward")
	await wait(0.8)
	Input.action_release("forward")
	var s0: Vector3 = me.global_position
	await wait(1.0)
	var dry: float = s0.distance_to(me.global_position)
	g.ice = [[131.0, 124.0, 14.0]]
	me.global_position = m.at(131, 118) + Vector3(0, 0.3, 0)
	await wait(0.3)
	Input.action_press("forward")
	await wait(1.6)
	Input.action_release("forward")
	s0 = me.global_position
	await wait(1.0)
	ok("you slide on ice", s0.distance_to(me.global_position) > dry + 0.5, "%.1f m, on stone %.1f m" % [s0.distance_to(me.global_position), dry])
	g.ice = []
	# the avalanche
	var av: Node3D = (load("res://scripts/line/avalanche.gd") as GDScript).new()
	g.add_child(av)
	var foe: Node = m._put("e_rifle", "guard", m.at(125, 138), Vector3(0, 0, 1))
	av.setup(g, 146.0, 100.0, 105.0, 155.0, 6.0)
	me.global_position = m.at(131, 112) + Vector3(0, 0.3, 0)
	await wait(1.8)
	ok("it comes closer and takes whoever it reaches", not foe.alive and av.gap(me.global_position) > 10.0, "%.0f m behind you" % av.gap(me.global_position))
	await snap("avalanche")
	av.stop()
	av.queue_free()
	# weather
	me.global_position = m.at(131, 120) + Vector3(0, 0.3, 0)
	g._yaw = 0.2
	g._pitch = 0.05
	for w in [["snow", 0.8], ["rain", 0.8], ["sand", 0.85]]:
		g.weather.start(w[0], w[1], Vector3(4, 0, 2) if w[0] != "sand" else Vector3(11, 0, 4))
		await wait(3.0)
		await snap("weather_" + str(w[0]))
		ok("%s hides what's far away" % w[0], g.see_far < 80.0, "%.0f m" % g.see_far)
		var sd: Node3D = g.weather
		for c in sd.get_children():
			c.queue_free()
	# somebody who never lets go of E at the wire gets down all the same
	var high: Vector3 = me.global_position + Vector3(0, 9.0, 0)
	var foot: Vector3 = m.level.near(me.global_position + Vector3(16, 0, 6)) + Vector3(0, 2.0, 0)
	m.set_physics_process(true)
	for i in 60:
		if i > 2 and not m._sliders.any(func(q): return q["who"] == me):
			break
		m._slide_down({"a": high, "b": foot})
		await wait(0.12)
	m.set_physics_process(false)
	ok("holding E on the wire doesn't start it again and again", me.global_position.distance_to(foot) < 5.0, "%.1f m from the bottom" % me.global_position.distance_to(foot))
	m._sliders.clear()
	print("PARTS %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
