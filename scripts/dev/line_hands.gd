extends SceneTree
## Plays with the real keys, the way a person would, and checks what happens (the auto player skips all of that):
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/line_hands.gd -- --line-hands --profile=test --kit=engineer --difficulty=easy --no-fx

var g: Node = null
var bad := 0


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


func tap(action: String, hold := 0.06) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	Input.action_press(action)
	await wait(hold)
	Input.action_release(action)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await wait(0.05)


func calm() -> void:
	for u in g.foes():
		if u.kit_id != "e_car":
			g.fighters.erase(u)
			u.queue_free()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	var m: Node = g.mission
	await wait(1.5)
	# the ride
	await tap("answer")
	ok("T does nothing in the boat", not g.hud._answers)
	await tap("up")
	await wait(0.5)
	ok("Space skips the ride", m.step == 1, "step %d" % m.step)
	calm()
	await wait(0.6)
	var me: Node = g.me
	# standing, crouching, jumping
	await tap("crouch")
	await wait(0.4)
	ok("C crouches", me.crouch > 0.9)
	var top: float = me.global_position.y
	Input.action_press("up")
	for i in 40:
		await physics_frame
		top = maxf(top, me.global_position.y)
	Input.action_release("up")
	ok("Space stands up without jumping", me.crouch < 0.1 and top - me.global_position.y < 0.15, "%.2f" % (top - me.global_position.y))
	await wait(0.2)
	top = me.global_position.y
	var y0 := top
	Input.action_press("up")
	for i in 20:
		await physics_frame
		top = maxf(top, me.global_position.y)
	Input.action_release("up")
	ok("Space jumps", top - y0 > 0.4, "%.2f m" % (top - y0))
	await wait(0.8)
	# walking
	var p0: Vector3 = me.global_position
	Input.action_press("forward")
	await wait(1.0)
	Input.action_release("forward")
	ok("W walks", p0.distance_to(me.global_position) > 2.5, "%.1f m" % p0.distance_to(me.global_position))
	# sights with a key and with a slow trigger
	await tap("zoom")
	ok("Q switches the sights on", g.sight_on)
	await tap("zoom")
	ok("Q switches them off", not g.sight_on)
	for v in [0.1, 0.3, 0.45, 0.6, 0.8, 1.0, 0.9, 0.95, 0.7, 0.4, 0.1, 0.0]:
		var j := InputEventJoypadMotion.new()
		j.axis = JOY_AXIS_TRIGGER_LEFT
		j.axis_value = v
		Input.parse_input_event(j)
		await wait(0.05)
	ok("one slow squeeze of the trigger is one press", g.sight_on)
	g.sight_on = false
	# shooting and reloading
	var a0: int = int(me.gun()["ammo"])
	await tap("fire", 0.2)
	ok("a click fires", int(me.gun()["ammo"]) < a0)
	await tap("reload")
	await wait(0.2)
	ok("R reloads", float(me.gun()["reload"]) > 0.0)
	await wait(4.0)
	# grenades
	var n0: int = me.grenades
	await tap("grenade")
	await wait(0.6)
	ok("F throws one grenade", me.grenades == n0 - 1 and g.shots._flying.size() == 1, "%d left, %d in the air" % [me.grenades, g.shots._flying.size()])
	await wait(5.0)
	n0 = me.grenades
	await tap("fire", 0.2)
	await tap("grenade", 0.03)
	await tap("reload", 0.03)
	await wait(0.5)
	ok("F then R loses nothing", n0 - me.grenades == g.shots._flying.size(), "%d gone, %d in the air" % [n0 - me.grenades, g.shots._flying.size()])
	await wait(6.0)
	n0 = me.grenades
	await tap("grenade", 0.03)
	await tap("grenade", 0.03)
	await wait(0.5)
	ok("F twice loses nothing", n0 - me.grenades == g.shots._flying.size(), "%d gone, %d in the air" % [n0 - me.grenades, g.shots._flying.size()])
	await wait(5.0)
	# bomb packs
	var s0: int = me.satchels
	me.hp = me.max_hp
	await tap("boom")
	if s0 > 0:
		ok("B puts a bomb pack down", me.satchels == s0 - 1 and g.shots.packs_of(me).size() == 1, "%d left" % me.satchels)
	else:
		ok("only engineers have bomb packs", g.shots.packs_of(me).is_empty())
	Input.action_press("back")
	Input.action_press("sprint")
	await wait(4.0)
	Input.action_release("back")
	Input.action_release("sprint")
	var hp0: float = me.hp
	await tap("boom")
	ok("B again sets it off", g.shots.packs_of(me).is_empty(), "health %.0f -> %.0f" % [hp0, me.hp])
	# wounded: no working, and U doesn't hurt
	me.hp = me.max_hp
	await tap("unstuck")
	await wait(0.3)
	ok("U doesn't hurt", me.hp > me.max_hp - 1.0)
	for u in g.squad():
		u._die(Vector3.ZERO, "test", false)
	await wait(0.2)
	me._go_down()
	ok("nobody left: a short wait", me.bleed <= 7.0, "%.0f s" % me.bleed)
	Input.action_press("use")
	await wait(0.5)
	Input.action_release("use")
	ok("E does nothing while you're down", g.use_t == 0.0)
	await wait(1.4)
	await tap("up")
	await wait(0.3)
	ok("Space brings you back with a whole squad", me.active() and g.squad().size() == 4, "%d" % g.squad().size())
	# run past everybody to the square
	calm()
	m._begin(3)
	await wait(0.3)
	var skipped: int = m._left()
	me.global_position = m.at(131, 118) + Vector3(0, 0.3, 0)
	await wait(0.4)
	ok("the ones you slipped past don't count in the waves", m.step == 4 and m._left() == 0, "skipped %d, counted %d" % [skipped, m._left()])
	calm()
	await wait(8.0)
	ok("the square can be taken", m._phase >= 1, "phase %d" % m._phase)
	m._t = 23.9
	await wait(1.5)
	ok("the first wave comes", m._phase == 2 and m._wave == 1 and m._left() > 3, "%d" % m._left())
	# lose it, come back: nobody waiting
	m._wave = 2
	for u in g.foes():
		u.global_position = m.at(131, 128) + Vector3(randf_range(-6, 6), 0.3, randf_range(-6, 6))
	m._phase = 0
	m._lost = true
	me._go_down()
	await wait(1.6)
	await tap("up")
	await wait(0.2)
	var close: int = g.foes().filter(func(u): return u.global_position.distance_to(me.global_position) < 20.0).size()
	ok("nobody waits where you come back", close == 0 and me.active(), "%d within 20 m" % close)
	# pause
	await tap("menu")
	ok("Esc pauses", paused and g.hud._pause.visible)
	var f: Control = root.gui_get_focus_owner()
	for i in 3:
		await process_frame
	f = root.gui_get_focus_owner()
	ok("a controller has a button to press", f is Button, f.text if f is Button else "-")
	g.hud.toggle_pause()
	ok("and goes on", not paused)
	# talk to the squad
	await tap("answer")
	ok("T opens the calls", g.hud._answers)
	await tap("weapon3")
	ok("3 = hold this spot, and doesn't change your gun", not g.hud._answers and g.squad()[0].brain.holding != Vector3.INF)
	print("HANDS %d failed" % bad)
	quit(bad)


func _physics_process(_dt: float) -> bool:
	return false
