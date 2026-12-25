extends "res://scripts/line/beast.gd"
## The Stacker: a harbour crane that won't stop working. To it everybody is cargo. Shoot out its four lamps and it's blind: it stands still,
## and the red buttons on its feet flash. Run underneath, hold E at one, and that leg is off; its belly opens, and there's its core. Four
## buttons, and it's switched off: one in the first phase, one in the second, two in the third.
##   button_at(i)       where to stand for it                press(i, who)    somebody has held E there
##   can_press(i)       can that one be pressed now?         announce(text)   ding-dong, and it says something
##   take_up(node, to, secs, then) ...  for the film: its claw picks something up and puts it down somewhere
## Its claw hangs on a cable and is a node of its own, and so is every box it throws.
## What anybody who only watches needs to know: lamp_hp (0 = out), dark_t, off (legs), core_open, _claw_do with _claw_to and _claw_t, cargo;
## a box is drop_box(to, turn, secs).

const Crane := preload("res://scripts/battle/models_monster_crane.gd")
const NEED := [1, 2, 4]            # so many legs have to be off before a phase can end
const FLY := 27.0                  # a box comes down from so high
const BOX := Vector2(6.1, 2.44)
const LINES := {
	"drop": ["SPECIAL DELIVERY.", "PLEASE MIND YOUR HEAD.", "THIS SIDE UP."],
	"claw": ["COLLECTING CARGO. PLEASE HOLD STILL.", "THIS ITEM IS IN THE WRONG PLACE.", "TIDYING UP."],
	"steam": ["CAUTION. HOT SURFACE.", "PLEASE DO NOT STAND UNDER THE CRANE."],
	"swing": ["PLEASE STAND CLEAR OF THE LOAD.", "WIDE LOAD COMING THROUGH."]}


## Whoever hangs in the claw sits on this (fighter.gd `riding`): you can look round and shoot from there.
class Seat extends Node3D:
	var offer := ""
	var riders: Array = []

	func choose() -> void:
		pass

	func let_off(u: Node, _p: Vector3) -> void:
		riders.erase(u)
		u.riding = null


var lamp_hp := [0.0, 0.0, 0.0, 0.0]
var dark_t := 0.0                 # so long it's blind
var dark_all := 14.0
var off := [false, false, false, false]          # its legs
var pressed_now := 0              # in this phase
var core_open := false
var claw: Node3D
var seat: Seat
var cargo: Node = null            # who hangs in it
var held: Node3D = null           # or what
var boxes: Array = []             # on their way through the air: {node, from, to, turn, t, secs, d, shade}
var flat_boxes: Array = []        # and what's left of them: {node, t, spill}
var _lamp := [1.0, 1.0, 1.0, 1.0]
var _leg := [0.0, 0.0, 0.0, 0.0]
var _push := [0.0, 0.0, 0.0, 0.0]
var _cable: MeshInstance3D
var _tip: Node3D
var _claw_do := ""                # "" hang, chase, fall, up, look, down, swing, film
var _claw_t := 0.0
var _claw_to := Vector3.ZERO
var _claw_v := Vector3.ZERO
var _claw_d := {}
var _grip := 0.5
var _boom := Vector2(0.0, 0.25)
var _aim_boom := Vector3.INF      # the boom points there
var _look_lamp := 0
var _talk_t := 0.0
var _load_t := 0.0
var _load := 2
var _throw := 0
var _throw_t := 0.0
var _steam_t := 0.0
var _smoke_t := 0.0
var _film_move := {}
var _chime_t := -9.0
var _nth_line := {}
var _jobs := 0
var _stroll_t := 0.0
var _cargo_t := 0.0


var _paint := -1                  # what the box in its claw is painted like (-1: no box)
var _held_turn := 0.0

func shares() -> Array:
	return ["lamp_hp", "off", "dark_t", "core_open", "_claw_do", "_grip", "_boom", "_load", "_talk_t", "_paint", "_held_turn"]


func more_shows() -> Array:
	return ["_lamp_look", "_press_look", "_steam_from", "_box_seen", "_no_boxes"]


## The boxes in the air, its lamps, its legs, smoke, the cable: every computer, every step.
func _seen(dt: float) -> void:
	_boxes_fly(dt)
	_boxes_lie(dt)
	for i in 4:
		if float(lamp_hp[i]) > 0.0 and _claw_do != "asleep":
			_lamp[i] = move_toward(_lamp[i], 1.0, dt * (1.2 + 0.7 * i))
		elif only_seen():
			_lamp[i] = 0.0
		_leg[i] = move_toward(_leg[i], 1.0 if off[i] else 0.0, dt * 1.6)
		_push[i] = move_toward(_push[i], 1.0 if off[i] else 0.0, dt * 6.0)
	if only_seen():
		if (_paint >= 0) != is_instance_valid(held):
			if _paint >= 0:
				_box_in_claw(_paint)
			else:
				held.queue_free()
				held = null
		if is_instance_valid(held):
			held.rotation.y = _held_turn
	if action == "steam" and act_t >= act_wind and act_t < act_wind + act_time and game.fx:
		for k in 4:
			_steam_from(k, 2)
	_smoke_t -= dt
	if _smoke_t <= 0.0 and game.fx and mood in ["fight", "own", "film"] and game.near_camera(global_position, 130.0):
		_smoke_t = 0.14 if speed > 1.0 or action != "" else 0.4
		for k in 2:
			var p: Vector3 = (model.get_node("Pipe%d" % k) as Node3D).global_position
			game.fx._puff(p, Vector3(randf_range(-0.4, 0.4), randf_range(1.5, 3.0), randf_range(-0.4, 0.4)), Color(0.17, 0.17, 0.18, 0.42), 0.35, randf_range(1.4, 2.4), randf_range(1.2, 2.2), 0.8, 0.9, 0.0, 2.0)
	if tricks_seen() > 0 and speed > 0.5 and game.fx and randf() < dt * 30.0:          # a dragged leg makes sparks
		for i in 4:
			if off[i] and randf() < 0.6:
				var f: Vector3 = (model.get_node("Hit_Foot%d" % i) as Node3D).global_position
				game.fx._spark(Vector3(f.x, global_position.y + 0.1, f.z), -look() * randf_range(2, 6) + Vector3(randf_range(-2, 2), randf_range(0.5, 3), randf_range(-2, 2)), 0.6, 0.04, 6.0, Color(1.0, 0.7, 0.35), 1.0, 0.4)
	_hang()


func setup(g: Node, r: Dictionary) -> void:
	super.setup(g, r)
	_tip = model.get_node("BoomTip")
	claw = Crane.make_claw()
	_layers(claw)
	g.add_child(claw)
	seat = Seat.new()
	claw.add_child(seat)
	_cable = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 0.05
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.09)
	m.metallic = 0.5
	m.roughness = 0.5
	c.material = m
	_cable.mesh = c
	g.add_child(_cable)
	for h in _hits:
		h["i"] = int(str(h["part"]).right(1)) if str(h["part"]).begins_with("Lamp") else -1
	_shut_core(true)
	lamps_on(true)


func _exit_tree() -> void:
	let_go()


# ---------------------------------------------------------------- its lamps
func lamps_on(at_once := false) -> void:
	for i in 4:
		lamp_hp[i] = float(row["lamp"]) * float({"easy": 0.75, "normal": 1.0, "hard": 1.35}[game.difficulty]) * (1.0 if i < 2 else 0.75)
		if at_once:
			_lamp[i] = 1.0


func lit() -> int:
	return lamp_hp.filter(func(h): return float(h) > 0.0).size()


func blind() -> bool:
	return dark_t > 0.0


func _lamp_at(i: int) -> Vector3:
	return (model.get_node("Hit_Lamp%d" % i) as Node3D).global_position


func _own_hit(h: Dictionary, dmg: float, shooter: int, at: Vector3, how: String) -> bool:
	var i := int(h.get("i", -1))
	if i < 0 or float(lamp_hp[i]) <= 0.0 or mood != "fight" or calm_t > 0.0:
		return false
	var mine: bool = game.is_person(shooter)
	if mine:
		_feels(shooter, 2)
	if not mine:
		dmg *= float(hard["team"]) * 1.5
	if how == "blast":
		dmg *= 0.8
	_lose(dmg * 0.55, "bang" if how == "blast" else ("me" if mine else "team"))
	if mood != "fight":                  # (that was the last bit of this phase)
		return true
	lamp_hp[i] = float(lamp_hp[i]) - dmg
	_lamp[i] = minf(_lamp[i], 0.55 + 0.4 * randf())
	if game.near_camera(at, 80.0) and randf() < 0.5:
		game.sound("break/glass", at, -7.0, 1.5)
	if float(lamp_hp[i]) <= 0.0:
		_lamp_out(i)
	return true


func _lamp_out(i: int) -> void:
	var p := _lamp_at(i)
	lamp_hp[i] = 0.0
	_lamp[i] = 0.0
	_hurt_t = 0.0
	game.sound("break/glass_big" if i < 2 else "break/glass", p, 9.0, 1.1)
	everywhere("_lamp_look", [p])
	if lit() == 0:
		_go_blind()
	else:
		game.mission.on_lamp(lit())
		if lit() == 2:
			announce("LAMP FAILURE. PLEASE CONTACT THE OFFICE.", 3)


func _lamp_look(p: Vector3) -> void:
	if game.fx:
		for k in 26:
			var d := look() + Vector3(randf_range(-1, 1), randf_range(-0.6, 1.0), randf_range(-1, 1))
			game.fx._spark(p, d * randf_range(2.0, 9.0), randf_range(0.5, 1.3), 0.05, 8.0, Color(1.0, 0.85, 0.5), 1.0, 0.5)


func _press_look(p: Vector3) -> void:
	if game.fx:
		for k in 30:
			game.fx._spark(p + Vector3(0, 1.0, 0), Vector3(randf_range(-5, 5), randf_range(1, 8), randf_range(-5, 5)), randf_range(0.5, 1.4), 0.05, 7.0, Color(1.0, 0.7, 0.3), 1.0, 0.5)


func _go_blind() -> void:
	_stop_act()
	goal = Vector3.INF
	_path = PackedVector3Array()
	dark_all = {"easy": 17.0, "normal": 14.0, "hard": 12.0}[game.difficulty]
	dark_t = dark_all
	ask("blind", 1.0, 0.5)
	ask("brow", 1.0, 0.3)
	game.big_sound("crane_down", eye(), 3.0)
	announce(["WHO TURNED OFF THE LIGHT?", "GOOD NIGHT.", "IT IS VERY DARK IN HERE."][mini(2, tricks_seen())], 5)
	if quota():                          # one leg is off in this phase already: this time its belly comes open by itself
		stun(dark_t)
		game.mission.on_core(false)
	else:
		game.mission.on_blind()


func tricks_seen() -> int:
	return off.filter(func(o): return o).size()


## Enough legs off for this phase?
func quota() -> bool:
	return tricks_seen() >= int(NEED[phase - 1])


## New bulbs: it sees again.
func _light_again() -> void:
	dark_t = 0.0
	ask("blind", 0.0, 0.4)
	ask("brow", -0.45, 0.6)
	lamps_on()
	if mood == "fight":
		announce(["NEW BULBS FITTED. THANK YOU FOR WAITING.", "THAT IS BETTER. WHERE WERE WE?"][randi() % 2], 4)
		game.mission.on_light()


# ---------------------------------------------------------------- its buttons
func button_at(i: int) -> Vector3:
	return (model.get_node("Button%d" % i) as Node3D).global_position


func can_press(i: int) -> bool:
	return blind() and mood == "fight" and not off[i] and not quota()


func press(i: int, who: Node) -> bool:
	if not can_press(i):
		return false
	off[i] = true
	pressed_now += 1
	dark_t = 0.0
	ask("blind", 0.0, 0.3)
	game.sound("hit/metal", button_at(i), 6.0, 0.6)
	game.big_sound("crane_down", button_at(i), 5.0, 0.8)
	game.shake(global_position, 7.0)
	everywhere("_press_look", [button_at(i)])
	everywhere("_steam_from", [i, 14])
	var n := tricks_seen()
	announce(["LEG ONE IS NOW CLOSED. PLEASE USE ANOTHER LEG.", "LEG TWO IS NOW CLOSED. WE ARE SORRY FOR ANY INCONVENIENCE.", "LEG THREE IS NOW CLOSED. EVERYTHING IS FINE.", "ALL LEGS ARE NOW CLOSED."][n - 1], 5)
	game.mission.on_pressed(i, who, n)
	if n >= 4:
		tricked = true
		_lose(hp, "trick")
		return true
	if quota():
		trick(0.30, float(row["stun"]) * float({"easy": 1.3, "normal": 1.1, "hard": 0.95}[game.difficulty]))
	else:
		stun(float(row["stun"]) * float({"easy": 1.1, "normal": 0.9, "hard": 0.75}[game.difficulty]))
		_lose(max_hp / 3.0 * 0.30, "trick")
	game.mission.on_core(true)
	return true


# ---------------------------------------------------------------- its core
func stun(secs: float) -> void:
	super.stun(secs)
	dark_t = 0.0
	ask("stun", 0.0, 0.01)
	ask("core", 1.0, 0.8)
	ask("droop", 0.75, 0.6)
	ask("blind", 0.35, 0.4)
	ask("brow", 0.8, 0.3)
	game.big_sound("monster_whoosh", global_position + Vector3(0, 7, 0), 0.0, 0.5)
	_core_hit(true)


func _core_hit(on: bool) -> void:
	core_open = on
	for h in _hits:
		if h["part"] == "Core":
			h["off"] = not on
			h["first"] = 0.6
			(h["cs"] as CollisionShape3D).set_deferred("disabled", not on)


func _shut_core(at_once := false) -> void:
	_core_hit(false)
	var s := 0.01 if at_once else 0.6
	ask("core", 0.0, s)
	ask("droop", 0.0, s)
	ask("blind", 0.0, s)
	ask("brow", -0.45, s)


func _stun_over() -> void:
	_shut_core()
	lamps_on()
	game.mission.on_light()
	_begin_roar()


func _begin_roar() -> void:
	super._begin_roar()
	announce(["PLEASE STAND CLEAR.", "NORMAL SERVICE WILL NOW CONTINUE.", "MORE CARGO DETECTED."][randi() % 3], 3)


func throat() -> Vector3:
	return core()


func core() -> Vector3:
	return (model.get_node("Hit_Core") as Node3D).global_position


func counts(h: Dictionary) -> bool:
	if str(h["part"]) == "Core":
		return core_open
	var i := int(h.get("i", -1))
	return i >= 0 and float(lamp_hp[i]) > 0.0 and mood == "fight"


func chest() -> Vector3:
	if core_open:
		return core()
	if mood == "fight" and lit() > 0:
		return _lamp_at(_look_lamp)
	return super.chest()


func wants_rocket() -> bool:
	return active() and core_open


func again(calm := 6.0) -> void:
	let_go()
	everywhere("_no_boxes")
	super.again(calm)
	# the leg you had switched off in this phase works again: everything has to be done once more
	var keep_ := 0 if phase == 1 else int(NEED[phase - 2])
	while tricks_seen() > keep_:
		off[off.rfind(true)] = false
	pressed_now = 0
	dark_t = 0.0
	_stroll_t = 0.0
	_shut_core()
	lamps_on()


func _phase_done() -> void:
	let_go()
	pressed_now = 0
	dark_t = 0.0
	_shut_core()
	if phase < 3:
		lamps_on()
	super._phase_done()


# ---------------------------------------------------------------- it says so
func announce(text: String, pri := 3) -> void:
	if game.clock - _chime_t < 2.5 and pri < 5:
		return
	_chime_t = game.clock
	game.big_sound("crane_chime", eye(), 3.0)
	_talk_t = 1.1 + text.length() * 0.06
	game.calls.say("The Stacker", text, pri, "", 0.0, Vector3.INF, Callable(), 0.0)


func _line_for(id: String) -> void:
	if not LINES.has(id) or game.clock - float(_nth_line.get(id, -99.0)) < 15.0 or randf() < 0.25:
		return
	_nth_line[id] = game.clock
	var l: Array = LINES[id]
	announce(l[randi() % l.size()], 3)


# ---------------------------------------------------------------- what it does
func _busy(dt: float) -> bool:
	if dark_t <= 0.0:
		return _strolls(dt)
	dark_t -= dt
	goal = Vector3.INF
	if dark_t <= 0.0:
		_light_again()
	return true


## It never stands about for long: after every other job it goes and looks at things from another side.
func _strolls(dt: float) -> bool:
	if _stroll_t <= 0.0:
		return false
	_stroll_t -= dt
	if goal == Vector3.INF and arrived or _stroll_t <= 0.0 or not is_instance_valid(target):
		_stroll_t = 0.0
		goal = Vector3.INF
		return false
	if goal == Vector3.INF:
		var p: Vector3 = target.global_position
		var from := global_position - p
		from.y = 0.0
		var best := Vector3.INF
		var bk := 1e9
		for i in 10:
			var q := p + from.normalized().rotated(Vector3.UP, randf_range(0.7, 1.7) * (1.0 if randf() < 0.5 else -1.0)) * randf_range(13.0, 20.0)
			q = ways.near(_kept(q) if keep.has_area() else q, 8.0)
			if q == Vector3.INF:
				continue
			var k := absf(q.distance_to(p) - 16.0) + absf(q.distance_to(global_position) - 14.0) * 0.5
			if k < bk:
				bk = k
				best = q
		if best == Vector3.INF or best.distance_to(global_position) < 5.0:
			_stroll_t = 0.0
			return false
		goal = best
		fast = true
	return true


func pace() -> float:
	return (1.0 - 0.09 * tricks_seen()) * (1.3 if mood == "own" else 1.0)


func _may(id: String, _a: Dictionary) -> bool:
	if id in ["claw", "swing"]:          # it has only one
		return _claw_do == "" and cargo == null
	if id == "steam":                    # only when somebody is right underneath
		return ([game.me] + game.squad()).any(func(u): return u.active() and u.riding == null and _flat_to(u.global_position) < 7.5)
	return true


func _flat_to(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	_line_for(id)
	match id:
		"drop":
			game.big_sound("crane_servo", eye(), 2.0)
		"claw":
			game.big_sound("crane_servo", eye(), 2.0, 1.2)
			_claw_do = "out"
			_claw_t = 0.0
		"steam":
			game.big_sound("monster_whoosh", global_position + Vector3(0, 2, 0), 2.0, 0.6)
		"swing":
			game.big_sound("crane_servo", eye(), 2.0, 0.8)
			_hold_box()
			_claw_do = "swing"
			_claw_t = 0.0


func _stop_act() -> void:
	super._stop_act()
	_throw = 0
	if _claw_do in ["out", "chase", "swing", "fall"]:
		_claw_home()


func _claw_home() -> void:
	_claw_do = ""
	if not _claw_d.is_empty():
		game.mission.dangers.erase(_claw_d)
		_claw_d = {}
	_paint = -1
	if is_instance_valid(held) and _film_move.is_empty():
		held.queue_free()
		held = null


func _lands() -> bool:
	match action:
		"drop":
			_throw = int((act["n"] as Array)[phase - 1])
			_throw_t = 0.0
			return true
		"claw":
			_claw_do = "chase"
			_claw_t = act_time
			_claw_to = target.global_position if is_instance_valid(target) else act_point
			_claw_d = {"kind": "circle", "pos": _claw_to, "r": float(act["r"]), "t": act_time + 0.45, "all": act_time + 0.45, "stay": 0.2, "what": "claw"}
			game.mission.dangers.append(_claw_d)
			return true
		"swing":
			game.big_sound("monster_whoosh", eye(), 5.0, 0.7)
			var c := global_position + look() * 9.0
			smash(c, float(act["walls"][0]), float(act["walls"][1]))
			for u in game.mission.inside_all(_danger):
				hurt(u, float(act["dmg"]), global_position, float(act["push"]), "swing")
			return true
	return false


func _going_on(dt: float) -> void:
	if action == "steam":
		_tick -= dt
		if _tick <= 0.0:
			_tick = 0.2
			for u in game.mission.inside_all(_danger):
				hurt(u, float(act["dmg"]) * 0.2, global_position, 4.0 if randf() < 0.3 else 0.0, "steam")


func _act_over(_id: String) -> void:
	_jobs += 1
	if _jobs % 2 == 0 and mood == "fight" and not blind():
		_stroll_t = 5.0
		goal = Vector3.INF
		arrived = false
	_wait = maxf(_wait, {"easy": 2.4, "normal": 1.4, "hard": 0.8}[game.difficulty])


# ---------------------------------------------------------------- every step
func _live(dt: float) -> void:
	super._live(dt)
	_throwing(dt)
	_move_claw(dt)
	_talk_t = maxf(0.0, _talk_t - dt)
	if mood == "fight" and dark_t <= 0.0 and lit() > 0:
		if float(lamp_hp[_look_lamp]) <= 0.0:
			for i in 4:
				if float(lamp_hp[i]) > 0.0:
					_look_lamp = i
					break
		aim_spot = _lamp_at(_look_lamp)
	else:
		aim_spot = Vector3.INF
	_load_t -= dt
	if _load < 2 and _load_t <= 0.0:
		_load = 2


func _own_pose(st: Dictionary) -> void:
	st["lamps"] = _lamp
	st["off"] = _leg
	st["press"] = _push
	st["ready"] = 1.0 if blind() and mood == "fight" and not quota() else 0.0
	st["load"] = _load
	st["talk"] = clampf(_talk_t - 0.6, 0.0, 1.0) if _talk_t < 90.0 else 0.0
	st["boom"] = [_boom.x, _boom.y]
	if blind():
		st.erase("look")


func _step_down() -> void:
	game.sound("hit/metal", global_position, 3.0, 0.42)


func treads() -> bool:
	return true


func _steam_from(i: int, n: int) -> void:
	if game.fx == null:
		return
	var f: Vector3 = (model.get_node("Hit_Foot%d" % i) as Node3D).global_position
	for k in n:
		var a := randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		game.fx._puff(Vector3(f.x, global_position.y + 0.35, f.z) + d * 1.2, d * randf_range(5.0, 10.0) + Vector3(0, randf_range(0.5, 2.5), 0), Color(0.95, 0.96, 0.98, 0.62), 0.6, randf_range(2.6, 4.2), randf_range(0.8, 1.6), 0.9, 2.0, 0.0, 3.0)


# ---------------------------------------------------------------- boxes
func _throwing(dt: float) -> void:
	if _throw <= 0:
		return
	_throw_t -= dt
	if _throw_t > 0.0:
		return
	_throw_t = 0.75
	_throw -= 1
	_load = maxi(0, _load - 1)
	_load_t = 2.6
	var to: Vector3 = target.global_position if is_instance_valid(target) else act_point
	var n := int((act.get("n", [1, 1, 1]) as Array)[phase - 1]) if act.has("n") else 1
	if n - _throw > 1:                   # the others: where you're going, and beside you
		var u: Node = target
		var v := Vector3(u.velocity.x, 0, u.velocity.z) if is_instance_valid(u) else Vector3.ZERO
		to += v * 1.3 + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
	drop_box(to, randf() * PI, 2.35 * float(hard["wind"]))


## A box goes up and comes down there.
## A friend's computer: one comes down there, too.
func _box_seen(to: Vector3, turn: float, secs: float, paint: int) -> void:
	if only_seen() and boxes.size() < 8:
		drop_box(to, turn, clampf(secs, 0.2, 9.0), clampi(paint, 0, PAINT.size() - 1))


func _no_boxes() -> void:
	_clear_boxes()


func drop_box(to: Vector3, turn: float, secs: float, paint := -1) -> void:
	to.y = game.level.ground_at(to.x, to.z)
	var n := MeshInstance3D.new()
	if paint < 0:
		paint = randi() % PAINT.size()
	if game.wire:
		game.wire.did("beast", "_box_seen", [to, float(turn), float(secs), paint], false)
	n.mesh = _box_mesh(paint)
	game.add_child(n)
	var from: Vector3 = (model.get_node("Load1") as Node3D).global_position
	n.global_position = from
	var dir := Vector3(cos(turn), 0, -sin(turn))
	var a := {"kind": "lane", "pos": to - dir * (BOX.x * 0.5 + 0.5), "dir": dir, "r": BOX.x + 1.0, "wide": BOX.y + 1.2, "t": secs, "all": secs, "stay": 0.0, "what": "box"}
	if not only_seen():                  # (what's red comes from the host)
		game.mission.dangers.append(a)
	boxes.append({"node": n, "from": from, "to": to, "turn": turn, "t": 0.0, "secs": secs, "d": a, "shade": _shade(to, turn)})
	game.big_sound("rock_throw", from, 3.0, 0.8)


const PAINT := [Color(0.05, 0.42, 0.62), Color(0.16, 0.50, 0.26), Color(0.86, 0.36, 0.04), Color(0.45, 0.16, 0.50), Color(0.80, 0.72, 0.60)]
static var _meshes := {}


static func _box_mesh(i: int) -> ArrayMesh:
	if not _meshes.has(i):
		var b := Monsters.SB.new()
		Crane.box_at(b, Vector3.ZERO, PAINT[i])
		var m := b.commit("box%d" % i)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		Monsters.dress_mesh(mi, "crane", false)
		mi.free()
		_meshes[i] = m
	return _meshes[i]


## The shadow of something that's coming down: a dark oblong that gets darker.
func _shade(p: Vector3, turn: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = BOX
	var c := StandardMaterial3D.new()
	c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	c.albedo_color = Color(0, 0, 0, 0.0)
	q.material = c
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(m)
	m.global_position = p + Vector3(0, 0.07, 0)
	m.rotation.y = turn
	return m


func _boxes_fly(dt: float) -> void:
	for b in boxes.duplicate():
		b["t"] = float(b["t"]) + dt
		var k := minf(1.0, float(b["t"]) / float(b["secs"]))
		var n: Node3D = b["node"]
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		var up := smoothstep(0.0, 0.62, k)
		var p := from.lerp(to, up)
		p.y = lerpf(from.y, to.y + FLY, 1.0 - pow(1.0 - minf(1.0, k / 0.55), 2.0))
		if k > 0.66:
			var f := (k - 0.66) / 0.34
			p = Vector3(to.x, lerpf(to.y + FLY, to.y, f * f), to.z)
		n.global_position = p
		n.rotation = Vector3(0, lerp_angle(yaw, float(b["turn"]), up), 0.5 * sin(PI * up) * (1.0 - up))
		var s: MeshInstance3D = b["shade"]
		((s.mesh as PlaneMesh).material as StandardMaterial3D).albedo_color.a = 0.10 + 0.62 * k * k
		s.scale = Vector3.ONE * lerpf(1.5, 1.0, k)
		if k >= 1.0:
			boxes.erase(b)
			game.mission.dangers.erase(b["d"])
			s.queue_free()
			_box_bursts(b)


func _box_bursts(b: Dictionary) -> void:
	var p: Vector3 = b["to"]
	var n: Node3D = b["node"]
	if not only_seen():
		game.big_sound("monster_slam", p, 2.0, 1.2)
		game.sound("break/metal", p + Vector3(0, 1, 0), 10.0, 0.6)
		game.shake(p, 8.0)
		var a: Dictionary = row["attacks"]["drop"]
		var d: Dictionary = b["d"]
		for u in game.mission.inside_all(d):
			hurt(u, float(a["dmg"]), p, float(a["push"]), "box")
		smash(p, float(a["walls"][0]), float(a["walls"][1]))
	var fl := {"node": null, "t": 0.0, "spill": null, "walls": []}
	if game.fx and game.near_camera(p, 110.0):
		_dust(p, 3.4, 14, Color(0.80, 0.78, 0.72, 0.5))
	if DisplayServer.get_name() != "headless":          # its walls fall outwards, and what was in it rolls about
		var root := Node3D.new()
		game.add_child(root)
		root.global_position = p
		root.rotation.y = float(b["turn"])
		var c: Color = PAINT[randi() % PAINT.size()] if n == null else _paint_of(n)
		for q: Array in [[Vector3(0, 0.06, 1.2), 0.0, 6.1], [Vector3(0, 0.06, -1.2), PI, 6.1], [Vector3(3.02, 0.06, 0), PI * 0.5, 2.4], [Vector3(-3.02, 0.06, 0), -PI * 0.5, 2.4]]:
			var h := Node3D.new()
			root.add_child(h)
			h.position = q[0]
			h.rotation.y = q[1]
			var w := MeshInstance3D.new()
			w.mesh = _wall_mesh(float(q[2]), c)
			h.add_child(w)
			fl["walls"].append(w)
		fl["node"] = root
		if game.level.has_method("_spill"):
			game.level._spill(p + Vector3(0, 0.6, 0), randi() % 2)
			fl["spill"] = game.level.get_child(-1)
		flat_boxes.append(fl)
	n.queue_free()


func _paint_of(n: Node3D) -> Color:
	for i in _meshes:
		if (n as MeshInstance3D).mesh == _meshes[i]:
			return PAINT[int(i)]
	return PAINT[0]


static var _walls := {}


static func _wall_mesh(w: float, c: Color) -> ArrayMesh:
	var key := "%s%.1f" % [c.to_html(), w]
	if not _walls.has(key):
		var b := Monsters.SB.new()
		b.use("steel")
		b.raw(c, 0.5)
		b.m2 = 0.8
		b.box(Vector3(0, 1.28, 0), Vector3(w - 0.05, 2.5, 0.05))
		var n := int(w / 0.34)
		for i in n:
			b.box(Vector3((i - (n - 1) * 0.5) * 0.34, 1.28, 0.04), Vector3(0.17, 2.3, 0.06))
		b.raw(c.darkened(0.2), 0.5)
		for y: float in [0.05, 2.5]:
			b.box(Vector3(0, y, 0), Vector3(w, 0.14, 0.12))
		var m := b.commit("wall")
		var mi := MeshInstance3D.new()
		mi.mesh = m
		Monsters.dress_mesh(mi, "crane", false)
		mi.free()
		_walls[key] = m
	return _walls[key]


func _boxes_lie(dt: float) -> void:
	for f in flat_boxes.duplicate():
		f["t"] = float(f["t"]) + dt
		var t: float = f["t"]
		var k := minf(1.0, t / 0.42)
		for i in f["walls"].size():
			(f["walls"][i] as Node3D).rotation.x = minf(1.0, k * k * (1.0 + 0.12 * i)) * PI * 0.5 * 0.985 - (0.10 * sin((t - 0.42) * 16.0) * exp(-(t - 0.42) * 7.0) if t > 0.42 else 0.0)
		if t > 15.0:                         # into the ground, slowly
			(f["node"] as Node3D).position.y -= dt * 0.08
		if t > 17.0:
			_box_gone(f)


func _box_gone(f: Dictionary) -> void:
	flat_boxes.erase(f)
	for k in ["node", "spill"]:
		if is_instance_valid(f[k]):
			(f[k] as Node).queue_free()


func _clear_boxes() -> void:
	for b in boxes:
		game.mission.dangers.erase(b["d"])
		(b["node"] as Node).queue_free()
		(b["shade"] as Node).queue_free()
	boxes.clear()


## The box it swings.
func _hold_box() -> void:
	if is_instance_valid(held):
		held.queue_free()
	_paint = randi() % PAINT.size()
	_box_in_claw(_paint)


func _box_in_claw(i: int) -> void:
	held = MeshInstance3D.new()
	(held as MeshInstance3D).mesh = _box_mesh(clampi(i, 0, PAINT.size() - 1))
	claw.add_child(held)
	held.position = Vector3(0, -4.5, 0)


# ---------------------------------------------------------------- its claw
## Where the claw hangs when it has nothing to do.
func _home() -> Vector3:
	return _tip.global_position - Vector3(0, 3.0, 0)


func _move_claw(dt: float) -> void:
	_claw_t -= dt
	if cargo:                            # nobody hangs there for ever, whatever happens
		_cargo_t += dt
		if _cargo_t > 9.0 or not is_instance_valid(cargo) or not cargo.active():
			let_go()
	var want := _home()
	var pull := 5.0
	var grip := 0.35
	_aim_boom = Vector3.INF
	match _claw_do:
		"out":                            # up, and it opens
			grip = 1.0
			var u: Node = target
			if is_instance_valid(u):
				want = u.global_position + Vector3(0, 8.0, 0)
				_aim_boom = want
			pull = 2.5
		"chase":
			grip = 1.0
			if is_instance_valid(target) and _claw_t > 0.45:
				var to: Vector3 = target.global_position - _claw_to
				to.y = 0.0
				_claw_to += to.limit_length(float(row["claw_speed"]) * (0.86 + 0.12 * phase) * dt)
			_claw_to.y = game.level.ground_at(_claw_to.x, _claw_to.z)
			if is_instance_valid(target) and absf(target.global_position.y - _claw_to.y) < 6.0 and Vector2(target.global_position.x - _claw_to.x, target.global_position.z - _claw_to.z).length() < 2.0:
				_claw_to.y = minf(target.global_position.y, _claw_to.y + 4.0)
			_claw_d["pos"] = _claw_to
			want = _claw_to + Vector3(0, 7.5, 0)
			_aim_boom = want
			pull = 9.0
			if _claw_t <= 0.0:
				_claw_do = "fall"
				_claw_t = 0.32
				_claw_v = claw.global_position
				game.big_sound("monster_whoosh", want, 5.0, 1.2)
		"fall":
			grip = 1.0
			var k := 1.0 - clampf(_claw_t / 0.32, 0.0, 1.0)
			claw.global_position = _claw_v.lerp(_claw_to + Vector3(0, 2.3, 0), k * k)
			want = Vector3.INF
			if _claw_t <= 0.0:
				_grab()
		"up":                             # with somebody in it, or with nothing
			grip = 0.0 if cargo or held else 0.12
			want = _in_front(4.4) if cargo else _home()
			_aim_boom = want + Vector3(0, 3, 0)
			pull = 2.2
			if cargo and _claw_t <= 0.0:
				_claw_do = "look"
				_claw_t = 3.4
				announce(["THIS IS NOT A BOX.", "THIS ITEM HAS NO LABEL.", "WHERE DOES THIS GO?"][randi() % 3], 5)
				ask("brow", 0.9, 0.3)
				game.mission.on_look(cargo)
			elif cargo == null and _claw_t <= -0.5:
				_claw_do = ""
		"look":
			grip = 0.0
			want = _in_front(4.2) + Vector3(sin(game.clock * 1.7) * 0.5, sin(game.clock * 2.3) * 0.25, 0)
			_aim_boom = want + Vector3(0, 3, 0)
			pull = 4.0
			if _claw_t <= 0.0 or lit() == 0:
				_claw_do = "down"
				_claw_t = 1.5
				ask("brow", -0.45, 0.4)
				_claw_to = _put_down_at()
		"down":
			grip = 0.0
			want = _claw_to + Vector3(0, 2.75, 0)
			_aim_boom = want + Vector3(0, 4, 0)
			pull = 3.2
			if _claw_t <= 0.0:
				let_go()
				_claw_do = "up"
				_claw_t = 0.6
		"swing":
			grip = 0.0
			var k := act_t / maxf(0.1, act_wind)
			var side := -1.35 if k < 0.75 else lerpf(-1.35, 1.35, smoothstep(0.75, 1.22, k))
			if k > 1.35:
				side = 1.35
			var dir := look().rotated(Vector3.UP, -side)
			want = global_position + dir * 12.5 + Vector3(0, 5.6 + 2.0 * absf(side), 0)
			_aim_boom = want + Vector3(0, 6, 0)
			pull = 14.0
			if is_instance_valid(held):
				held.rotation.y = -side + (yaw - claw.rotation.y) + PI * 0.5
				_held_turn = held.rotation.y
			if action != "swing":
				_claw_home()
		"film":
			want = Vector3.INF
			grip = _film_grip(dt)
		"asleep":
			grip = 0.2
	if want != Vector3.INF:
		claw.global_position = claw.global_position.lerp(want, minf(1.0, dt * pull))
	if claw.global_position.distance_to(_tip.global_position) > 70.0:
		claw.global_position = _home()
	_grip = move_toward(_grip, grip, dt * 3.5)
	# the boom points at it, or hangs about in front
	var by := 0.10 * sin(game.clock * 0.6)
	var bp := 0.28 if mood != "sleep" else 0.38
	if action == "drop" and act_t < act_wind * 1.1:       # back to its load, then over your head
		var k2 := act_t / act_wind
		by = PI * (smoothstep(0.0, 0.55, k2) - smoothstep(0.62, 1.05, k2))
		bp = lerpf(0.28, 0.75, sin(PI * clampf(k2, 0.0, 1.0)))
	elif _aim_boom != Vector3.INF:
		var o: Vector3 = _aim_boom - (global_position + Vector3(0, 13.5, 0))
		by = clampf(angle_difference(yaw, atan2(-o.x, -o.z)), -2.6, 2.6)
		bp = clampf(atan2(o.y + 2.0, maxf(2.0, Vector2(o.x, o.z).length())), -0.35, 1.0)
	_boom.x = lerp_angle(_boom.x, by, minf(1.0, dt * 4.5))
	_boom.y = lerpf(_boom.y, bp, minf(1.0, dt * 4.5))
	# and the cable between them


## The cable, and how far its claw is open.
func _hang() -> void:
	Crane.spread(claw, _grip)
	var a := _tip.global_position
	var b := claw.global_position + Vector3(0, 1.0, 0)
	var l := maxf(0.05, a.distance_to(b))
	_cable.global_transform = Transform3D(Monsters.K.MB.basis_y(b - a) * Basis.from_scale(Vector3(1, l, 1)), (a + b) * 0.5)
	_cable.visible = visible and mood != "gone"
	claw.visible = _cable.visible


## In front of its lamps, so far away.
func _in_front(m: float) -> Vector3:
	return eye() + look() * m + Vector3(0, 2.2, 0)


func _put_down_at() -> Vector3:
	var p: Vector3 = game.mission._by(global_position + look() * 13.0)
	return p


## Shut! Whoever is under it is cargo now.
func _grab() -> void:
	game.mission.dangers.erase(_claw_d)
	_claw_d = {}
	var p := _claw_to
	game.big_sound("monster_slam", p, 1.0, 1.5)
	game.sound("break/metal", p + Vector3(0, 1, 0), 6.0, 0.9)
	game.shake(p, 5.0)
	if game.fx and game.near_camera(p, 90.0):
		dust(p, 2.0, 8, Color(0.80, 0.78, 0.72, 0.5))
	var a: Dictionary = row["attacks"]["claw"]
	var got: Node = null
	for u in [game.me] + game.squad():
		if not u.alive or u.downed or u.riding != null or Vector2(u.global_position.x - p.x, u.global_position.z - p.z).length() > float(a["r"]) + 0.1 or absf(u.global_position.y - p.y) > 3.0:
			continue
		var before: float = u.hp
		hurt(u, float(a["dmg"]), p, 0.0, "claw")
		if u.active() and u.hp < before + 1.0 and (got == null or u.is_player):
			got = u
	_claw_do = "up"
	_claw_t = 1.5
	if got and mood == "fight" and not game.is_protected(got):
		cargo = got
		_cargo_t = 0.0
		got.velocity = Vector3.ZERO
		if game.has_method("off_mount") and got == game.me:
			game.off_mount()
			game._ride_yaw = 0.0
		got.riding = seat
		got.seat = Vector3(0, -2.9, 0)
		seat.riders = [got]
		game.mission.on_grabbed(got)
	else:
		_claw_t = 0.0


## The nearest place where somebody can stand and walk away from. (The walking map alone doesn't know the cars it has piled up itself:
## one time in seven you stood in one.)
func _room_by(p: Vector3) -> Vector3:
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


## Whoever hangs in the claw comes down, wherever it is, onto the ground.
func let_go() -> void:
	if cargo == null:
		return
	var u := cargo
	cargo = null
	if not is_instance_valid(u):
		return
	seat.riders = []
	u.riding = null
	u.velocity = Vector3.ZERO
	if game.is_inside_tree() and is_instance_valid(game.mission):
		var p: Vector3 = u.global_position
		var g: Vector3 = _room_by(p)
		if g.distance_to(p) < 40.0:
			u.global_position = g + Vector3(0, 0.1, 0)
		u._fall = 0.0
	if _claw_do in ["look", "down"]:
		_claw_do = "up"
		_claw_t = 0.3


# ---------------------------------------------------------------- for the film: it picks something up and puts it down
func take_up(node: Node3D, secs: float, high: float) -> void:
	_claw_do = "film"
	_film_move = {"node": node, "do": "take", "t": 0.0, "secs": secs, "high": high, "from": claw.global_position, "at": node.global_position + Vector3(0, high, 0)}


func put_down(to: Vector3, secs: float) -> void:
	var n: Node3D = _film_move["node"]
	_film_move = {"node": n, "do": "put", "t": 0.0, "secs": secs, "high": _film_move["high"], "from": claw.global_position, "at": to + Vector3(0, float(_film_move["high"]), 0)}


func film_over() -> void:
	_film_move = {}
	_claw_do = ""


func _film_grip(dt: float) -> float:
	if _film_move.is_empty():
		return 0.4
	_film_move["t"] = float(_film_move["t"]) + dt / float(_film_move["secs"])
	var k := clampf(float(_film_move["t"]), 0.0, 1.0)
	var n: Node3D = _film_move["node"]
	var from: Vector3 = _film_move["from"]
	var at: Vector3 = _film_move["at"]
	_aim_boom = claw.global_position + Vector3(0, 4, 0)
	if _film_move["do"] == "take":
		if k < 0.55:                       # down it comes, open
			var e := smoothstep(0.0, 0.55, k)
			var over := Vector3(at.x, maxf(from.y, at.y + 5.0), at.z)
			claw.global_position = from.lerp(over, minf(1.0, e * 1.6)).lerp(at, clampf(e * 2.0 - 1.0, 0.0, 1.0))
			return 1.0
		if k < 0.66:
			claw.global_position = at
			return 0.1
		claw.global_position = at + Vector3(0, 7.0 * smoothstep(0.66, 1.0, k), 0)
	else:
		var e2 := smoothstep(0.0, 0.6, k)
		var top := Vector3(at.x, maxf(from.y, at.y + 3.0), at.z)
		claw.global_position = from.lerp(top, e2).lerp(at, smoothstep(0.55, 0.86, k))
		if k > 0.9:
			claw.global_position = at + Vector3(0, 3.0 * (k - 0.9) * 10.0, 0)
			return 0.9
	if is_instance_valid(n):
		n.global_position = claw.global_position - Vector3(0, float(_film_move["high"]), 0)
	return 0.1


func state_line() -> String:
	return " lamps %d dark %.0f legs off %d claw %s%s boxes %d" % [lit(), dark_t, tricks_seen(), _claw_do, " CARGO" if cargo else "", boxes.size()]
