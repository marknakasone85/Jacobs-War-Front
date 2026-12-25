extends SceneTree
## What the armoury's parts do in a level: godot --headless --fixed-fps 60 --path . -s res://scripts/dev/arms_check.gd -- --line-hands --profile=test --kit=rifleman --no-fx
var bad := 0


func ok(what: String, yes: bool, more := "") -> void:
	if not yes:
		bad += 1
	print("%s %s %s" % ["PASS" if yes else "FAIL", what, more])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var pr: Node = root.get_node("Profile")
	var Arms: GDScript = load("res://scripts/line/arms.gd")
	var Gear: GDScript = load("res://scripts/line/gear.gd")
	var G: GDScript = load("res://scripts/line/guns.gd")
	pr.data["line_gear"] = {}
	pr.data["line_cash"] = 9000
	pr.data.erase("line_arms")
	for q in [["rifle", "suppressor"], ["rifle", "gl40"], ["rifle", "longmag"], ["rifle", "laser"], ["rifle", "x3"]]:
		ok("buy %s" % q[1], Arms.buy(q[0], q[1]))
	ok("buy the .45", Arms.buy_side("p45"))
	ok("nothing is bought twice", not Arms.buy("rifle", "x3") and not Arms.buy("mg", "suppressor"))
	change_scene_to_file("res://scenes/line.tscn")
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	var m: Node = g.mission
	for i in 20:
		await physics_frame
	m._skip_to(3)
	m.set_physics_process(false)
	for u in g.foes():
		g.fighters.erase(u)
		u.queue_free()
	var me: Node3D = g.me
	ok("rifle, .45 and launcher", me.guns.size() == 3 and me.guns[1]["id"] == "p45" and me.guns[2]["id"] == "gl40", str(me.guns.map(func(s): return s["id"])))
	var r: Dictionary = me.guns[0]["g"]
	var plain: Dictionary = G.GUNS["rifle"]
	ok("quiet, and 40 in the magazine", r["quiet"] == true and float(r["loud"]) < 15.0 and int(r["mag"]) == 40, "loud %.0f m, %d in the magazine, %d in all (before: %d)" % [r["loud"], r["mag"], int(me.guns[0]["ammo"]) + int(me.guns[0]["spare"]), int(plain["mag"]) * (int(plain["spare"]) + 1)])
	ok("the numbers in guns.gd are untouched", not plain.has("quiet") and int(plain["mag"]) == 30)
	ok("three shells", int(me.guns[2]["ammo"]) + int(me.guns[2]["spare"]) == 3, str(int(me.guns[2]["ammo"]) + int(me.guns[2]["spare"])))
	# a suppressed shot: who hears it?
	me.global_position = m.at(58, 110) + Vector3(0, 0.3, 0)
	var far: Node = m._put("e_rifle", "guard", m.at(84, 110), Vector3(1, 0, 0))
	await create_timer(0.3).timeout
	g.shots.fire(me, me.guns[0], 0.0)
	await create_timer(0.3).timeout
	ok("26 m away nobody hears a suppressed shot", not far.brain.awake)
	var loud: Dictionary = G.state("rifle")
	g.shots.fire(me, loud, 0.0)
	await create_timer(0.3).timeout
	ok("but an ordinary one", far.brain.awake)
	g.fighters.erase(far)
	far.queue_free()
	# the 40 mm shell: flies in an arc and goes off where it lands
	var foe: Node = m._put("e_rifle", "guard", m.at(96, 110), Vector3(1, 0, 0))
	await create_timer(0.2).timeout
	foe.set_physics_process(false)
	var from: Vector3 = me.eye()
	var to: Vector3 = foe.global_position + Vector3(0, 0.6, 0) - from
	var t := to.length() / 62.0
	g.shots._lob40(me, (to / t + Vector3(0, 4.9 * t, 0)).normalized(), from + to.normalized() * 0.8, me.guns[2]["g"])
	await create_timer(1.6).timeout
	ok("the shell hits 38 m away", not is_instance_valid(foe) or not foe.alive, "%.1f s of flight" % t)
	# coins
	var had: int = Gear.cash()
	var pay: Array = Gear.reward(1, {"kills": 30, "heads": 10, "revives": 2, "drums": 1, "shots": 100, "hits": 40, "downs": 1}, "normal", 3, true)
	var sum := 0
	for q in pay:
		sum += int(q[1])
	ok("a level pays", Gear.cash() == had + sum and sum > 700 and sum < 1600, "%d coins: %s" % [sum, str(pay)])
	print("ARMS %d failed" % bad)
	root.get_node("Settings").quit_game(0 if bad == 0 else 1)
