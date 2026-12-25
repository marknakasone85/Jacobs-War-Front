extends Node3D
## Quokkas (level 9, Sydney; the owner's idea, 2026-12-25): small, round, always smiling. While you hold the quay they come hopping up
## one after the other, each with ONE grenade in its paws, stretch up and hold it out to you. Walk up to one and it's yours; it does a
## little jump and hops off to fetch another. Nobody ever aims at them, they stay away from red circles, and nothing can hurt them.
##   setup(game)      on = true / false       they keep what they carry till you've taken it
##   play = true      it's quiet: two of them hop about near you for fun
## Homes: the plan's spots "quokkas"; without them, cover out of sight near you.

const Animals := preload("res://scripts/battle/models_animal.gd")
const MANY := 3                      # on their way at the same time
const EVERY := 5.0                   # seconds between two of them
const TAKE := 1.7                    # so near you have it
const POCKET := 3                    # so many more than your kit carries
const LINES := ["A quokka brought you a grenade!", "Special delivery, with a smile!", "Thank you, little one!", "One grenade, slightly furry"]

var game: Node
var on := false
var play := false
var given := 0
var list: Array = []
var _next := 1.5
var _said := {}
var _full_t := 0.0


func setup(g: Node) -> void:
	game = g
	if g.wire:                                     # with friends all of them are there from the start, asleep: the same ones on every computer
		for i in MANY + 1:
			list.append(_new_one(i))


## With friends (wire.gd): the host's ones hop, the others' only look like it.
func cast() -> Array:
	return list.map(func(q): return [q["node"], q["st"]])


func play_one(i: int, doing: Dictionary, dt: float) -> void:
	list[i]["grenade"].visible = doing.get("carry", false) == true
	Animals.animate(list[i]["node"], doing, dt)


func _new_one(i: int) -> Dictionary:
	var kind := "quokka" if Animals.kinds().has("quokka") else "kangaroo"
	var n: Node3D = Animals.build(kind, i % maxi(1, Animals.variants(kind)))
	if kind == "kangaroo":
		n.scale = Vector3.ONE * 0.36
	add_child(n)
	n.visible = false
	var q := {"node": n, "st": {"speed": 0.0}, "v": 0.0, "grenade": _grenade(), "state": "home"}
	var paws := n.find_child("Paws", true, false) as Node3D
	(paws if paws else n).add_child(q["grenade"])
	if paws == null:
		q["grenade"].position = Vector3(0, 0.9, -0.42)
	return q


## Whom this one hops to (with friends each of you gets visitors).
func _whose(q: Dictionary) -> Node:
	var u = q.get("who")
	return u if is_instance_valid(u) and u.is_player else game.me


func _process(dt: float) -> void:
	if game == null or game.me == null or game.wire and not game.wire.host:
		return
	_full_t = maxf(0.0, _full_t - dt)
	if on and game.playing and list.filter(func(q): return q["state"] != "home").size() < MANY:
		_next -= dt
		if _next <= 0.0:
			_next = EVERY * randf_range(0.8, 1.25)
			_send()
	elif play and game.playing and list.filter(func(q): return q["state"] != "home").size() < 2:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(3.0, 6.0)
			_send(false)
	for q in list.duplicate():
		_one(q, dt)


# ---------------------------------------------------------------- one of them sets off
func _send(carries := true) -> void:
	var who: Node = game.me if game.wire == null else game.people().pick_random()
	var me: Vector3 = who.global_position
	var from := _home(me)
	if from == Vector3.INF:
		_next = 0.8                                # nowhere to come from just now: ask again soon
		return
	var q: Dictionary = {}
	for o in list:
		if o["state"] == "home":
			q = o
			break
	if q.is_empty():
		if list.size() >= MANY + 1:
			return
		q = _new_one(list.size())
		list.append(q)
	var node: Node3D = q["node"]
	q["who"] = who
	node.visible = true
	node.global_position = from
	q["home"] = from
	q["grenade"].visible = carries
	q["st"] = {"speed": 0.0, "carry": carries}
	q["state"] = "coming" if carries else "plays"
	q["goal"] = _beside(me)
	q["rest"] = 0.0
	q["path"] = PackedVector3Array()
	q["pi"] = 0
	q["path_t"] = -9.0
	q["t"] = 0.0
	if carries and not _said.has("tip"):
		_said["tip"] = true
		game.hud.tip("quokkas", "Quokkas are bringing you grenades! Walk up to one and it's yours. G throws it.", 10.0)


## A spot a few hops from you.
func _beside(me: Vector3) -> Vector3:
	var a := randf() * TAU
	var p := me + Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 8.5)
	return game.level.near(p) if game.level.has_method("near") else p


## Somewhere to come from: near, with a way to you, and not where you're looking.
func _home(me: Vector3) -> Vector3:
	var lv: Node = game.level
	var spots: Array = lv.spots.get("quokkas", [])
	if spots.is_empty():
		spots = lv.covers.map(func(c): return c["pos"])
	var good: Array = []
	for i in 40:
		var p: Vector3 = spots[randi() % spots.size()] if not spots.is_empty() else Vector3.INF
		var d := p.distance_to(me)
		if p == Vector3.INF or d < 12.0 or d > 46.0 or absf(p.y - me.y) > 2.5 or not _calm_at(p):
			continue
		if d < 19.0 and game.cam.is_position_in_frustum(p + Vector3(0, 0.3, 0)):
			continue
		good.append(p)
		if good.size() >= 4:
			break
	good.sort_custom(func(a, b): return a.distance_squared_to(me) < b.distance_squared_to(me))
	for p in good:
		var way: PackedVector3Array = lv.path(p, me)
		if way.size() < 2:
			continue
		var l := 0.0
		for k in range(1, way.size()):
			l += way[k].distance_to(way[k - 1])
		if l < 70.0:
			return p
	return Vector3.INF


func _calm_at(p: Vector3) -> bool:
	return not game.mission.strikes.any(func(s): return (s["pos"] as Vector3).distance_to(p) < float(s["r"]) + 3.0)


func _grenade() -> Node3D:
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.21, 0.26, 0.12)
	mat.roughness = 0.5
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.25)
	mat.emission_energy_multiplier = 0.22
	var a := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.036
	s.height = 0.085
	a.mesh = s
	a.material_override = mat
	n.add_child(a)
	var b := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.012
	c.bottom_radius = 0.016
	c.height = 0.034
	b.mesh = c
	b.material_override = mat
	b.position.y = 0.053
	n.add_child(b)
	return n


# ---------------------------------------------------------------- what one of them is doing
func _one(q: Dictionary, dt: float) -> void:
	var n: Node3D = q["node"]
	var st: Dictionary = q["st"]
	if q["state"] == "home":
		return
	q["t"] = float(q["t"]) + dt
	var me: Node3D = _whose(q)
	var d := n.global_position.distance_to(me.global_position)
	var want := 0.0
	var to := me.global_position
	match q["state"]:
		"coming":
			if not game.playing or (not on and d > 25.0):          # it's over: home
				_leave(q)
			elif d < 1.9:
				q["state"] = "offers"
				q["t"] = 0.0
				if not _said.has("hello") and game.mission.has_method("say"):
					_said["hello"] = true
					game.mission.say("medic", "Is that a rat? It's... smiling at me.", "", n.global_position, 0.6)
					game.mission.say("engineer", "That's a quokka. Say thank you and take the grenade.", "", n.global_position, 0.6)
			else:
				want = 4.6 if d > 6.0 else 3.2
		"offers":
			st["offer"] = move_toward(float(st.get("offer", 0.0)), 1.0, dt * 3.0)
			st["look_at"] = n.to_local(me.global_position + Vector3(0, 1.5, 0))
			_turn(n, me.global_position - n.global_position, dt * 8.0)
			if d > 3.4:                            # you've walked on: after you
				q["state"] = "coming"
				st["offer"] = 0.0
			elif d < TAKE and me.active() and float(q["t"]) > 0.25:
				_give(q)
			elif float(q["t"]) > 25.0 and d > 2.2:
				_leave(q)
		"plays":                                       # hop, hop, sit, look round, hop
			to = q["goal"]
			if not play or not game.playing or float(q["t"]) > 45.0 or d > 22.0:
				_leave(q)
			elif n.global_position.distance_to(to) > 0.7 and float(q["rest"]) <= 0.0:
				want = 2.6
				st["hop"] = false
			else:
				if float(q["rest"]) <= 0.0:
					q["rest"] = randf_range(1.2, 3.6)
				q["rest"] = float(q["rest"]) - dt
				st["hop"] = fmod(float(q["rest"]), 1.4) < 0.45
				st["look_at"] = n.to_local(me.global_position + Vector3(0, 1.4, 0))
				if float(q["rest"]) <= 0.0:
					q["goal"] = _beside(me.global_position)
					st.erase("look_at")
		"happy":
			st["happy"] = clampf(sin(minf(float(q["t"]) / 0.9, 1.0) * PI), 0.0, 1.0)
			if float(q["t"]) > 0.95:
				_leave(q)
		"leaves":
			to = q["home"]
			want = 5.0
			if n.global_position.distance_to(to) < 1.2 or float(q["t"]) > 5.0 and d > 14.0 and not game.cam.is_position_in_frustum(n.global_position + Vector3(0, 0.3, 0)):
				q["state"] = "home"
				n.visible = false
				return
			if float(q["t"]) > 30.0:
				q["state"] = "home"
				n.visible = false
				return
	if not _calm_at(n.global_position + (n.global_basis * Vector3(0, 0, -2.0))) and want > 0.0:          # a red circle ahead: flat, and wait
		st["scared"] = true
		want = 0.0
	else:
		st["scared"] = false
	_hop(q, to, want, dt)
	Animals.animate(n, st, dt)


func _give(q: Dictionary) -> void:
	var me: Node = _whose(q)
	if me != game.me:                              # a friend's pockets are on the friend's computer
		game.wire.tell_to(me.peer, "got", ["grenade"])
		game.note_for(me.uid, LINES[given % LINES.size()])
		given += 1
		q["grenade"].visible = false
		q["state"] = "happy"
		q["t"] = 0.0
		(q["st"] as Dictionary).merge({"offer": 0.0, "carry": false}, true)
		return
	if me.grenades >= int(me.kit.get("grenades", 0)) + POCKET:
		if _full_t <= 0.0:
			_full_t = 7.0
			game.hud.note("Your pockets are full. Throw one (G), it waits!")
		return
	me.grenades += 1
	given += 1
	q["grenade"].visible = false
	game.bank.play_flat("reload/rifle_b", 0.0, 1.3)
	game.hud.note(LINES[(given - 1) % LINES.size()])
	if given == 5 and game.mission.has_method("say"):
		game.mission.say("heavy", "I want one. Not the grenade. The quokka.", "", me.global_position, 0.4)
	q["state"] = "happy"
	q["t"] = 0.0
	(q["st"] as Dictionary).merge({"offer": 0.0, "carry": false}, true)


func _leave(q: Dictionary) -> void:
	q["state"] = "leaves"
	q["t"] = 0.0
	q["path_t"] = -9.0
	(q["st"] as Dictionary).merge({"offer": 0.0, "happy": 0.0}, true)
	(q["st"] as Dictionary).erase("look_at")


func _turn(n: Node3D, to: Vector3, k: float) -> void:
	to.y = 0.0
	if to.length() > 0.05:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, k))


func _hop(q: Dictionary, to: Vector3, want: float, dt: float) -> void:
	var n: Node3D = q["node"]
	var st: Dictionary = q["st"]
	if want > 0.0:
		var way: PackedVector3Array = q["path"]
		if game.clock - float(q["path_t"]) > 0.8 or int(q["pi"]) >= way.size():
			way = game.level.path(n.global_position, to)
			q["path"] = way
			q["path_t"] = game.clock
			q["pi"] = mini(1, way.size() - 1)
		if way.size() < 2:
			want = 0.0
			if q["state"] == "leaves":           # no way home from here: it's gone the next time you look
				q["t"] = maxf(float(q["t"]), 5.1)
		else:
			var i := clampi(int(q["pi"]), 0, way.size() - 1)
			while i < way.size() - 1 and Vector2(way[i].x - n.global_position.x, way[i].z - n.global_position.z).length() < 0.35:
				i += 1
			q["pi"] = i
			_turn(n, way[i] - n.global_position, dt * 9.0)
	q["v"] = move_toward(float(q["v"]), want, dt * 9.0)
	var v := float(q["v"])
	st["speed"] = v
	st["sit"] = v < 0.1
	if v < 0.05:
		return
	var p := n.global_position - n.global_basis.z.normalized() * v * dt
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.6, 0))
	if not g.is_empty() and absf((g["position"] as Vector3).y - n.global_position.y) < 0.8:
		p.y = lerpf(n.global_position.y, (g["position"] as Vector3).y, minf(1.0, dt * 14.0))
	n.global_position = p


func _exit_tree() -> void:
	list.clear()
