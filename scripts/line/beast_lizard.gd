extends "res://scripts/line/beast.gd"
## Scorchjaw. He breathes fire, and fire costs fuel: when he has none left he looks for a fuel tank, picks it up in his jaws and
## chews on it. Shoot it then and it goes off in his mouth. After a fire he has to cough, and the spikes on his back stand open.
## In the last phase he's in the harbour: he swims along the quay with his spikes out of the water, comes up, and reaches over the edge.
##   tanks        the hunt's fuel tanks: dictionaries out of shots.drums      starving       so long there's been none for him
##   go_to(p)     marches there, whatever happens, then `there`               into_sea(from, to)

signal there

const BITE := 7.6                 # from his middle to what he picks up
const TANK_HP := 110.0
const DEEP := -2.2                # his feet, when he stands in the harbour
const SWIM := -3.7                # and when he swims: only the back is out
const DIVE := -9.0

var tanks: Array = []
var fuel := 2
var starving := 0.0               # so long he has had no fuel, and there's none he can get at
var meal := {}
var eating := ""                  # "" go bite chew gulp
var eat_t := 0.0
var held: Node3D = null           # the tank between his teeth
var held_hp := 0.0
var hold_all := 6.0
var missed := 0                   # how often he got it down since the last bang
var cough_t := 0.0
var big := false                  # he has just drunk a tank: the next fire is a big one
var sea := false
var sea_from := 0.0               # how far along the quay he comes up (world x), and on which line
var sea_end := 0.0
var sea_z := 0.0
var piers: Array = []             # [x0, x1] in the world: he dives under them
var _tank_hit: Dictionary
var _march := false
var _sea_do := ""                 # swim rise stand
var _sea_t := 0.0
var _sea_to := Vector3.ZERO
var _sea_n := 0
var _jump := {}
var _bolts := 0
var _bolt_t := 0.0


var holding := false              # there's a tank between his teeth
var _swims := false               # his spikes meet the water: steam

func shares() -> Array:
	return ["holding", "sea", "big", "_swims"]


func more_shows() -> Array:
	return ["_fireball_look"]


## What goes on for a while and everybody sees (every computer, every step).
func _seen(dt: float) -> void:
	if only_seen() and holding != (held != null):
		if held:
			held.queue_free()
		_hold(_tank_in_jaws() if holding else null)
	if game.fx == null:
		return
	if float(_want.get("cough", 0.0)) > 0.5 and randf() < dt * 6.0:
		_smoke(eye(), look() * 2.0, 0.8)
	if float(_want.get("chew", 0.0)) > 0.5 and randf() < dt * 5.0:
		game.fx._spark(eye(), Vector3(randf_range(-2, 2), randf_range(-1, 2), randf_range(-2, 2)), 0.6, 0.04, 6.0, Color(1.0, 0.8, 0.4))
	if _swims and randf() < dt * 14.0:          # steam where the hot spikes meet the water
		game.fx._puff(global_position - look() * randf_range(-3.0, 6.0) + Vector3(0, 4.2, 0), Vector3(0, 2.0, 0), Color(0.95, 0.94, 0.95, 0.34), 0.7, 3.0, randf_range(1.0, 2.2), 0.8, 1.0, 0.0, 1.5)
	if action == "breath" and act_t >= act_wind and act_t < act_wind + act_time:
		var r := red()
		if not r.is_empty():
			var from := eye()
			var dir := _fire_way()
			Sfx.loop3d("scorch_fire", "fire_breath", from + dir * 5.0, 3.0)
			game._heat = 1.0
			flame(from, dir, float(r["r"]), dt)


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	_links = [2.75, 2.97, 3.16, 3.23, 3.23, 2.93, 2.5]
	var n := Node3D.new()
	n.name = "Hit_Tank"
	n.set_meta("r", 2.7)
	_mouth.add_child(n)
	n.position = Vector3(0, -0.6, 2.6)
	_tank_hit = _add_hit(n, "Tank", false)
	_tank_hit["first"] = 1.0
	_hold(null)


## The eye on this side of his head (-1 left, 1 right).
func eyeball(side: float) -> Vector3:
	var sk := model.get_node("Skeleton") as Skeleton3D
	var t := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
	return t * Vector3(1.8 * side, 1.05, -2.6)


func throat() -> Vector3:
	return (_tank_hit["node"] as Node3D).global_position - Vector3(0, 0.3, 0)


func woken(by: int) -> void:
	game.mission.on_woken(by)


# ---------------------------------------------------------------- his fuel
func _hold(n: Node3D) -> void:
	held = n
	holding = n != null
	_tank_hit["off"] = n == null
	(_tank_hit["cs"] as CollisionShape3D).disabled = n == null
	aim_spot = Vector3.INF


func _nearest_tank() -> Dictionary:
	var best := {}
	var bd := 1e9
	for t in tanks:
		if not game.shots.drums.has(t) or float(t["burn"]) >= 0.0 or game.clock < float(t.get("later", 0.0)):
			continue
		var p: Vector3 = t["pos"]
		var d: float = p.distance_to(global_position) * randf_range(0.85, 1.15) + p.distance_to(near_you().global_position) * 1.3          # where you can see it
		if d < bd and (sea or ways.near(p, BITE) != Vector3.INF):
			bd = d
			best = t
	return best


func _busy(dt: float) -> bool:
	if cough_t > 0.0:
		cough_t -= dt
		if cough_t <= 0.0:
			ask("cough", 0.0, 0.8)
			ask("lid", 0.1)
			_wait = maxf(_wait, 0.5)
		return cough_t > 0.0
	if eating == "" and fuel <= 0:
		meal = _nearest_tank()
		starving = starving + dt if meal.is_empty() else 0.0
		if not meal.is_empty():
			eating = "go"
			eat_t = 0.0
			game.mission.on_hungry(meal["pos"])
	match eating:
		"go":
			eat_t += dt
			if not game.shots.drums.has(meal) or eat_t > 26.0:
				if eat_t > 26.0:
					meal["later"] = game.clock + 25.0
				eating = ""
				goal = Vector3.INF
				return true
			var p: Vector3 = meal["pos"]
			var to := p - global_position
			to.y = 0.0
			var d := to.length()
			fast = true
			if sea:
				return _sea_feed(p, dt)
			if d > BITE + 1.4:
				goal = p if ways.stands(p) else ways.near(p - to.normalized() * BITE)
				if arrived and no_way:
					meal["later"] = game.clock + 25.0          # he can't get at that one: another one first
					eating = ""
				return true
			goal = Vector3.INF
			_path = PackedVector3Array()
			if d < BITE - 1.6:                 # too close: a step back
				global_position -= look() * dt * 2.2
			if _turn_to(atan2(-to.x, -to.z), dt, 1.3) and d >= BITE - 1.7:
				_bite()
			return true
		"chew":
			eat_t -= dt
			aim_spot = (_tank_hit["node"] as Node3D).global_position if held else Vector3.INF
			if is_instance_valid(target) and not sea:
				var t2: Vector3 = target.global_position - global_position
				_turn_to(atan2(-t2.x, -t2.z), dt, 0.7)
			if eat_t <= 0.0:
				_gulp()
			return true
		"bite", "gulp":
			return true
	return false


func _own_act(id: String, wind: float, rest: float) -> void:
	action = id
	act = {"kind": "", "wind": wind, "rest": rest}
	act_t = 0.0
	act_wind = wind
	act_time = 0.0
	act_len = wind + rest
	_landed = false
	_danger = {}
	seen_acts[id] = int(seen_acts.get(id, 0)) + 1


func _bite() -> void:
	eating = "bite"
	_own_act("bite", 1.25, 0.75)


func _gulp() -> void:
	eating = "gulp"
	ask("chew", 0.0, 0.2)
	_own_act("gulp", 0.6, 1.5)


func _lands() -> bool:
	match action:
		"bite":
			if not game.shots.drums.has(meal):          # somebody was quicker
				eating = ""
				return true
			game.shots.drums.erase(meal)
			tanks.erase(meal)
			(meal["node"] as Node).queue_free()
			if game.wire:
				game.wire.did("shots", "drum_gone", [int(meal["id"])])
			held_hp = TANK_HP
			_hold(_tank_in_jaws())
			game.sound("break/metal", eye(), 6.0, 0.7)
			return true
		"gulp":
			if is_instance_valid(held):
				held.queue_free()
			_hold(null)
			fuel = 3
			missed += 1
			big = true
			_cds["breath"] = 0.0
			_wait = 0.4
			game.big_sound("monster_whoosh", eye(), 4.0, 0.6)
			game.mission.on_gulp()
			return true
		"fireball":
			_bolts = int((act["n"] as Array)[phase - 1])
			_bolt_t = 0.0
			fuel -= 1
			return true
	return false


func _act_over(id: String) -> void:
	match id:
		"bite":
			if held:
				eating = "chew"
				eat_t = float(hard["hold"]) * (1.0 + 0.3 * mini(missed, 3))          # (longer every time nobody hit it)
				hold_all = eat_t
				ask("chew", 1.0, 0.3)
				game.mission.on_chew()
			else:
				eating = ""
		"gulp":
			eating = ""
		"breath":
			big = false
			_cough({"easy": 5.2, "normal": 4.2, "hard": 3.2}[game.difficulty])


## He has to get his breath back: bent over, his back towards you, spikes open.
func _cough(secs: float) -> void:
	cough_t = secs
	open_up(secs)
	ask("cough", 1.0, 0.6)
	ask("lid", 0.5)
	voice("monster_hurt", -2.0, 1.3)
	game.mission.on_open()


func _tank_in_jaws() -> Node3D:
	var m := MeshInstance3D.new()
	m.mesh = game.shots._drum()
	m.layers = 4
	var n: Node3D = _tank_hit["node"]
	n.add_child(m)
	m.scale = Vector3.ONE * 4.2          # (he's drawn at half his size: two metres and a bit)
	m.rotation = Vector3(0, 0, PI * 0.5)
	m.position = Vector3(4.2 * 0.45, 0, 0)
	return m


func counts(h: Dictionary) -> bool:
	return h == _tank_hit or held == null and super.counts(h)


func _own_hit(h: Dictionary, dmg: float, shooter: int, _at: Vector3, how: String) -> bool:
	if h != _tank_hit or held == null:
		return false
	var mine: bool = is_you(shooter)
	if mine:
		_feels(shooter, 2)
	else:                              # your team waits a moment: it's your shot
		dmg *= 0.5 if eat_t < hold_all * (0.42 if missed < 1 else 0.62) else 0.0
	if game.near_camera(eye(), 80.0):
		game.sound("hit/metal", eye(), 2.0, 1.1)
	held_hp -= dmg * (3.0 if how == "blast" else 1.0)
	if held_hp <= 0.0:
		_goes_off(mine, shooter)
	return true


func _goes_off(mine: bool, who := 0) -> void:
	var p := eye()
	if is_instance_valid(held):
		held.queue_free()
	_hold(null)
	eating = ""
	missed = 0
	fuel = 2                              # some of it went down: enough for two more fires
	ask("chew", 0.0, 0.1)
	game.shots.explode(p, 40.0, 5.0, null, 1, true)
	everywhere("_fireball_look", [p])
	game.shake(p, 12.0)
	if mine:
		game.reward(who, 25, "bang", "drums")
	trick(0.28, float(row["stun"]) * (1.15 if game.difficulty == "easy" else 1.0))
	game.mission.on_bang(mine)


## A tank blew up beside his head, before he had it: that counts too, a bit less.
func _fireball_look(p: Vector3) -> void:
	if game.fx:                        # a ball of fire, and not so much smoke: you want to see his face
		for i in 46:
			var d := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)).normalized()
			game.fx._fire(p + d * 0.4, d * randf_range(4.0, 15.0), 1.2, randf_range(3.0, 5.5), randf_range(0.5, 1.0), 1.2, 2.2, randf_range(4.0, 7.0))
			game.fx._spark(p, d * randf_range(9.0, 26.0) + Vector3.UP * 3.0, randf_range(0.7, 1.6), 0.05, 8.0, Color(1.0, 0.5, 0.14), 0.9, 0.4)


func on_blast_near(p: Vector3) -> void:
	if mood == "fight" and eating in ["go", "bite"] and p.distance_to(eye()) < 6.5 and not (meal.is_empty() or game.shots.drums.has(meal)):
		eating = ""
		fuel = 2
		trick(0.16, float(row["stun"]) * 0.7)
		game.mission.on_bang(true)


# ---------------------------------------------------------------- his fire
func _may(id: String, _a: Dictionary) -> bool:
	if id in ["breath", "fireball"]:
		return fuel > 0
	return not sea                       # in the harbour only his head gets as far as the quay


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "breath":
		fuel -= 1
		if big:
			act = act.duplicate()
			act_time += 0.9
			act_len += 0.9
			_danger["stay"] = act_time
			_danger["r"] = float(_danger["r"]) * 1.2
		game.big_sound("monster_whoosh", eye(), 2.0, 0.5)
	elif id == "fireball":
		game.big_sound("monster_whoosh", eye(), 0.0, 0.8)


func _stop_act() -> void:
	super._stop_act()
	_bolts = 0
	if eating in ["bite", "gulp"]:          # stopped with his mouth open: he goes on chewing what he has, or forgets about it (he stood there for good)
		eating = "chew" if is_instance_valid(held) else ""
		eat_t = 1.0


func _fire_way() -> Vector3:
	var to := act_point + Vector3(0, 0.6, 0) - eye()
	var flat := Vector3(to.x, 0, to.z)
	var d := clampf(flat.length(), 9.0, 22.0)
	var dir: Vector3 = red().get("dir", look())
	return (dir * d + Vector3(0, to.y, 0)).normalized()


func _going_on(dt: float) -> void:
	if action != "breath":
		return
	# he swings his head slowly after you
	if is_instance_valid(target):
		act_point = act_point.move_toward(target.global_position, dt * 2.5)
		var to: Vector3 = target.global_position - global_position
		yaw = rotate_toward(yaw, atan2(-to.x, -to.z), dt * 0.16)
		_danger["dir"] = look()
		_danger["pos"] = _ahead(float(act.get("ahead", 0.0)))
	var from := eye()
	var dir := _fire_way()
	var reach := float(_danger["r"])
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 0.2
	game.shake(from, 1.6)
	for u in game.mission.inside_all(_danger):
		if _fire_gets(from, u):
			u.take_hit(float(act["dmg"]) * 0.2, from, uid, u.chest(), "beast")
	for d in game.shots.drums.duplicate():
		if not tanks.has(d) and game.mission.inside(_danger, d["pos"]):
			game.shots.hurt_drum(d, 30.0, null)
	# what it hits goes on burning for a bit
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.rotated(Vector3.UP, randf_range(-0.3, 0.3)) * reach, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and randf() < 0.5:
		game.mission.burn(hit["position"], 4.5)
		game.level.blast(hit["position"], 2.5, 40.0)


func _fire_gets(from: Vector3, u: Node) -> bool:
	var space := get_world_3d().direct_space_state
	for p: Vector3 in [u.chest(), u.eye()]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, p, 1)).is_empty():
			return true
	return false


func _live(dt: float) -> void:
	if _bolts > 0:
		_bolt_t -= dt
		if _bolt_t <= 0.0:
			_bolt_t = 0.42
			_bolts -= 1
			_spit()
	super._live(dt)


func _spit() -> void:
	var to := act_point
	var u: Node = target
	if is_instance_valid(u):
		to = u.global_position
		if _bolts % 2 == 1:                      # where you're running to, not where you are
			to += Vector3(u.velocity.x, 0, u.velocity.z) * 1.1
	to += Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	to.y = maxf(game.level.ground_at(to.x, to.z), 0.0)
	var from := eye()
	var n := _bolt_node()
	lob(n, from, to, clampf(from.distance_to(to) / 24.0, 1.0, 2.4), act if act.has("r") else row["attacks"]["fireball"])
	game.big_sound("spit", from, 4.0, 0.8)


## A ball of fire.
func _bolt_node() -> Node3D:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.55
	s.height = 1.1
	s.radial_segments = 14
	s.rings = 8
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.62, 0.18)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.42, 0.08)
	m.emission_energy_multiplier = 6.0
	s.material = m
	n.mesh = s
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.2)
	l.omni_range = 9.0
	l.light_energy = 3.0
	n.add_child(l)
	n.set_meta("look", ["bolt"])
	return n


func look_node(l: Array) -> Node3D:
	return _bolt_node() if l.size() == 1 and str(l[0]) == "bolt" else super.look_node(l)


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	super._lob_lands(p, a)
	game.sound("boom/cannon", p, 1.0, 0.8)
	game.shake(p, 6.0)
	bang_look(p, 2.6, "he" if p.y > 0.5 else "water", "concrete")
	if p.y > 0.5:
		game.mission.burn(p, 5.0)


func _fly(dt: float) -> void:
	super._fly(dt)
	if game.fx:
		for l in _lobs:
			var p: Vector3 = (l["node"] as Node3D).global_position
			for i in 2:
				game.fx._fire(p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), Vector3(0, 0.6, 0), 0.7, 0.25, 0.45, 0.5, 1.0, 4.0)
			_smoke(p, Vector3.ZERO, 0.5)


## Fire out of a mouth two metres wide: a hot narrow jet that opens up, embers, and not so much smoke that you can't see him.
func flame(from: Vector3, dir: Vector3, reach: float, dt: float) -> void:
	var fx: Node3D = game.fx
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	var v := reach * 1.25
	for i in int(ceil(115.0 * dt + randf())):
		var a := randf() * TAU
		var w := sqrt(randf()) * 0.30
		var d := (dir + side * cos(a) * w * 1.25 + up * sin(a) * w * 0.55).normalized()
		fx._fire(from + d * randf_range(0.0, 1.5), d * v * randf_range(0.7, 1.05), 0.7, randf_range(2.6, 4.6), randf_range(0.6, 0.95), 0.9, 1.0, randf_range(1.5, 2.8), randf_range(0.72, 1.0), 0.45, 1.4)
	for i in int(ceil(30.0 * dt + randf() - 0.5)):
		var d2 := (dir + side * randf_range(-0.35, 0.35) + up * randf_range(-0.1, 0.2)).normalized()
		fx._spark(from + d2 * randf_range(1.0, 6.0), d2 * v * randf_range(0.4, 0.8) + Vector3.UP * 2.0, randf_range(0.6, 1.3), 0.04, randf_range(4.0, 8.0), Color(1.0, 0.45, 0.12), 0.4, 0.5, 0.03, 0.05)
	if randf() < dt * 9.0:
		fx._puff(from + dir * reach * randf_range(0.6, 0.95), dir * 3.0 + Vector3.UP * 3.0, Color(0.13, 0.11, 0.10, 0.42), 1.6, randf_range(3.5, 6.0), randf_range(2.0, 3.5), 1.4, 1.0, 0.6, 4.0)
	if randf() < dt * 8.0:
		fx._light(from + dir * reach * 0.4, Color(1.0, 0.5, 0.18), 3.0, reach * 0.8, 0.22)


func _smoke(p: Vector3, v: Vector3, k: float) -> void:
	game.fx._puff(p, v + Vector3(randf_range(-0.4, 0.4), randf_range(0.6, 1.4), randf_range(-0.4, 0.4)), Color(0.28, 0.25, 0.24, 0.42 * k), 0.5 * k, 2.4 * k, randf_range(1.2, 2.2), 0.6, 1.0, 0.0, 2.0)


func _own_pose(st: Dictionary) -> void:
	if action == "tail":
		st["trail"] = (st["trail"] as Array).map(func(x): return float(x) * 0.35)
	if action == "fireball":             # the same as a fire, only short
		st["action"] = "breath"
		st["time"] = 0.42 * float((act["n"] as Array)[phase - 1])
	st["deck"] = 0.52 if sea else 0.0


# ---------------------------------------------------------------- marching off, and the sea
func go_to(p: Vector3) -> void:
	_stop_act()
	eating = ""
	if held:
		held.queue_free()
	_hold(null)
	cough_t = 0.0
	ask("cough", 0.0)
	ask("droop", 0.0)
	ask("chew", 0.0)
	mood = "own"
	_march = true
	fast = true
	goal = ways.near(p)
	_path = PackedVector3Array()


func _own(dt: float) -> void:
	if not _jump.is_empty():
		_leap(dt)
		return
	if _off_to != Vector3.INF:
		_swim_home(dt)
		return
	if _march:
		if action != "":
			return
		if goal == Vector3.INF and arrived:
			_march = false
			there.emit()


## From the quay into the harbour, in one jump.
func into_sea(to: Vector3) -> void:
	_stop_act()
	mood = "own"
	_march = false
	goal = Vector3.INF
	_jump = {"from": global_position, "to": Vector3(to.x, SWIM, to.z), "t": 0.0}
	ask("swim", 1.0, 0.8)


func _leap(dt: float) -> void:
	var a: Vector3 = _jump["from"]
	var b: Vector3 = _jump["to"]
	_jump["t"] = float(_jump["t"]) + dt / 1.25
	var k := minf(1.0, float(_jump["t"]))
	var d := b - a
	yaw = rotate_toward(yaw, atan2(-d.x, -d.z), dt * 3.0)
	global_position = a.lerp(b, k) + Vector3(0, 4.0 * k * (1.0 - k) * 3.2, 0)
	if k >= 1.0:
		_jump = {}
		sea = true
		splash(global_position, 5.0)
		_lay_rope()
		there.emit()


## Beaten: he turns round and swims away.
var _off_to := Vector3.INF


func leave(to: Vector3) -> void:
	mood = "own"
	_off_to = to
	_sea_do = "swim"
	ask("swim", 1.0, 0.8)
	var d := to - global_position
	yaw = atan2(-d.x, -d.z)
	speed = 4.0
	_lay_rope()


func _swim_home(dt: float) -> void:
	var to := _off_to - global_position
	to.y = 0.0
	if to.length() < 3.0:
		return
	_turn_to(atan2(-to.x, -to.z), dt, 1.7)
	speed = move_toward(speed, 8.5, dt * 2.5)
	global_position += look() * speed * dt


func splash(p: Vector3, k: float) -> void:
	p.y = 0.1
	game.big_sound("monster_slam", p, 2.0, 1.2)
	game.shake(p, 7.0)
	bang_look(p, k, "water")


## He starts to fight from the water.
func fight_in_sea() -> void:
	mood = "fight"
	fuel = 3
	downed = false
	_sea_n = 0
	_swim_on()


func _fight(dt: float) -> void:
	if not sea:
		super._fight(dt)
		return
	_pick_t -= dt
	if _pick_t <= 0.0 or not is_instance_valid(target) or not target.active():
		_choose()
	match _sea_do:
		"swim":
			_swim(dt)
		"rise":
			_sea_t -= dt
			_face_quay(dt)
			if _sea_t <= 0.0:
				_sea_do = "stand"
				_wait = 0.4
				_sea_n = 0
		"stand":
			if action != "" or _busy(dt):
				return
			_face_quay(dt)
			_wait -= dt
			if _wait > 0.0 or calm_t > 0.0 or target == null:
				return
			if _sea_n >= 2:
				_swim_on()
				return
			var to: Vector3 = target.global_position - global_position
			var id := "breath" if to.length() < 32.0 and (randf() < 0.65 or big) else "fireball"
			if fuel <= 0:                         # nothing left, and nothing to eat: somewhere else, then
				_swim_on()
				return
			_sea_n += 1
			begin(id)


func _face_quay(dt: float) -> void:
	var want := 0.0
	if is_instance_valid(target):
		var to: Vector3 = target.global_position - global_position
		want = clampf(atan2(-to.x, -to.z), -1.05, 1.05)
	_turn_to(want, dt, 1.0)


## Along the quay to the next place, spikes out of the water: that's when everybody can hit them.
func _swim_on() -> void:
	_sea_do = "swim"
	ask("swim", 1.0, 0.9)
	ask("cough", 0.0)
	var me: Vector3 = near_you().global_position
	var x := me.x + randf_range(4.0, 11.0) * (1.0 if randf() < 0.5 else -1.0)
	if absf(x - global_position.x) < 17.0:            # far enough to show you his back on the way
		x = me.x + (22.0 if global_position.x < me.x else -22.0)
	_sea_to = Vector3(_between_piers(clampf(x, sea_from, sea_end)), 0, sea_z)
	splash(global_position, 2.2)
	game.mission.on_swim()


func _between_piers(x: float) -> float:
	for p in piers:
		if x > float(p[0]) - 7.0 and x < float(p[1]) + 7.0:
			var l := float(p[0]) - 7.5
			var r := float(p[1]) + 7.5
			x = l if x - l < r - x and l > sea_from else r
	return x


func _swim(dt: float) -> void:
	var to := _sea_to - global_position
	to.y = 0.0
	open_t = maxf(open_t, 0.3) if to.length() > 3.0 else open_t
	if to.length() < 2.0:
		_come_up()
		return
	_turn_to(atan2(-to.x, -to.z), dt, 1.9)
	speed = 7.0 * clampf(1.5 - absf(angle_difference(yaw, atan2(-to.x, -to.z))), 0.15, 1.0)
	global_position += look() * speed * dt


func _come_up() -> void:
	_sea_do = "rise"
	_sea_t = 1.7
	speed = 0.0
	ask("swim", 0.0, 1.1)
	splash(global_position, 3.6)
	voice(str(row["roar"]), 3.0, 1.1)


## A tank on the edge of the quay: he swims there and reaches over.
func _sea_feed(p: Vector3, dt: float) -> bool:
	var to := Vector3(p.x, 0, p.z + BITE - 1.0) - global_position
	to.y = 0.0
	if to.length() > 1.0:
		ask("swim", 1.0, 0.7)
		open_t = maxf(open_t, 0.3)
		_turn_to(atan2(-to.x, -to.z), dt, 1.9)
		speed = minf(6.0, to.length() * 2.0 + 0.5)
		global_position += to.normalized() * speed * dt
		return true
	ask("swim", 0.0, 0.6)
	speed = 0.0
	var t := p - global_position
	if _turn_to(atan2(-t.x, -t.z), dt, 1.6) and float(_pose.get("swim", 0.0)) < 0.05:
		_bite()
	return true


func _on_ground(dt: float) -> void:
	if not _jump.is_empty():
		return
	if not sea:
		super._on_ground(dt)
		return
	var y := lerpf(DEEP, SWIM, float(_pose.get("swim", 0.0)))
	if speed > 0.5:
		for p in piers:
			if global_position.x > float(p[0]) - 9.0 and global_position.x < float(p[1]) + 9.0:
				y = DIVE
	global_position.y = lerpf(global_position.y, y, minf(1.0, dt * 2.4)) if dt > 0.0 else y
	_tilt = lerpf(_tilt, 0.0, minf(1.0, dt * 4.0))
	rotation.x = _tilt


func _walk(dt: float) -> void:
	_swims = sea and _sea_do == "swim" and mood == "fight"
	if not sea:
		super._walk(dt)
		return
	if mood == "stun" or _sea_do in ["stand", "rise"]:
		speed = 0.0
	velocity = look() * speed
	rotation.y = yaw
	_on_ground(dt)
	_drag_rope()


func stun(secs: float) -> void:
	super.stun(secs)
	cough_t = 0.0
	ask("cough", 0.0, 0.3)


func again(calm := 6.0) -> void:
	super.again(calm)
	eating = ""
	if held:
		held.queue_free()
	_hold(null)
	cough_t = 0.0
	ask("cough", 0.0)
	fuel = 2
	big = false
	ask("droop", 0.0)
	ask("chew", 0.0)
	if sea:
		_swim_on()


func state_line() -> String:
	return " fuel %d %s%s%s" % [fuel, eating, " cough" if cough_t > 0.0 else "", " sea:" + _sea_do if sea else ""]
