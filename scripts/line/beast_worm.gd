extends "res://scripts/line/beast.gd"
## The Burrower. It swims under the sand and hunts by ear: running feet, shots, and best of all something that beeps. It can't come up
## through rock. It swallows whatever it comes up under, bomb packs too: then press B. When it's up it slams down full length, or spits
## stones, and its mouth stands open.
##   soft(p)            sand, and no stone on it                 slabs     flat stones to stand on: {pos, r}
##   belly              it has swallowed a bomb pack             boom()    off it goes

const Ways2 := preload("res://scripts/line/beast_ways.gd")
const HOLE := 2.6                 # how wide it is where it comes out

var under := true
var rise := 0.0
var doing := "swim"               # swim burst up dig
var slabs: Array = []
var belly := false
var belly_t := 0.0
var wary_t := 0.0                 # after a bang it leaves packs alone for a while, and goes for feet
var hears := ""                   # what it's after: "" nothing, "you", "team", "pack"
var prey := Vector3.INF
var _do_t := 0.0
var _swim_t := 0.0
var _still_t := 0.0
var _loud := {}
var _ring := {}
var _bait = null                  # the pack it's coming for
var _mound: MeshInstance3D
var _up_for := 9.0
var _acts := 0
var _told_t := -99.0


var hears_id := 0                  # whom it hears: every computer asks if that's you

func shares() -> Array:
	return ["rise", "under", "doing", "belly", "hears", "hears_id", "wary_t"]


func more_shows() -> Array:
	return ["_burst_look", "_boom_look"]


func _seen(dt: float) -> void:
	if only_seen() and hears in ["you", "team"]:
		hears = "you" if game.me != null and hears_id == game.me.uid else "team"
	_ripples(dt)
	if doing == "burst" and mood == "fight" and game.fx and randf() < dt * 7.0:
		game.fx.shake_ring(global_position, float(row["attacks"]["burst"]["r"]) * 0.8)


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	_mound = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 2.3
	s.height = 1.9
	s.radial_segments = 22
	s.rings = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.70, 0.52, 0.37)
	m.roughness = 1.0
	s.material = m
	_mound.mesh = s
	_mound.visible = false
	g.add_child(_mound)
	_switch(false)


func _make_ways() -> void:
	ways.make(game, float(row["wide"]), func(p: Vector3) -> bool: return _sand(p))


func _sand(p: Vector3) -> bool:
	var h: Dictionary = game.ground_under(p + Vector3(0, 0.4, 0))
	return not h.is_empty() and str(h.get("surface", "")) == "sand"


func soft(p: Vector3) -> bool:
	return _sand(p) and not on_slab(p)


func on_slab(p: Vector3) -> bool:
	return slabs.any(func(s): return Vector2(p.x - s["pos"].x, p.z - s["pos"].z).length() < float(s["r"]) + 0.2)


## Its shapes are only there when it is.
func _switch(on: bool) -> void:
	under = not on
	downed = not on
	for h in _hits:
		h["off"] = not on
		(h["cs"] as CollisionShape3D).set_deferred("disabled", not on)


func treads() -> bool:
	return not under


func _on_ground(dt: float) -> void:
	var y: float = game.level.ground_at(global_position.x, global_position.z)
	global_position.y = lerpf(global_position.y, y, minf(1.0, dt * 8.0)) if dt > 0.0 else y
	rotation.x = 0.0


func throat() -> Vector3:
	return weak_point()


func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun")


# ---------------------------------------------------------------- what it hears
func _listen(dt: float) -> void:
	_bait = null
	for k in (game.shots._packs if wary_t <= 0.0 else []):
		if is_instance_valid(k["who"]) and int(k["who"].team) == 1 and soft(k["pos"]):
			_bait = k
	var best := Vector3.INF
	var most := 0.16
	hears = ""
	for u in [game.me] + game.squad():
		if not u.active():
			continue
		var n := 0.0
		if soft(u.global_position):
			n = 1.0 if u.speed > 5.0 else (0.62 if u.speed > 2.6 else (0.30 if u.speed > 1.0 and u.crouch < 0.5 else (0.10 if u.speed > 0.6 else 0.0)))
		if u.fired_t > 0.0:
			n = maxf(n, 0.7)
		if not u.is_player:
			n *= 0.45
		_loud[u.uid] = lerpf(float(_loud.get(u.uid, 0.0)), n, minf(1.0, dt * (4.0 if n > float(_loud.get(u.uid, 0.0)) else 0.9)))
		var k: float = float(_loud[u.uid]) * clampf(38.0 / maxf(8.0, u.global_position.distance_to(global_position)), 0.4, 1.3)
		if k > most:
			most = k
			best = u.global_position
			target = u
			hears = "you" if u == game.me else "team"
			hears_id = int(u.uid)
	if _bait != null:
		best = _bait["pos"]
		hears = "pack"
	if best != Vector3.INF:
		prey = best
		_still_t = 0.0
	else:
		_still_t += dt


# ---------------------------------------------------------------- what it does
func _fight(dt: float) -> void:
	if wary_t > 0.0:
		wary_t -= dt
		if wary_t <= 0.0:
			game.mission.on_hungry()
	if belly:
		belly_t -= dt
		if belly_t <= 0.0:                 # nobody pressed B: it goes off by itself, only not so well
			boom(false)
			return
	_do_t += dt
	match doing:
		"swim":
			_swimming(dt)
		"burst":
			_bursting(dt)
		"up":
			_standing(dt)
		"dig":
			rise = move_toward(rise, 0.0, dt / 1.1)
			if rise <= 0.24 and not under:
				_switch(false)
			if rise <= 0.0:
				_go_under()


func _go_under() -> void:
	doing = "swim"
	_do_t = 0.0
	_swim_t = 0.0
	_still_t = 0.0
	prey = Vector3.INF
	_acts = 0
	game.mission.on_under()


func dig() -> void:
	if doing == "dig" or under:
		return
	_stop_act()
	doing = "dig"
	_do_t = 0.0
	open_t = 0.0
	game.big_sound("monster_emerge", global_position, 0.0, 1.25)
	if game.fx:
		dust(global_position, 4.0, 14, Color(0.80, 0.62, 0.45, 0.55))


func _swimming(dt: float) -> void:
	_listen(dt)
	_swim_t += dt
	rumble(0.3, 0.0)
	if calm_t > 0.0:
		goal = Vector3.INF
		return
	if prey == Vector3.INF or _still_t > 7.5:
		if _still_t > 7.5:                 # not a sound: it comes up to have a look
			_still_t = 0.0
			var me: Vector3 = near_you().global_position
			for i in 14:
				var q := me + Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * randf_range(12.0, 19.0)
				if ways.stands(q) and soft(q):
					global_position = ways.ground(q)
					_come_up(global_position, 1.6, 3.5)
					game.mission.on_look()
					return
		goal = Vector3.INF
		return
	var d := Vector2(prey.x - global_position.x, prey.z - global_position.z).length()
	var near := ways.near(prey, 16.0)
	fast = true
	if near != Vector3.INF and (goal == Vector3.INF or goal.distance_to(near) > 2.0):
		goal = near
	var far_off := near == Vector3.INF or Vector2(near.x - global_position.x, near.z - global_position.z).length() < 2.4
	if d < 2.4 or _bait == null and _swim_t > 9.0 and d < 7.0:
		_come_up(_bait["pos"] if _bait != null else prey, 1.35 if _bait != null else 1.9 * float(hard["wind"]), 9.5)
	elif far_off and d < 15.0:             # you're on a rock: beside it, then
		_come_up(global_position, 1.6 * float(hard["wind"]), 9.5)
	elif near == Vector3.INF or far_off and d >= 15.0:
		_swim_t += dt * 2.0
		if _swim_t > 12.0:
			_come_up(global_position, 1.6, 6.0)


func _come_up(p: Vector3, wind: float, stay: float) -> void:
	if not ways.stands(p) or on_slab(p):   # close to a rock: as near as it can. It swims under the flat stones, but not up through one
		for i in 40:
			var q := p + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.8 + i * 0.16)
			if ways.stands(q) and not on_slab(q) or i > 12 and soft(q) and _bait != null and i < 16:
				p = q
				break
	goal = Vector3.INF
	_path = PackedVector3Array()
	p.y = game.level.ground_at(p.x, p.z)
	doing = "burst"
	_do_t = 0.0
	_up_for = stay * (1.15 if game.difficulty == "easy" else 1.0)
	global_position = p
	_ring = {"kind": "circle", "pos": p, "r": float(row["attacks"]["burst"]["r"]), "t": wind, "all": wind, "stay": 0.0, "what": "burst"}
	game.mission.dangers.append(_ring)
	seen_acts["burst"] = int(seen_acts.get("burst", 0)) + 1
	rumble(wind, 7.0)
	if game.clock - _told_t > 7.0:
		_told_t = game.clock
		var say: Array = row["attacks"]["burst"]["say"]
		game.mission.shout("sniper", say[randi() % say.size()], p, func() -> bool: return doing == "burst")


func _bursting(dt: float) -> void:
	game.shake(global_position, 0.9)
	if float(_ring["t"]) > 0.0:
		return
	var a: Dictionary = row["attacks"]["burst"]
	game.mission.dangers.erase(_ring)
	var p := global_position
	game.big_sound("monster_emerge", p, 5.0)
	game.shake(p, 13.0)
	everywhere("_burst_look", [p])
	for u in game.mission.inside_all(_ring):
		hurt(u, float(a["dmg"]), p, 0.0, "burst")
		var away: Vector3 = u.global_position - p
		away.y = 0.0
		game.push(u, (away.normalized() if away.length() > 0.3 else Vector3(1, 0, 0)) * 9.0 + Vector3(0, 7.0, 0))
	smash(p, 4.0, 300.0)
	doing = "up"
	_do_t = 0.0
	_acts = 0
	_wait = 0.9
	_switch(true)
	rise = 0.12
	if _bait != null and Vector2(_bait["pos"].x - p.x, _bait["pos"].z - p.z).length() < 4.5 and game.shots._packs.has(_bait):
		_swallow()
	elif is_instance_valid(target):
		var to: Vector3 = target.global_position - p
		yaw = atan2(-to.x, -to.z)


func _burst_look(p: Vector3) -> void:
	if game.fx:
		for i in 26:
			var d := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
			game.fx._puff(p + d * 2.0, d * 5.0 + Vector3(0, randf_range(5, 14), 0), Color(0.80, 0.62, 0.45, 0.6), 1.0, randf_range(3.0, 5.5), randf_range(1.4, 2.8), -0.6, 1.2, 0.0, 3.0)
			game.fx._drop(p + d * 1.5, d * 6.0 + Vector3(0, randf_range(6, 15), 0), Color(0.72, 0.54, 0.38), randf_range(1.2, 2.4), randf_range(0.08, 0.3), 1.0, 0.25, 0.012, p.y - 0.2)


func _boom_look(p: Vector3) -> void:
	if game.fx:
		for i in 30:
			var d := (-(model.get_node("Mouth") as Node3D).global_basis.z + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.8), randf_range(-0.6, 0.6))).normalized()
			game.fx._fire(p, d * randf_range(5.0, 16.0), 1.0, randf_range(2.4, 4.2), randf_range(0.5, 0.9), 1.2, 2.0, randf_range(2.0, 4.0))
			game.fx._spark(p, d * randf_range(9.0, 24.0), randf_range(0.6, 1.4), 0.05, 7.0, Color(1.0, 0.5, 0.14), 0.9, 0.4)


func _swallow() -> void:
	game.shots._packs.erase(_bait)
	(_bait["node"] as Node).queue_free()
	if game.wire:
		game.wire.tell("pack_gone", [_bait["pos"]])
	_bait = null
	belly = true
	belly_t = {"easy": 7.0, "normal": 7.0, "hard": 6.0}[game.difficulty]
	action = "gulp"
	act = {"kind": "", "wind": 1.0, "rest": 1.6}
	act_t = 0.0
	act_wind = 1.0
	act_time = 0.0
	act_len = 2.6
	_landed = false
	_danger = {}
	seen_acts["gulp"] = int(seen_acts.get("gulp", 0)) + 1
	game.mission.on_gulp()


func boom(mine: bool) -> void:
	if not belly:
		return
	belly = false
	_stop_act()
	var p := weak_point()
	game.shots.explode(p, 30.0, 4.0, null, 1, true)
	everywhere("_boom_look", [p])
	game.shake(p, 12.0)
	rise = 1.0
	_switch(true)
	doing = "up"
	wary_t = {"easy": 13.0, "normal": 16.0, "hard": 19.0}[game.difficulty]
	trick(0.26 if mine else 0.18, float(row["stun"]) * (1.0 if mine else 0.7))
	game.mission.on_boom(mine)


func stun(secs: float) -> void:
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	_back_t = 0.0
	glow = 0.7                             # (its mouth is right in front of you now: not blinding)


## The bang throws it back through the sand, away from you: its head has to come down in front of you, not on top of you.
func _thrown_back(dt: float) -> void:
	var me: Vector3 = near_you().global_position
	var away := global_position - me
	away.y = 0.0
	var d := away.length()
	ask("hang", clampf((d - 6.0) / 10.0, 0.15, 1.0), 0.5)
	_back_t += dt
	if d > 17.0 or _back_t > 1.6:
		return
	var best := Vector3.ZERO
	var bd := d + 0.02
	for i in 9:
		var dir := away.normalized().rotated(Vector3.UP, (i + 1) / 2 * 0.32 * (1.0 if i % 2 == 0 else -1.0))
		var q := global_position + dir * 11.0 * dt
		var far := Vector2(q.x - me.x, q.z - me.z).length()
		if ways.stands(q + dir * 1.0) and far > bd:
			bd = far
			best = q
			break
	if best != Vector3.ZERO:
		global_position = Vector3(best.x, global_position.y, best.z)
		if game.fx and randf() < dt * 40.0:
			dust(global_position, 2.4, 3, Color(0.80, 0.62, 0.45, 0.5))


var _back_t := 0.0


func _stun_over() -> void:
	glow = -1.0
	ask("hang", 0.0, 0.8)
	doing = "up"
	_do_t = _up_for - 1.4
	_wait = 9.0


func _standing(dt: float) -> void:
	rise = move_toward(rise, 1.0, dt / 0.55)
	if action != "":
		return
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	if target == null:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	_turn_to(atan2(-to.x, -to.z), dt, 1.0)
	if _do_t > _up_for:
		dig()
		return
	_wait -= dt
	if _wait > 0.0 or calm_t > 0.0 or belly:
		return
	var id := _pick_attack(to.length(), to, true)
	if id == "":
		_begin_roar()
		return
	_acts += 1
	begin(id)


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "spit":
		open_up(act_wind + 1.3)
		game.mission.on_mouth()


func _begin_roar() -> void:
	super._begin_roar()
	glow = -1.0
	ask("hang", 0.0, 0.6)
	if mood == "fight":
		open_up(3.0)
		game.mission.on_mouth()


func _lands() -> bool:
	match action:
		"slam":
			var d: Vector3 = _danger["dir"]
			var p: Vector3 = (_danger["pos"] as Vector3) + d * float(_danger["r"]) * 0.7
			game.big_sound("monster_slam", p, 5.0)
			game.shake(p, 12.0)
			if game.fx:
				for i in 6:
					dust((_danger["pos"] as Vector3) + d * (2.0 + i * 1.8), 2.6, 5, Color(0.80, 0.62, 0.45, 0.5))
			for u in game.mission.inside_all(_danger):
				hurt(u, float(act["dmg"]), u.global_position - d, float(act["push"]))
			smash(p, 4.0, 420.0)
			return true
		"spit":
			var n := int((act["n"] as Array)[phase - 1])
			for i in n:
				var to: Vector3 = target.global_position if is_instance_valid(target) else act_point
				if i > 0:
					to += Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				to.y = game.level.ground_at(to.x, to.z)
				var from := eye()
				lob(rock_node(0.7, Color(0.66, 0.48, 0.34)), from, to, clampf(from.distance_to(to) / 20.0, 1.0, 2.2) + 0.22 * i, act)
			game.big_sound("spit", eye(), 5.0, 0.7)
			return true
	return false


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	super._lob_lands(p, a)
	game.big_sound("rock_smash", p, 2.0, 1.1)
	game.shake(p, 4.5)
	if game.fx:
		dust(p, 2.6, 9, Color(0.80, 0.62, 0.45, 0.5))


## Somebody set off a pack near it, before it had it.
func startled(p: Vector3) -> void:
	if mood == "fight" and doing == "swim" and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 9.0 and calm_t <= 0.0:
		_come_up(global_position, 1.2, 5.0)


# ---------------------------------------------------------------- off it goes, under the sand
func travel(p: Vector3) -> void:
	_stop_act()
	belly = false
	ask("hang", 0.0, 0.5)
	mood = "own"
	_trip_to = p
	_trip_t = 0.0


var _trip_to := Vector3.INF
var _trip_t := 0.0


func _own(dt: float) -> void:
	if _trip_to == Vector3.INF:
		super._own(dt)
		return
	_trip_t += dt
	if not under or rise > 0.0:
		rise = move_toward(rise, 0.0, dt / 1.2)
		if rise <= 0.24 and not under:
			_switch(false)
		return
	rumble(0.3, 2.0)
	if goal == Vector3.INF and not arrived:
		fast = true
		goal = ways.near(_trip_to)
	if arrived or _trip_t > 40.0:
		_trip_to = Vector3.INF
		goal = Vector3.INF
		marched.emit()


func _own_pose(st: Dictionary) -> void:
	st["rise"] = rise
	st["speed"] = 0.0


func _live(dt: float) -> void:
	super._live(dt)
	if mood == "stun":
		_thrown_back(dt)


## The sand it pushes up while it swims.
func _ripples(dt: float) -> void:
	var moving := under and rise <= 0.0 and speed > 0.4 and mood in ["fight", "own"]
	_mound.visible = moving or doing == "burst" and mood == "fight"
	if _mound.visible:
		_mound.global_position = global_position - Vector3(0, 0.45 if moving else 0.25, 0)
		_mound.scale = Vector3(1.0, 1.0 + 0.12 * sin(game.clock * 9.0), 1.35)
		_mound.rotation.y = yaw
		if game.fx and moving:
			if randf() < dt * 26.0:
				var a := randf() * TAU
				game.fx._puff(global_position + Vector3(cos(a), 0.2, sin(a)) * 1.6, Vector3(cos(a) * 2.0, 1.8, sin(a) * 2.0), Color(0.80, 0.62, 0.45, 0.5), 0.6, 2.4, randf_range(0.8, 1.6), 0.1, 1.8, 0.0, 2.5)


func again(calm := 6.0) -> void:
	super.again(calm)
	belly = false
	wary_t = 0.0
	ask("hang", 0.0)
	_ring = {}
	rise = 0.0
	doing = "swim"
	_go_under()
	_switch(false)
	for i in 10:                         # not right under you
		var q := global_position + Vector3(cos(i * 0.63), 0, sin(i * 0.63)) * 20.0
		if ways.stands(q) and q.distance_to(near_you().global_position) > 16.0:
			global_position = ways.ground(q)
			break


func state_line() -> String:
	return " %s hears %s%s rise %.1f" % [doing, hears if hears != "" else "-", " BELLY" if belly else "", rise]
