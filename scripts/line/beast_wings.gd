extends "res://scripts/line/beast.gd"
## Something with wings (hunts: Duskwing; made so that a dragon can have it, too). While `up` it flies by itself: it steers, leans into its
## turns, stays over the roofs, and nothing on the ground holds it. On the ground everything is as in beast.gd.
##   air_to(p, speed, then)   there through the air (p: where its body will be), then `then`; air_goal = INF: it hovers and looks at you
##   swoop(dir, length, low, speed)   down along a lane, `low` metres over the ground in the middle, and up again; swoop_hits(u) for everybody it sweeps
##   take_off(high)  come_down()       over(p, h) = p, but h metres over the ground, and over the roofs
## With friends: they see where it is from its place; up, dives and climbs tell their picture of it the rest.

var up := false
var air_goal := Vector3.INF
var air_speed := 12.0
var air_vel := Vector3.ZERO
var hang := 0.0                    # how much higher its middle is than its feet (m)
var _air_then := Callable()
var _swoop := {}
var _roll := 0.0
var _nose := 0.0
var _bob := 0.0
var _fall := 0.0
var dives := false                 # it's sweeping down a lane
var climbs := 0.0                  # how fast it goes up (m/s), for the beat of its wings


func shares() -> Array:
	return ["up", "dives", "climbs"]


## The highest thing at p: the ground or a roof.
func top_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 70.0, p.z), Vector3(p.x, -20.0, p.z), 1)
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var g: float = game.level.ground_at(p.x, p.z)
	return maxf(g, (h["position"] as Vector3).y) if not h.is_empty() else g


func over(p: Vector3, h: float) -> Vector3:
	var g: float = game.level.ground_at(p.x, p.z)
	return Vector3(p.x, maxf(g + h, top_at(p) + 5.0), p.z)


func take_off(h := 10.0) -> void:
	up = true
	_fall = 0.0
	air_vel = Vector3(0, 5.0, 0)
	air_to(over(global_position, h), 9.0)


func come_down() -> void:
	up = false
	air_goal = Vector3.INF
	_air_then = Callable()
	_swoop = {}
	_fall = maxf(0.0, -air_vel.y)
	air_vel = Vector3.ZERO


func air_to(p: Vector3, speed_: float, then := Callable()) -> void:
	if mood == "fight":                    # it stays over the map, where you can see it
		var half := Vector2(float(game.level_plan["size"][0]), float(game.level_plan["size"][1])) * 0.5
		p.x = clampf(p.x, -half.x, half.x)
		p.z = clampf(p.z, -half.y, half.y)
	air_goal = p
	air_speed = speed_
	_air_then = then


func swoop(dir: Vector3, length: float, low: float, speed_: float) -> void:
	air_goal = Vector3.INF
	_air_then = Callable()
	_swoop = {"from": global_position, "dir": dir, "len": length, "low": low, "v": speed_, "s": 0.0, "hit": {}}


## Stopped in the middle of it: it doesn't go on diving. (It's low then: hovering, it comes up by itself.)
func _stop_act() -> void:
	if not _swoop.is_empty():
		_swoop = {}
		if up:
			air_to(over(global_position, 11.0), 10.0)
	super._stop_act()


func swooping() -> bool:
	return not _swoop.is_empty()


## It sweeps over u right now.
func swoop_hits(_u: Node) -> void:
	pass


func swoop_over() -> void:
	pass


func treads() -> bool:
	return not up


func _on_ground(dt: float) -> void:
	if up:
		return
	var y: float = game.level.ground_at(global_position.x, global_position.z)
	if global_position.y > y + 0.05 and dt > 0.0:          # it falls
		_fall += 16.0 * dt
		global_position.y = maxf(y, global_position.y - _fall * dt)
		if global_position.y <= y:
			_lands_hard(_fall)
			_fall = 0.0
	else:
		global_position.y = y
	_tilt = 0.0
	_roll = lerpf(_roll, 0.0, minf(1.0, dt * 6.0))
	_nose = lerpf(_nose, 0.0, minf(1.0, dt * 6.0))
	rotation.x = _nose
	rotation.z = _roll


func _lands_hard(v: float) -> void:
	game.big_sound("monster_slam", global_position, clampf(v * 0.4, 0.0, 5.0))
	game.shake(global_position, clampf(v, 2.0, 11.0))
	if game.fx:
		dust(global_position, 4.0, 16)
	for u in game.people() + game.squad():          # whoever's underneath is blown aside: it never lies on anybody
		var o: Vector3 = u.global_position - global_position
		o.y = 0.0
		if o.length() < 6.5 and u.riding == null and u.active():
			game.push(u, (o.normalized() if o.length() > 0.3 else look()) * 9.5 + Vector3(0, 4.5, 0))


func _live(dt: float) -> void:
	super._live(dt)
	if up and mood != "gone" and (game.playing or mood in ["film", "own", "sleep"]):
		_wing(dt)
	dives = swooping()
	climbs = clampf(snappedf(air_vel.y, 0.5), -12.0, 12.0) if up else 0.0


func _wing(dt: float) -> void:
	_bob += dt
	if not _swoop.is_empty():
		_swooping(dt)
		return
	var want := Vector3.ZERO
	if air_goal != Vector3.INF:
		var to := air_goal - global_position
		var d := to.length()
		if d < maxf(1.8, air_speed * 0.16):
			var then := _air_then
			air_goal = Vector3.INF
			_air_then = Callable()
			if then.is_valid():
				then.call()
		else:
			want = to / d * air_speed * clampf(d / 7.0, 0.35, 1.0)
			var ahead := global_position + Vector3(air_vel.x, 0, air_vel.z).normalized() * 6.0
			if global_position.y < top_at(ahead) + 2.5 and Vector2(to.x, to.z).length() > 9.0:          # a roof in the way: over it
				want.y = maxf(want.y, 7.0)
	else:
		want = Vector3(sin(_bob * 0.7) * 0.8, sin(_bob * 1.5) * 0.7, cos(_bob * 0.5) * 0.8)
	var near := air_goal != Vector3.INF and global_position.distance_to(air_goal) < 12.0
	air_vel = air_vel.lerp(want, minf(1.0, dt * (4.0 if near else 1.9)))
	global_position += air_vel * dt
	var flat := Vector2(air_vel.x, air_vel.z).length()
	var was := yaw
	if flat > 3.5 and (action == "" or mood == "film"):
		_turn_to(atan2(-air_vel.x, -air_vel.z), dt, 1.0)
	elif action == "" and mood == "fight" and is_instance_valid(target):
		var t: Vector3 = target.global_position - global_position
		_turn_to(atan2(-t.x, -t.z), dt, 0.9)
	_lean(dt, clampf(angle_difference(was, yaw) / maxf(dt, 0.001) * 0.28, -0.6, 0.6), clampf(air_vel.y * 0.035 - flat * 0.012, -0.4, 0.35))
	speed = 0.0                              # (that one is for walking)


func _lean(dt: float, roll: float, nose: float) -> void:
	_roll = lerpf(_roll, roll, minf(1.0, dt * 3.0))
	_nose = lerpf(_nose, nose, minf(1.0, dt * 4.0))
	rotation = Vector3(_nose, yaw, _roll)


func _swooping(dt: float) -> void:
	var s := float(_swoop["s"]) + float(_swoop["v"]) * dt
	_swoop["s"] = s
	var l := float(_swoop["len"])
	var from: Vector3 = _swoop["from"]
	var dir: Vector3 = _swoop["dir"]
	var u := clampf(s / l, 0.0, 1.0)
	var p := from + dir * s
	var g: float = game.level.ground_at(p.x, p.z)
	var high: float = maxf(from.y - game.level.ground_at(from.x, from.z), float(_swoop["low"]) + 2.0)
	var k := pow(absf(2.0 * u - 1.0), 1.6)
	var y := g + lerpf(float(_swoop["low"]), high, k)
	if k > 0.25:
		y = maxf(y, top_at(p) + 1.5)
	var was := global_position
	global_position = Vector3(p.x, y, p.z)
	air_vel = (global_position - was) / maxf(dt, 0.001)
	yaw = rotate_toward(yaw, atan2(-dir.x, -dir.z), dt * 6.0)
	_lean(dt, 0.0, clampf(air_vel.y * 0.03, -0.7, 0.6))
	speed = 0.0
	for o in game.people() + game.squad():
		if o.active() and not (_swoop["hit"] as Dictionary).has(o.uid):
			var d: Vector3 = o.global_position - global_position
			if absf(d.y) < 5.0 and absf(d.dot(dir)) < 3.0 and absf(d.dot(Vector3(-dir.z, 0, dir.x))) < float(row.get("sweeps", 3.0)):
				_swoop["hit"][o.uid] = true
				swoop_hits(o)
	if u >= 1.0:
		_swoop = {}
		air_vel *= 0.4                         # (it brakes with its wings: or it would be off the map)
		swoop_over()


func _own_pose(st: Dictionary) -> void:
	st["air"] = up
	st["flap"] = 0.15 if dives else clampf(0.6 + climbs * 0.08, 0.15, 1.0)


func again(calm := 6.0) -> void:
	super.again(calm)
	_swoop = {}
	if not up:
		take_off()
