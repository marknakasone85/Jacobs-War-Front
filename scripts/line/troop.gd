extends Node3D
## Tumbo's troop: six gorillas (level 5). Before they know you they sit in their clearing. Give Tumbo a banana and they come
## with you; F sends them at whatever you look at: soldiers get thrown into the bushes, trucks turned over, snipers shaken
## out of their trees, and the weak places in the fortress walls broken down. Nothing can hurt them. Afterwards they're out
## of breath for a while; a banana gets them going again at once.
##   setup(game, homes)     homes: where they sit [Vector3], Tumbo first
##   look() -> Dictionary   what F would do now: {kind: soldier truck wall tree ground, ref, pos, name}, {} = nothing
##   go_wild(what)          off they go        call_back()    that's enough
##   friends, bananas, wild_t, rest_t          signals: wall_down(id), all_back
## Weak walls come from the place (level.weak, crack(), break_wall()), tree houses from level.spots["lookouts"].

signal wall_down(id: String)
signal all_back
signal tree_shaken(id: String)

const Animals := preload("res://scripts/battle/models_animal.gd")
const Banana := preload("res://scripts/line/banana.gd")
const NAMES := ["Tumbo", "Mama Safi", "Knuckles", "Pepper", "Moto", "Biscuit"]
const FAST := [8.2, 7.8, 8.4, 9.4, 9.2, 5.0]
const REACH := [2.3, 2.1, 2.2, 1.8, 1.8, 0.6]
const FOLLOW := [Vector3(-3.6, 0, 3.4), Vector3(4.2, 0, 4.6), Vector3(3.4, 0, 2.6), Vector3(-5.6, 0, 1.6), Vector3(6.0, 0, 1.0), Vector3(2.0, 0, 5.5)]
const WILD := 17.0                    # seconds they go on for
const REST := 22.0                    # and then this long to get their breath back
const MOST := 9                       # bananas in your pack
const SEEN := 75.0                    # how far away you can point at something

var game: Node
var apes: Array = []                  # {i, name, node, st, pos, yaw, v, job, ref, goal, path, pi, path_t, act, hit, wait, home}
var friends := false
var bananas := 6
var wild_t := 0.0
var rest_t := 0.0
var _what := {}
var _turn := 0
var _still := 0.0
var _last_me := Vector3.ZERO
var _look_t := 0.0
var _seen := {}
var _flying: Array = []               # bananas in the air: {node, from, to, t, ape}
var _voice_t := 3.0


func setup(g: Node, homes: Array) -> void:
	game = g
	game.bank.add_apes()
	for i in NAMES.size():
		var n: Node3D = Animals.build("gorilla", i)
		var back: Node3D = apes[1]["node"].find_child("Rider", true, false) if i == 5 else null          # Biscuit rides on Mama Safi
		(back if back else self).add_child(n)
		var home: Vector3 = homes[i % homes.size()] + (Vector3.ZERO if i < homes.size() else Vector3(1.4, 0, 0.8))
		var a := {"i": i, "name": NAMES[i], "node": n, "st": {"speed": 0.0, "sit": true, "slam": 0, "swing": 0, "throw": 0}, "pos": home, "yaw": randf() * TAU, "v": 0.0, "job": "home",
			"ref": null, "goal": home, "path": PackedVector3Array(), "pi": 0, "path_t": -9.0, "act": -1.0, "hit": false, "wait": 0.0, "home": home, "n": 0}
		if back:
			a["job"] = "ride"
			a["st"].merge({"ride": true, "sit": false}, true)
		else:
			n.global_position = home
			n.rotation.y = a["yaw"]
		apes.append(a)


func ape(i: int) -> Dictionary:
	return apes[i]


func boss() -> Vector3:
	return apes[0]["pos"]


func found_bananas() -> bool:
	if bananas >= MOST:
		return false
	var n := mini(3, MOST - bananas)
	bananas += n
	game.hud.note("%d banana%s" % [n, "" if n == 1 else "s"])
	return true


# ---------------------------------------------------------------- what you're looking at
func look(by: Node = null) -> Dictionary:
	if not friends or wild_t > 0.0:
		return {}
	if game.clock - _look_t < 0.12 and (by == null or by == game.me):
		return _seen
	_look_t = game.clock
	_seen = {}
	var eye: Vector3 = game.eyes_of(by)[0]
	var ahead: Vector3 = game.eyes_of(by)[1]
	var best := 0.0
	for c in _things():
		var to: Vector3 = (c["pos"] as Vector3) + Vector3(0, 1.0, 0) - eye
		var d := to.length()
		if d > SEEN or d < 0.5:
			continue
		var off := ahead.angle_to(to)
		var wide := 0.055 + float(c.get("wide", 1.0)) / d          # bigger and nearer things are easier to point at
		if off > wide:
			continue
		var k: float = (1.0 - off / wide) * float(c.get("w", 1.0)) + 0.2 / d
		if k > best and (c["kind"] == "wall" or _open(eye, eye + to, c)):
			best = k
			_seen = c
	return _seen


func _things() -> Array:
	var out := []
	var level: Node = game.level
	for w in (level.get("weak") if level.get("weak") is Array else []):
		if not bool(w["broken"]) and not bool(w.get("later", false)):          # (later: not while they're shooting from it)
			out.append({"kind": "wall", "ref": w, "pos": w["pos"], "name": str(w.get("name", "the wall")), "wide": 2.8, "w": 1.6})
	if level.get("breakables") != null:                  # watchtowers, water tanks: they push them over (breakables.gd)
		for w in level.breakables.offers(game.cam.global_position, SEEN):
			out.append({"kind": "wall", "ref": w, "pos": (w["pos"] as Vector3) + Vector3(0, 2.2, 0), "name": str(w["name"]), "wide": 3.2, "w": 1.1})
	for t in level.spots.get("lookouts", []):
		var up: Array = _up_there(t["pos"])
		if not up.is_empty():
			out.append({"kind": "tree", "ref": t, "pos": t["pos"], "name": "the tree house", "wide": 2.2, "w": 1.4})
	for u in game.foes():
		if u.kit_id in ["e_car", "e_truck"]:
			out.append({"kind": "truck", "ref": u, "pos": u.global_position, "name": "the truck" if u.kit_id == "e_truck" else "the armoured car", "wide": 2.6, "w": 1.3})
		elif u.kit_id != "e_heli" and (u.brain or u.copy and "guns" in u) and not _indoors(u.global_position):
			out.append({"kind": "soldier", "ref": u, "pos": u.global_position, "name": "the soldiers", "wide": 1.2})
	return out


func _open(from: Vector3, to: Vector3, _c: Dictionary) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or (h["position"] as Vector3).distance_to(to) < 2.5


func _up_there(p: Vector3) -> Array:
	return game.foes().filter(func(u): return (u.brain != null or u.copy) and u.global_position.distance_to(p) < 4.5)


## Under a roof? A gorilla doesn't go through a door.
func _indoors(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, 6.0, 0), 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- orders
## F. Returns what to tell the player ("" = they're off).
## Who sent them last: what they do counts for him (with friends that isn't always you).
var _for: Node = null

func whose() -> Node:
	return _for if is_instance_valid(_for) else game.me


## With friends (wire.gd): the troop lives on the host's computer, the others only see it. Biscuit rides on Mama Safi, so he comes with her.
func cast() -> Array:
	return apes.map(func(a): return [a["node"] if a["job"] != "ride" else null, a["st"]])


func play(i: int, doing: Dictionary, dt: float, _sp: float) -> void:
	apes[i]["pos"] = (apes[i]["node"] as Node3D).global_position
	Animals.animate(apes[i]["node"], doing, dt)
	if i == 1:
		apes[5]["pos"] = (apes[5]["node"] as Node3D).global_position
		Animals.animate(apes[5]["node"], apes[5]["st"], dt)


func order(what: Dictionary, by: Node = null) -> String:
	_for = by
	if not friends:
		return ""
	if wild_t > 0.0:
		call_back()
		return "They're coming back"
	if what.is_empty():
		return "Look at a soldier, a truck or a weak wall, then press F"
	if rest_t > 0.0:
		if bananas <= 0:
			return "They're out of breath: %d s. A banana would help!" % ceili(rest_t)
		bananas -= 1
		_toss(apes[0])
	go_wild(what)
	return ""


func go_wild(what: Dictionary) -> void:
	_what = what
	wild_t = WILD
	rest_t = 0.0
	game.sound("ape/hoot", boss(), 3.0)
	for a in apes:
		if a["job"] == "ride":
			continue
		a["job"] = "wild"
		a["ref"] = null
		a["wait"] = 0.12 * float(a["i"])
		a["act"] = -1.0
		a["path_t"] = -9.0
	_share_out()


func call_back() -> void:
	wild_t = 0.0
	rest_t = REST
	_what = {}
	for a in apes:
		if a["job"] == "wild":
			a["job"] = "follow"
			a["ref"] = null
			a["act"] = -1.0
			a["path_t"] = -9.0
	all_back.emit()


## Who does what: the big ones take the wall, the truck or the tree; everybody else takes a soldier near there.
func _share_out() -> void:
	var kind := str(_what.get("kind", ""))
	var main_up := _main_up()
	for a in apes:
		if a["job"] != "wild" or a["act"] >= 0.0:
			continue
		if main_up and (kind == "wall" and a["i"] in [0, 2] or kind == "truck" and a["i"] in [0, 1, 2] or kind == "tree" and a["i"] in [0]):
			a["ref"] = _what
			continue
		var r = a["ref"]
		if r is Object and is_instance_valid(r) and r.alive and not r.is_queued_for_deletion():
			continue
		a["ref"] = _next_soldier(a)


func _main_up() -> bool:
	match str(_what.get("kind", "")):
		"wall":
			return not bool(_what["ref"]["broken"])
		"truck":
			return is_instance_valid(_what["ref"]) and _what["ref"].alive
		"tree":
			return not _up_there(_what["pos"]).is_empty()
	return false


func _next_soldier(a: Dictionary) -> Variant:
	var best = null
	var bd := 1e9
	var about: Vector3 = _what.get("pos", a["pos"])
	for u in game.foes():
		if u.brain == null or u.kit_id in ["e_car", "e_truck", "e_heli"] or u.is_queued_for_deletion():
			continue
		var far: float = u.global_position.distance_to(about)
		if far > 26.0 or absf(u.global_position.y - (a["pos"] as Vector3).y) > 5.0 or _indoors(u.global_position):
			continue
		if apes.any(func(o): return o != a and o["ref"] is Object and is_instance_valid(o["ref"]) and o["ref"] == u):
			continue
		var d: float = u.global_position.distance_to(a["pos"]) + far * 0.6
		if d < bd:
			bd = d
			best = u
	return best


# ---------------------------------------------------------------- every step
func _physics_process(dt: float) -> void:
	if game == null or game.me == null or game.wire and not game.wire.host:
		return
	_bananas_fly(dt)
	var me: Vector3 = game.me.global_position
	_still = _still + dt if me.distance_to(_last_me) < 0.02 else maxf(0.0, _still - dt * 3.0)
	_last_me = me
	if wild_t > 0.0:
		wild_t -= dt
		_share_out()
		_frighten()
		var idle: bool = not _main_up() and not apes.any(func(a): return a["job"] == "wild" and (a["act"] >= 0.0 or a["ref"] is Object and is_instance_valid(a["ref"])))
		if wild_t <= 0.0 or (idle and wild_t < WILD - 2.0):
			if _main_up() and wild_t <= 0.0 and str(_what["kind"]) == "wall":
				wild_t = 4.0          # they finish a wall they've started
			else:
				call_back()
	elif rest_t > 0.0 and friends:
		rest_t = maxf(0.0, rest_t - dt)
	_turn = (_turn + 1) % apes.size()
	for a in apes:
		_live(a, dt, me)
	_voice_t -= dt
	if _voice_t <= 0.0:
		_voice_t = randf_range(6.0, 14.0)
		var a: Dictionary = apes[randi() % 5]
		if (a["pos"] as Vector3).distance_to(me) < 40.0:
			game.sound("ape/grunt", a["pos"], -4.0, [0.85, 1.05, 0.95, 1.3, 1.25][a["i"]])


## Soldiers near a gorilla that's running at them drop everything and run.
func _frighten() -> void:
	if Engine.get_physics_frames() % 20 != 0:
		return
	for a in apes:
		if a["job"] != "wild":
			continue
		for u in game.foes():
			if u.brain and u.global_position.distance_to(a["pos"]) < 13.0 and not _indoors(u.global_position):
				u.brain.scare(a["pos"], 2.6)


func _live(a: Dictionary, dt: float, me: Vector3) -> void:
	var st: Dictionary = a["st"]
	if a["job"] == "ride":
		a["pos"] = (a["node"] as Node3D).global_position
		Animals.animate(a["node"], st, dt)
		return
	var want := 0.0
	st["charge"] = false
	st["push"] = false
	match str(a["job"]):
		"home":                               # sitting in the clearing
			st["sit"] = true
		"stay":                               # the mission moves it (the first meeting)
			pass
		"go":                                 # walk there, then stay
			st["sit"] = false
			want = 2.6 if (a["pos"] as Vector3).distance_to(a["goal"]) < 6.0 else 5.0
			if _walk(a, a["goal"], want, dt, 0.5):
				a["job"] = "stay"
				want = 0.0
		"follow":
			want = _follow(a, dt, me)
		"wild":
			want = _rage(a, dt)
	a["v"] = move_toward(float(a["v"]), want if a.get("moved", false) else 0.0, dt * 16.0)
	a["moved"] = false
	st["speed"] = float(a["v"])
	var n: Node3D = a["node"]
	n.global_position = a["pos"]
	n.rotation.y = lerp_angle(n.rotation.y, float(a["yaw"]), minf(1.0, dt * 7.0))
	st["turn"] = clampf(angle_difference(n.rotation.y, float(a["yaw"])), -1.0, 1.0)
	Animals.animate(n, st, dt)


func _follow(a: Dictionary, dt: float, me: Vector3) -> float:
	var st: Dictionary = a["st"]
	var b: Basis = Basis(Vector3.UP, float(game.me.ctl["yaw"]))
	var to: Vector3 = me + b * (FOLLOW[a["i"]] as Vector3)
	var p: Vector3 = a["pos"]
	var d := Vector2(p.x - to.x, p.z - to.z).length()
	var near := Vector2(p.x - me.x, p.z - me.z).length()
	var slack := 2.6 if float(a["v"]) > 0.3 else 5.0          # they don't fuss about being exactly there
	if near < 2.2 and _still < 1.0:                             # you're walking into one: it steps aside
		var off := p - me
		off.y = 0.0
		if off.length() < 0.1:
			off = b.x
		st["sit"] = false
		_step_to(a, p + off.normalized() * 2.0, 2.5, dt)
		return 2.5
	if d < slack:
		a["wait"] = float(a["wait"]) + dt
		st["sit"] = float(a["wait"]) > 2.5 + float(a["i"]) * 0.7
		if not st["sit"]:
			a["yaw"] = lerp_angle(float(a["yaw"]), b.get_euler().y, minf(1.0, dt * 0.7))
		return 0.0
	a["wait"] = 0.0
	st["sit"] = false
	var v := clampf(d * 0.9, 1.6, FAST[a["i"]] * 0.82)
	if d > 45.0 and not _watched(p) and not _watched(to):          # left behind far away: it knows a shorter way
		var q: Vector3 = game.level.near(to) if game.level.has_method("near") else to
		a["pos"] = q
		a["path_t"] = -9.0
		return 0.0
	_walk(a, to, v, dt, slack * 0.6)
	return v


func _watched(p: Vector3) -> bool:
	return game.cam.is_position_in_frustum(p + Vector3(0, 0.8, 0)) and _open(game.cam.global_position, p + Vector3(0, 0.8, 0), {})


## One gorilla in full swing. Returns how fast it's running.
func _rage(a: Dictionary, dt: float) -> float:
	var st: Dictionary = a["st"]
	st["sit"] = false
	if float(a["wait"]) > 0.0:
		a["wait"] = float(a["wait"]) - dt
		return 0.0
	var r = a["ref"]
	if r is Dictionary:
		match str(r["kind"]):
			"wall":
				return _on_wall(a, r["ref"], dt)
			"truck":
				return _on_truck(a, r["ref"], dt)
			"tree":
				return _on_tree(a, r["ref"], dt)
		return 0.0
	if float(a["act"]) >= 0.0:                 # in the middle of a throw
		a["act"] = float(a["act"]) + dt
		if not a["hit"] and float(a["act"]) > 0.29:
			a["hit"] = true
			if r is Object and is_instance_valid(r) and r.alive and r.global_position.distance_to(a["pos"]) < REACH[a["i"]] + 1.6:
				_throw(a, r)
		if float(a["act"]) > 0.62:
			a["act"] = -1.0
			a["ref"] = null
		return 0.0
	if not (r is Object and is_instance_valid(r) and r.alive):
		a["ref"] = null
		var c: Vector3 = _what.get("pos", a["pos"])          # nobody left for it: it drums and looks round
		if (a["pos"] as Vector3).distance_to(c) > 12.0:
			_walk(a, c, FAST[a["i"]] * 0.7, dt, 8.0)
			return FAST[a["i"]] * 0.7
		st["beat"] = true
		st["up"] = 1.0
		return 0.0
	st["beat"] = false
	st["up"] = 0.0
	var to: Vector3 = r.global_position
	if (a["pos"] as Vector3).distance_to(to) < REACH[a["i"]]:
		a["yaw"] = _yaw_to(a["pos"], to)
		a["act"] = 0.0
		a["hit"] = false
		st["swing"] = int(st["swing"]) + 1
		return 0.0
	st["charge"] = true
	_walk(a, to, FAST[a["i"]], dt, 0.3)
	return FAST[a["i"]]


func _throw(a: Dictionary, u: Node) -> void:
	var away: Vector3 = u.global_position - (a["pos"] as Vector3)
	away.y = 0.0
	away = (away.normalized() if away.length() > 0.1 else -(a["node"] as Node3D).global_basis.z).rotated(Vector3.UP, randf_range(-0.7, 0.7))
	var k: float = [1.15, 0.95, 1.05, 0.8, 0.8, 0.5][a["i"]]
	u.fling(away * randf_range(6.5, 9.0) * k + Vector3(0, randf_range(5.5, 7.5) * k, 0), whose().uid)
	game.sound("ape/slam", a["pos"], -5.0, 1.35)
	game.sound("ape/grunt", a["pos"], 2.0, 1.1)
	_dust(u.global_position, 5, 0.5, Color(0.42, 0.5, 0.26, 0.55))


# ---- the wall: up to it, both fists, both fists, back a few steps, and through
func _on_wall(a: Dictionary, w: Dictionary, dt: float) -> float:
	var st: Dictionary = a["st"]
	var side: Vector3 = Vector3(w["look"].z, 0, -w["look"].x) * (0.0 if a["i"] == 0 else 1.7)
	var spot: Vector3 = (w["pos"] as Vector3) + side - (w["look"] as Vector3) * (1.1 if a["i"] == 0 else 1.4)          # his fists land 1.1 m in front of him
	if bool(w["broken"]):
		a["ref"] = null
		return 0.0
	if float(a["act"]) < 0.0:
		st["charge"] = true
		if _walk(a, spot, FAST[a["i"]], dt, 0.7):
			a["act"] = 0.0
			a["n"] = 0
			a["hit"] = false
		return FAST[a["i"]]
	a["yaw"] = atan2(-(w["look"] as Vector3).x, -(w["look"] as Vector3).z)
	var t := float(a["act"])
	a["act"] = t + dt
	if t == 0.0:
		st["slam"] = int(st["slam"]) + 1
	if not a["hit"] and t > 0.35:
		a["hit"] = true
		if a["i"] == 0:
			a["n"] = int(a["n"]) + 1
			_wall_hit(w, int(a["n"]))
		else:
			game.sound("ape/slam", a["pos"], -4.0, 1.1)
	if t > (1.05 if a["i"] == 0 else 1.25):
		a["act"] = 0.0
		a["hit"] = false
	return 0.0


func _wall_hit(w: Dictionary, n: int) -> void:
	var p: Vector3 = (w["pos"] as Vector3) + (w["look"] as Vector3) * 0.9
	var id := str(w["id"])
	game.sound("ape/slam", p, 6.0, 0.85)
	game.sound("break/rock", p, 0.0 if n < 3 else 9.0, 0.9 if n < 3 else 0.6)
	game.shake(p, 7.0 + 3.0 * n)
	if n < 3:
		if w.has("breaks"):
			game.level.breakables.rattle(id)
			if game.wire:
				game.wire.did("breakables", "rattle", [id])
		else:
			game.mission.act("crack", [id, n])
		_dust(p + Vector3(0, 1.2, 0), 6 + 4 * n, 1.0, Color(0.66, 0.60, 0.50, 0.5))
		return
	if w.has("breaks"):
		game.level.breakables.smash(id, whose(), w["look"])
	else:
		game.mission.act("break_wall", [id])
	w["broken"] = true
	game.sound("big/howitzer_short", p, -6.0, 0.7)
	_dust(p + Vector3(0, 1.4, 0), 34, 2.4, Color(0.66, 0.60, 0.50, 0.6))
	for u in game.foes():                      # whoever stood behind it doesn't stand there any more
		if u.brain and u.global_position.distance_to(p + (w["look"] as Vector3) * 2.0) < 4.5:
			u.fling((w["look"] as Vector3) * 6.0 + Vector3(0, 4.5, 0), whose().uid)
		elif u.brain and u.global_position.distance_to(p) < 16.0:
			u.brain.scare(p, 2.0)
	wall_down.emit(id)


# ---- a truck: three of them against its side
func _on_truck(a: Dictionary, h, dt: float) -> float:
	if not is_instance_valid(h) or not h.alive:
		a["ref"] = null
		return 0.0
	var st: Dictionary = a["st"]
	var x: Vector3 = h.global_basis.x
	var side := signf(x.dot(boss() - h.global_position))
	side = side if side != 0.0 else 1.0
	var spot: Vector3 = h.global_position + x * side * [2.85, 2.5, 2.7][a["i"]] + h.global_basis.z * [0.0, 2.1, -1.8][a["i"]]
	if float(a["act"]) < 0.0:
		st["charge"] = true
		if _walk(a, spot, FAST[a["i"]] * 1.1, dt, 0.8) or (a["pos"] as Vector3).distance_to(spot) < 1.2:
			a["act"] = 0.0
		return FAST[a["i"]]
	a["act"] = float(a["act"]) + dt
	a["pos"] = Vector3(spot.x, (a["pos"] as Vector3).y, spot.z)
	a["yaw"] = _yaw_to(a["pos"], h.global_position + h.global_basis.z * [0.0, 2.1, -1.8][a["i"]])
	st["push"] = true
	h.speed = move_toward(h.speed, 0.0, dt * 9.0)          # it isn't going anywhere
	if a["i"] == 0 and float(a["act"]) > 1.15:
		h.tip(-side, whose().uid)
		for o in apes:
			if o["ref"] is Dictionary:
				o["act"] = -1.0
				o["ref"] = null
	return 0.0


# ---- a tree house: he shakes the tree until somebody falls out
func _on_tree(a: Dictionary, t: Dictionary, dt: float) -> float:
	var up := _up_there(t["pos"])
	if up.is_empty():
		a["ref"] = null
		return 0.0
	var foot: Vector3 = t["foot"]
	if float(a["act"]) < 0.0:
		a["st"]["charge"] = true
		if _walk(a, foot, FAST[0], dt, 2.0):
			a["act"] = 0.0
		return FAST[0]
	a["act"] = float(a["act"]) + dt
	a["yaw"] = _yaw_to(a["pos"], foot)
	a["st"]["push"] = true
	if fmod(float(a["act"]), 0.3) < dt:
		_dust(t["pos"], 3, 1.6, Color(0.30, 0.44, 0.16, 0.6))
		game.sound("hit/wood", t["pos"], 9.0, 0.6)
	if float(a["act"]) > 1.3:
		for u in up:
			u.fling(((u.global_position - foot) * Vector3(1, 0, 1)).normalized() * 3.5 + Vector3(0, 3.0, 0), whose().uid)
		a["act"] = -1.0
		a["ref"] = null
		tree_shaken.emit(str(t["id"]))
	return 0.0


# ---------------------------------------------------------------- getting about
static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## Along the walking map to `to`. True once it's within `near`.
func _walk(a: Dictionary, to: Vector3, v: float, dt: float, near: float) -> bool:
	var p: Vector3 = a["pos"]
	if Vector2(p.x - to.x, p.z - to.z).length() < near and absf(p.y - to.y) < 3.0:
		return true
	var path: PackedVector3Array = a["path"]
	var old: Vector3 = a.get("to", Vector3.INF)
	if (path.is_empty() or int(a["pi"]) >= path.size() or old.distance_to(to) > 1.5 or game.clock - float(a["path_t"]) > 3.0) and (_turn == a["i"] or path.is_empty()) and game.clock - float(a["path_t"]) > 0.25:
		path = game.level.path(p, to)
		a["path"] = path
		a["path_t"] = game.clock
		a["to"] = to
		a["pi"] = 0
	var i := int(a["pi"])
	while i < path.size() - 1 and Vector2(path[i].x - p.x, path[i].z - p.z).length() < 0.8:
		i += 1
	a["pi"] = i
	var next: Vector3 = path[i] if i < path.size() else to
	if i >= path.size() - 1 and Vector2(next.x - p.x, next.z - p.z).length() < 0.35:
		return Vector2(p.x - to.x, p.z - to.z).length() < near + 1.6          # as close as it gets
	_step_to(a, next, v, dt)
	return false


func _step_to(a: Dictionary, to: Vector3, v: float, dt: float) -> void:
	var p: Vector3 = a["pos"]
	var d := Vector3(to.x - p.x, 0, to.z - p.z)
	if d.length() < 0.05:
		return
	var dir := d.normalized()
	for o in apes:                            # shoulder to shoulder, not inside each other
		if o == a:
			continue
		var off: Vector3 = p - (o["pos"] as Vector3)
		off.y = 0.0
		var l := off.length()
		if l < 1.5 and l > 0.01:
			dir += off / l * (1.5 - l)
	dir = dir.normalized()
	p += dir * minf(maxf(float(a["v"]), 0.8), v) * dt
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.9, 0))
	var y: float = g["position"].y if not g.is_empty() else game.level.ground_at(p.x, p.z)
	p.y = lerpf(p.y, y, minf(1.0, dt * 12.0)) if absf(y - p.y) < 2.5 else y
	a["pos"] = p
	a["yaw"] = atan2(-dir.x, -dir.z)
	a["moved"] = true


# ---------------------------------------------------------------- bananas through the air, dust
func _toss(a: Dictionary) -> void:
	var n := Banana.build(0)
	add_child(n)
	var from: Vector3 = game.cam.global_position - game.cam.global_basis.z * 0.5 - Vector3(0, 0.3, 0)
	_flying.append({"node": n, "from": from, "t": 0.0, "ape": a})
	game.hud.note("Tumbo gets a banana. %d left" % bananas)


func _bananas_fly(dt: float) -> void:
	for f in _flying.duplicate():
		f["t"] = float(f["t"]) + dt / 0.55
		var k := float(f["t"])
		var n: Node3D = f["node"]
		if k >= 1.0:
			n.queue_free()
			_flying.erase(f)
			game.sound("ape/munch", f["ape"]["pos"], 2.0)
			continue
		var to: Vector3 = (f["ape"]["pos"] as Vector3) + Vector3(0, 1.3, 0)
		n.global_position = (f["from"] as Vector3).lerp(to, k) + Vector3(0, sin(PI * k) * 1.6, 0)
		n.rotation += Vector3(9.0, 3.0, 0) * dt


func _dust(p: Vector3, n: int, big: float, c: Color) -> void:
	if game.fx == null or not game.near_camera(p, 110.0):
		return
	for i in n:
		game.fx._puff(p + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)) * big, Vector3(randf_range(-1.5, 1.5), randf_range(0.2, 1.6), randf_range(-1.5, 1.5)) * big * 0.7,
			c, 0.4 * big, 1.5 * big, randf_range(0.8, 2.0), 0.15, 1.8, 0.0, 1.5)
