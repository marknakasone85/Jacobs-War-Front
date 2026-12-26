extends "res://scripts/line/beast.gd"
## Riverlong, 45 m of anaconda. The body lies wherever its head has been: it comes round a hut the way he went, under the boardwalks and
## through the river. He rears up and strikes, straight as a train, where it's red. Stand in front of a thick tree and jump aside at the
## last moment: his teeth are in the wood, and his soft throat is open.
##   trees             what he can bite into: [{pos, r, left, node}] (hunt_snake.gd fills it)
##   lay([Vector3...]) where the body lies, head first            glide([Vector3...], speed, then)   along these points, whatever is there
##   wet               he's in the river: he swims along `river` and strikes from there

const Snake := preload("res://scripts/battle/models_monster_snake.gd")
const REACH := 22.0                # how far a strike goes
const FAST := 36.0                 # m/s
const FLOATS := 0.35               # so deep he lies in the water

var trees: Array = []
var river: Array = []
var wet := false
var stuck_in := {}
var biting := false                # his teeth are in a tree
var lift := 1.0                    # how high his head is (m over the ground)
var _lift_to := 1.0
var _track := PackedVector3Array() # where the head was, newest first
var _since := 0.0
var _way := 0.0                    # metres he has slid (he goes in waves)
var _pull := 0.0
var _lunge := {}
var _glide: Array = []
var _glide_v := 9.0
var _glide_then := Callable()
var _k := 1.0
var _thick := 1.0
var _coil := {}
var _corner := 0
var _tongue := 0.0
var _tongue_t := 2.0
var _shake := 0.0
var _spot := -1
var _acts := 0
var _told_at := -1
var _dry := 0                      # so often he has found nobody near enough to the river
var shy_t := 0.0                   # his teeth hurt: for so long he doesn't strike, he comes close and goes round you
var sunk := 0.0                    # the log in the mud: so far he lies in it


func setup(g: Node, r: Dictionary) -> void:
	_k = float(r["scale"])
	_thick = 2.2 * _k
	super.setup(g, r)
	shove_r = 52.0
	ask("open", 0.0, 0.01)
	ask("lid", 0.0, 0.01)


# ---- what the others' computers have to know (beast.gd)
func shares() -> Array:
	return ["_lift_to", "biting", "sunk", "wet", "shy_t"]


func more_shows() -> Array:
	return ["_lie_there", "_lies_like", "_tight", "_tongue_out", "_splash_look"]


func _tongue_out(secs: float) -> void:
	_tongue_t = secs


func _splash_look(p: Vector3) -> void:
	if game.fx:
		for i in 5:
			game.fx.explosion(p + Vector3(randf_range(-3, 3), 0.2, randf_range(-3, 3)), Vector3.UP, 2.4, "water")


var _laid := -99.0
var _say_line := 1.0

## Every few seconds the host says roughly how he lies. Whoever came in late, or has got something wrong, puts him right.
func _lies_like(points: Array) -> void:
	if not only_seen() or game.clock - _laid < 2.5 or points.size() < 4 or not points.all(func(q): return q is Vector3):
		return
	var worst := 0.0
	for q: Vector3 in points.slice(1):
		var near := 1e9
		for p in _track:
			near = minf(near, Vector2(p.x - q.x, p.z - q.z).length_squared())
		worst = maxf(worst, near)
	if worst < 16.0:
		return
	var out := PackedVector3Array()
	var line: Array = [global_position] + points.slice(1)
	for i in line.size() - 1:
		var n := maxi(1, int((line[i] as Vector3).distance_to(line[i + 1]) / 0.5))
		for k in n:
			var p: Vector3 = (line[i] as Vector3).lerp(line[i + 1], float(k) / n)
			p.y = floor_at(p)
			out.append(p)
	_track = out


## The body lies like this from now on, on every computer.
func _lie_there(points: Array) -> void:
	_laid = game.clock
	if points.size() > 1 and points.all(func(q): return q is Vector3):
		lay(points)


func _make_ways() -> void:
	ways.make(game, float(row["wide"]), Callable(), 1.35, false)          # under the boardwalks and the huts on stilts


func treads() -> bool:
	return _lunge.is_empty() and mood != "sleep"


func throat() -> Vector3:
	return weak_point()


func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun")


# ---------------------------------------------------------------- the body
func floor_at(p: Vector3) -> float:
	var y: float = game.level.ground_at(p.x, p.z)
	return maxf(y, float(game.water_at) - FLOATS - _thick * 0.4) if game.water_at > -900.0 else y


func lay(points: Array) -> void:
	var out := PackedVector3Array()
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 0.5))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			p.y = floor_at(p)
			out.append(p)
	_track = out
	global_position = Vector3(points[0].x, floor_at(points[0]), points[0].z)
	var d: Vector3 = points[0] - points[1]
	yaw = atan2(-d.x, -d.z)
	rotation = Vector3(0, yaw, 0)
	_pose_now(0.0)


func _lay_rope() -> void:                 # (called by put(): straight behind him)
	if game.clock - _laid < 1.5 or only_seen() and not _track.is_empty() and _track[0].distance_to(global_position) < 3.0:          # (somebody has just said how he lies)
		return
	var p := global_position
	var l := []
	for i in 13:
		l.append(p - look() * i * 4.0)
	_track = PackedVector3Array()
	for q: Vector3 in l:
		q.y = floor_at(q)
	lay(l)


func _on_ground(dt: float) -> void:
	var y := floor_at(global_position)
	global_position.y = lerpf(global_position.y, y, minf(1.0, dt * 9.0)) if dt > 0.0 else y
	_tilt = 0.0
	rotation.x = 0.0


## The head has moved: the body will come this way, in waves.
func _remember() -> void:
	if _track.is_empty():
		_track.append(global_position)
	var last := _track[0]
	if game.clock - _laid < 1.0 and last.distance_to(global_position) > 2.5:          # (he has just been put somewhere else, and his place comes a moment later than the news)
		_last_p = global_position
		return
	var d := Vector2(global_position.x - _last_p.x, global_position.z - _last_p.z).length()
	if d > 6.0:
		_last_p = global_position
		return
	_way += d
	_since += d
	_last_p = global_position
	if _since < 0.45:
		return
	_since = 0.0
	var sway := 0.95 * sin(_way * 0.62) * (0.15 if action in ["strike", "coil"] else 1.0)
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var p := global_position + side * sway
	p.y = floor_at(p)
	if p.distance_to(last) < 0.1:
		return
	_track.insert(0, p)
	if _track.size() > 130:
		_track.resize(130)


var _last_p := Vector3.ZERO


## From the head backwards: the raised neck, then the track; a point for every joint of the model.
func _spine(st: Dictionary) -> void:
	var r := _thick * 0.86
	var f := look()
	var h := lift
	var head := global_position + Vector3(0, r + h, 0) - f * (3.2 * _pull)
	if biting:
		head += Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * 0.10 * _shake
	var back := 2.2 + h * 0.75 + 2.0 * _pull           # so far behind him the neck leaves the ground
	var poly := PackedVector3Array()
	var i0 := 0
	var gone := 0.0
	var prev := global_position
	while i0 < _track.size() and gone < back:
		gone += prev.distance_to(_track[i0])
		prev = _track[i0]
		i0 += 1
	var base: Vector3 = (_track[mini(i0, _track.size() - 1)] if not _track.is_empty() else global_position - f * back) + Vector3(0, r - sunk, 0)
	if h < 0.35 and _pull < 0.05 and i0 < _track.size():
		poly.append(head - Vector3(0, sunk, 0))
		for i in range(1, i0):
			poly.append(_track[i] + Vector3(0, r - sunk + h * (1.0 - float(i) / i0), 0))
	else:
		var tan: Vector3 = (base - (_track[mini(i0 + 2, _track.size() - 1)] + Vector3(0, r - sunk, 0))) if i0 + 2 < _track.size() else f
		tan.y = 0.0
		tan = tan.normalized() if tan.length() > 0.05 else f
		var p1 := base + tan * back * (0.55 + 0.5 * _pull) + Vector3(0, 0.15 * h, 0)
		var p2 := head - f * (1.3 + 0.45 * h) + Vector3(0, 0.12 * h, 0)
		for k in 14:
			var t := k / 14.0
			var q := 1.0 - t
			poly.append(head * q * q * q + p2 * 3.0 * q * q * t + p1 * 3.0 * q * t * t + base * t * t * t)
	for i in range(i0, _track.size()):
		poly.append(_track[i] + Vector3(0, r - sunk, 0))
	# joints at even distances
	var out := PackedVector3Array()
	var step := Snake.SEG * _k
	var want := 0.0
	var at := 0.0
	var inv := model.global_transform.affine_inverse()
	var wig := _shake * 0.35
	for i in poly.size() - 1:
		var a := poly[i]
		var b := poly[i + 1]
		var l := a.distance_to(b)
		while want <= at + l and out.size() <= Snake.NB:
			var p := a.lerp(b, (want - at) / maxf(l, 0.001))
			if wig > 0.01 and out.size() > 0:
				p += Vector3(sin(game.clock * 11.0 + want * 0.7), 0, cos(game.clock * 9.0 + want * 0.6)) * wig * smoothstep(0.0, 6.0, want) * (1.0 - smoothstep(16.0, 40.0, want))
			p.y -= maxf(0.0, 1.0 - _thin(out.size())) * r * 0.9         # the tail is thinner: it lies on the ground, too
			out.append(inv * p)
			want += step
		at += l
	while out.size() <= Snake.NB:
		var d := (out[-1] - out[-2]).normalized() if out.size() > 1 else Vector3.BACK
		out.append(out[-1] + d * Snake.SEG if not out.is_empty() else Vector3.ZERO)
	st["spine"] = out


static func _thin(k: int) -> float:
	return clampf(Snake._r(Snake.SEG * k) / 2.3, 0.0, 1.0) if k > 12 else 1.0


func _own_pose(st: Dictionary) -> void:
	_spine(st)
	st["action"] = ""
	st["tongue"] = _tongue
	st["looks"] = 0.0
	st["hp"] = -0.10 * lift * 0.4 if not biting else 0.0
	if action == "sweep" and act_t > act_wind - 0.25:
		st["hy"] = sin((act_t - act_wind + 0.25) * 7.0) * 0.8 * (1.0 - smoothstep(act_wind + 0.4, act_wind + 0.9, act_t))


# ---------------------------------------------------------------- every step
func _live(dt: float) -> void:
	super._live(dt)
	if mood == "sleep" or mood == "gone":
		return
	biting = not stuck_in.is_empty()
	if game.wire:
		_say_line -= dt
		if _say_line <= 0.0 and _track.size() > 30:
			_say_line = 2.5
			var line := []
			for i in range(0, _track.size(), 9):
				line.append(_track[i].snappedf(0.1))
			everywhere("_lies_like", [line])
	if game.playing or mood in ["film", "own"]:
		_lunging(dt)


## The body comes after the head, the neck goes up and down: every computer does that for itself.
func _seen(dt: float) -> void:
	if mood == "sleep" or mood == "gone":
		return
	_remember()
	if game.wire and int(game.clock) != _told_at and Settings.has_arg("probe"):          # (a test: does all of him lie in the same place on both screens?)
		_told_at = int(game.clock)
		print("BODY %s t=%d %s %s" % ["FRIEND" if only_seen() else "HOST", _told_at, mood, " ".join(["Head", "Body9", "Body17", "Body25", "Body33"].map(func(q): return "%.1f,%.1f,%.1f" % [_hit_at(q).x, _hit_at(q).y, _hit_at(q).z]))])
	var strikes := action == "strike"
	lift = lerpf(lift, _lift_to, minf(1.0, dt * (14.0 if strikes and act_t >= act_wind else 3.0)))
	var rear := strikes and act_t < act_wind
	_pull = lerpf(_pull, 1.0 if rear else 0.0, minf(1.0, dt * (3.5 if rear else 16.0)))
	_shake = move_toward(_shake, 1.0 if mood == "stun" and biting else 0.0, dt * 2.0)
	_tongue_t -= dt
	if _tongue_t <= 0.0:
		_tongue_t = randf_range(1.6, 3.4)
	_tongue = move_toward(_tongue, 1.0 if _tongue_t < 0.7 and action == "" and mood != "stun" else 0.0, dt * 7.0)


## Slides along points, whatever is there (the river; the film).
func glide(points: Array, speed_: float, then := Callable()) -> void:
	_glide = points.duplicate()
	_glide_v = speed_
	_glide_then = then
	goal = Vector3.INF


func _gliding(dt: float) -> bool:
	if _glide.is_empty():
		return false
	var to: Vector3 = _glide[0] - global_position
	to.y = 0.0
	if to.length() < 1.4:
		_glide.pop_front()
		if _glide.is_empty() and _glide_then.is_valid():
			var t := _glide_then
			_glide_then = Callable()
			t.call()
		return true
	_turn_to(atan2(-to.x, -to.z), dt, 1.6)
	speed = move_toward(speed, _glide_v * clampf(1.5 - absf(angle_difference(yaw, atan2(-to.x, -to.z))), 0.25, 1.0), dt * 14.0)
	return true


func _own(dt: float) -> void:
	if action == "" and not _glide.is_empty() or goal != Vector3.INF:
		_lift_to = 0.7
	if _gliding(dt):
		return
	super._own(dt)


# ---------------------------------------------------------------- what he does
func _choose() -> void:
	super._choose()
	var u := somebody()
	if u.active() and randf() < 0.85:
		target = u


func _fight(dt: float) -> void:
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	shy_t = maxf(0.0, shy_t - dt)
	if not _lunge.is_empty() or not _coil.is_empty():
		return
	if _gliding(dt):
		_lift_to = 0.5
		return
	if action != "" or target == null:
		return
	if no_way and not wet:                 # a strike has carried him into a corner: back the way he came
		no_way = false
		_corner += 1
		var back := []
		if _corner % 3 != 0 and _track.size() > 60:
			for i in [10, 25, 42, 58]:
				back.append(_track[i])
		else:                              # (that didn't help either: straight through the bushes)
			back.append(ways.near(target.global_position + (global_position - target.global_position).normalized() * 12.0))
		glide(back, 8.0)
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	_wait -= dt
	if wet:
		_from_the_river(dt, to, d)
		return
	var ready := _wait <= 0.0 and calm_t <= 0.0
	if shy_t > 0.0 and d > 7.5 and not (ready and d < 15.0 and float(_cds.get("coil", 0.0)) <= 0.0):          # closer
		_lift_to = 1.6
		fast = d > 16.0
		_toward(target.global_position, 5.5)
		return
	if d < REACH - 3.0 and d > 7.0 or ready and d <= 7.0:
		goal = Vector3.INF
		_lift_to = 3.0
		var turned := _turn_to(atan2(-to.x, -to.z), dt, 1.1)
		if ready and (turned or absf(angle_difference(yaw, atan2(-to.x, -to.z))) < 0.35):
			_next(d)
	else:
		_lift_to = 0.7
		fast = d > 26.0
		if d <= 7.0:                           # too close: he slides round you
			_toward(target.global_position, 14.0)
		else:
			_toward(target.global_position, 12.0)
		if goal == Vector3.INF:
			_turn_to(atan2(-to.x, -to.z), dt, 1.0)
			if ready:
				_next(d)


func _next(d: float) -> void:
	_acts += 1
	if d < 8.5 and float(_cds.get("sweep", 0.0)) <= 0.0 and randf() < 0.75:
		begin("sweep")
	elif d < 15.0 and (shy_t > 0.0 or phase >= 2 and _acts % 4 == 3) and float(_cds.get("coil", 0.0)) <= 0.0 and ways.stands(target.global_position):
		_coil_round()
	elif shy_t <= 0.0:
		begin("strike")
	else:
		_wait = 0.5


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "splash":
		_lift_to = 7.0
	elif id == "strike":
		_lift_to = 5.8 if wet else 3.6
		ask("open", 0.75, act_wind * 0.8)
		voice("monster_whoosh", -2.0, 0.6)


func _lands() -> bool:
	match action:
		"strike":
			_lunge = {"dir": _danger["dir"], "left": REACH + 1.5, "hit": {}, "a": act}
			_danger["stay"] = 0.55
			ask("open", 1.0, 0.1)
			_lift_to = 1.1
			game.big_sound("monster_whoosh", eye(), 5.0, 1.2)
			voice(str(row["roar"]), 2.0, 1.25)
			return true
		"sweep":
			game.big_sound("monster_whoosh", eye(), 4.0)
		"splash":                              # his whole head flat on the water
			var p: Vector3 = _danger["pos"]
			_lift_to = 0.4
			game.big_sound("monster_slam", p, 4.0, 1.1)
			game.shake(p, 8.0)
			everywhere("_splash_look", [p])
			wave(p, 24.0, 1.8, float(act["dmg"]) * 0.45, 5.0)
			return true
	return false


func _act_over(id: String) -> void:
	ask("open", 0.0, 0.4)
	if id == "strike" and wet:
		_back_to_the_river()


func _lunging(dt: float) -> void:
	if not _coil.is_empty():
		_coiling(dt)
		return
	if _lunge.is_empty():
		return
	var dir: Vector3 = _lunge["dir"]
	var n := 3
	for i in n:                                # in small steps: he goes through nothing
		var s := FAST * dt / n
		var p := global_position + dir * s
		var nose := p + dir * 2.4
		for t in trees:
			if int(t["left"]) > 0 and Vector2(nose.x - t["pos"].x, nose.z - t["pos"].z).length() < float(t["r"]) + 0.75:
				_bites(t)
				return
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.9, 0), nose + Vector3(0, 1.9, 0) + dir * s, 1)
		var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not wall.is_empty() and (wall["normal"] as Vector3).y < 0.6:
			smash(nose, 4.5, 420.0)
			game.big_sound("monster_slam", nose, 4.0)
			game.shake(nose, 9.0)
			if game.fx:
				dust(nose, 3.0, 10)
			_lunge = {}
			return
		global_position = Vector3(p.x, global_position.y, p.z)
		_on_ground(dt / n)
		_remember()
		for u in game.people() + game.squad():
			if u.active() and not (_lunge["hit"] as Dictionary).has(u.uid) and Vector2(u.global_position.x - nose.x, u.global_position.z - nose.z).length() < 2.0 and absf(u.global_position.y - global_position.y) < 5.0:
				_lunge["hit"][u.uid] = true
				hurt(u, float(_lunge["a"]["dmg"]), p - dir * 2.0, float(_lunge["a"]["push"]), "strike")
		_lunge["left"] = float(_lunge["left"]) - s
		if float(_lunge["left"]) <= 0.0:
			_lunge = {}
			if game.fx:
				dust(nose, 2.6, 8)
			return


## His teeth are in the wood.
func _bites(t: Dictionary) -> void:
	_lunge = {}
	t["left"] = int(t["left"]) - 1
	stuck_in = t
	seen_acts["bite"] = int(seen_acts.get("bite", 0)) + 1
	game.big_sound("monster_slam", global_position, 4.0, 1.3)
	game.sound("break/wood", global_position, 8.0, 0.7)
	game.shake(global_position, 10.0)
	if game.fx:
		dust(global_position + look() * 2.0 + Vector3(0, 2, 0), 2.4, 10, Color(0.55, 0.48, 0.36, 0.6))
	shy_t = {"easy": 9.0, "normal": 11.0, "hard": 13.0}[game.difficulty]
	trick({"easy": 0.24, "normal": 0.24, "hard": 0.28}[game.difficulty], float(row["stun"]))
	game.mission.on_bite(t)


func stun(secs: float) -> void:
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	ask("lid", 0.35, 0.3)
	ask("open", 0.8, 0.15)
	_lift_to = 1.6
	_coil = {}
	_lunge = {}


## Whatever stops him (a phase that's over, a tree, everybody down): the ring doesn't go on closing, and he doesn't go on flying.
func _stop_act() -> void:
	_coil = {}
	_lunge = {}
	super._stop_act()


func _stun_over() -> void:
	ask("open", 0.0, 0.4)
	ask("lid", 0.0, 0.3)
	var t := stuck_in
	stuck_in = {}
	if not t.is_empty() and int(t["left"]) <= 0:
		game.mission.tree_falls(t)
	game.big_sound("monster_whoosh", eye(), 2.0, 0.7)
	_begin_roar()
	if wet:
		_back_to_the_river()


func _begin_roar() -> void:
	super._begin_roar()
	stuck_in = {}
	_lift_to = 4.6
	ask("open", 0.7, 0.4)
	ask("lid", 0.0, 0.2)


# ---- round you, and then he pulls it tight
func _coil_round() -> void:
	var a: Dictionary = row["attacks"]["coil"]
	action = "coil"
	act = a
	act_t = 0.0
	act_wind = 99.0
	act_time = 0.0
	act_len = 99.0
	_landed = false
	_cds["coil"] = float(a["cd"]) * float(hard["rest"])
	seen_acts["coil"] = int(seen_acts.get("coil", 0)) + 1
	var c: Vector3 = target.global_position
	c.y = game.level.ground_at(c.x, c.z)
	var secs := float(a["wind"]) * float(hard["wind"])
	_danger = {"kind": "circle", "pos": c, "r": float(a["r"]), "t": secs, "all": secs, "stay": 0.0, "what": "coil"}
	game.mission.dangers.append(_danger)
	var o := global_position - c
	_coil = {"c": c, "a": atan2(o.z, o.x), "t": secs, "all": secs, "r": o.length(), "want": float(a["r"]) + 0.6}
	_shout("coil", a)
	game.mission.on_coil()


func _coiling(dt: float) -> void:
	_lift_to = 0.8
	_coil["t"] = float(_coil["t"]) - dt
	_coil["a"] = float(_coil["a"]) + dt * TAU * 1.12 / float(_coil["all"])
	_coil["r"] = lerpf(float(_coil["r"]), float(_coil["want"]), minf(1.0, dt * 3.0))
	var c: Vector3 = _coil["c"]
	var p := c + Vector3(cos(float(_coil["a"])), 0, sin(float(_coil["a"]))) * float(_coil["r"])
	var d := p - global_position
	d.y = 0.0
	if d.length() > 0.02:
		yaw = rotate_toward(yaw, atan2(-d.x, -d.z), dt * 9.0)
	speed = 0.0
	global_position = Vector3(p.x, global_position.y, p.z)
	if float(_coil["t"]) > 0.0:
		return
	var a := act
	game.big_sound("monster_slam", c, 3.0, 0.8)
	game.shake(c, 8.0)
	for u in game.mission.inside_all(_danger):
		hurt(u, float(a["dmg"]), c + Vector3(0.1, 0, 0), float(a["push"]), "coil")
	everywhere("_tight", [c, float(_coil["want"])])
	if game.fx:
		dust(c, 5.0, 14)
	_coil = {}
	_stop_act()
	_wait = 1.6 * float(hard["rest"])


## He pulls the ring tight.
func _tight(c: Vector3, want: float) -> void:
	for i in _track.size():
		var o := _track[i] - c
		o.y = 0.0
		if o.length() < want + 2.0 and i < 100:
			_track[i] = Vector3(c.x, _track[i].y, c.z) + o * 0.62


## While he closes it: over his back and out, he's not that high.
func _out_of_the_ring() -> void:
	var d := red()
	if d.is_empty():
		return
	var c: Vector3 = d["pos"]
	var want := float(d["r"]) + 0.6
	for u in game.people() + game.squad():
		if game.wire and game.wire.not_mine(u):
			continue
		var o: Vector3 = u.global_position - c
		o.y = 0.0
		if u.active() and o.length() > want - 2.4 and o.length() < want + 0.6 and u.velocity.dot(o.normalized()) > 1.0 and u.is_on_floor():
			game.push(u, (u.velocity as Vector3) + Vector3(0, 6.2, 0) + o.normalized() * 2.0)


var _lean_on := {}                 # uid -> so long somebody has been walking against him
var _over := {}                    # uid -> until then he's on his way over his back

## His body is a wall that you climb over: whoever keeps walking against it for a moment is up and across. So he never shuts anybody in,
## however he lies. (While he closes the ring he pushes nobody about at all.)
func _shove(dt: float) -> void:
	if mood in ["gone", "sleep"]:
		return
	if action == "coil":
		_out_of_the_ring()
		return
	for u in game.people() + game.squad():
		if game.wire and game.wire.not_mine(u):          # (a friend's own computer moves him)
			continue
		if not u.active() or u.riding != null or game.clock < float(_over.get(u.uid, -9.0)):
			continue
		var p: Vector3 = u.global_position
		if p.distance_squared_to(global_position) > shove_r * shove_r:
			continue
		var best := 0.0
		var out := Vector3.ZERO
		for h in _hits:
			if h["off"]:
				continue
			var t := (h["node"] as Node3D).global_transform
			var ax := t.basis.y.normalized() * float(h["h"])
			var c := Geometry3D.get_closest_points_between_segments(p + Vector3(0, 0.35, 0), p + Vector3(0, TALL, 0), t.origin - ax, t.origin + ax)
			var d := (c[0] as Vector3) - (c[1] as Vector3)
			var deep := float(h["r"]) + 0.42 - d.length()
			if deep > best:
				best = deep
				d.y = 0.0
				out = d.normalized() if d.length() > 0.05 else -look()
		if best <= 0.0:
			_lean_on[u.uid] = maxf(0.0, float(_lean_on.get(u.uid, 0.0)) - dt)
			continue
		var w: Vector2 = u.ctl["move"]
		var wish := (Basis(Vector3.UP, float(u.ctl["yaw"])) * Vector3(w.x, 0, -w.y)).normalized()
		if wish.dot(out) < -0.35 and u.is_on_floor():
			_lean_on[u.uid] = float(_lean_on.get(u.uid, 0.0)) + dt
			if float(_lean_on[u.uid]) > 0.35:
				_lean_on[u.uid] = 0.0
				_over[u.uid] = game.clock + 1.3
				game.push(u, wish * 5.5 + Vector3(0, 6.9, 0))
				if u == game.me:
					game.hud.note("Over his back!")
				continue
		var into: KinematicCollision3D = u.move_and_collide(out * minf(best, maxf(0.12, 9.0 * dt)))
		if into:
			u.move_and_collide(into.get_remainder().slide(into.get_normal()))


# ---------------------------------------------------------------- the river
func _from_the_river(dt: float, to: Vector3, d: float) -> void:
	_lift_to = 5.4                             # (the bank is higher than the water)
	_turn_to(atan2(-to.x, -to.z), dt, 1.3)
	if _wait > 0.0 or calm_t > 0.0:
		return
	if d > REACH - 1.0 or _acts >= 2:
		_acts = 0
		_dry = _dry + 1 if d > REACH - 1.0 else 0
		if _dry >= 3 and game.level.ground_at(target.global_position.x, target.global_position.z) > float(game.water_at):          # you keep away from the water: then he comes out
			_dry = 0
			shy_t = 0.0
			glide([ways.near(target.global_position - to.normalized() * 14.0)], 8.5)
			_wait = 0.4
			game.mission.on_ashore()
			return
		_swim_on()
		return
	_dry = 0
	_acts += 1
	var ashore: bool = game.level.ground_at(global_position.x, global_position.z) > float(game.water_at) + 0.3
	if not ashore and float(_cds.get("splash", 0.0)) <= 0.0 and (randf() < 0.45 or shy_t > 0.0):
		begin("splash")
	elif shy_t > 0.0:
		_swim_on()
	elif absf(angle_difference(yaw, atan2(-to.x, -to.z))) < 0.4:
		begin("strike")


## The bend of the river from where he sees you best, but not the one he's in.
func _swim_on() -> void:
	var me: Vector3 = target.global_position if is_instance_valid(target) else somebody().global_position
	var best := -1
	var bk := 1e9
	for i in river.size():
		var k := absf((river[i] as Vector3).distance_to(me) - 15.0) + randf() * 5.0 + (12.0 if i == _spot else 0.0)
		if k < bk:
			bk = k
			best = i
	var from := _spot if _spot >= 0 else best
	_spot = best
	var way := []
	var i := from
	while i != best:
		i += 1 if best > i else -1
		way.append(river[i])
	if way.is_empty():
		way.append(river[best])
	glide(way, 8.5)
	_wait = 0.5


func _back_to_the_river() -> void:
	if river.is_empty():
		return
	var best := 0
	for i in river.size():
		if (river[i] as Vector3).distance_to(global_position) < (river[best] as Vector3).distance_to(global_position):
			best = i
	_spot = best
	glide([river[best]], 7.5)
	_acts = 0


func again(calm := 6.0) -> void:
	super.again(calm)
	stuck_in = {}
	shy_t = 0.0
	_lunge = {}
	_coil = {}
	_glide = []
	_glide_then = Callable()
	_dry = 0
	ask("open", 0.0, 0.2)
	ask("lid", 0.0, 0.2)
	if wet:
		_back_to_the_river()


func state_line() -> String:
	return " %s%s%s" % ["wet " if wet else "", "glide " if not _glide.is_empty() else "", "stuck" if not stuck_in.is_empty() else ("lunge" if not _lunge.is_empty() else "")]
