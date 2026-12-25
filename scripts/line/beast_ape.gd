extends "res://scripts/line/beast.gd"
## Thunderback. The roofs are his: he leaps from one to the next, throws chimneys from up there, and comes down on you. He beats his chest
## before he roars, and then the scar is in the open. Bells hurt his ears: he puts both hands over them, and leaves everything else.
##   perches        roofs he can sit on in this phase: [Vector3]          high      he's on one of them
##   hear(bell)     a bell rings                                          travel([Vector3...])   over the roofs, then `there`

signal there

var perches: Array = []
var high := true
var waits := false                # you're still on the way: he beats his chest up there and throws nothing
var deaf_t := 0.0                 # so long he's too angry to notice a bell
var hates: Node = null            # the bell he's going to smash
var later: Node = null            # a bell that rang while he was in the air
var floor_y := 0.0                # what he stands on up there
var _n := 0                       # attacks since he last moved
var _last_perch := Vector3.INF
var _trip: Array = []
var _hop_wait := 0.0
var _walk_t := 0.0


func shares() -> Array:
	return ["high"]


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	g.bank.add_apes()


## On a roof (or anywhere) without asking the ground.
func sit_on(p: Vector3, turn: float) -> void:
	high = true
	floor_y = p.y
	put(p, turn)


func _on_ground(dt: float) -> void:
	if not high:
		super._on_ground(dt)
		return
	global_position.y = lerpf(global_position.y, floor_y, minf(1.0, dt * 8.0)) if dt > 0.0 else floor_y
	_tilt = 0.0
	rotation.x = 0.0


func treads() -> bool:
	return not high


func _event(e: String) -> void:
	if e == "beat":
		game.sound("ape/drum", chest(), 9.0, 0.55)
		game.shake(global_position, 2.2)
	elif e == "roar":
		game.sound("ape/hoot", eye(), 9.0, 0.5)


# ---------------------------------------------------------------- bells
func hear(bell: Node) -> bool:
	if not alive or downed or mood != "fight" or deaf_t > 0.0:
		return false
	if hopping() or calm_t > 0.0:          # in the air: it gets him when he's down
		later = bell
		return false
	hates = bell
	deaf_t = {"easy": 18.0, "normal": 21.0, "hard": 24.0}[game.difficulty]
	trick(0.22, float(row["stun"]))
	return true


func stun(secs: float) -> void:
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	ask("ears", 1.0, 0.35)
	ask("lid", 0.75, 0.3)
	game.sound("ape/hoot", eye(), 7.0, 0.62)


func throat() -> Vector3:              # when he can't hear, it's his chest
	return weak_point()


func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun")


func _stun_over() -> void:
	ask("ears", 0.0, 0.4)
	_begin_roar()


func _begin_roar() -> void:
	super._begin_roar()
	ask("ears", 0.0, 0.4)
	act_wind = 2.3
	act_len = 4.4
	act = {"kind": "", "wind": 2.3, "rest": 2.1}
	if mood == "fight":
		open_up(3.6)
		game.mission.on_chest()


# ---------------------------------------------------------------- what he does
func _fight(dt: float) -> void:
	deaf_t = maxf(0.0, deaf_t - dt)
	if later != null and calm_t <= 0.0:
		var b := later
		later = null
		if is_instance_valid(b) and not b.broken and b.ringing > 0.0:
			game.mission._rung(b)
			return
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	if action != "":
		return
	if is_instance_valid(hates):
		_smash_bell(dt)
		return
	if target == null:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if goal == Vector3.INF:
		_turn_to(atan2(-to.x, -to.z), dt, 1.3)
	_wait -= dt
	if _wait > 0.0 or calm_t > 0.0:
		return
	var sees := _sees(target)
	if high and waits:
		if float(_cds.get("chest", 0.0)) <= 0.0:
			_cds["chest"] = 8.5
			_begin_roar()
	elif high:
		_from_above(d, to, sees)
	else:
		_in_the_street(dt, d, to, sees)


func _from_above(d: float, _to: Vector3, sees: bool) -> void:
	var list := []
	if sees and d > 9.0 and float(_cds.get("throw", 0.0)) <= 0.0:
		list.append(["throw", 2.2])
	if _n > 0 and float(_cds.get("chest", 0.0)) <= 0.0:
		list.append(["chest", 1.0])
	if _can_land(target.global_position) and d < 46.0 and float(_cds.get("leap", 0.0)) <= 0.0:
		list.append(["leap", 1.8 + 0.5 * phase])
	if not sees or _n >= 3:
		list.append(["perch", 2.4])
	match _draw(list):
		"throw":
			begin("throw")
			_n += 1
		"chest":
			_cds["chest"] = 16.0
			_n += 1
			_begin_roar()
		"leap":
			_n = 0
			_pounce(target.global_position)
		"perch":
			_to_perch()
		_:
			_wait = 0.4


func _in_the_street(dt: float, d: float, to: Vector3, sees: bool) -> void:
	var off := absf(angle_difference(yaw, atan2(-to.x, -to.z)))
	if _n >= 2 + randi() % 2:
		_to_perch()
		return
	if d < 11.0 and off < 0.7:
		goal = Vector3.INF
		_n += 1
		begin("pound" if float(_cds.get("pound", 0.0)) <= 0.0 and randf() < 0.6 else "swat")
		return
	if d < 26.0 and sees and _walk_t < 3.0 and absf(target.global_position.y - global_position.y) < 3.0:          # on his knuckles after you
		_walk_t += dt
		fast = true
		if goal == Vector3.INF:
			_toward(target.global_position, 6.0)
			if goal == Vector3.INF:
				_walk_t = 9.0
		return
	goal = Vector3.INF
	_walk_t = 0.0
	_n += 1
	if _can_land(target.global_position) and d > 12.0 and randf() < 0.5:
		_pounce(target.global_position)
	else:
		_to_perch()


func _draw(list: Array) -> String:
	var sum := 0.0
	for q in list:
		sum += float(q[1])
	var x := randf() * sum
	for q in list:
		x -= float(q[1])
		if x <= 0.0:
			return q[0]
	return ""


## Is there room for him where you are (a street, not a room)?
func _can_land(p: Vector3) -> bool:
	return ways.stands(p) and absf(p.y - game.level.ground_at(p.x, p.z)) < 1.6


func _pounce(p: Vector3) -> void:
	p = ways.ground(p)
	seen_acts["leap"] = int(seen_acts.get("leap", 0)) + 1
	var a: Dictionary = row["attacks"]["leap"]
	_cds["leap"] = float(a["cd"]) * float(hard["rest"])
	_crouch_then(p, 1.30 * float(hard["wind"]), 7.0, a, false)
	_shout("leap", a)                      # (after it: whether it still holds is asked of `action`)


## Gathers himself, then he's in the air. Up there it's red already.
func _crouch_then(p: Vector3, secs: float, how_high: float, a: Dictionary, roof: bool, then := Callable()) -> void:
	action = "leap"
	act = {"kind": "", "wind": 0.55, "rest": 90.0}
	act_t = 0.0
	act_wind = 0.55
	act_time = 0.0
	act_len = 90.0
	_landed = false
	_danger = {}
	_aim_d = {}
	if a.has("r"):                          # it's red from the moment he crouches: you have to be able to get away
		_aim_d = {"kind": "circle", "pos": p, "r": float(a["r"]), "t": act_wind + secs, "all": act_wind + secs, "stay": 0.0, "what": "leap"}
		game.mission.dangers.append(_aim_d)
	_jump_to = {"p": p, "secs": secs, "high": how_high, "a": a, "roof": roof, "then": then}


var _jump_to := {}
var _aim_d := {}


func _stop_act() -> void:
	super._stop_act()
	if not _aim_d.is_empty():
		game.mission.dangers.erase(_aim_d)
		_aim_d = {}


func _lands() -> bool:
	match action:
		"leap":
			var j := _jump_to
			var act_was := action
			var red := _aim_d
			_aim_d = {}
			high = true                    # (in the air nothing asks for the ground)
			leap(j["p"], j["secs"], float(j["high"]) + maxf(0.0, (j["p"] as Vector3).y - global_position.y) * 0.35, j["a"], func() -> void:
				high = j["roof"]
				floor_y = (j["p"] as Vector3).y
				action = ""
				_wait = randf_range(0.7, 1.4) * float(hard["rest"])
				if (j["then"] as Callable).is_valid():
					(j["then"] as Callable).call(), red)
			action = act_was               # (the model keeps its pose for the leap)
			game.sound("ape/grunt", eye(), 8.0, 0.6)
			return true
		"throw":
			var n := int((act["n"] as Array)[phase - 1])
			for i in n:
				var to: Vector3 = target.global_position if is_instance_valid(target) else act_point
				if i > 0:
					to += Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				to.y = _floor_at(to)
				var from: Vector3 = (model.get_node("HandR") as Node3D).global_position
				lob(rock_node(0.85, Color(0.55, 0.36, 0.28)), from, to, clampf(from.distance_to(to) / 21.0, 1.1, 2.4) + 0.25 * i, act)
			game.big_sound("rock_throw", eye(), 4.0)
			return true
		"pound":
			var p: Vector3 = _danger["pos"]
			game.big_sound("monster_slam", p, 4.0)
			game.shake(p, 11.0)
			if game.fx:
				dust(p, 4.5, 18)
			wave(p, 19.0, 1.5, float(act["dmg"]) * 0.36, 4.0)
			return false
		"swat":
			game.big_sound("monster_whoosh", eye(), 3.0)
	return false


func _floor_at(p: Vector3) -> float:
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.5, 0))
	return (g["position"] as Vector3).y if not g.is_empty() else game.level.ground_at(p.x, p.z)


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	super._lob_lands(p, a)
	game.big_sound("rock_smash", p, 3.0)
	game.shake(p, 5.0)
	bang_look(p, 1.2, "he", "concrete")


## The roof he can see you best from, but not the one he's on.
func _to_perch() -> void:
	var me: Vector3 = target.global_position if is_instance_valid(target) else global_position
	var best := Vector3.INF
	var bk := 1e9
	var space := get_world_3d().direct_space_state
	for p: Vector3 in perches:
		if p.distance_to(global_position) < 5.0 or p == _last_perch:
			continue
		var k := absf(Vector2(p.x - me.x, p.z - me.z).length() - 19.0) + randf() * 9.0 + (18.0 if p.distance_to(global_position) > 48.0 else 0.0)
		if is_instance_valid(target) and not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 6.5, 0), target.chest(), 1)).is_empty():
			k += 25.0
		if k < bk:
			bk = k
			best = p
	_n = 0
	if best == Vector3.INF:
		_wait = 0.8
		return
	_last_perch = best
	_crouch_then(best, clampf(best.distance_to(global_position) / 20.0, 0.9, 1.7), 4.5, {}, true)


func _smash_bell(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	var b := hates
	hates = null
	if b.broken:
		return
	var p: Vector3 = b.global_position
	var a: Dictionary = (row["attacks"]["leap"] as Dictionary).duplicate()
	seen_acts["bell"] = int(seen_acts.get("bell", 0)) + 1
	_n = 1
	game.mission.on_going_for(b)
	_crouch_then(ways.ground(p), 1.45, 8.0, a, false, func() -> void:
		if is_instance_valid(b):
			game.mission.smash_bell(b))


func _landed_on(p: Vector3, a: Dictionary) -> void:
	if a.is_empty():                    # on a roof: softer
		game.big_sound("monster_step", p, 4.0)
		game.shake(p, 4.0)
		if game.fx and game.near_camera(p, 90.0):
			dust(p, 2.6, 8)
		return
	super._landed_on(p, a)


# ---------------------------------------------------------------- over the roofs
func travel(way: Array) -> void:
	_stop_act()
	mood = "own"
	hates = null
	_trip = way.duplicate()
	_hop_wait = 0.2


func _own(dt: float) -> void:
	if action != "" or hopping():
		return
	if _trip.is_empty():
		return
	_hop_wait -= dt
	if _hop_wait > 0.0:
		return
	_hop_wait = 0.12
	var p: Vector3 = _trip.pop_front()
	var last := _trip.is_empty()
	_crouch_then(p, clampf(p.distance_to(global_position) / 19.0, 0.9, 1.8), 5.0, {}, true, func() -> void:
		if last:
			there.emit())


func _own_pose(st: Dictionary) -> void:
	st["air"] = hopping()
	if hopping():
		st["action"] = "leap"
		st["t"] = 1.0
		st["wind"] = 0.55
		st["length"] = 90.0


func again(calm := 6.0) -> void:
	super.again(calm)
	ask("ears", 0.0)
	hates = null
	later = null
	deaf_t = 0.0
	_n = 0


func state_line() -> String:
	return " %s deaf %.0f%s" % ["high" if high else "street", deaf_t, " hop" if hopping() else ""]
