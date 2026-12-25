extends "res://scripts/line/beast.gd"
## The Ember Queen. She flies round the place she's defending, just above the roofs, and nobody has to wait for her: everything that hits her
## up there makes her tired, and then she has to land. She always lands beside a water tank (the one nearest to you). On the ground she
## breathes fire, sweeps her tail, beats her wings. Empty the tank over her head and her fire is out: she sits there soaked and coughs, and
## the bright cracks in her chest count in full. After a while she's warm again, and off she goes.
##   air, doing         in the air / what she's at: "round" "path" (flying along `_legs`) "ground" "wet" "rest" (soaked for good: she only looks at the keep)
##   tired 0..1         full = she lands                 roost, wide    the middle of her round, and how big it is
##   tanks              the ones she can land at (water_tank.gd)      by_tank      the one she's standing at
##   splash(tank)       it opened: is she under it?      fly_to(p, then)   off she goes, whatever happens
##   carried            whom she has in her claws
## With friends (CONTRACT.md): what she decides happens in _live() on the host's computer; _seen() is what every computer draws by itself, from
## shares(). Whoever hangs in her claws: the host says so (carriers).

const Dragon := preload("res://scripts/battle/models_monster_dragon.gd")
const SPEED := 13.0
const HIGH := 11.5                 # her feet over the ground when she flies round (her chest is 4 m higher)
const STRAFE := 20.0               # m/s along a line of fire
const REACH := 7.6                 # a tank opens so near to her chest: she's wet

class Seat extends Node3D:          # whoever hangs in her claws sits on this (as with the Stacker's)
	var offer := ""
	var riders: Array = []

	func choose() -> void:
		pass

	func let_off(u: Node, _p: Vector3) -> void:
		riders.erase(u)
		u.riding = null


var air := false
var doing := "ground"
var tired := 0.0
var roost := Vector3.ZERO
var wide := 27.0
var tanks: Array = []
var by_tank: Node = null
var ground_t := 0.0               # how long she has been down
var stay := 15.0                  # and how long she stays if nobody empties the tank
var wet_t := 0.0
var carried: Node = null
var holding := 0.0                 # her egg
var waits := false                 # you're still on your way: she flies round and does nothing
var missed := 0                   # how often she got away dry
var seat: Seat
var _vel := Vector3.ZERO
var _legs: Array = []             # what she flies along: {p0, v0, p1, v1, secs, t, land, then}
var _turn_way := 1.0
var _pitch := 0.0
var _bank := 0.0
var _fly_k := 0.0
var _beat := 1.0
var _land_k := 0.0
var _dive_k := 0.0
var _air_n := 0                   # attacks since she took off
var _ground_n := 0
var _strafe := {}
var _held_t := 0.0
var _held_hurt := 0.0
var _land_yaw := INF
var _bolts := 0
var _bolt_t := 0.0
var _carry_to := Vector3.ZERO
var _grab_d := {}


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	max_hp *= float({"easy": 1.0, "normal": 1.25, "hard": 0.85}[g.difficulty])          # (she's the last one: on Normal she may take her time)
	hp = max_hp
	_links = [1.6, 2.03, 2.17, 2.2, 2.09, 1.95, 1.6]
	seat = Seat.new()
	(model.get_node("Claws") as Node3D).add_child(seat)
	seat.top_level = true


func _exit_tree() -> void:
	let_go()


var landing := false               # she brakes
var diving := false                # her wings half in
var clutched := false              # somebody hangs in her claws
var look_spot := Vector3.INF       # she looks at this, whatever else she does (her egg, one of you)


func shares() -> Array:
	return ["air", "doing", "tired", "waits", "holding", "landing", "diving", "clutched", "_beat", "look_spot", "roost"]


func more_shows() -> Array:
	return ["_soak_look", "_gust_look"]


## What goes on for a while (every computer, every step): fire, steam, and how her wings go from one thing to the next.
func _seen(dt: float) -> void:
	_fly_k = move_toward(_fly_k, 1.0 if air else 0.0, dt * 2.2)
	_land_k = move_toward(_land_k, 1.0 if landing else 0.0, dt * 3.0)
	_dive_k = move_toward(_dive_k, 1.0 if diving else 0.0, dt * 3.0)
	seat.global_position = (model.get_node("Claws") as Node3D).global_position          # (whoever hangs there doesn't roll about with her)
	seat.global_rotation = Vector3.ZERO
	if action in ["breath", "strafe"] and act_t >= act_wind and act_t < act_wind + act_time:
		var r := red()
		if not r.is_empty():
			var mouth := eye()
			var p: Vector3 = _breath_end(r, mouth) if action == "breath" else _strafe_front(r)
			Sfx.loop3d("queen_fire", "fire_breath", mouth.lerp(p, 0.6), 4.0)
			game._heat = 1.0
			if game.fx:
				flame(mouth, (p - mouth).normalized(), mouth.distance_to(p), dt)
				if action == "strafe" and game.near_camera(p, 110.0):
					for i in 3:
						var o := Vector3(randf_range(-2, 2), 0.2, randf_range(-2, 2))
						game.fx._fire(p + o, Vector3(0, randf_range(1.5, 5.0), 0) + (r["dir"] as Vector3) * 3.0, 1.0, randf_range(2.0, 3.4), randf_range(0.5, 1.1), 1.4, 1.0, randf_range(2.0, 3.4))
	if mood == "stun" and game.fx and randf() < dt * 4.0 and game.near_camera(global_position, 90.0):          # she steams
		game.fx._puff(weak_point() + Vector3(randf_range(-1, 1), randf_range(-1, 2), randf_range(-1, 1)), Vector3(0, 1.6, 0), Color(0.93, 0.95, 0.98, 0.4), 0.5, randf_range(1.6, 2.8), randf_range(1.2, 2.2), 1.0, 1.0, 0.0, 2.0)


## Where her fire ends now: in front of her, or on the line along the ground.
func _breath_end(r: Dictionary, mouth: Vector3) -> Vector3:
	var reach := float(r["r"])
	return mouth + ((r["dir"] as Vector3) * reach + Vector3(0, -mouth.y + global_position.y + 1.0, 0)).normalized() * reach


func _strafe_front(r: Dictionary) -> Vector3:
	var p: Vector3 = (r["pos"] as Vector3) + (r["dir"] as Vector3) * (act_t - act_wind) * STRAFE
	p.y = floor_at(p)
	return p


# ---------------------------------------------------------------- in the air
## Where she stands or flies now, in one go.
func put_air(p: Vector3, v: Vector3) -> void:
	global_position = p
	_vel = v
	yaw = atan2(-v.x, -v.z)
	air = true
	doing = "round"
	_legs = []
	_fly_k = 1.0
	_land_k = 0.0
	_pose_now(0.0)


func floor_at(p: Vector3) -> float:
	return game.level.ground_at(p.x, p.z)


func _leg(p1: Vector3, v1: Vector3, secs: float, then := Callable(), land := false) -> void:
	var a: Vector3 = global_position if _legs.is_empty() else _legs[-1]["p1"]
	var v: Vector3 = _vel if _legs.is_empty() else _legs[-1]["v1"]
	_legs.append({"p0": a, "v0": v, "p1": p1, "v1": v1, "secs": maxf(0.1, secs), "t": 0.0, "then": then, "land": land})
	doing = "path"


## Off she goes, along a wide curve over everything that's in the way.
func fly_to(p: Vector3, then := Callable()) -> void:
	_stop_act()
	mood = "own"
	goal = Vector3.INF
	if not air:
		_take_off()
	var d := p - global_position
	var flat := Vector3(d.x, 0, d.z)
	var high := maxf(global_position.y, p.y) + 9.0
	var mid := global_position + flat * 0.5
	mid.y = high
	_leg(mid, flat.normalized() * 17.0, clampf(flat.length() * 0.5 / 14.0, 1.6, 6.0))
	_leg(p, flat.normalized() * SPEED, clampf(flat.length() * 0.5 / 14.0, 1.4, 6.0), then)


func _take_off() -> void:
	air = true
	by_tank = null
	doing = "round"
	_vel = look() * 3.0 + Vector3(0, 7.0, 0)
	_land_yaw = INF
	game.big_sound("wing_beat", global_position, 8.0, 0.8)
	game.big_sound("monster_whoosh", global_position + Vector3(0, 3, 0), 3.0, 0.6)
	game.shake(global_position, 6.0)
	dust(global_position, 8.0, 26)


func _walk(dt: float) -> void:
	if not air:
		super._walk(dt)
		rotation.z = lerpf(rotation.z, 0.0, minf(1.0, dt * 6.0))
		return
	speed = 0.0
	var before := yaw
	if not _legs.is_empty():
		_along_leg(dt)
	else:
		_round(dt)
	var flat := Vector2(_vel.x, _vel.z)
	if _land_yaw != INF:
		yaw = rotate_toward(yaw, _land_yaw, dt * 2.4)
	elif flat.length() > 2.0:
		yaw = rotate_toward(yaw, atan2(-_vel.x, -_vel.z), dt * 2.6)
	var turn := angle_difference(before, yaw) / maxf(dt, 0.001)
	_bank = lerpf(_bank, clampf(turn * 0.75, -0.75, 0.75) if _land_yaw == INF else 0.0, minf(1.0, dt * 3.0))
	_pitch = lerpf(_pitch, clampf(atan2(_vel.y, maxf(4.0, flat.length())) * 0.6, -0.5, 0.5) if _land_yaw == INF else 0.0, minf(1.0, dt * 3.0))
	rotation = Vector3(_pitch, yaw, _bank)
	velocity = _vel


## Round and round, a bit above everything, and lower on the side where you are.
func _round(dt: float) -> void:
	var o := global_position - roost
	var a := atan2(o.z, o.x) + _turn_way * 0.62
	var to := roost + Vector3(cos(a), 0, sin(a)) * wide
	to.y = maxf(floor_at(to), roost.y) + HIGH + 1.6 * sin(game.clock * 0.7)
	for h: Rect2 in _houses:                      # over a roof, not through it
		if h.grow(3.0).has_point(Vector2(to.x, to.z)):
			to.y = maxf(to.y, _roof_of(h) + 3.0)
	var want := (to - global_position).normalized() * SPEED
	_vel = _vel.move_toward(want, dt * 13.0)
	global_position += _vel * dt
	_beat = 0.35 + 0.65 * smoothstep(-0.2, 0.7, sin(game.clock * 0.55) + _vel.y * 0.12)


var _tops := {}

func _roof_of(h: Rect2) -> float:
	if not _tops.has(h):
		_tops[h] = 0.0
		for p in game.level.places:
			var b: AABB = p["box"]
			if str(p["kind"]) == "building" and absf(b.position.x - h.position.x) < 0.1 and absf(b.position.z - h.position.y) < 0.1:
				_tops[h] = b.end.y
	return _tops[h]


func _along_leg(dt: float) -> void:
	var l: Dictionary = _legs[0]
	l["t"] = float(l["t"]) + dt / float(l["secs"])
	var k := minf(1.0, float(l["t"]))
	var s := float(l["secs"])
	var p0: Vector3 = l["p0"]
	var p1: Vector3 = l["p1"]
	var v0: Vector3 = (l["v0"] as Vector3) * s
	var v1: Vector3 = (l["v1"] as Vector3) * s
	var k2 := k * k
	var k3 := k2 * k
	var p := p0 * (2.0 * k3 - 3.0 * k2 + 1.0) + v0 * (k3 - 2.0 * k2 + k) + p1 * (3.0 * k2 - 2.0 * k3) + v1 * (k3 - k2)
	if not bool(l["land"]):
		p.y = maxf(p.y, floor_at(p) + 1.2)          # never into the hill
	if dt > 0.0:
		_vel = (p - global_position) / dt
	global_position = p
	_beat = 1.0 if _vel.y > -2.0 or bool(l["land"]) else 0.2
	if k >= 1.0:
		_legs.pop_front()
		_vel = l["v1"]
		if _legs.is_empty():
			doing = "round"
		if (l["then"] as Callable).is_valid():
			(l["then"] as Callable).call()


func _on_ground(dt: float) -> void:
	if not air:
		super._on_ground(dt)


func treads() -> bool:
	return not air


func _shove(dt: float) -> void:
	if not air or global_position.y - floor_at(global_position) < 2.5:
		super._shove(dt)


# ---------------------------------------------------------------- what counts
func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun") and not air


func throat() -> Vector3:
	return weak_point()


func chest() -> Vector3:
	if aim_spot != Vector3.INF:
		return aim_spot
	if mood == "stun":
		return weak_point()
	return _cam.global_position if _cam else global_position + Vector3(0, 4, 0)


## In the air every hit counts a good bit more than on her back when she stands: there's nothing else to shoot at, and it has to be worth it
## with every gun. Head and chest count most.
func _own_hit(h: Dictionary, dmg: float, shooter: int, _at: Vector3, how: String) -> bool:
	if not air or mood != "fight" or how == "blast":
		return false
	var mine: bool = is_you(shooter)
	var good := str(h["part"]) in ["Head", "Chest", "NeckA", "NeckB"]
	if mine:
		_feels(shooter, 2 if good else 1)
	_lose(dmg * (0.42 if good else 0.20) * (1.0 if mine else float(hard["team"])), "me" if mine else "team")
	return true


func take_hit(dmg: float, from: Vector3, shooter: int, at: Vector3, how: String) -> void:
	super.take_hit(dmg, from, shooter, at, how)
	if only_seen() or mood != "fight" or not air or dmg <= 0.0 or calm_t > 0.0:
		return
	var mine: bool = is_you(shooter)
	var k := dmg / float(row["puff"]) * float({"easy": 1.35, "normal": 1.0, "hard": 0.75}[game.difficulty]) * (1.0 if mine else 0.22) * (1.5 if how == "blast" else 1.0)
	if carried:
		_held_hurt += k
	else:
		tired = minf(1.0, tired + k)


## Water comes down: is she under it?
func splash(tank: Node, by: Node) -> void:
	var c := (_hit_at("Chest") + global_position) * 0.5
	if air or not active() or mood != "fight" or Vector2(tank.global_position.x - c.x, tank.global_position.z - c.z).length() > REACH + 1.5:
		game.mission.on_wasted(tank, by)
		return
	soak(float({"easy": 0.30, "normal": 0.20, "hard": 0.22}[game.difficulty]))
	game.mission.on_soaked(by)


## Her fire is out.
func soak(share: float) -> void:
	missed = 0
	aim_spot = Vector3.INF
	game.big_sound("dust_cloud", weak_point(), 7.0, 0.6)
	everywhere("_soak_look", [weak_point()])
	doing = "wet"
	var secs := float(row["stun"]) * float({"easy": 1.25, "normal": 1.05, "hard": 0.9}[game.difficulty])
	if phase < 3:
		trick(share, secs)
	else:                                 # the last phase only ends with the egg
		stun(secs)
		_lose(max_hp / 3.0 * share, "trick")


func _soak_look(p: Vector3) -> void:
	if game.fx:
		for i in 34:                      # up and to the sides: you want to see her chest
			var d := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1))
			game.fx._puff(p - look() * 1.5 + d * 1.2, d * randf_range(3.0, 8.0) - look() * 3.0 + Vector3(0, 4, 0), Color(0.93, 0.95, 0.98, 0.5), 0.8, randf_range(2.2, 4.2), randf_range(0.8, 1.6), 2.4, 1.2, 0.0, 2.5)


func stun(secs: float) -> void:
	if air:                               # she doesn't stop in the middle of the sky: she has had enough, and lands
		_stop_act()
		tired = 1.0
		_air_n = maxi(_air_n, 1)
		return
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	ask("sit", 1.0, 0.6)
	ask("lid", 0.45, 0.5)


func _stun_over() -> void:
	ask("sit", 0.0, 0.7)
	ask("lid", 0.05)
	doing = "ground"
	ground_t = 0.0
	stay = 3.5                          # a roar, perhaps one more fire, and up
	_ground_n = 1
	_begin_roar()


func _phase_done() -> void:
	let_go()
	ask("sit", 0.0, 0.7)
	ask("lid", 0.05)
	aim_spot = Vector3.INF
	_legs = []
	super._phase_done()


func again(calm := 6.0) -> void:
	let_go()
	if doing == "rest":                   # so near the end she has no more fight in her, whoever is down
		return
	super.again(calm)
	ask("sit", 0.0, 0.5)
	ask("lid", 0.05)
	aim_spot = Vector3.INF
	_legs = []
	tired = 0.0
	_strafe = {}
	if not air:
		_take_off()
	doing = "round"
	_wait = calm


# ---------------------------------------------------------------- what she does
func _fight(dt: float) -> void:
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	if air:
		_fight_from_above(dt)
	else:
		_fight_on_the_ground(dt)


func _fight_from_above(dt: float) -> void:
	if waits:
		return
	if doing != "round" and action == "" and carried == null and _legs.is_empty():          # whatever came between: nothing left to fly to, so round and round again
		doing = "round"
	if carried == null and doing == "round":
		tired = minf(1.0, tired + dt / float({"easy": 14.0, "normal": 16.0, "hard": 18.0}[game.difficulty]))
	if action != "" or doing != "round" or calm_t > 0.0:
		return
	_wait -= dt
	if target == null:
		return
	if tired >= 1.0 and _air_n > 0 or _air_n >= 3:
		_come_down()
		return
	if _wait > 0.0:
		return
	var list := []
	for id: String in ["strafe", "grab", "spit"]:
		var a: Dictionary = row["attacks"][id]
		if float(_cds.get(id, 0.0)) <= 0.0 and phase >= int(a.get("from", 1)) and (id != "grab" or _can_grab(target)):
			list.append([id, float(a["w"]) * (0.3 if id == str(_cds.get("last", "")) else 1.0)])
	var sum := 0.0
	for q in list:
		sum += float(q[1])
	var x := randf() * sum
	for q in list:
		x -= float(q[1])
		if x <= 0.0:
			_air_n += 1
			match str(q[0]):
				"strafe":
					_begin_strafe()
				"grab":
					_begin_grab()
				"spit":
					_begin_spit()
			return


func _own_act(id: String, wind: float, time: float, rest: float) -> void:
	var a: Dictionary = row["attacks"][id]
	action = id
	act = a.duplicate()
	act["kind"] = ""
	act_t = 0.0
	act_wind = wind
	act_time = time
	act_len = wind + time + rest
	_landed = false
	_tick = 0.0
	_danger = {}
	_cds[id] = act_len + float(a["cd"]) * float(hard["rest"])
	_cds["last"] = id
	seen_acts[id] = int(seen_acts.get(id, 0)) + 1
	_shout(id, a)


# ---- a line of fire on the ground, from one end to the other
func _begin_strafe() -> void:
	var a: Dictionary = row["attacks"]["strafe"]
	var t: Vector3 = target.global_position
	var d := t - global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 4.0 else look()
	var L := float(a["r"])
	var y := floor_at(t)
	var from := t - d * L * 0.5
	from.y = y
	var wind := float(a["wind"]) * float(hard["wind"])
	var pace_ := STRAFE
	_own_act("strafe", wind, L / pace_, 0.5)
	act_point = t
	_strafe = {"from": from, "dir": d, "len": L, "speed": pace_, "hit": {}, "burnt": -4.0}
	_danger = {"kind": "lane", "pos": from, "dir": d, "r": L, "wide": float(a["wide"]), "t": wind, "all": wind, "stay": act_time, "what": "strafe"}
	game.mission.dangers.append(_danger)
	var p1 := from - d * 11.0 + Vector3(0, 9.0, 0)
	_leg(p1, d * pace_, wind)
	_leg(from + d * (L + 4.0) + Vector3(0, 9.0, 0), d * pace_, (L + 15.0) / pace_)
	_leg(from + d * (L + 18.0) + Vector3(0, 15.0, 0), (d + Vector3(d.z, 0.3, -d.x) * 0.8).normalized() * SPEED, 1.0)
	game.big_sound("monster_whoosh", eye(), 4.0, 0.5)


func _strafing(dt: float) -> void:
	var d: Vector3 = _strafe["dir"]
	var s := (act_t - act_wind) * float(_strafe["speed"])
	var p: Vector3 = (_strafe["from"] as Vector3) + d * s
	p.y = floor_at(p)
	var mouth := eye()
	for u in [game.me] + game.squad():
		if not u.active() or u.riding or (_strafe["hit"] as Dictionary).has(u.uid) or not game.mission.inside(_danger, u.global_position, 0.1):
			continue
		var along: float = (u.global_position - (_strafe["from"] as Vector3)).dot(d)
		if absf(along - s) < 2.4:
			_strafe["hit"][u.uid] = true
			if _reaches(mouth, u):
				hurt(u, float(act["dmg"]), p, 2.0, "strafe")
	if s - float(_strafe["burnt"]) > 9.0:
		_strafe["burnt"] = s
		game.mission.burn(p, 3.6)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.15
		game.shake(p, 2.0)
		for q in game.shots.drums.duplicate():
			if (q["pos"] as Vector3).distance_to(p) < 3.4:
				game.shots.hurt_drum(q, 60.0, null)


## Nothing solid between her mouth and somebody?
func _reaches(from: Vector3, u: Node) -> bool:
	var space := get_world_3d().direct_space_state
	for p: Vector3 in [u.chest(), u.eye()]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, p, 1)).is_empty():
			return true
	return false


# ---- down she comes, and if you're still there she takes you along
func _can_grab(u: Node) -> bool:
	return is_instance_valid(u) and u.active() and u.riding == null and absf(u.global_position.y - floor_at(u.global_position)) < 1.6 and ways.stands(u.global_position)


func _begin_grab() -> void:
	var a: Dictionary = row["attacks"]["grab"]
	var secs := float(a["wind"]) * float(hard["wind"])
	_own_act("grab", secs, 0.0, 90.0)
	var t: Vector3 = target.global_position
	t.y = floor_at(t)
	_grab_d = {"kind": "circle", "pos": t, "r": float(a["r"]), "t": secs, "all": secs, "stay": 0.2, "what": "grab"}
	game.mission.dangers.append(_grab_d)
	doing = "path"
	game.big_sound("roar_dragon", eye(), 2.0, 1.25)


## Every step while she dives: the circle follows you, but slower than you run, and not at the very end.
func _diving(dt: float) -> void:
	var left := act_wind - act_t
	var c: Vector3 = _grab_d["pos"]
	if is_instance_valid(target) and left > 0.55:
		var to: Vector3 = target.global_position - c
		to.y = 0.0
		c += to.limit_length(4.6 * dt)
		c.y = floor_at(c)
		_grab_d["pos"] = c
	var d := c - global_position
	d.y = 0.0
	var over := c + Vector3(0, 0.6, 0)
	_legs = []
	if left > 0.02:                       # always along a new curve: down behind you, and through the circle
		var way := (d.normalized() if d.length() > 3.0 else look()) * 17.0
		_leg(over, way + Vector3(0, -2.0, 0), left)


func _snatch() -> void:
	game.mission.dangers.erase(_grab_d)
	var c: Vector3 = _grab_d["pos"]
	_grab_d = {}
	_legs = []
	var a: Dictionary = row["attacks"]["grab"]
	game.big_sound("monster_whoosh", c, 7.0, 0.9)
	game.shake(c, 6.0)
	dust(c, 4.0, 14)
	var got: Node = null
	for u in [game.me] + game.squad():
		if not u.active() or u.riding or Vector2(u.global_position.x - c.x, u.global_position.z - c.z).length() > float(a["r"]) + 0.2 or absf(u.global_position.y - c.y) > 3.0:
			continue
		hurt(u, float(a["dmg"]), c, 0.0, "grab")
		if u.active() and not game.is_protected(u) and (got == null or u.is_player):
			got = u
	var way := look() * 15.0
	if got == null:
		_leg(c + look() * 16.0 + Vector3(0, 11.0, 0), look() * SPEED + Vector3(0, 2, 0), 1.3, func() -> void: _act_done())
		return
	carried = got
	_held_t = 0.0
	_held_hurt = 0.0
	got.velocity = Vector3.ZERO
	if got == game.me:
		game.off_mount()
		game._ride_yaw = 0.0
	got.riding = seat
	got.seat = Vector3(0, -2.7, 0)
	seat.riders = [got]
	game.mission.on_grabbed(got)
	# up, half a round, and down again beside the middle of it all
	var side := Vector3(-way.z, 0, way.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	_carry_to = room_by(roost + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)))
	var high := roost.y + 11.0
	_leg(Vector3(c.x, high - 2.0, c.z) + way * 1.2, way.normalized() * SPEED + Vector3(0, 3, 0), 1.5)
	var far := roost + (way.normalized() * 0.7 + side).normalized() * wide * 0.8
	far.y = high
	_leg(far, side * SPEED, 1.7)
	_leg(_carry_to + Vector3(0, 2.6, 0), (_carry_to - far).normalized() * Vector3(6, 0, 6), 2.6, func() -> void:
		let_go()
		_leg(_carry_to + look() * 14.0 + Vector3(0, 11.0, 0), look() * SPEED, 1.5, func() -> void: _act_done()))


func _act_done() -> void:
	if action != "":
		_stop_act()
	doing = "round"
	_wait = randf_range(1.6, 2.6) * float(hard["rest"])


## Whoever hangs in her claws comes down, wherever she is, onto the ground.
func let_go() -> void:
	if carried == null:
		return
	var u := carried
	carried = null
	if not is_instance_valid(u):
		return
	seat.riders = []
	u.riding = null
	u.velocity = Vector3.ZERO
	if game.is_inside_tree() and is_instance_valid(game.mission):
		var p: Vector3 = u.global_position
		p.y = floor_at(p)
		var g: Vector3 = room_by(p)
		if g.distance_to(p) > 25.0 or absf(g.y - roost.y) > 6.0:          # (over a roof, over the wall: back to where the fight is)
			g = room_by(roost)
		u.global_position = g + Vector3(0, 0.1, 0)
		u._fall = 0.0
		if game.wire:                      # (a friend's own computer has to know where he stands now)
			game.wire.put(u)


## The nearest place where somebody can stand and walk away from (as the Stacker's _room_by): the walking map alone doesn't know what a hunt
## has put there, like the water tanks.
func room_by(p: Vector3) -> Vector3:
	var c := CapsuleShape3D.new()
	c.radius = 0.36
	c.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.collision_mask = 1 | 256
	var home: Vector3 = game.level.near(game.mission.checkpoint())
	for r: float in [0.0, 1.0, 2.0, 3.0, 4.5, 6.0, 8.0, 11.0, 15.0]:
		for k in (1 if r == 0.0 else 10):
			var a := TAU * k / 10.0
			var g: Vector3 = game.mission._by(p + Vector3(cos(a), 0, sin(a)) * r)
			q.transform = Transform3D(Basis(), g + Vector3(0, 1.05, 0))
			if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() and not (game.level.path(g, home) as PackedVector3Array).is_empty():
				return g
	return home


func _carrying(dt: float) -> void:
	if carried == null:
		return
	_held_t += dt
	if not is_instance_valid(carried) or not carried.active():
		let_go()
	elif _held_hurt >= 0.55 and _held_t > 0.8 and _legs.size() > 1:          # ow! she wants to get rid of you
		_held_hurt = -99.0
		game.mission.on_ouch(carried)
		tired = 1.0
		voice("monster_hurt", 5.0, 0.9)
		var last: Dictionary = _legs[-1]
		_legs = []
		var p: Vector3 = room_by(Vector3(global_position.x, floor_at(global_position), global_position.z).lerp(roost, 0.35))
		_leg(p + Vector3(0, 2.6, 0), (p - global_position).normalized() * Vector3(6, 0, 6), 1.5, last["then"])
		_carry_to = p
	elif _held_t > 9.0:
		let_go()


# ---- fireballs from up there
func _begin_spit() -> void:
	var a: Dictionary = row["attacks"]["spit"]
	_bolts = 0
	_own_act("spit", float(a["wind"]) * float(hard["wind"]), 0.9, 0.5)
	game.big_sound("monster_whoosh", eye(), 1.0, 0.8)


func _bolt() -> void:
	var a: Dictionary = row["attacks"]["spit"]
	var u: Node = target
	var to: Vector3 = u.global_position if is_instance_valid(u) else act_point
	if _bolts % 2 == 1 and is_instance_valid(u):
		to += Vector3(u.velocity.x, 0, u.velocity.z) * 1.1
	to += Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	to.y = floor_at(to)
	var n := look_node(["ball"])
	var from := eye()
	lob(n, from, to, clampf(from.distance_to(to) / 22.0, 1.1, 2.4), a)
	game.big_sound("spit", from, 4.0, 0.8)


func look_node(l: Array) -> Node3D:
	if l.size() != 1 or str(l[0]) != "ball":
		return super.look_node(l)
	var n := MeshInstance3D.new()
	n.mesh = _ball()
	n.set_meta("look", ["ball"])
	return n


static var _ball_mesh: SphereMesh

static func _ball() -> SphereMesh:
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = 0.5
		_ball_mesh.height = 1.0
		_ball_mesh.radial_segments = 14
		_ball_mesh.rings = 8
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.62, 0.18)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.42, 0.08)
		m.emission_energy_multiplier = 6.0
		_ball_mesh.material = m
	return _ball_mesh


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	super._lob_lands(p, a)
	game.sound("boom/cannon", p, 1.0, 0.85)
	game.shake(p, 6.0)
	bang_look(p, 2.4, "he", "concrete")
	game.mission.burn(p, 4.5)


func _fly(dt: float) -> void:
	super._fly(dt)
	if game.fx:
		for l in _lobs:
			var p: Vector3 = (l["node"] as Node3D).global_position
			for i in 2:
				game.fx._fire(p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), Vector3(0, 0.6, 0), 0.7, 0.25, 0.45, 0.5, 1.0, 4.0)


# ---------------------------------------------------------------- she has to land
## The tank nearest to you that's full, and a free spot beside it.
func _spot_by_tank() -> Array:
	var best := []
	var bk := 1e9
	var me: Vector3 = target.global_position if is_instance_valid(target) else roost
	for t in tanks:
		for i in 8:
			var a := TAU * i / 8.0
			var q: Vector3 = t.global_position + Vector3(cos(a), 0, sin(a)) * 5.0
			if not ways.stands(q) or absf(floor_at(q) - t.global_position.y) > 0.8:
				continue
			var see: Vector3 = (t.global_position - me) * Vector3(1, 0, 1)
			var in_line := see.normalized().dot((q - t.global_position).normalized())          # beside it, seen from where you are: she mustn't stand in your line of fire
			var k: float = t.global_position.distance_to(me) + absf(q.distance_to(me) - 13.0) * 0.8 + absf(in_line) * 12.0 + (60.0 if t.fill < 0.85 else 0.0)
			if k < bk:
				bk = k
				best = [t, ways.ground(q)]
	return best


func _come_down() -> void:
	var s := _spot_by_tank()
	if s.is_empty():
		_air_n = 1
		tired = 0.4
		return
	var p: Vector3 = s[1]
	by_tank = s[0]
	var a: Dictionary = row["attacks"]["land"]
	var secs := float(a["wind"]) * float(hard["wind"])
	_own_act("land", secs, 0.0, 0.6)
	var red := {"kind": "circle", "pos": p, "r": float(a["r"]), "t": secs, "all": secs, "stay": 0.1, "what": "land"}
	_danger = red
	game.mission.dangers.append(red)
	var to: Vector3 = (target.global_position if is_instance_valid(target) else roost) - p
	var face_ := atan2(-to.x, -to.z)
	var off := Vector3(-sin(face_), 0, -cos(face_))
	_leg(p - off * 5.0 + Vector3(0, 6.5, 0), off * 5.0 + Vector3(0, -3.0, 0), secs * 0.62, func() -> void:
		_land_yaw = face_)
	_leg(p, Vector3(0, -2.0, 0), secs * 0.38, func() -> void: _touch_down(p), true)
	game.mission.on_landing(by_tank)


func _touch_down(p: Vector3) -> void:
	air = false
	doing = "ground"
	_vel = Vector3.ZERO
	_land_yaw = INF
	rotation = Vector3(0, yaw, 0)
	global_position = p
	tired = 0.0
	_air_n = 0
	_ground_n = 0
	ground_t = 0.0
	stay = float({"easy": 19.0, "normal": 15.0, "hard": 12.5}[game.difficulty]) + 2.5 * mini(missed, 3)
	game.mission.dangers.erase(_danger)
	_danger = {}
	game.big_sound("monster_slam", p, 3.0)
	game.shake(p, 10.0)
	dust(p, 6.0, 24)
	_lay_rope()
	var a: Dictionary = row["attacks"]["land"]
	for u in game.mission.inside_all({"kind": "circle", "pos": p, "r": float(a["r"])}):
		hurt(u, float(a["dmg"]), p, float(a["push"]), "land")
	_stop_act()
	_wait = 1.2 * float(hard["rest"])
	game.mission.on_down(by_tank)


func _fight_on_the_ground(dt: float) -> void:
	ground_t += dt
	_wait -= dt
	aim_spot = Vector3.INF
	if is_instance_valid(by_tank) and by_tank.full():
		by_tank.help = 0.35 if ground_t > stay * 0.72 and game.difficulty == "easy" else 0.0
		if ground_t > 0.8:
			aim_spot = by_tank.where()
	if action != "" or target == null:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	if ground_t > stay and _ground_n > 0:                # dry and rested: up again
		missed += 1
		aim_spot = Vector3.INF
		_take_off()
		_wait = 2.0 * float(hard["rest"])
		game.mission.on_up()
		return
	if _wait <= 0.0 and calm_t <= 0.0:
		var id := _pick_attack(to.length(), to, _sees(target))
		if id != "":
			_ground_n += 1
			begin(id)
			return
	_turn_to(atan2(-to.x, -to.z), dt, 1.0)               # she stays where she is: that's what you want


func _may(id: String, _a: Dictionary) -> bool:
	return id in ["breath", "tail", "wings"]


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "breath":
		game.big_sound("monster_whoosh", eye(), 2.0, 0.5)


func _lands() -> bool:
	match action:
		"grab":
			_snatch()
			return true
		"spit":
			_bolts = int((act["n"] as Array)[phase - 1])
			_bolt_t = 0.0
			return true
		"wings":
			var p: Vector3 = _danger["pos"]
			game.big_sound("wing_beat", p, 9.0, 0.7)
			game.big_sound("monster_slam", p, 0.0, 1.2)
			game.shake(p, 8.0)
			everywhere("_gust_look", [global_position, yaw])
			return false
		"tail":
			game.big_sound("monster_whoosh", global_position, 5.0, 0.8)
	return false


func _gust_look(p: Vector3, turn: float) -> void:
	if game.fx and game.near_camera(p, 100.0):
		for i in 40:
			var a := turn + randf_range(-1.1, 1.1)
			var d := Vector3(-sin(a), 0, -cos(a))
			game.fx._puff(p + d * randf_range(3.0, 7.0) + Vector3(0, 0.5, 0), d * randf_range(9.0, 20.0) + Vector3(0, 1.0, 0), Color(0.55, 0.48, 0.42, 0.42), 1.0, randf_range(3.0, 5.0), randf_range(0.7, 1.4), 0.4, 1.6, 0.0, 3.0)


func _going_on(dt: float) -> void:
	if action == "strafe":
		_strafing(dt)
	elif action == "breath":
		_breathing(dt)


func _breathing(dt: float) -> void:
	if is_instance_valid(target):
		act_point = act_point.move_toward(target.global_position, dt * 2.5)
		var to: Vector3 = target.global_position - global_position
		yaw = rotate_toward(yaw, atan2(-to.x, -to.z), dt * 0.18)
		_danger["dir"] = look()
		_danger["pos"] = _ahead(0.0)
	var from := eye()
	var dir := (_breath_end(_danger, from) - from).normalized()
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.2
	game.shake(from, 1.6)
	for u in game.mission.inside_all(_danger):
		if _reaches(from, u):
			hurt(u, float(act["dmg"]) * 0.2, u.global_position - dir, 0.0, "breath")
	for d in game.shots.drums.duplicate():
		if game.mission.inside(_danger, d["pos"]):
			game.shots.hurt_drum(d, 30.0, null)


## Fire out of her mouth: a hot narrow jet that opens up, embers, not so much smoke that you can't see her (as Scorchjaw's, a bit bigger).
func flame(from: Vector3, dir: Vector3, reach: float, dt: float) -> void:
	var fx: Node3D = game.fx
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	var v := reach * 1.25
	for i in int(ceil(125.0 * dt + randf())):
		var a := randf() * TAU
		var w := sqrt(randf()) * 0.28
		var d := (dir + side * cos(a) * w * 1.25 + up * sin(a) * w * 0.6).normalized()
		fx._fire(from + d * randf_range(0.0, 1.5), d * v * randf_range(0.7, 1.05), 0.6, randf_range(2.6, 4.8), randf_range(0.6, 0.95), 0.9, 1.0, randf_range(1.6, 3.0), randf_range(0.72, 1.0), 0.45, 1.4)
	for i in int(ceil(34.0 * dt + randf() - 0.5)):
		var d2 := (dir + side * randf_range(-0.35, 0.35) + up * randf_range(-0.1, 0.2)).normalized()
		fx._spark(from + d2 * randf_range(1.0, 6.0), d2 * v * randf_range(0.4, 0.8) + Vector3.UP * 2.0, randf_range(0.6, 1.3), 0.04, randf_range(4.0, 8.0), Color(1.0, 0.45, 0.12), 0.4, 0.5, 0.03, 0.05)
	if randf() < dt * 8.0:
		fx._light(from + dir * reach * 0.4, Color(1.0, 0.5, 0.18), 3.0, reach * 0.8, 0.22)


# ---------------------------------------------------------------- every step
func _stop_act() -> void:
	super._stop_act()
	_bolts = 0
	_strafe = {}
	if not _grab_d.is_empty():
		game.mission.dangers.erase(_grab_d)
		_grab_d = {}
		doing = "round" if air else doing


func _act_over(id: String) -> void:
	if air:
		_wait = randf_range(1.6, 2.8) * float(hard["rest"])
	elif id == "roar":
		_wait = 0.5


func _live(dt: float) -> void:
	if action == "grab" and not _grab_d.is_empty() and mood == "fight":
		_diving(dt)
	if _bolts > 0:
		_bolt_t -= dt
		if _bolt_t <= 0.0:
			_bolt_t = 0.38
			_bolts -= 1
			_bolt()
	super._live(dt)
	_carrying(dt)
	landing = air and _land_yaw != INF
	diving = action == "grab" and carried == null and _vel.y < -1.0
	clutched = carried != null


func _event(e: String) -> void:
	if e == "beat" and air:
		Sfx.play3d("wing_beat", global_position + Vector3(0, 5, 0), 6.0 if landing else 2.0, 0.9)          # (every computer hears its own)
		var h := global_position.y - floor_at(global_position)
		if h < 8.0 and game.fx and game.near_camera(global_position, 90.0):
			_dust(Vector3(global_position.x, floor_at(global_position), global_position.z), 6.0, 10)


func _own_pose(st: Dictionary) -> void:
	st["fly"] = _fly_k
	if look_spot != Vector3.INF:
		st["look"] = look_spot
	st["beat"] = _beat
	st["land"] = _land_k
	st["dive"] = _dive_k
	st["hold"] = 1.0 if clutched else holding
	if action == "spit":
		st["action"] = "strafe"
		st["time"] = 0.9
	elif action in ["grab", "land"]:
		st["action"] = ""
	if air:
		st["trail"] = []
	elif action == "tail":
		st["trail"] = (st["trail"] as Array).map(func(x): return float(x) * 0.35)


func state_line() -> String:
	return " %s %s tired %.2f down %.0f/%.0f%s%s" % ["air" if air else "ground", doing, tired, ground_t, stay, " CARRIES" if carried else "", (" waits" if waits else "") + (" tank %.0f" % by_tank.hurt if by_tank else "")]
