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


func Settings_() -> Node:
	return root.get_node("Settings")


## Your grenades in the air (not somebody else's).
func mine() -> int:
	return g.shots._flying.filter(func(f): return f.get("who") == g.me).size()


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
	me.max_hp = 100000.0          # the keys are what's tested here, not the fighting
	me.hp = me.max_hp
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
	# grenades: pressed while you're still reloading, it flies as soon as your hands are free
	var n0: int = me.grenades
	await tap("grenade")
	var early: bool = me.grenades == n0
	for i in 70:
		await wait(0.1)
		if me.grenades < n0:
			break
	ok("G while reloading: it's thrown right afterwards", early and me.grenades == n0 - 1, "%d left" % me.grenades)
	await wait(4.5)
	n0 = me.grenades
	await tap("grenade")
	await wait(0.6)
	ok("F throws one grenade", me.grenades == n0 - 1 and mine() == 1, "%d left, %d in the air" % [me.grenades, mine()])
	await wait(5.0)
	n0 = me.grenades
	await tap("fire", 0.2)
	await tap("grenade", 0.03)
	await tap("reload", 0.03)
	await wait(0.5)
	ok("F then R loses nothing", n0 - me.grenades == mine(), "%d gone, %d in the air" % [n0 - me.grenades, mine()])
	await wait(6.0)
	n0 = me.grenades
	await tap("grenade", 0.03)
	await tap("grenade", 0.03)
	await wait(0.5)
	ok("F twice loses nothing", n0 - me.grenades == mine(), "%d gone, %d in the air" % [n0 - me.grenades, mine()])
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
	ok("U doesn't hurt", me.hp > me.max_hp * 0.98)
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
	m.set_physics_process(false)          # nobody new turns up while these are tested
	calm()
	# the map and the list of buttons
	var map: Control = g.hud.map
	ok("the small map is on the screen", map.visible and not map.big)
	await tap("line_map")
	await wait(0.4)
	ok("M makes it big", map.big and map.k > 0.99)
	var w0: Vector3 = me.global_position
	Input.action_press("forward")
	await wait(0.7)
	Input.action_release("forward")
	ok("you can walk with the big map open", w0.distance_to(me.global_position) > 1.0, "%.1f m" % w0.distance_to(me.global_position))
	await tap("line_map")
	await wait(0.4)
	ok("M again makes it small, and it stays", not map.big and map.k < 0.01 and map.visible)
	await tap("line_map")
	await tap("menu")
	ok("Esc puts the big map away without pausing", not map.big and not paused)
	await tap("line_map")
	g.hud.on_hurt(me.global_position + Vector3(5, 0, 0), 5.0)
	ok("being shot makes it small", not map.big)
	Settings_().line_keys = false
	await tap("line_keys")
	await wait(0.4)
	ok("H shows every button", Settings_().line_keys and g.hud.keys.visible)
	await tap("line_keys")
	await wait(0.4)
	ok("H again hides them", not Settings_().line_keys and not g.hud.keys.visible)
	# every button in the list exists, and every key is used once
	var used := {}
	var twice := ""
	for r in g.hud.keys.ROWS:
		if not r.is_empty():
			for act in r[0]:
				if not InputMap.has_action(act):
					twice += " missing:" + act
			if used.has(r[1]):
				twice += " twice:" + r[1]
			used[r[1]] = true
	ok("the list is right", twice == "", twice)
	var gk: bool = InputMap.action_get_events("grenade").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_G)
	var fk: bool = InputMap.action_get_events("animal").any(func(e): return e is InputEventKey and e.physical_keycode == KEY_F)
	ok("G is the grenade, F the animal", gk and fk)
	# the way there is worked out, and enemies show only when somebody sees them
	await wait(2.5)
	ok("the map knows the way", map._route.size() > 1, "%d corners" % map._route.size())
	me.global_position = m.at(100, 110) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5                              # looking east along Baker Street
	for u in g.squad():
		u.global_position = m.at(90, 110) + Vector3(randf(), 0.3, randf())
	var open_: Node = m._put("e_rifle", "guard", m.at(112, 110), Vector3(1, 0, 0))
	var hid: Node = m._put("e_rifle", "guard", m.at(196, 146), Vector3(1, 0, 0))
	g.playing = false
	await wait(0.5)
	ok("an enemy in sight is on the map", map.seen.has(open_.uid))
	ok("one behind the houses isn't", not map.seen.has(hid.uid))
	calm()
	g.playing = true
	# the knife: quiet from behind, two stabs in a fight
	me.global_position = m.at(60, 110) + Vector3(0, 0.3, 0)
	g._yaw = -PI * 0.5
	g._pitch = 0.0
	for u in g.squad():
		u.global_position = m.at(30, 110) + Vector3(randf(), 0.3, randf())
	var g1: Node = m._put("e_rifle", "guard", m.at(61.5, 110), Vector3(1, 0, 0))
	var g2: Node = m._put("e_rifle", "guard", m.at(68, 110), Vector3(1, 0, 0))
	g.our_shot = -99.0                              # nobody has fired for a while: the squad waits
	await wait(0.15)
	ok("the knife can reach the guard", g.knife_at == g1)
	await tap("melee")
	await wait(0.3)
	ok("V takes out a guard from behind", not g1.alive)
	ok("and his friend heard nothing", g2.alive and not g2.brain.awake)
	calm()
	await wait(0.8)
	g.calm = true                                  # or somebody of ours shoots the same man, and the numbers are wrong
	var g3: Node = m._put("e_mg", "guard", m.at(61.6, 110), Vector3(-1, 0, 0))
	g3.brain.awake = true
	g3.ctl["yaw"] = PI * 0.5
	g3.set_physics_process(false)
	g3.brain._react = 99.0
	await tap("melee")
	await wait(0.3)
	var hurt3: float = g3.max_hp - g3.hp
	await wait(0.6)
	await tap("melee")
	await wait(0.3)
	ok("face to face it takes two", hurt3 > 10.0 and hurt3 < g3.max_hp and not g3.alive, "%.0f of %.0f" % [hurt3, g3.max_hp])
	calm()
	me.hp = me.max_hp
	# 1 is the pistol, 2 the main gun, and the wheel goes through them in that order
	await tap("weapon1")
	await wait(0.3)
	ok("1 is your pistol", str(me.gun()["id"]) == "pistol", str(me.gun()["id"]))
	await tap("weapon2")
	await wait(0.3)
	ok("2 is your main gun", me.slot == 0, str(me.gun()["id"]))
	await tap("weapon_next")
	await wait(0.3)
	ok("the wheel brings the next one", me.slot != 0, str(me.gun()["id"]))
	await tap("weapon2")
	await wait(0.3)
	# armour: the body takes a lot, the head takes one
	var g4: Node = m._put("e_armor", "guard", m.at(66, 110), Vector3(1, 0, 0))
	await wait(0.1)
	g4.take_hit(36.0, me.global_position, me.uid, g4.global_position + Vector3(0, 1.2, 0), "bullet")
	ok("plates take most of a bullet", g4.alive and g4.max_hp - g4.hp < 6.0 and g4.armor < g4.max_armor, "health -%.1f, armour -%.1f" % [g4.max_hp - g4.hp, g4.max_armor - g4.armor])
	g.calm = false
	g4.take_hit(12.0, me.global_position, me.uid, g4.global_position + Vector3(0, 1.62, 0), "bullet")
	ok("one shot to the head is enough", not g4.alive)
	me.armor = me.max_armor
	var h1: float = me.hp
	me.take_hit(50.0, me.global_position + Vector3(3, 0, 0), 0, me.chest(), "bullet")
	ok("your own plates work too", me.armor < me.max_armor and h1 - me.hp < 50.0 * float(g.level_data["hurt"]) * 0.5, "armour %.0f of %.0f" % [me.armor, me.max_armor])
	m.refill(me)
	ok("a green box brings new plates", me.armor == me.max_armor)
	calm()
	# things to find
	var fi: Node3D = g.finds
	ok("there are things to find", fi.items.size() > 15, "%d: %d ammo, %d grenades, %d armour" % [fi.items.size(), fi.items.filter(func(q): return q["kind"] == "ammo").size(), fi.items.filter(func(q): return q["kind"] == "grenade").size(), fi.items.filter(func(q): return q["kind"] == "armor").size()])
	var here: Vector3 = m.at(100, 110)
	me.global_position = here + Vector3(0, 0.3, 0)
	me.armor = 10.0
	me.grenades = 0
	me.guns[0]["spare"] = 0
	for kind in ["ammo", "grenade", "armor"]:
		fi.add(kind, here + Vector3(0.3, 0, 0))
	await wait(0.4)
	ok("walk over them and they're yours", me.armor >= minf(40.0, me.max_armor) and me.grenades == 1 and int(me.guns[0]["spare"]) > 0, "armour %.0f, %d grenade, %d bullets" % [me.armor, me.grenades, me.guns[0]["spare"]])
	m.refill(me)
	me.armor = me.max_armor
	var left0: int = fi.items.size()
	fi.add("armor", here + Vector3(0.3, 0, 0))
	await wait(0.3)
	ok("what you don't need stays there", fi.items.size() == left0 + 1)
	var boxes: int = m.crates.size()
	fi.drop(m.at(100, 114))
	await wait(3.0)
	ok("a crate comes down on a parachute", fi._drops.size() == 1 and m.crates.size() == boxes)
	await wait(7.0)
	ok("and lands as an ammo box", fi._drops.is_empty() and m.crates.size() == boxes + 1)
	var dead: Node = m._put("e_armor", "guard", m.at(110, 110), Vector3(1, 0, 0))
	left0 = fi.items.size()
	await wait(0.1)
	dead.take_hit(9999.0, me.global_position, me.uid, dead.global_position + Vector3(0, 1.6, 0), "bullet")
	await wait(0.1)
	ok("an armoured soldier leaves his plates", fi.items.size() == left0 + 1)
	calm()
	# sending the fire team
	var o: Node = g.orders
	me.global_position = m.at(100, 110) + Vector3(0, 0.3, 0)
	g._yaw = PI * 0.5                               # west, a little down: the street
	g._pitch = -0.16
	await wait(0.3)
	await tap("line_order")
	await wait(0.3)
	ok("X points at the street", o.on and not o.spot.is_empty(), str(o.spot.get("name", "nowhere")))
	var gun0: int = me.slot if "slot" in me else 0
	await tap("weapon2")
	await wait(0.2)
	var b: Array = g.squad().filter(func(u): return o.team_of(u.kit_id) == "bravo")
	var a: Array = g.squad().filter(func(u): return o.team_of(u.kit_id) == "alpha")
	ok("2 sends Bravo and nobody else", not o.on and b.all(func(u): return u.brain.order != Vector3.INF) and a.all(func(u): return u.brain.order == Vector3.INF))
	ok("and doesn't change your gun", (me.slot if "slot" in me else 0) == gun0)
	for i in 30:
		await wait(0.5)
		if o.active.has("bravo") and o.active["bravo"]["set"]:
			break
	ok("Bravo gets there and says so", o.active.has("bravo") and bool(o.active["bravo"]["set"]), ", ".join(b.map(func(u): return "%.1f m off" % u.global_position.distance_to(u.brain.order))))
	# up to a window
	var win := {}
	for q in g.level.posts:
		if q["place"] == "Bakery" and int(q["floor"]) == 1 and q["kind"] == "window":
			win = q
	o.on = true
	o.spot = {"pos": win["pos"], "look": win["look"], "post": win, "name": g.calls.where(win["pos"])}
	o._t = 9.0
	await tap("weapon1")
	for i in 50:
		await wait(0.5)
		if o.active.has("alpha") and o.active["alpha"]["set"]:
			break
	ok("Alpha goes upstairs to the windows", o.active.has("alpha") and bool(o.active["alpha"]["set"]) and a.all(func(u): return g.level.floor_of(u.global_position) == 1), ", ".join(a.map(func(u): return "floor %d" % g.level.floor_of(u.global_position))))
	# by the map
	await tap("line_map")
	await tap("line_order")
	map.cursor = Vector2(66, 110)
	await wait(0.3)
	ok("the pointer on the big map finds a place", map.big and not o.spot.is_empty(), str(o.spot.get("name", "nowhere")))
	await tap("weapon3")
	ok("3 sends everybody", o.active.size() == 2)
	await tap("line_map")
	await tap("line_order")
	await tap("weapon4")
	ok("4 calls them all back", o.active.is_empty() and g.squad().all(func(u): return u.brain.order == Vector3.INF))
	await tap("line_order")
	await tap("fire", 0.1)
	ok("shooting puts the orders away", not o.on)
	await wait(4.0)
	m.set_physics_process(true)
	# run past everybody to the square
	calm()
	m._begin(3)
	await wait(0.3)
	var skipped: int = m._left()
	me.global_position = m.at(131, 118) + Vector3(0, 0.3, 0)
	await wait(0.4)
	ok("the ones you slipped past don't count in the waves", m.step == 4 and m._left() <= m._in_the_way.size() and m._left() <= 3, "skipped %d, counted %d, in the way %d" % [skipped, m._left(), m._in_the_way.size()])
	calm()
	await wait(8.0)
	ok("the square can be taken", m._phase >= 1 and m._in_the_way.is_empty() and m._left() == 0, "phase %d, counted %d" % [m._phase, m._left()])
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
	ok("the pause menu lists every button", not g.hud._pause.find_children("KeySheet", "", true, false).is_empty())
	ok("a controller has a button to press", f is Button, f.text if f is Button else "-")
	g.hud.toggle_pause()
	ok("and goes on", not paused)
	# talk to the squad
	await tap("answer")
	ok("T opens the calls", g.hud._answers)
	await tap("weapon3")
	ok("3 = hold this spot, and doesn't change your gun", not g.hud._answers and g.squad()[0].brain.holding != Vector3.INF)
	# the fort: the radar and the guns are marked, until they're gone
	calm()
	m._begin(6)
	calm()
	await wait(0.3)
	var marks: Array = g.uses.filter(func(u): return u.has("mark")).map(func(u): return u["mark"])
	ok("the radar and the guns are marked", "Radar" in marks and "Guns" in marks and m._ghost.size() == 2, str(marks))
	me.global_position = m._radar() + Vector3(0.6, 0.4, 0.6)
	await wait(0.3)
	Input.action_press("use")
	await wait(3.2)
	Input.action_release("use")
	ok("hold E puts the pack on the radar", g.shots.packs_of(me).size() == 1 and not m._ghost.has("radar"))
	me.global_position = m.at(200, 178) + Vector3(0, 0.4, 0)
	await wait(0.2)
	await tap("boom")
	await wait(0.3)
	ok("and B blows it up", not m._radar_up)
	await wait(0.2)
	ok("the list says the radar is done and the rest isn't", m.tasks.size() == 3 and m.tasks[1][1] and not m.tasks[0][1] and not m.tasks[2][1])
	m.on_blast(m._battery(), 9.0, me)
	await wait(0.2)
	ok("the guns gone: it says to take the headquarters", m.tasks[0][1] and str(m.tasks[1][0]) == "Get into the headquarters" and m.title == "Take the headquarters" and m.aim.distance_to(m._centre("Headquarters")) < 3.0, m.title)
	me.global_position = m._centre("Headquarters") + Vector3(0, 0.3, 0)
	await wait(0.3)
	ok("inside: the safe is next", m.step == 7 and str(m.tasks[0][0]) == "Crack the safe", m.title)
	print("HANDS %d failed" % bad)
	root.get_node("Settings").quit_game(bad)


func _physics_process(_dt: float) -> bool:
	return false
