extends "res://scripts/line/mission_base.gd"
## Mission 10, Monsoon Bridge: by patrol car through the rain to a long wooden bridge the whole valley depends on. First you
## build: sandbags, guns, barbed wire, where YOU want them. Then hold it, one end after the other, wave after wave, with Lotus
## the elephant who pushes wrecks and trucks out of the way (F). And then blow it up under the biggest column of all.
## New here: building your own defences, rain, holding for long.

const STUFF := 7                   # how many things you may build
const LOTUS_REST := 16.0

var _jeep: Node3D
var _stuff := STUFF
var _builds: Array = []           # the places something can be built: {id, pos, yaw, kind, done}
var _end_at := "west"
var _lotus_t := 0.0
var _push: Node3D = null           # what Lotus is pushing
var _down := false


func shared() -> Array:
	return ["_lotus_t"]


func shows() -> Array:
	return ["_make_build", "_shoved"]


func _set_up() -> void:
	_check = _spot("village")
	for d in level.spots.get("drums", []):
		game.shots.add_drum(d)
	for c in level.spots.get("crates", []):
		_ammo_box(c)
	for p in plan.get("mounts", []):
		add_mount("hmg", _pt(p.slice(0, 2)), float(p[2]), 1.3)
	var i := 0
	for b in plan.get("builds", []):       # [x, y, compass degrees, "bags" / "gun" / "wire"]
		_builds.append({"id": "build%d" % i, "pos": _pt((b as Array).slice(0, 2)), "yaw": float(b[2]), "kind": str(b[3]), "done": false})
		i += 1
	add_targets("pier", level.spots.get("piers", []), {"mark": "Bridge pillar", "text": "put a bomb pack on the pillar", "lift": 0.5, "bangs": 0, "burn": false, "r": 3.4})


func _ride() -> void:
	var way: Array = level.spots.get("road", [])
	_jeep = carrier("jeep", way[0] if not way.is_empty() else _spot("village"))
	board_all(_jeep)
	game.weather.start("rain", 0.55, Vector3(3, 0, 1))
	say("hq", "All call signs, Home Plate. One bridge, one road, and the Admiral's whole army on the wrong side of it.", "r1")
	say("hq", "The people here need two hours to get to the hills. You're the two hours.", "r2")
	say("medic", "My socks are wet. I want that written down.", "r3")
	_begin.call_deferred(1)


func _step(n: int) -> void:
	match n:
		1:
			title = "To the bridge"
			hint = "Their scouts are already on this side. Shoot from the car."
			_guards("road", ["e_rifle", "e_storm", "e_rifle"])
			var way: Array = level.spots.get("road", [])
			if way.size() > 1:
				_jeep.go(way, 7.0)
				_jeep.arrived.connect(func() -> void: _off(), CONNECT_ONE_SHOT)
			else:
				_off.call_deferred()
		2:
			_check = _by(_spot("west"))
			title = "Build your defences"
			hint = "Walk to a blue mark and hold E. You have things for %d of them, so choose." % STUFF
			_stuff = STUFF
			for b in _builds:
				if not b["done"]:
					game.uses.append({"id": b["id"], "pos": (b["pos"] as Vector3) + Vector3(0, 0.6, 0), "r": 2.2, "text": "Hold E: build " + {"bags": "sandbags", "gun": "a machine gun", "wire": "barbed wire"}[b["kind"]], "secs": 0.8,
						"mark": {"bags": "Sandbags", "gun": "Machine gun", "wire": "Barbed wire"}[b["kind"]], "job": "hold E there"})
			put_animal("elephant", "Lotus", _by(_spot("stable")), PI * 0.5)
			say("engineer", "I brought a blueprint, sandbags, two guns and a lot of wire. Where do you want them?", "b1", _spot("west"))
			say("hq", "You have about a minute and a half before their first wave.", "b2")
			game.hud.tip("animal", "Lotus the elephant pushes trucks and wrecks off the road. Look at one and press F.", 10.0)
		3:
			_end_at = "west"
			_check = _by(_spot("west"))
			title = "Hold the west end"
			_hold = 0.0
			_wave = 0
			aim = _spot("west")
			aim_name = "West end"
		4:
			_end_at = "east"
			_check = _by(_spot("west"))
			title = "Take the east end"
			hint = "Over the bridge. They've come round behind it."
			_hold = 0.0
			_wave = 0
			aim = _spot("east")
			aim_name = "East end"
			_guards("east", ["e_rifle", "e_storm", "e_armor", "e_rifle"])
			_houses("east", 2, _spot("west"), ["e_rifle", "e_sniper", "e_mg"])
			say("sniper", "They've gone round through the ford. The other end, quick!", "d1", _spot("east"), 0.9)
			game.weather.change(0.95, 12.0)
		5:
			_check = _by(_spot("east"))
			title = "Mine the bridge"
			hint = "A bomb pack on every pillar. Don't press B yet. Really: don't."
			ask_targets("pier")
			say("hq", "Everybody's in the hills. Now make sure nobody follows them.", "e1", next_target("pier", _check))
			_come(7, _from("east"), _spot("east"), ["e_storm", "e_rifle"])
		6:
			_check = _by(_spot("safe_end"))
			title = "Get off the bridge"
			hint = "Everybody to the hill above the river. Then wait for it... and press B."
			aim = _spot("safe_end")
			aim_name = "The hill"
			_column()


func _off() -> void:
	if step > 1:                               # (a test has gone on without the jeep)
		return
	get_off(_jeep, _by(_spot("west")))
	_jeep.hover()
	_begin(2)


func _skipped(n: int) -> void:
	game.weather.start("rain", 0.7, Vector3(3, 0, 1))
	if _jeep == null:
		_jeep = carrier("jeep", _spot("west") + Vector3(4, 0, 0))
		_jeep.hover()
	put_animal("elephant", "Lotus", _by(_spot("stable")), PI * 0.5)
	if n >= 3:
		var k := 0
		for b in _builds:
			if k < STUFF:
				all_do("_make_build", [_builds.find(b)])
				k += 1


func _run(dt: float, me: Vector3) -> void:
	var n := _left()
	_lotus(dt, me)
	if step == 5:
		_flush(dt, n)
	match step:
		1:
			_count_left()
			aim = _spot("west")
			aim_name = "Bridge"
		2:
			counter = "Things to build with: %d" % _stuff
			progress = clampf(_t / 95.0, 0.0, 1.0)
			progress_text = "They're coming"
			var best := Vector3.INF
			for u in game.uses:
				if str(u["id"]).begins_with("build") and (best == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(best)):
					best = u["pos"]
			aim = best
			aim_name = "Build here"
			if _stuff <= 0 or _t > 95.0 or best == Vector3.INF:
				game.uses = game.uses.filter(func(u): return not str(u["id"]).begins_with("build"))
				_begin(3)
		3:
			hold_place(dt, me, {"at": _spot("west"), "r": 18.0, "clear": 16.0, "name": "west end", "won": "This end is yours!", "check": _by(_spot("west")), "fall": "the village", "wait": 12.0, "drop": _spot("village"),
				"then": "They come along the road and out of the rice fields.",
				"lines": ["Is it raining harder, or is that just bullets?", "One more on this side."],
				"ready": func() -> void: say("heavy", "Whoever put that sandbag there: thank you.", "h1")},
				_send_west, func() -> void: _begin(4))
		4:
			hold_place(dt, me, {"at": _spot("east"), "r": 18.0, "clear": 16.0, "name": "east end", "won": "Both ends are yours!", "check": _by(_spot("east")), "fall": "the bridge", "waves": 2,
				"then": "Two more waves, and everybody's safe in the hills.",
				"lines": ["Last one. Then we do something about this bridge."]},
				_send_east, func() -> void: _begin(5))
		5:
			var set_: int = our_packs().size()
			var all: int = _targets["pier"].size()
			for t in _targets["pier"]:       # a pillar with a pack on it needs no more
				if our_packs().any(func(k): return (k["pos"] as Vector3).distance_to(t["pos"]) < 5.0):
					job_gone(t["id"])
			tasks = [["Bomb packs on the pillars: %d of %d" % [mini(set_, all), all], set_ >= all, "hold E at the gold marks, and DON'T press B"]]
			aim = Vector3.INF
			for u in game.uses:
				if u.get("pack", false) and (aim == Vector3.INF or me.distance_to(u["pos"]) < me.distance_to(aim)):
					aim = u["pos"]
			aim_name = "Pillar"
			if set_ >= all:
				_begin(6)
		6:
			_goodbye_bridge(me)


# ---- 2: the blueprint
func _used(u: Dictionary) -> void:
	var id := str(u["id"])
	if not id.begins_with("build") or _stuff <= 0:
		return
	game.uses.erase(u)
	for b in _builds:
		if str(b["id"]) == id:
			all_do("_make_build", [_builds.find(b)])
			_stuff -= 1
			game.bank.play("break/wood", b["pos"], -4.0, 1.2)
	if _stuff == STUFF - 1:
		say("engineer", "Good spot. I'd have put it there too. Probably.", "b3")


func _make_build(i: int) -> void:
	if i < 0 or i >= _builds.size():
		return
	var b: Dictionary = _builds[i]
	b["done"] = true
	if b["kind"] == "gun":
		add_mount("hmg", b["pos"], b["yaw"], 1.35)
	if level.has_method("build_piece"):
		level.build_piece(str(b["kind"]), b["pos"], -deg_to_rad(float(b["yaw"])))


func _send_west(n: int) -> void:
	var c := _spot("west")
	match n:
		1:
			_come(10, _from("fields"), c, ["e_rifle", "e_storm", "e_rifle"])
			_truck("west", 8, c)
			say("sniper", "Out of the rice fields! And lights on the road!", "w1", _from("fields"), 0.9)
		2:
			_come(10, _from("west"), c, ["e_storm", "e_rifle", "e_armor"])
			_truck("west", 8, c, ["e_rifle", "e_mg", "e_storm"])
			say("heavy", "Along the road, in step! Who marches in this weather?", "w2", _from("west"), 0.9)
		3:
			_come(10, _from("fields"), c, ["e_armor", "e_rifle", "e_storm"])
			_come(9, _from("west"), c, ["e_rifle", "e_rocket", "e_storm"])
			if plan.has("car"):
				_car(plan["car"])
			say("sniper", "Everything at once, and an armoured car!", "w3", _from("west"), 1.0)


func _send_east(n: int) -> void:
	var c := _spot("east")
	if n == 1:
		_come(10, _from("ford"), c, ["e_storm", "e_rifle", "e_storm"])
		_truck("east", 8, c)
		say("medic", "They're wading through the ford!", "x1", _from("ford"), 0.9)
	else:
		_come(10, _from("ford"), c, ["e_armor", "e_rifle", "e_storm"])
		_come(9, _from("east"), c, ["e_rifle", "e_mg", "e_storm"])
		_truck("east", 8, c, ["e_storm", "e_armor", "e_rifle"])
		say("sniper", "The hills are full of them! Last push!", "x2", _from("east"), 1.0)


# ---- 6: and there it goes
## The whole army on the bridge: trucks one behind the other, soldiers between them.
func _column() -> void:
	_come(14, _from("east"), _spot("west"), ["e_rifle", "e_storm", "e_armor"])
	say("hq", "The Admiral's whole column is coming down the road. Let them. Get off that bridge!", "f1", _spot("safe_end"), 0.9)
	say("engineer", "Not yet... not yet... I'll tell you when.", "f2")


func _goodbye_bridge(me: Vector3) -> void:
	if _phase == 0:
		counter = "%d m to the hill" % int(me.distance_to(aim))
		if me.distance_to(aim) < 6.0 or _t > 70.0:
			_phase = 1
			_t = 0.0
			charges = true
			if (plan.get("trucks", {}) as Dictionary).has("column"):
				for i in 3:
					get_tree().create_timer(0.1 + i * 3.2).timeout.connect(func() -> void: _truck("column", 8, _spot("west")))
			title = "Wait for it..."
			hint = "Let them get onto the bridge."
			counter = ""
			game.hud.banner(title, hint)
	elif _phase == 1:
		progress = clampf(_t / 13.5, 0.0, 1.0)          # all three trucks are on it by then
		progress_text = "The column is on the bridge"
		if _t > 13.5:
			_phase = 2
			_t = 0.0
			progress = -1.0
			title = "NOW! Press B!"
			hint = ""
			game.hud.banner(title, "Blow the bridge.")
			say("engineer", "NOW!", "f3", Vector3.INF, 1.0)
	elif _phase == 3 and _t > 8.0:
		_finish()


func b_waits() -> bool:
	return step == 5 or step == 6 and _phase < 2


func _b_key() -> bool:
	if step == 5 or step == 6 and _phase < 2:
		game.hud.note("Not yet! Wait for the word" if step == 6 else "Not yet: put a pack on every pillar first")
		return true
	if step != 6 or _phase != 2:
		return false
	var late := _still_on_it()
	if late != "" and _t < 14.0:           # nobody of ours goes down with it (after that the place puts them on the bank)
		game.hud.note("Not yet! %s still on the bridge" % late)
		return true
	_phase = 3
	_t = 0.0
	_down = true
	set_off_all()
	act("fell", ["bridge"])
	var ends: Array = level.spots.get("bridge_ends", [_spot("west"), _spot("east")])
	var a: Vector3 = ends[0]
	var b: Vector3 = ends[1]
	for i in 12:
		_later.append([0.15 + i * 0.22, a.lerp(b, (i + 0.5) / 12.0) + Vector3(randf_range(-2, 2), 1.0, randf_range(-2, 2))])
	for u in game.foes():
		if u.brain and u.global_position.distance_to(a.lerp(b, 0.5)) < a.distance_to(b) * 0.55:
			u.fling(Vector3(randf_range(-3, 3), 7.0, randf_range(-3, 3)), by().uid)
	game.hud.banner("The bridge is gone!", "And everybody who was on it is having a very wet day.", true)
	say("heavy", "That's the best thing I've ever seen, and I've seen a gorilla sit in a general's chair.", "f4")
	say("hq", "Nobody crosses today. Come home, all call signs.", "f5")
	return true


## The fall, seen from the river: from the hill the smoke hides the best of it.
func film() -> bool:
	return step == 6 and _phase == 3 and _t > 0.45 and _t < 5.6


func camera(dt: float) -> bool:
	if not film():
		return super.camera(dt)
	var k := (_t - 0.45) / 5.15
	var from := _pt([140.0 + 5.0 * k, 66.0 + 2.0 * k]) * Vector3(1, 0, 1) + Vector3(0, 4.4 + 0.8 * k, 0)
	var to := _pt([146.0 + 14.0 * k, 101.0]) * Vector3(1, 0, 1) + Vector3(0, 6.8 - 1.6 * k, 0)
	game.cam.global_position = from + Vector3(sin(_t * 31.0), cos(_t * 27.0), 0) * 0.05 * game._shake
	game.cam.look_at(to, Vector3.UP)
	game.cam.fov = lerpf(72.0, 62.0, k)
	return true


func _still_on_it() -> String:
	if not level.has_method("on_bridge"):
		return ""
	if level.on_bridge(by().global_position):
		return "You're"
	for u in game.squad():
		if level.on_bridge(u.global_position):
			return "%s is" % u.call_sign
	if is_instance_valid(animal) and level.on_bridge(animal.global_position):
		return "%s is" % animal_name
	return ""


# ---- Lotus
func _aimed() -> Node3D:
	var eye: Vector3 = game.eyes_of(by())[0]
	var ahead: Vector3 = game.eyes_of(by())[1]
	var best: Node3D = null
	var bk := 0.0
	for h in game.hulls:
		if not is_instance_valid(h) or not h is Node3D:
			continue
		var to: Vector3 = h.global_position + Vector3(0, 1.2, 0) - eye
		var k := 1.0 - ahead.angle_to(to) / (0.08 + 3.2 / maxf(to.length(), 1.0))
		if to.length() < 80.0 and k > bk:
			bk = k
			best = h
	return best


func f_hint() -> String:
	if animal == null or animal_state != "waiting" or _aimed() == null:
		return ""
	return "F: Lotus pushes it away" if _lotus_t <= 0.0 else "Lotus is having a shower: %d s" % ceili(_lotus_t)


func _animal_key() -> void:
	if animal == null or animal_state != "waiting":
		return
	if _lotus_t > 0.0:
		game.hud.note("Lotus is having a shower: %d s" % ceili(_lotus_t))
		return
	_push = _aimed()
	if _push == null:
		game.hud.note("Look at a truck or a wreck, then press F")
		return
	if animal.global_position.distance_to(by().global_position) > 30.0 and not game.cam.is_position_in_frustum(animal.global_position):
		animal.global_position = _by(by().global_position, Vector3(3.0, 0, 4.0))
	var side: Vector3 = _push.global_basis.x * signf(_push.global_basis.x.dot(animal.global_position - _push.global_position))
	var way: PackedVector3Array = level.path(animal.global_position, _by(_push.global_position + side * 4.2))
	if way.size() < 2:
		return
	send_animal(way, 5.2, 0.0)
	say("medic", "Go on, Lotus! Show them!", "", animal.global_position)


func _animal_there() -> void:
	animal_state = "clear"
	animal_does = {"push": true}
	_t_push = 0.0


var _t_push := -1.0
var _shoving := false


## A friend's computer: a wreck slides off the road there, too.
func _shoved(id: int, off: Vector3, secs: float) -> void:
	for h in game.hulls:
		if is_instance_valid(h) and h.get("uid") == id and not h.alive:
			create_tween().tween_property(h, "global_position", h.global_position + off.limit_length(12.0), clampf(secs, 0.1, 6.0))


func _lotus(dt: float, me: Vector3) -> void:
	_lotus_t = maxf(0.0, _lotus_t - dt)
	if animal == null:
		return
	if _t_push >= 0.0:
		_t_push += dt
		if is_instance_valid(_push):
			var away: Vector3 = _push.global_position - animal.global_position
			away.y = 0.0
			animal.rotation.y = lerp_angle(animal.rotation.y, atan2(-away.x, -away.z), minf(1.0, dt * 5.0))
			for u in game.foes():
				if u.brain and u.global_position.distance_to(animal.global_position) < 11.0:
					u.brain.scare(animal.global_position, 2.0)
			if _t_push > 1.2 and _push.get("alive") == true and _push.has_method("tip"):
				var s := signf(_push.global_basis.x.dot(away))
				_push.tip(s if s != 0.0 else 1.0, game.me.uid)
				_t_push = maxf(_t_push, 1.2)
			elif _t_push > 1.0:                # a wreck slides off the road
				if not _shoving:
					_shoving = true
					tell_all("_shoved", [int(_push.get("uid")) if _push.get("uid") != null else 0, away.normalized() * 7.8, 3.0])
				_push.global_position += away.normalized() * dt * 2.6
				animal.global_position += away.normalized() * dt * 2.6
		if _t_push > 4.0:
			_shoving = false
			_t_push = -1.0
			_lotus_t = LOTUS_REST
			animal_does = {"trumpet": true}
			get_tree().create_timer(2.5).timeout.connect(func() -> void: animal_does = {})
			animal_state = "waiting"
			charges = charges and step == 6
	elif animal_state == "waiting" and animal.global_position.distance_to(me) > 34.0 and not game.cam.is_position_in_frustum(animal.global_position + Vector3(0, 1.5, 0)) and step in [3, 4]:
		animal.global_position = _by(_spot("village") if _end_at == "west" else _spot("east"), Vector3(5, 0, 4))


func _auto() -> Vector3:
	match step:
		2:
			return aim if aim != Vector3.INF else _spot("west")
		3, 4:
			var c := _spot(_end_at)
			return c if _phase == 0 else _by(c, Vector3(-3, 0, 2))
		5:
			return aim if aim != Vector3.INF else _spot("east")
		6:
			return _spot("safe_end")
	return Vector3.INF


func _auto_press() -> void:
	if step == 6 and _phase == 2:
		_b_key()
