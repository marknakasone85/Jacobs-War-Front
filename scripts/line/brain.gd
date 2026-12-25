extends RefCounted
## What a soldier who isn't a person decides. It only fills in `me.ctl`, so brains move, aim and miss by the same rules
## as people. It thinks four times a second and steers every step.
##
## Enemies: "post" (hold a window, a gun, a gate), "guard" (stand or stroll until something happens), "wave" (keep coming
## at `goal`). Once they know about you they shoot from cover, duck when bullets come close, go round the side, and throw
## grenades at people who stay hidden. Your squad: "squad" (stay with you, fight from cover, pick up the wounded).

const G := preload("res://scripts/line/guns.gd")

const THINK := 0.25
const SEE := 120.0
const TURN := 5.2                 # radians a second

var game: Node
var me: Node
var mode := "guard"
var post := Vector3.INF           # where "post" stands
var post_look := Vector3.ZERO
var goal := Vector3.INF           # where a "wave" is going, or an order for the squad
var awake := false                # knows there's a fight
var target: Node = null
var sees := false                 # the target is in sight right now
var seen_t := -99.0               # when it last was
var known := Vector3.INF          # where we think it is
var tactic := ""                  # what it's doing now (for the test line): "cover" "peek" "flank" "push" "run" "help"
var helping: Node = null
var holding := Vector3.INF        # the squad: "hold this spot"
var rush := false                # no more hiding: straight at them (the last of a wave)
var order := Vector3.INF          # the squad: your own place there (orders.gd)
var order_look := Vector3.ZERO
var _order_cover := {}

var _t := 0.0
var _path := PackedVector3Array()
var _pi := 0
var _path_to := Vector3.INF
var _path_t := -9.0
var _cover := {}
var _cover_until := 0.0
var _peek := false
var _peek_t := 0.0
var _burst := 0.0
var _rest := 0.0
var _scared_until := -9.0
var _puzzled_until := -9.0
var _scared_of := Vector3.ZERO
var _on_target := 0.0             # seconds this target has been in sight (aim gets better)
var _react := 0.0
var _notice := 0.0
var _err := Vector2.ZERO
var _err_t := 0.0
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _look_at := Vector3.INF
var _flank := Vector3.INF
var _flank_until := 0.0
var _stuck_n := 0
var _aside_until := -1.0         # stuck on something the walking map doesn't know: a few steps to the side first
var _aside := Vector3.ZERO
var _aside_sd := 1.0
var _other_way := -1.0           # until then: round the other side of a car, this side is blocked
var _frag_t := 0.0
var _side := 1.0
var _wander_t := 0.0
var _skill := 1.0                 # error multiplier of this one
var _rng := RandomNumberGenerator.new()


func setup(g: Node, m: Node, start_mode: String) -> void:
	game = g
	me = m
	mode = start_mode
	_rng.seed = int(m.uid) * 7919 + 13
	_t = _rng.randf() * THINK
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_skill = _rng.randf_range(0.8, 1.25)
	_wander_t = _rng.randf_range(2.0, 7.0)
	_last_pos = m.global_position


## Something's behind him, he's sure of it. He stands still, looks about and doesn't shoot.
func puzzled(secs: float) -> void:
	_puzzled_until = game.clock + secs
	_stop()
	me.ctl["fire"] = false


## Something big and hairy is coming at him: he runs for a while.
func scare(from: Vector3, secs: float) -> void:
	if game.clock > _scared_until - secs * 0.5:
		_path_t = -9.0
	awake = true
	_scared_of = from
	_scared_until = game.clock + secs


func alert(where: Vector3, sure := false) -> void:
	if me.team == 0 and not awake:
		awake = true
		if Settings.has_arg("wake-debug"):
			print("WAKE ", me.global_position.snapped(Vector3.ONE * 0.1), " by ", where.snapped(Vector3.ONE * 0.1), " ", get_stack().slice(1, 4).map(func(f): return "%s:%d" % [f["function"], f["line"]]))
		_react = float(game.level_data["react"]) * _rng.randf_range(0.7, 1.5)
		game.on_awake(me)
	if sure or known == Vector3.INF or game.clock - seen_t > 4.0:
		known = where
		if not sure:
			seen_t = maxf(seen_t, game.clock - 3.0)


# ---------------------------------------------------------------- every physics step
func step(dt: float) -> void:
	if not me.active():
		return
	if game.clock < _puzzled_until:
		me.ctl["move"] = Vector2.ZERO
		me.ctl["fire"] = false
		me.ctl["crouch"] = false
		me.ctl["pitch"] = 0.12 * sin(game.clock * 2.0)
		return
	_t -= dt
	if _t <= 0.0:
		_t = THINK
		_think()
	if me.riding:                           # sitting on something: only look and shoot
		me.ctl["move"] = Vector2.ZERO
	else:
		_steer(dt)
	_aim(dt)


# ---------------------------------------------------------------- thinking
func _think() -> void:
	if not is_instance_valid(target):       # gone (a freed object also counts as null)
		target = null
		sees = false
	if game.clock < _scared_until:          # a gorilla! Nobody thinks about shooting now
		target = null
		sees = false
		me.ctl["fire"] = false
		me.ctl["crouch"] = false
		tactic = "scared"
		_leave_cover()
		var off := _flat(me.global_position - _scared_of).normalized()
		_go(me.global_position + off.rotated(Vector3.UP, _side * 0.5) * 13.0, true)
		return
	_watch()
	var c: Dictionary = me.ctl
	c["reload"] = false
	c["grenade"] = false
	c["jump"] = false
	if me.riding:
		c["ads"] = sees
		var gs: Dictionary = me.gun()
		c["reload"] = not sees and int(gs["ammo"]) < int(gs["g"]["mag"]) * 0.45
		return
	# a grenade at your feet beats everything
	var gr: Array = game.shots.grenades_near(me.global_position, 6.0, me.team)
	if not gr.is_empty():
		var away: Vector3 = me.global_position - (gr[0]["node"] as Node3D).global_position
		away.y = 0.0
		tactic = "run"
		_go(me.global_position + away.normalized() * 8.0, true)
		return
	if me.team == 1 and game.mission.has_method("dodge"):          # a monster is about to hit something: out of the red
		var out: Vector3 = game.mission.dodge(me)
		if out != Vector3.INF:
			tactic = "run"
			_leave_cover()
			_go(out, true)
			return
	if me.team == 1:
		_think_squad()
	else:
		_think_enemy()
	# reload when nobody's looking
	var s: Dictionary = me.gun()
	if not sees and int(s["ammo"]) < int(s["g"]["mag"]) * 0.45:
		c["reload"] = true


func _watch() -> void:
	var best: Node = null
	var best_k := 1e9
	var eye: Vector3 = me.eye()
	var facing: Vector3 = me.look()
	var tries := 0
	var list: Array = game.enemies_of(me)
	for u in list:
		var d: float = eye.distance_to(u.global_position)
		if d > minf(SEE, game.see_far) * _light_on(u):
			continue
		var k: float = d * (0.55 if u == target else 1.0) * (0.8 if u.uid == me.last_shooter else 1.0)
		if u.kit_id == "e_car" or u.kit_id == "e_heli":
			k *= 0.5 if _has_rockets() or me.kit_id == "heavy" else 2.6        # bullets don't hurt it: leave it to whoever has something that does
		if k >= best_k:
			continue
		var to: Vector3 = (u.chest() - eye).normalized()
		if me.team == 0 and not awake and facing.dot(to) < 0.42:
			continue
		if me.team == 0 and awake and facing.dot(to) < -0.35 and d > 7.0:
			continue
		tries += 1
		if tries > 4:
			break
		if game.can_see(me, u):
			best = u
			best_k = k
	if best == null:
		if sees:
			_on_target = 0.0
		sees = false
		_notice = maxf(0.0, _notice - 0.05)
		if target and (not is_instance_valid(target) or not target.alive or game.clock - seen_t > 14.0):
			target = null
		return
	# somebody who doesn't expect you needs a moment to notice
	if me.team == 0 and not awake:
		var d2: float = eye.distance_to(best.global_position)
		_notice += THINK * clampf(26.0 / maxf(4.0, d2), 0.12, 4.0) * (0.45 if best.crouch > 0.5 else 1.0) * (1.6 if best.sprinting else 1.0)
		if _notice < 1.0:
			_look_at = best.chest() if _notice > 0.45 else _look_at
			return
		alert(best.global_position, true)
	if target != best:
		_on_target = 0.0
		target = best
	sees = true
	seen_t = game.clock
	known = best.global_position


func _has_rockets() -> bool:
	return me.guns.size() > 1 and str(me.guns[1]["id"]) == "launcher" and int(me.guns[1]["ammo"]) + int(me.guns[1]["spare"]) > 0


# ---- Scorn's soldiers
func _think_enemy() -> void:
	var c: Dictionary = me.ctl
	c["ads"] = sees
	if not awake:
		c["fire"] = false
		c["crouch"] = false
		_stroll()
		return
	_react = maxf(0.0, _react - THINK)
	if mode == "post":
		_hold_post()
		return
	var quiet: float = game.clock - seen_t
	var d: float = me.global_position.distance_to(known) if known != Vector3.INF else 999.0
	# hidden too long? flush them out
	if not sees and quiet > 2.5 and quiet < 9.0 and d > 8.0 and d < 27.0 and me.grenades > 0 and game.may_throw(me):
		game.shots.lob(me, known + Vector3(_rng.randf_range(-1.5, 1.5), 0.3, _rng.randf_range(-1.5, 1.5)))
		_cover_until = game.clock + 1.0
		return
	if rush and goal != Vector3.INF:
		tactic = "rush"
		if sees and d < 14.0:
			_stop()
		else:
			_go(goal, not sees)
		return
	if _in_cover():
		_fight_from_cover(quiet)
		return
	# somewhere to be
	if tactic == "flank" and _flank != Vector3.INF:
		if me.global_position.distance_to(_flank) < 1.6 or (sees and d < 16.0) or game.clock > _flank_until:
			_flank = Vector3.INF
			tactic = ""
			game.give_flank(me)
		else:
			_go(_flank, not sees)
			return
	if mode == "wave" and goal != Vector3.INF and not sees and quiet > 1.5:
		tactic = "push"
		if me.global_position.distance_to(goal) > 3.0:
			_go(goal, me.global_position.distance_to(goal) > 25.0)
			return
	if known == Vector3.INF:
		_stroll()
		return
	var kit: String = me.kit_id
	var near := 9.0 if kit == "e_storm" else (34.0 if kit == "e_sniper" or kit == "e_mg" else 17.0)
	if sees and d < near * 1.4 or me.suppressed > 0.55:
		if _take_cover(16.0 if me.suppressed > 0.5 else 11.0):
			return
	if d > near or not sees:
		if game.take_flank(me) and d < 60.0:
			var f: Vector3 = game.flank_point(me, known, _side)
			if f != Vector3.INF:
				_flank = f
				_flank_until = game.clock + 15.0
				tactic = "flank"
				_go(f, true)
				return
		# bound forward from cover to cover
		if _take_cover(22.0, known):
			return
		tactic = "push"
		_go(known, d > 30.0 and not sees)
		return
	# in the open and in sight: side-step while shooting
	tactic = "open"
	_go(me.global_position + _sideways() * 3.0, false)


func _hold_post() -> void:
	tactic = "post"
	var c: Dictionary = me.ctl
	if post != Vector3.INF and me.global_position.distance_to(post) > 0.7:
		_go(post, me.global_position.distance_to(post) > 6.0)
		c["crouch"] = false
		return
	_stop()
	# up to shoot, down when it gets hot or to reload
	_peek_t -= THINK
	if me.suppressed > 0.62 or game.clock - me.last_hit_t < 0.5 or float(me.gun()["reload"]) > 0.0:
		c["crouch"] = true
		_peek_t = _rng.randf_range(0.8, 2.2)
	elif _peek_t <= 0.0:
		c["crouch"] = false
	# somebody got inside: turn round and face them (the target does that); alone and flanked, leave the post
	if sees and target and me.global_position.distance_to(target.global_position) < 5.0:
		c["crouch"] = false
	if not sees and game.clock - seen_t > 25.0 and _rng.randf() < 0.01:
		mode = "guard"


## A place with searchlights (level.in_the_light): in one you're seen from far away, in the dark only from near by.
func _light_on(u: Node) -> float:
	if me.team == 1 or not game.level.has_method("in_the_light"):
		return 1.0
	return 1.0 if game.level.in_the_light(u.global_position) or float(u.get("fired_t") if u.get("fired_t") != null else 0.0) > 0.0 else 0.34          # (a muzzle flash gives you away)


func _in_cover() -> bool:
	return not _cover.is_empty() and me.global_position.distance_to(_cover["pos"]) < 0.8 and game.clock < _cover_until


func _fight_from_cover(quiet: float) -> void:
	var c: Dictionary = me.ctl
	_stop()
	tactic = "peek" if _peek else "cover"
	_peek_t -= THINK
	if _peek and (me.suppressed > 0.6 or float(me.gun()["reload"]) > 0.0 or _peek_t <= 0.0):
		_peek = false
		_peek_t = _rng.randf_range(0.7, 2.0) + me.suppressed * 1.4
	elif not _peek and _peek_t <= 0.0 and float(me.gun()["reload"]) <= 0.0:
		_peek = true
		_peek_t = _rng.randf_range(1.4, 3.2)
	c["crouch"] = not _peek
	if quiet > 5.0 or not _covers_us():
		_leave_cover()


## Does this wall still stand between us and where they are?
func _covers_us() -> bool:
	if known == Vector3.INF:
		return true
	var to: Vector3 = known - (_cover["pos"] as Vector3)
	to.y = 0.0
	return to.normalized().dot(_cover["normal"]) > 0.15


func _leave_cover() -> void:
	if not _cover.is_empty():
		game.free_cover(_cover)
	_cover = {}
	_cover_until = 0.0


func _take_cover(reach: float, towards := Vector3.INF) -> bool:
	if known == Vector3.INF:
		return false
	if not _cover.is_empty() and game.clock < _cover_until:
		if me.global_position.distance_to(_cover["pos"]) > 0.8:
			tactic = "cover"
			_go(_cover["pos"], true)
		return true
	_leave_cover()
	var k: Dictionary = game.pick_cover(me, known, reach, towards)
	if k.is_empty():
		return false
	_cover = k
	_cover_until = game.clock + _rng.randf_range(7.0, 14.0)
	_peek = false
	_peek_t = _rng.randf_range(0.2, 0.8)
	tactic = "cover"
	_go(k["pos"], true)
	return true


func _stroll() -> void:
	_wander_t -= THINK
	if post != Vector3.INF and me.global_position.distance_to(post) > 7.0:
		_go(post, false)
		return
	if _wander_t <= 0.0:
		_wander_t = _rng.randf_range(4.0, 11.0)
		if post_look != Vector3.ZERO and _rng.randf() < 0.6:
			_look_at = me.eye() + post_look.rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * 20.0
		elif mode == "guard" and post != Vector3.INF:
			_go(post + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4)), false)


# ---- your squad
## Sent to a place of their own (orders.gd): they go there, stay there, and fight from there.
func send(p: Vector3, look: Vector3, cover := {}) -> void:
	recall()
	_leave_cover()
	order = p
	order_look = look
	holding = p
	_order_cover = cover
	if not cover.is_empty():
		game._taken[cover["pos"]] = true
	_path_t = -9.0


func recall() -> void:
	if not _order_cover.is_empty():
		game.free_cover(_order_cover)
	_order_cover = {}
	order = Vector3.INF
	holding = Vector3.INF


func _on_orders() -> void:
	var c: Dictionary = me.ctl
	var d: float = me.global_position.distance_to(order)
	if d > 0.9:
		tactic = "order"
		c["crouch"] = false
		_go(order, d > 7.0 and not (sees and me.global_position.distance_to(target.global_position) < 22.0))
		return
	_stop()
	tactic = "hold"
	_look_at = me.eye() + order_look * 20.0 if order_look != Vector3.ZERO else Vector3.INF
	var quiet: float = game.clock - seen_t
	_peek_t -= THINK
	if me.suppressed > 0.6 or game.clock - me.last_hit_t < 0.6 or float(me.gun()["reload"]) > 0.0:
		c["crouch"] = true
		_peek_t = _rng.randf_range(0.7, 1.8)
	elif _peek_t <= 0.0:
		c["crouch"] = quiet > 6.0 and not _order_cover.is_empty()        # nothing going on: keep low behind the wall
		if quiet > 6.0:
			_peek_t = _rng.randf_range(2.0, 4.0)
			if _rng.randf() < 0.35:
				c["crouch"] = false                 # a look over the top


func _think_squad() -> void:
	var c: Dictionary = me.ctl
	c["ads"] = sees and me.speed < 2.0
	var boss: Node = game.boss_of(me)
	# somebody's bleeding: the medic goes, or whoever is nearest when the medic can't
	if not is_instance_valid(helping) or not helping.downed or not helping.alive:
		helping = game.who_to_help(me)
	if helping:
		tactic = "help"
		_leave_cover()
		var d: float = me.global_position.distance_to(helping.global_position)
		if d > 1.5:
			_go(helping.global_position, d > 5.0)
			c["crouch"] = false
		else:
			_stop()
			c["crouch"] = true
			c["fire"] = false
			_look_at = helping.global_position
			game.help_up(me, helping, THINK)
		return
	if order != Vector3.INF:
		_on_orders()
		return
	var base: Vector3 = holding if holding != Vector3.INF else (boss.global_position if boss else me.global_position)
	var away: float = me.global_position.distance_to(base)
	# lost behind and out of sight: catch up without making you wait
	if holding == Vector3.INF and boss and away > 42.0 and game.sneak_up(me):
		return
	# don't stand on your toes, or in front of your gun
	if boss and _in_the_way(boss):
		tactic = "aside"
		var out: Vector3 = _clear_of(boss)
		_leave_cover()
		_path_t = -9.0
		_go(out, false)
		return
	var leash := 9.0 if holding != Vector3.INF else 15.0
	if away > leash * 1.7:
		_leave_cover()
		tactic = "follow"
		c["crouch"] = false
		_go(_spot_by(base), away > 11.0)
		return
	if sees and target and target.kit_id in ["e_car", "e_truck"] and me.grenades > 0 and game.clock > _frag_t:
		var dc: float = me.global_position.distance_to(target.global_position)
		if dc > 8.0 and dc < 26.0:
			_frag_t = game.clock + _rng.randf_range(6.0, 11.0)
			game.shots.lob(me, target.global_position + Vector3(0, 0.5, 0))
	var fight: bool = known != Vector3.INF and game.clock - seen_t < 5.0
	if fight:
		if _in_cover():
			_fight_from_cover(game.clock - seen_t)
			return
		if _take_cover(9.0):
			return
		tactic = "open"
		c["crouch"] = me.suppressed > 0.3 or me.speed < 0.3
		if sees:
			_stop()
		return
	_leave_cover()
	tactic = "follow"
	c["crouch"] = bool(boss and boss.crouch > 0.6 and away < 14.0)
	var spot := _spot_by(base)
	if me.global_position.distance_to(spot) > 3.2:
		_go(spot, boss != null and bool(boss.sprinting) or me.global_position.distance_to(spot) > 9.0)
	elif boss and boss.speed < 0.5:
		_stop()
		_wander_t -= THINK
		if _wander_t <= 0.0:
			_wander_t = _rng.randf_range(2.0, 5.0)
			_look_at = me.eye() + Vector3(sin(float(boss.ctl["yaw"]) + PI + me.uid * 1.3), 0, cos(float(boss.ctl["yaw"]) + PI + me.uid * 1.3)) * 20.0


func _in_the_way(boss: Node) -> bool:
	var off := _flat(me.global_position - boss.global_position)
	var d := off.length()
	if absf(me.global_position.y - boss.global_position.y) > 1.8:
		return false
	if d < 1.7:
		return true
	var ahead := _flat(boss.look()).normalized()
	return d < 9.0 and off.normalized().dot(ahead) > 0.93 and boss.speed < 3.0


func _clear_of(boss: Node) -> Vector3:
	var ahead := _flat(boss.look()).normalized()
	var right := Vector3(-ahead.z, 0, ahead.x)
	var off := _flat(me.global_position - boss.global_position)
	var side := 1.0 if off.dot(right) > 0.0 or (absf(off.dot(right)) < 0.2 and int(me.uid) % 2 == 0) else -1.0
	var p: Vector3 = boss.global_position + right * side * 3.4 - ahead * (0.5 + 0.9 * (int(me.uid) % 4))
	p.y = me.global_position.y
	return p


## A loose diamond round you, wide outside, tight indoors.
func _spot_by(base: Vector3) -> Vector3:
	var boss: Node = game.boss_of(me)
	var yaw: float = float(boss.ctl["yaw"]) if boss else 0.0
	var i: int = int(me.uid) % 4
	var wide := 1.0 if game.level.floor_of(base) < 0 else 0.55
	var off: Vector3 = [Vector3(-4.2, 0, 0.8), Vector3(4.2, 0, 1.2), Vector3(-2.8, 0, 5.0), Vector3(3.0, 0, 5.6)][i]
	return base + (off * wide).rotated(Vector3.UP, yaw)


# ---------------------------------------------------------------- getting there
func _go(where: Vector3, fast: bool) -> void:
	me.ctl["sprint"] = fast
	if fast:
		me.ctl["crouch"] = false
	if _path_to.distance_to(where) < 1.3 and game.clock - _path_t < 3.0 and _pi < _path.size():
		return
	if game.clock - _path_t < 0.35:
		return
	var got = game.find_path(me.global_position, where)
	if got == null:
		return
	_path_to = where
	_path_t = game.clock
	_path = got
	_pi = 0
	while _pi < _path.size() - 1 and _flat(_path[_pi] - me.global_position).length() < 0.5:
		_pi += 1


func _stop() -> void:
	_path = PackedVector3Array()
	_pi = 0
	_path_to = Vector3.INF
	me.ctl["sprint"] = false


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _sideways() -> Vector3:
	var to := _flat(known - me.global_position).normalized()
	if _rng.randf() < 0.12:
		_side = -_side
	return Vector3(-to.z, 0, to.x) * _side


func _steer(dt: float) -> void:
	var c: Dictionary = me.ctl
	if _pi >= _path.size():
		c["move"] = Vector2.ZERO
		_stuck = 0.0
		_last_pos = me.global_position
		return
	var to := _flat(_path[_pi] - me.global_position)
	while to.length() < 0.45 and _pi < _path.size() - 1:
		_pi += 1
		to = _flat(_path[_pi] - me.global_position)
	if _pi == _path.size() - 1 and to.length() < 0.35:
		_pi += 1
		c["move"] = Vector2.ZERO
		return
	var dir := to.normalized()
	# don't walk inside each other
	for u in game.fighters:
		if u == me or not u.alive:
			continue
		var off: Vector3 = _flat(me.global_position - u.global_position)
		var l := off.length()
		if l < 0.95 and l > 0.01 and absf(u.global_position.y - me.global_position.y) < 1.5:
			dir += off / l * (0.95 - l) * 1.3
	dir = _round_drums(_round_hulls(dir.normalized()))
	if game.clock < _aside_until:
		dir = _aside
	var yaw := float(c["yaw"])
	c["move"] = Vector2(dir.x * cos(yaw) - dir.z * sin(yaw), -dir.x * sin(yaw) - dir.z * cos(yaw))
	# trying to move without moving (whoever waits for a rope or slides down it isn't trying)
	if not me.is_physics_processing():
		_stuck = 0.0
		return
	_stuck += dt
	if me.global_position.distance_to(_last_pos) > 0.35:
		_stuck = 0.0
		_last_pos = me.global_position
		_stuck_n = maxi(0, _stuck_n - 1) if _rng.randf() < 0.2 else _stuck_n
	elif _stuck > 1.1:
		_stuck = 0.0
		_stuck_n += 1
		_other_way = -1.0 if game.clock < _other_way else game.clock + 4.5
		_flank = Vector3.INF
		if tactic == "flank":
			tactic = ""
		if _stuck_n >= 2:              # a parked helicopter, a wreck: along it, the other side each time, further every time
			if _stuck_n == 2 or _stuck_n == 4:
				_aside_sd = -_aside_sd
			var sd := _aside_sd
			var fl := _flat(_path[_pi] - me.global_position).normalized()
			_aside = (Vector3(-fl.z, 0, fl.x) * sd - fl * 0.25).normalized()
			_aside_until = game.clock + 0.5 + 0.45 * _stuck_n
		if _stuck_n >= 5:
			_stuck_n = 0
			game.free_up(me)
		c["jump"] = true
		_path_t = -9.0
		_path_to = Vector3.INF
		game.stuck_count += 1
		if _rng.randf() < 0.5:
			_leave_cover()


## Nor about fuel drums: a step to the side in good time.
func _round_drums(dir: Vector3) -> Vector3:
	for d in game.shots.drums:
		var o: Vector3 = (d["pos"] as Vector3) - me.global_position
		if absf(o.y) > 2.0 or absf(o.x) > 1.9 or absf(o.z) > 1.9:
			continue
		o.y = 0.0
		var ahead := o.dot(dir)
		if ahead < -0.1 or ahead > 1.7:
			continue
		var right := Vector3(-dir.z, 0, dir.x)
		var off := o.dot(right)                  # how far to the right of our way it stands
		if absf(off) < 0.78:
			var s := -signf(off) if absf(off) > 0.05 else _side
			return (dir * clampf(ahead * 0.6, 0.15, 1.0) + right * s).normalized()
	return dir


## The walking map doesn't know about cars and wrecks: slide along their sides.
func _round_hulls(dir: Vector3) -> Vector3:
	for q in game.hulls + game.blocks:
		var h = q[0] if q is Array else q          # blocks: [node, half its width, half its length]
		if not is_instance_valid(h):
			continue
		var hx := float(q[1]) if q is Array else 1.45
		var hz := float(q[2]) if q is Array else 3.8
		var p: Vector3 = h.global_transform.affine_inverse() * me.global_position
		if absf(p.x) > hx + 1.25 or absf(p.z) > hz + 1.4 or absf(p.y) > 3.0:
			continue
		var side := signf(p.x) if absf(p.x) > 0.25 else _side
		var turn: bool = game.clock < _other_way          # a wall or a drum is in the way on this side
		if turn and absf(p.z) > hz + 0.1:
			side = -side if absf(p.x) > 0.6 else _side
		var ax: Vector3 = _flat(h.global_basis.x).normalized()
		var az: Vector3 = _flat(h.global_basis.z).normalized()
		var along := az * signf(dir.dot(az) if absf(dir.dot(az)) > 0.05 else p.z)
		if absf(p.z) > hz + 0.1:
			return (ax * side + dir * 0.35).normalized()         # at the nose or the tail: out to the side first
		if turn:                       # back to the nose or the tail it came from
			along = -along
		return (along + ax * side * clampf(hx + 1.15 - absf(p.x), 0.0, 1.2)).normalized()
	return dir


# ---------------------------------------------------------------- aiming and pulling the trigger
func _aim(dt: float) -> void:
	var c: Dictionary = me.ctl
	var eye: Vector3 = me.eye()
	var at := Vector3.INF
	if not is_instance_valid(target):       # gone (a freed object also counts as null)
		target = null
		sees = false
	if sees and target and not target.alive:       # somebody else got him: don't shoot at a body
		sees = false
	if sees and target and target.alive:
		_on_target += dt
		at = target.chest() + Vector3(target.velocity.x, 0, target.velocity.z) * 0.06
		if target.kit_id in ["e_car", "e_truck"] and not game.clear_line(eye, at):          # sandbags in between: over them, at the turret
			at = target.eye() if target.has_method("eye") else target.global_position + Vector3(0, 2.6, 0)
	elif awake and known != Vector3.INF and game.clock - seen_t < 7.0 and me.team == 0:
		at = known + Vector3(0, 1.2, 0)
	elif me.team == 1 and known != Vector3.INF and game.clock - seen_t < 3.0:
		at = known + Vector3(0, 1.2, 0)
	elif _pi < _path.size():
		at = _path[mini(_pi + 1, _path.size() - 1)] + Vector3(0, 1.5, 0)
		if _flat(at - eye).length() < 0.8:
			at = Vector3.INF
	elif _look_at != Vector3.INF:
		at = _look_at
	elif post_look != Vector3.ZERO:
		at = eye + post_look * 20.0
	if at == Vector3.INF:
		c["fire"] = false
		return
	var to := at - eye
	var d := to.length()
	if sees and target:
		# the error shrinks while they keep looking at you, grows when you run or they're being shot at
		_err_t -= dt
		if _err_t <= 0.0:
			_err_t = _rng.randf_range(0.18, 0.42)
			var aim: float = float(game.level_data["aim"]) if me.team == 0 else 1.0
			var e: float = (0.55 + 1.9 * exp(-_on_target * 0.9)) * aim * _skill
			e *= 1.0 + float(target.speed) * 0.13 + me.suppressed * 1.5 + me.speed * 0.2
			if target.is_player and me.team == 0 and _on_target < 1.0:
				e *= 1.8                       # the first shots go wide: you get a warning, not a bullet
			_err = Vector2(_rng.randfn(0.0, 1.0), _rng.randfn(0.0, 0.7)) * deg_to_rad(e)
	var yaw := atan2(-to.x, -to.z) + (_err.x if sees else 0.0)
	var pitch := atan2(to.y, _flat(to).length()) + (_err.y if sees else 0.0)
	var turn := TURN * dt * (1.0 if sees else 0.7)
	c["yaw"] = rotate_toward(float(c["yaw"]), yaw, turn)
	c["pitch"] = move_toward(float(c["pitch"]), clampf(pitch, -1.2, 1.2), turn)
	_trigger(dt, d, absf(angle_difference(float(c["yaw"]), yaw)) + absf(float(c["pitch"]) - pitch))


func _trigger(dt: float, d: float, off: float) -> void:
	var c: Dictionary = me.ctl
	var fire := false
	_react = maxf(0.0, _react - dt)
	if me.team == 1 and game.calm:
		c["fire"] = false
		return
	# they haven't noticed us and nobody has fired: your squad waits for your first shot (or your knife)
	if me.team == 1 and not me.is_player and target and target.brain and not target.brain.awake and game.clock - game.our_shot > 8.0:
		c["fire"] = false
		return
	if sees and _react <= 0.0 and off < 0.06 and not me.sprinting and tactic != "run":
		if _rest > 0.0:
			_rest -= dt
		elif _burst > 0.0:
			_burst -= dt
			fire = true
			if _burst <= 0.0:
				_rest = _rng.randf_range(0.35, 1.0) * (1.0 + d * 0.012) * (0.75 if me.team == 1 else 1.0)
				game.done_shooting(me)
		elif game.may_shoot(me, target):
			var id: String = str(me.gun()["id"])
			_burst = _rng.randf_range(1.0, 2.2) if id == "mg" else (_rng.randf_range(0.18, 0.55) if bool(me.gun()["g"]["auto"]) else 0.05)
			if id == "sniper" or id == "launcher":
				_rest = _rng.randf_range(0.9, 1.6)
	# keep their heads down: shoot at where they went
	elif not sees and (awake and me.team == 0 or order != Vector3.INF) and str(me.gun()["id"]) == "mg" and known != Vector3.INF and game.clock - seen_t < 3.5 and off < 0.08:
		_burst -= dt
		fire = _burst > 0.0
		if _burst < -0.8:
			_burst = _rng.randf_range(0.5, 1.1)
	c["fire"] = fire
	# rockets are for people behind walls or in a bunch, not for one soldier at ten steps
	if me.guns.size() > 1:
		var want := 0
		if me.kit_id == "e_rocket":
			want = 0 if d > 14.0 and int(me.guns[0]["ammo"]) + int(me.guns[0]["spare"]) > 0 else 1
		elif me.kit_id == "sniper":
			want = 1 if d < 16.0 and sees else 0
		elif me.kit_id == "heavy":
			want = 1 if target and is_instance_valid(target) and (target.kit_id in ["e_car", "e_truck"] or target.kit_id == "beast" and target.wants_rocket()) and _has_rockets() else 0
		c["slot"] = want
