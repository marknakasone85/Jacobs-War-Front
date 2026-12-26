extends "res://scripts/line/beast_wings.gd"
## Duskwing, 24 m from tip to tip. It only sees what's in the light, or what makes light (a gun that fires), and it can't leave a lamp alone.
## It dives along a lane, blows you over with its wings, and lets glittering dust fall that makes you slow. When a big lamp is on, it goes
## there, whatever it was doing: into the wires over it, and down.
##   lamps         the big ones (moth_lamp.gd), filled by hunt_moth.gd          sees(u)     who's in the light
##   wary_t        so long it has had enough of lamps

var lamps: Array = []
var lure: Node = null
var wary_t := 0.0
var plan_ := ""                    # what it's flying to: "" dive gust dust lamp
var blind_t := 0.0                 # so long it has seen nobody
var _flap_t := 0.0
var _again := false                # it has just come back for a second dive
var _side := 1.0


func shares() -> Array:
	return super.shares() + ["wary_t", "plan_"]


func more_shows() -> Array:
	return ["_gust_look"]


func _gust_look(f: Vector3) -> void:
	if game.fx:
		for i in 40:
			var d := f.rotated(Vector3.UP, randf_range(-0.6, 0.6))
			var p := global_position + d * randf_range(2.0, 7.0)
			p.y = game.level.ground_at(p.x, p.z) + 0.4
			game.fx._puff(p, d * randf_range(9.0, 18.0) + Vector3(0, randf_range(0.5, 3.0), 0), Color(0.86, 0.93, 1.0, 0.45), 0.8, randf_range(2.0, 3.6), randf_range(0.7, 1.3), 0.0, 1.6, 0.0, 3.0)


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	hang = 5.6 * float(r["scale"])
	shove_r = 16.0


## Its wings lie flat on the snow when it's down: nobody bumps into them, and no bullet stops there.
func _wings_solid(on: bool) -> void:
	for h in _hits:
		if str(h["part"]).begins_with("Fw") or str(h["part"]).begins_with("Hw"):
			h["off"] = not on
			(h["cs"] as CollisionShape3D).set_deferred("disabled", not on)


func come_down() -> void:
	super.come_down()
	_wings_solid(false)


func take_off(h := 10.0) -> void:
	super.take_off(h)
	_wings_solid(true)


func throat() -> Vector3:
	return weak_point()


func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun")


func sees(u: Node) -> bool:
	var p: Vector3 = u.global_position
	if u.fired_t > 0.0 or p.distance_to(global_position) < 9.0:
		return true
	for l in lamps:
		if l.state == "on" and l.global_position.distance_to(p) < 15.0:
			return true
	return game.level.has_method("in_the_light") and game.level.in_the_light(p)


func _choose() -> void:
	_pick_t = randf_range(3.0, 5.0)
	var best: Node = null
	var bk := 1e9
	for u in game.people() + game.squad():
		if not u.active() or not sees(u):
			continue
		var k: float = u.global_position.distance_to(global_position) * randf_range(0.6, 1.4) * (0.6 if u.is_player else 1.0)
		if k < bk:
			bk = k
			best = u
	target = best


# ---------------------------------------------------------------- the lamps
func _lit() -> Node:
	var best: Node = null
	for l in lamps:
		if l.state == "on" and l.t > 0.5 and l.global_position.distance_to(global_position) < 110.0 and (best == null or l.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = l
	return best


func _to_the_lamp(l: Node) -> void:
	_stop_act()
	_swoop = {}
	lure = l
	plan_ = "lamp"
	voice(str(row["roar"]), 0.0, 1.3)
	game.mission.on_lured(l)
	air_to(l.wires() - Vector3(0, hang, 0), 15.0, _in_the_wires)


func _in_the_wires() -> void:
	var l := lure
	lure = null
	plan_ = ""
	if not is_instance_valid(l) or l.state != "on":
		return
	seen_acts["zap"] = int(seen_acts.get("zap", 0)) + 1
	game.mission.lamp_does(l, "zap", {"easy": 20.0, "normal": 24.0, "hard": 28.0}[game.difficulty])
	voice("monster_hurt", 6.0, 1.3)
	come_down()
	wary_t = {"easy": 11.0, "normal": 14.0, "hard": 17.0}[game.difficulty] + float(row["stun"])
	if mood == "film":
		ask("daze", 1.0, 0.3)
		return
	trick({"easy": 0.26, "normal": 0.26, "hard": 0.30}[game.difficulty], float(row["stun"]))
	game.mission.on_zapped(l)


func stun(secs: float) -> void:
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	ask("daze", 1.0, 0.35)
	glow = 0.9                             # (right in front of you: not blinding)
	come_down()


func _stun_over() -> void:
	ask("daze", 0.0, 0.7)
	glow = -1.0
	take_off(12.0)
	voice(str(row["roar"]), 5.0)
	plan_ = ""
	_wait = 2.2


# ---------------------------------------------------------------- what it does
func _fight(dt: float) -> void:
	wary_t = maxf(0.0, wary_t - dt)
	_pick_t -= dt
	if not up:
		take_off(12.0)
	if swooping():
		return
	if plan_ != "lamp" and wary_t <= 0.0 and calm_t <= 0.0:
		var l := _lit()
		if l:
			_to_the_lamp(l)
			return
	if plan_ == "lamp":
		if not is_instance_valid(lure) or lure.state != "on":
			plan_ = ""
			lure = null
			air_goal = Vector3.INF
		elif air_goal == Vector3.INF:          # (something has stopped it on its way)
			_to_the_lamp(lure)
		return
	if action != "":
		return
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	blind_t = 0.0 if target != null else blind_t + dt
	_wait -= dt
	if air_goal != Vector3.INF and plan_ != "":
		return
	if _wait > 0.0 or calm_t > 0.0:
		if air_goal == Vector3.INF:
			_round_and_round()
		return
	var u: Node = target
	if u == null:                          # nobody in the light: it goes round and round, and now and then it guesses
		if blind_t < 9.0:
			if air_goal == Vector3.INF:
				_round_and_round()
			return
		blind_t = 0.0
		u = somebody()
		target = u
	_next(u)


func _round_and_round() -> void:
	var c: Vector3 = somebody().global_position
	var o := global_position - c
	o.y = 0.0
	o = (o.normalized() if o.length() > 1.0 else Vector3.RIGHT).rotated(Vector3.UP, _side * 0.75) * 25.0
	air_to(over(c + o, 13.0), 10.0)


func _next(u: Node) -> void:
	_side = -_side
	var p: Vector3 = u.global_position
	var o := global_position - p
	o.y = 0.0
	o = o.normalized() if o.length() > 1.0 else look() * -1.0
	var list := [["dive", 2.4]]
	if float(_cds.get("gust", 0.0)) <= 0.0:
		list.append(["gust", 1.6])
	if float(_cds.get("dust", 0.0)) <= 0.0:
		list.append(["dust", 1.8])
	var sum := 0.0
	for q in list:
		sum += float(q[1])
	var x := randf() * sum
	for q in list:
		x -= float(q[1])
		if x <= 0.0:
			plan_ = q[0]
			break
	match plan_:
		"dive":                            # from far enough away, where nothing stands between you
			var best := over(p + o * 25.0, 11.0)
			for i in 8:
				var dir := o.rotated(Vector3.UP, (i + 1) / 2 * 0.5 * (1.0 if i % 2 == 0 else -1.0))
				var from := p + dir * 25.0
				if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 6.0, 0), p + Vector3(0, 2.0, 0), 1)).is_empty():
					best = over(from, 11.0)
					break
			air_to(best, 15.0, _begin_now)
		"gust":
			air_to(over(p + o * 11.0, 4.5), 12.0, _begin_now)
		"dust":
			air_to(over(p + o * 2.0, 10.5), 12.0, _begin_now)


func _begin_now() -> void:
	var id := plan_
	plan_ = ""
	if mood != "fight" or id == "" or not is_instance_valid(target):
		return
	begin(id)


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "dive":
		act_len = act_wind + 5.0               # (it's over when it's up again: swoop_over)
		_danger["r"] = minf(float(_danger["r"]), (act_point - global_position).length() + 22.0)
		game.big_sound("wing_beat", global_position, 6.0, 0.7)
	elif id == "dust":
		_danger["pos"] = Vector3(act_point.x, game.level.ground_at(act_point.x, act_point.z), act_point.z)
		open_up(act_wind + 2.4)
		game.mission.on_dust()


func _acting(dt: float) -> void:
	var was: Vector3 = _danger.get("pos", Vector3.ZERO) if action == "dust" else Vector3.ZERO
	super._acting(dt)
	if action == "dust" and not _danger.is_empty():          # (that one falls where you were, not in front of it)
		_danger["pos"] = Vector3(act_point.x, game.level.ground_at(act_point.x, act_point.z), act_point.z) if act_t < act_wind * 0.62 else was


func _lands() -> bool:
	match action:
		"dive":
			swoop(_danger["dir"], float(_danger["r"]) + 6.0, 1.0, 27.0)
			_danger["stay"] = 1.4
			voice(str(row["roar"]), 4.0, 1.15)
			game.big_sound("monster_whoosh", global_position, 6.0, 0.7)
			return true
		"gust":
			var f: Vector3 = _danger["dir"]
			game.big_sound("wing_beat", global_position, 9.0, 0.55)
			game.big_sound("monster_whoosh", global_position, 6.0, 0.6)
			game.shake(global_position, 6.0)
			for u in game.mission.inside_all(_danger):
				hurt(u, float(act["dmg"]), u.global_position - f * 2.0, 0.0)
				game.push(u, f * 13.0 + Vector3(0, 4.5, 0))
			for l in lamps:
				if game.mission.inside(_danger, l.global_position, 2.0):
					game.mission.lamp_does(l, "out")
			everywhere("_gust_look", [f])
			return true
		"dust":
			game.big_sound("dust_cloud", global_position, 6.0)
			game.mission.add_dust(_danger["pos"], float(act["r"]), 7.0)
			return true
	return false


func swoop_hits(u: Node) -> void:
	var a: Dictionary = row["attacks"]["dive"]
	hurt(u, float(a["dmg"]), global_position - air_vel.normalized(), float(a["push"]), "dive")


## Whatever stops it: it isn't on its way to a lamp or a dive any more. (If the lamp is still on, it sees it again at once.)
func _stop_act() -> void:
	super._stop_act()
	if plan_ != "":
		plan_ = ""
		lure = null
		air_goal = Vector3.INF
		_air_then = Callable()


func swoop_over() -> void:
	_stop_act()
	if phase >= 2 and mood == "fight" and not _again and is_instance_valid(target) and target.active() and randf() < 0.55:          # and straight back
		_again = true
		plan_ = "dive"
		var back := Vector3(air_vel.x, 0, air_vel.z).normalized()
		air_to(over(target.global_position + back * 26.0, 11.0), 17.0, _begin_now)
		return
	_again = false
	_wait = randf_range(1.2, 2.2) * float(hard["rest"])
	air_to(over(global_position + Vector3(air_vel.x, 0, air_vel.z).normalized() * 8.0, 12.0), 12.0)


func _own_pose(st: Dictionary) -> void:
	super._own_pose(st)
	if action == "dive" and dives:
		st["t"] = maxf(act_t, act_wind)
		st["length"] = act_t + 2.0


func _seen(dt: float) -> void:
	if up and mood in ["fight", "own", "film"] and not dives:
		_flap_t -= dt
		if _flap_t <= 0.0:
			_flap_t = 1.5
			Sfx.play3d("wing_beat", global_position, -1.0, randf_range(0.8, 0.95))          # (every computer hears its own)


func again(calm := 6.0) -> void:
	super.again(calm)
	ask("daze", 0.0, 0.3)
	glow = -1.0
	plan_ = ""
	lure = null
	wary_t = 0.0
	_again = false
	game.mission.all_do("_no_dust", [], false)


func state_line() -> String:
	return " %s%s%s%s" % ["air " if up else "down ", plan_, " swoop" if swooping() else "", " wary" if wary_t > 0.0 else ""]
