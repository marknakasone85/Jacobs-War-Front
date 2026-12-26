extends "res://scripts/line/mission_hunt.gd"
## Hunt 5: Riverlong at Sloth Border. The path crosses the creek, and there's such a good, dry trunk lying over the mud. The trunk sticks its
## tongue out. Three phases: the forest by the creek, the village on stilts, the bank by the fishing hut (he's in the river there). He
## strikes in a straight line: stand in front of a thick tree and jump aside. At the end Flash, very slowly, gives him the slap of his
## life, and he floats away down the river; two parrots think he's a log.

const Monsters := preload("res://scripts/battle/models_monster.gd")
const Birds := preload("res://scripts/line/place_jungle_birds.gd")
const LOG := [[44.0, 93.5], [49.0, 90.6], [55.0, 89.6], [61.0, 91.4], [66.5, 95.6], [70.5, 101.5], [71.5, 108.5], [69.0, 116.0], [64.0, 122.0]]      # how he lies there, head first
## thick trees by phase: kapoks that are there anyway [x, y, radius], and big dead ones, white as bones (r 0): you see them from far away
const TREES := {1: [[66.8, 76.6, 1.5], [57.5, 99.5, 0], [67.5, 86.5, 0], [48.0, 100.5, 0], [57.0, 79.5, 0], [43.0, 85.0, 0]],
	2: [[83.6, 124.0, 0], [80.0, 133.5, 0], [92.0, 158.0, 0], [84.0, 151.0, 0], [76.4, 150.6, 1.5], [80.5, 110.0, 0], [103.0, 158.5, 0]],
	3: [[103.5, 66.5, 0], [110.0, 48.0, 1.5], [110.5, 78.5, 0], [97.0, 74.0, 0], [110.0, 66.5, 0], [104.5, 47.5, 0], [103.5, 80.5, 0]]}
const RIVER := [[126.5, 86.0], [125.5, 79.0], [125.0, 72.0], [125.0, 65.0], [126.0, 57.5], [128.0, 50.5], [131.5, 45.0]]
const CHECKS := [[57.5, 83.5], [84.5, 129.0], [101.0, 71.5]]

var _told := {}
var _after := []
var _near_t := 0.0
var _hint_t := 9.0
var _birds: Array = []
var _flash: Node3D
var _flash_st := {"speed": 0.0, "slap": 0}


func more_shows() -> Array:
	return ["_tree_down", "_flash_comes", "_flash_does", "_stars", "_two_birds"]


func _place() -> void:
	_check = at(47.5, 62.0)
	for d in [[52.0, 76.0], [88.5, 132.6], [108.6, 66.4]]:
		game.shots.add_drum(at(d[0], d[1]))
	for c in [[50.4, 66.0], [63.5, 104.0], [74.0, 92.0], [86.0, 121.5], [84.0, 139.0], [96.0, 159.0], [98.5, 66.5], [106.5, 50.5]]:
		_ammo_box(at(c[0], c[1]))
	game.bank._sets.merge((load("res://scripts/line/sloth_sounds.gd") as GDScript).all(), true)
	beast = _own_beast()
	for n in TREES:
		for q in TREES[n]:
			var dead := float(q[2]) <= 0.0
			var t := {"pos": at(q[0], q[1]), "r": 1.05 if dead else float(q[2]), "left": 2 if dead else 99, "zone": n, "id": "tree_%d_%d" % [int(q[0]), int(q[1])], "node": null}
			if dead:
				t["node"] = _snag(t["pos"])
			beast.trees.append(t)
	for q in RIVER:
		beast.river.append(at(q[0], q[1]))
	beast.sunk = 0.95
	beast.lift = 0.0
	beast._lift_to = 0.0
	beast.ask("lid", 1.0, 0.01)
	beast.look_at_me = false
	beast.lay(LOG.map(func(q): return at(q[0], q[1])))


## A dead giant, white as a bone: as thick as a barrel, broken off at the top, with roots like walls.
func _snag(p: Vector3) -> Node3D:
	var rng := RandomNumberGenerator.new()          # (the same tree on every computer)
	rng.seed = int(absf(p.x * 71.0 + p.z * 13.0)) + 5
	var b := Monsters.SB.new()
	b.use("horn")
	var wood := Color(0.74, 0.70, 0.62)
	b.raw(wood, 0.85)
	var h := rng.randf_range(6.5, 8.5)
	var bend := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	Monsters.tube(b, PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 0.6, 0), Vector3(0, 2.6, 0) + bend * 0.2, Vector3(0, h * 0.7, 0) + bend * 0.7, Vector3(0, h, 0) + bend]),
		PackedVector3Array([Vector3(1.45, 1.4, 1.4), Vector3(1.18, 1.12, 1.12), Vector3(0.98, 0.95, 0.95), Vector3(0.86, 0.84, 0.84), Vector3(0.62, 0.66, 0.66)]), Vector3.FORWARD, 16, 4, 2.0, [], 1.5, 0.0, 0.0,
		func(f: float, _q: Vector3, o: Vector3) -> Color: return wood.darkened(0.32 * Monsters.h3(Vector3(roundf(atan2(o.z, o.x) * 5.0), 1.0, 2.0)) + 0.25 * (1.0 - smoothstep(0.0, 0.25, f))))
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf() * 0.5
		var o := Vector3(cos(a), 0, sin(a))
		b.raw(wood.darkened(0.12 + 0.15 * rng.randf()), 0.9)
		Monsters.tube(b, PackedVector3Array([o * 0.7 + Vector3(0, 1.7, 0), o * 1.5 + Vector3(0, 0.55, 0), o * 2.7 + Vector3(0, -0.2, 0)]), PackedVector3Array([Vector3(0.20, 0.5, 0.9), Vector3(0.18, 0.4, 0.6), Vector3(0.10, 0.12, 0.2)]), Vector3.UP, 8, 3)
	for i in 5:                                    # splinters where it broke off, and two stumps of branches
		var a := TAU * i / 5.0
		Monsters.cone(b, Vector3(cos(a) * 0.45, h - 0.2, sin(a) * 0.45) + bend, Vector3(cos(a) * 0.55, h + rng.randf_range(0.5, 1.3), sin(a) * 0.55) + bend, 0.24, 5)
	for i in 2:
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0.45, sin(a))
		var from := Vector3(0, h * (0.55 + 0.2 * i), 0) + bend * 0.6
		Monsters.tube(b, PackedVector3Array([from, from + o * 1.9]), PackedVector3Array([Vector3(0.3, 0.3, 0.3), Vector3(0.16, 0.16, 0.16)]), Vector3.UP, 8, 2)
	var m := MeshInstance3D.new()
	m.mesh = b.commit("snag")
	Monsters.dress_mesh(m, "snake", false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("surface", "wood")
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 1.0
	c.height = h
	cs.shape = c
	cs.position.y = h * 0.5
	body.add_child(cs)
	body.add_child(m)
	game.add_child(body)
	body.global_position = p
	game.blocks.append([body, 1.2, 1.2])
	beast.ways.shut(p, 2.2)
	return body


# ---------------------------------------------------------------- the way in
func _ride() -> void:
	put_us(_check, 0.0)
	_begin.call_deferred(1)


func _skipped(n: int) -> void:
	_check = at(47.5, 62.0) if n <= 1 else at(CHECKS[mini(n, 4) - 2][0], CHECKS[mini(n, 4) - 2][1])
	if n >= 2:
		_awake()
		beast.phase = mini(3, n - 1)
		beast.hp = beast.max_hp * (1.0 - (beast.phase - 1) / 3.0)
	if n == 3:
		beast.put(beast.ways.near(at(82, 148)), 0.0)
	if n >= 4:
		beast.put(at(RIVER[2][0], RIVER[2][1]), 0.0)


func _awake() -> void:
	beast.sunk = 0.0
	beast.look_at_me = true
	beast.downed = false
	beast.glow = -1.0
	beast.ask("lid", 0.0, 0.3)
	game.calm = false


func _step(n: int) -> void:
	match n:
		1:
			_start_t = game.clock
			title = "Follow the path"
			hint = "The village has stopped answering. Go and see."
			aim = at(59.0, 88.0) + Vector3(0, 1.2, 0)
			aim_name = "Over the creek"
			tasks = [["Cross the creek", false, ""]]
			game.calm = true
			if not Settings.has_arg("line-step"):
				play_film([{"secs": 4.6, "from": at(143, 62) + Vector3(0, 47, 0), "to": at(134, 76) + Vector3(0, 40, 0), "at": at(100, 126) + Vector3(0, 3, 0), "fov": 52.0, "text": str(row["clock"])}], func() -> void: pass)
			say("hq", "All call signs, Home Plate. The fishermen say the river has moved. Rivers don't move. Go and have a look.", "s1")
			say("medic", "Mud, mosquitoes and a river that moves. Lovely.", "s2")
		2:
			_check = at(CHECKS[0][0], CHECKS[0][1])
			title = "Beat Riverlong"
			hint = "He strikes in a straight line. Get out of the lane."
			aim_name = ""
			tasks = []
			beast.mood = "fight"
			beast.calm_t = 2.5
			_open_trees(1)
			game.hud.tip("hunt5", "The red lane is where he strikes. Step sideways out of it. If a thick tree is behind you, his teeth get stuck in it.", 9.0)
			say("heavy", "I SAT on that trunk!", "w1", Vector3.INF, 0.8)
			say("engineer", "He only goes straight ahead. What if there's a tree behind you?", "w2", Vector3.INF, 0.5)
		3:
			_check = at(CHECKS[1][0], CHECKS[1][1])
			title = "He's under the village"
			hint = "Follow him. He slides along under the boardwalks."
			beast.phase = 2
			_open_trees(2)
			if beast.mood != "own":
				beast.mood = "fight"
		4:
			_check = at(CHECKS[2][0], CHECKS[2][1])
			title = "He's in the river"
			hint = "To the fishing hut. He strikes from the water there."
			beast.phase = 3
			beast.wet = true
			_open_trees(3)
			if beast.mood != "own":
				beast.mood = "fight"
				beast._back_to_the_river()
		5:
			title = ""
			hint = ""
			aim = Vector3.INF
			_goodbye()


func _soon(secs: float, what: Callable) -> void:
	_after.append([secs, what])


func _each(dt: float) -> void:
	for q in _after.duplicate():
		q[0] = float(q[0]) - dt
		if float(q[0]) <= 0.0:
			_after.erase(q)
			(q[1] as Callable).call()
	_hint_t -= dt


func _each_seen(dt: float) -> void:
	if is_instance_valid(_flash):
		Animals.animate(_flash, _flash_st, dt)
	for i in _birds.size():                      # two parrots on a log
		var bird: Node3D = _birds[i]
		var p: Vector3 = beast._hit_at("Body%d" % (7 + i * 2))
		bird.global_position = p + Vector3(0, 0.98 + 0.03 * absf(sin(game.clock * 5.0 + i)), 0)
		bird.rotation.y = beast.yaw + 1.2 + 0.5 * sin(game.clock * 0.9 + i * 2.0)


func _hunting(dt: float, me: Vector3) -> void:
	if step == 1:
		_way_in(dt)
		return
	aim = beast.global_position + Vector3(0, 3, 0) if me.distance_to(beast.global_position) > 45.0 else Vector3.INF
	aim_name = str(row["name"])
	_tag = "HIS THROAT"
	if beast.mood == "fight" and _hint_t <= 0.0:
		_hint_t = 16.0
		if beast.shy_t > 3.0:
			_hint_t = beast.shy_t
			now("HIS TEETH HURT. HE WON'T STRIKE JUST NOW: KEEP AWAY FROM HIM", 4.0)
			return
		now("STAND IN FRONT OF A THICK TREE. WHEN IT GOES RED: JUMP ASIDE", 5.5)
		if not _told.has("t%d" % step):
			_told["t%d" % step] = true
			shout("engineer", ["Get a tree behind you! Then jump!", "There are trees here, too! Same trick!", "Those white trees on the bank! Stand in front of one!"][step - 2])


func _way_in(dt: float) -> void:
	var d := 1e9
	for u in game.people():
		if game.plan_of(u.global_position).y > 70.0 and not _told.has("mud"):
			_told["mud"] = true
			say("sniper", "The creek's right ahead. It's all mud.", "c1")
			say("heavy", "There's a trunk over it. Big one. Good and dry.", "c2", at(61, 92))
			say("medic", "Funny. It wasn't there yesterday.", "c3")
		for p in beast._track:
			d = minf(d, Vector2(p.x - u.global_position.x, p.z - u.global_position.z).length())
	if d < 5.2:
		_near_t += dt
		if _near_t > 0.5 and not _told.has("warm"):
			_told["warm"] = true
			say("heavy", "I'll sit down for a second.", "c4")
		if _near_t > 1.6:
			_meet_him()


func _meet_him() -> void:
	if _told.has("met"):
		return
	_told["met"] = true
	tasks[0][1] = true
	beast.mood = "film"
	game.calls._queue.clear()
	var h := beast.global_position
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var mid: Vector3 = beast._track[mini(26, beast._track.size() - 1)]
	play_film([
		{"secs": 3.4, "from": mid + side * 8.5 - f * 4.0 + Vector3(0, 2.0, 0), "to": mid + side * 7.6 + f * 1.0 + Vector3(0, 1.9, 0), "at": mid + Vector3(0, 0.9, 0), "at_to": mid + f * 5.0 + Vector3(0, 0.8, 0), "fov": 58.0, "text": "What a trunk.", "run": func() -> void:
			_soon(1.4, func() -> void:
				beast.rumble(1.2, 0.0)
				game.shake(mid, 4.0))},
		{"secs": 3.3, "from": h + f * 7.6 + side * 3.6 + Vector3(0, 1.1, 0), "to": h + f * 6.6 + side * 2.9 + Vector3(0, 1.2, 0), "at": func() -> Vector3: return beast._hit_at("Head"), "fov": 42.0, "text": "The trunk stuck its tongue out.", "run": func() -> void:
			beast.sunk = 0.10
			beast._lift_to = 0.75
			beast.ask("lid", 0.0, 1.1)
			for i in 3:
				_soon(1.0 + i * 0.62, func() -> void:
					beast.everywhere("_tongue_out", [0.65])
					game.big_sound("monster_whoosh", h, -8.0, 2.2))},
		{"secs": 4.0, "from": h + f * 14.0 - side * 4.5 + Vector3(0, 2.0, 0), "to": h + f * 13.0 - side * 3.8 + Vector3(0, 2.2, 0), "at": h + Vector3(0, 4.2, 0), "fov": 60.0, "name": true, "run": func() -> void:
			put_us(_by(at(CHECKS[0][0], CHECKS[0][1])), 0.3)
			beast.sunk = 0.0
			beast.ask("lid", 0.0, 0.2)
			beast.roar()
			beast._lift_to = 5.6}],
		func() -> void:
			_awake()
			beast.target = lead
			_begin(2))


# ---------------------------------------------------------------- trees
func _open_trees(zone: int) -> void:
	for t in beast.trees:
		job_gone(t["id"])
		if t["zone"] == zone and int(t["left"]) > 0:
			game.uses.append({"id": t["id"], "pos": (t["pos"] as Vector3) + Vector3(0, 1.4, 0), "r": 0.0, "text": "", "secs": 1.0, "mark": "Thick tree", "job": "stand in front of it"})


func on_bite(t: Dictionary) -> void:
	tricks += 1
	for u in game.people():
		game.reward(u.uid, 25, "crunch!")
	now("HIS TEETH ARE STUCK! SHOOT HIS THROAT!", beast.stun_t, true)
	shout("heavy", ["He's biting the tree! Shoot his throat!", "Ha! Tastes like wood! Fire!", "He's stuck! Everybody, NOW!", "Shoot the soft bit! The soft bit!"][randi() % 4], beast.weak_point(), func() -> bool: return beast.mood == "stun")
	if int(t["left"]) <= 0:
		job_gone(t["id"])


## Two bites are enough for a dead tree.
func tree_falls(t: Dictionary) -> void:
	var n: Node3D = t["node"]
	if not is_instance_valid(n):
		return
	var away: Vector3 = n.global_position - beast.global_position
	away.y = 0.0
	all_do("_tree_down", [beast.trees.find(t), away.normalized() if away.length() > 0.1 else Vector3.RIGHT])


func _tree_down(i: int, away: Vector3) -> void:
	if i < 0 or i >= beast.trees.size() or not is_instance_valid(beast.trees[i]["node"]):
		return
	var n: Node3D = beast.trees[i]["node"]
	beast.trees[i]["node"] = null
	for c in n.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	game.blocks = game.blocks.filter(func(q): return not (q is Array and q[0] == n))
	game.bank.play("break/wood", n.global_position, 9.0, 0.55)          # (all of this happens on every computer)
	var ax := Vector3.UP.cross(away).normalized()
	var was := n.global_basis
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void:
		if is_instance_valid(n):
			n.global_basis = Basis(ax, a) * was, 0.0, 1.50, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		Sfx.play3d("monster_slam", n.global_position, 0.0, 1.3)
		game._shake = maxf(game._shake, clampf(0.5 - game.me.global_position.distance_to(n.global_position) * 0.02, 0.0, 0.4))
		if game.fx:
			beast._dust(n.global_position + away * 4.0, 3.0, 10))
	tw.tween_interval(6.0)
	tw.tween_property(n, "position:y", n.position.y - 3.0, 4.0)
	tw.tween_callback(n.queue_free)


func on_ashore() -> void:
	now("HE'S COMING OUT OF THE WATER!", 3.5, true)
	shout("sniper", ["He's coming out! He's coming ashore!", "Out of the river, straight at us!"][randi() % 2], beast.global_position)


func on_coil() -> void:
	now("HE'S CLOSING A RING ROUND YOU. GET OUT, OVER HIS BACK!", 3.0, true)


# ---------------------------------------------------------------- between the phases
func _phase_over(n: int) -> void:
	beast.roar()
	beast.open_t = 0.0
	if n == 1:
		game.hud.banner("He's off through the trees", "To the village. After him!")
		shout("sniper", "He's going for the village!", at(84, 128))
		_soon(2.6, func() -> void:
			beast.mood = "own"
			beast.glide([at(64, 97), at(66, 106), at(71, 112), at(73, 121), at(78.5, 128), at(82, 139), at(82.5, 148)], 9.5, func() -> void:          # along the path: so you can follow him
				if beast.mood == "own":
					beast.mood = "fight")
			_begin(3))
	else:
		game.hud.banner("Into the river!", "Follow him down the bank, to the fishing hut")
		shout("sniper", "He's in the water! He's swimming down the river!", at(120, 90))
		_soon(2.6, func() -> void:
			_swims_down()
			_begin(4))


func _swims_down() -> void:
	beast.mood = "own"
	beast.glide([at(83, 131), at(82.5, 148), at(91, 159.5), at(104, 163), at(113, 163), at(121.5, 160), at(125.5, 142), at(126, 120), at(125, 100), at(126.5, 84), at(125, 72)], 11.0, func() -> void:
		if beast.mood == "own":
			beast._spot = 2
			beast.mood = "fight")


func _beaten() -> void:
	game.hud.banner("He's worn out!", "")
	_begin.call_deferred(5)


# ---------------------------------------------------------------- the slap of his life
func _goodbye() -> void:
	game.calls._queue.clear()
	dangers.clear()
	beast._stop_act()
	beast._lunge = {}
	beast._glide = []
	beast.stuck_in = {}
	beast.mood = "film"
	beast.downed = true
	beast.look_at_me = false
	beast.glow = 0.2
	for q in [["open", 0.12], ["lid", 0.55]]:
		beast.ask(q[0], q[1], 0.5)
	# he lies on the bank with his chin on the ground
	var h := at(106.0, 73.0)
	beast.lift = 0.05
	beast._lift_to = 0.05
	beast.everywhere("_lie_there", [[h, at(111.5, 73.4), at(117.5, 74.6), at(122.5, 78.5), at(125.0, 86.0), at(126.0, 96.0), at(125.0, 107.0), at(126.0, 117.0)]])
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	h.y = level.ground_at(h.x, h.z)
	all_do("_flash_comes", [h, h + f * 3.4 + side * 1.1, f])
	play_film([
		{"secs": 3.6, "from": h + f * 9.0 - side * 3.4 + Vector3(0, 1.9, 0), "to": h + f * 7.8 - side * 2.9 + Vector3(0, 2.0, 0), "at": h + Vector3(0, 1.4, 0), "fov": 52.0, "text": "Somebody is coming. Very slowly.", "run": func() -> void:
			_stand_round(h + f * 7.5 + side * 6.0, f, h)
			all_do("_flash_does", ["wave"], false)},
		{"secs": 3.9, "from": h + f * 6.6 - side * 3.9 + Vector3(0, 1.8, 0), "to": h + f * 6.0 - side * 3.5 + Vector3(0, 1.9, 0), "at": h + f * 1.8 + Vector3(0, 1.6, 0), "fov": 58.0, "run": func() -> void:
			all_do("_flash_does", ["slap"], false)
			game.sound("sloth/up", h, 10.0)
			_soon(1.82, _slapped)},
		{"secs": 6.0, "from": at(114.5, 69.0) + Vector3(0, 2.4, 0), "to": at(114.5, 65.0) + Vector3(0, 4.0, 0), "at": func() -> Vector3: return beast._hit_at("Body7") + Vector3(0, 0.6, 0), "fov": 40.0, "text": "Two parrots think he's a log.", "run": func() -> void:
			all_do("_flash_does", ["gone"])
			beast.ask("lid", 1.0, 0.1)
			beast.ask("open", 0.2, 0.1)
			beast.lift = 0.0
			beast._lift_to = 0.0
			beast.mood = "own"
			beast.everywhere("_lie_there", [[at(127.0, 54.0), at(126.4, 62.0), at(127.4, 70.0), at(126.6, 79.0), at(128.0, 88.0), at(127.4, 97.0), at(128.0, 107.0)]])
			beast.glide([at(129.0, 45.0), at(140.0, 37.5), at(160, 32)], 2.4)
			all_do("_two_birds", [], false)}],
		func() -> void:
			beast.mood = "gone"
			game.fighters.erase(beast)
			beast.visible = false
			if game.me.model:
				game.me.model.visible = false
			_finish())
	say("engineer", "Is that... Flash?", "g1", Vector3.INF, 0.2)
	say("heavy", "Wait for it.", "g2", Vector3.INF, 0.0)
	say("medic", "He'll wake up in the next country.", "g3", Vector3.INF, 0.1)


## He's here. (And nothing stands in the picture.)
func _flash_comes(h: Vector3, p: Vector3, f: Vector3) -> void:
	for t in beast.trees:
		if is_instance_valid(t["node"]) and (t["pos"] as Vector3).distance_to(h) < 17.0:
			(t["node"] as Node3D).visible = false
	_flash = Animals.build("flash", 0)
	game.add_child(_flash)
	_flash.scale = Vector3.ONE * 1.7
	_flash.global_position = Vector3(p.x, level.ground_at(p.x, p.z), p.z)
	_flash.rotation.y = atan2(f.x, f.z)


func _flash_does(what: String) -> void:
	if not is_instance_valid(_flash):
		return
	_flash_st.erase("wave")
	match what:
		"wave":
			_flash_st["wave"] = true
		"slap":
			_flash_st["slap"] = int(_flash_st["slap"]) + 1
		"gone":
			_flash.visible = false


func _slapped() -> void:
	var p: Vector3 = beast._hit_at("Head")
	game.sound("sloth/slap", p, 16.0)
	game.sound("sloth/stars", p, 8.0)
	game.big_sound("monster_slam", p, 2.0, 1.4)
	game.shake(p, 12.0)
	beast.ask("lid", 1.0, 0.05)
	beast.ask("open", 0.9, 0.05)
	var f := beast.look()
	var side := Vector3(-f.z, 0, f.x)
	var from := beast.global_position
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: beast.global_position = from + side * 3.6 * k - f * 1.2 * k, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	all_do("_stars", [p], false)


func _stars(p: Vector3) -> void:
	if game.fx:
		for i in 14:
			var a := TAU * i / 14.0
			game.fx._spark(p + Vector3(0, 1.0, 0), Vector3(cos(a) * 5.0, randf_range(3, 7), sin(a) * 5.0), 1.0, 0.09, 6.0, Color(1.0, 0.92, 0.35), 0.9, 0.3)


func _two_birds() -> void:
	var b: Node3D = Birds.new()
	game.add_child(b)
	for i in 2:
		_birds.append(b._bird(i))


# ---------------------------------------------------------------- the test player: a tree behind him
func _auto_fight(me: Vector3) -> Vector3:
	if beast.mood != "fight":
		return me
	var best := {}
	var bk := 1e9
	for t in beast.trees:
		if int(t["left"]) <= 0 or t["zone"] != step - 1:
			continue
		var k: float = (t["pos"] as Vector3).distance_to(me) + 0.5 * absf((t["pos"] as Vector3).distance_to(beast.global_position) - 15.0)
		if k < bk:
			bk = k
			best = t
	if best.is_empty():
		return me
	var d: Vector3 = beast.global_position - (best["pos"] as Vector3)
	d.y = 0.0
	var q := _by((best["pos"] as Vector3) + d.normalized() * (float(best["r"]) + 1.6))
	auto_runs = me.distance_to(q) > 6.0
	return q if me.distance_to(q) > 1.2 else me
