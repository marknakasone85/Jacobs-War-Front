extends "res://scripts/line/beast.gd"
## Old Granite. Bullets do nothing to rock; his heart is a crystal, and it only lights up when he lifts his foot for a quake. He weighs as
## much as a church bell factory, and the ponds here are frozen: get him onto the ice and blow it up (or let him stamp on it himself),
## and he's in up to his chest, with his heart right in front of you.
##   ponds              the hunt's ponds (pond.gd)
##   on_ice()           the one he's standing on, null = none            ice_goes()    it breaks under him
##   crumble(to_stay)   he falls apart into rocks                         gather(then)  and they roll together again

const DEEP := 5.4                  # so far he sinks in

var ponds: Array = []
var in_pond: Node = null
var _sink := 0.0
var _creak_t := 0.0
var _rolls: Array = []             # {node, p, dir, left, a, hit}
var _bits: Array = []              # {node, from, v, rest, home, spin, r}
var _bits_t := 0.0
var _together := Callable()
var heart: MeshInstance3D = null    # what's left of him: a small blue light


var pond_n := -1                  # which pond he's stuck in (the others' computers)
var _goes_on := false

func shares() -> Array:
	return ["pond_n"]


func more_shows() -> Array:
	return ["_roll_look", "_crumble", "_gather_look", "dim"]


func _seen(_dt: float) -> void:
	if mood == "fight" and pond_n < 0:          # the ice creaks and cracks under him
		var p := on_ice()
		if p:
			p.crack(0.35 + 0.35 * (1.0 - clampf(global_position.distance_to(p.global_position) / p.r, 0.0, 1.0)))


func on_ice() -> Node:
	for p in ponds:
		if not p.broken and p.has(global_position, -1.6):
			return p
	return null


func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if only_seen():
		_rolling(dt)
		_bits_fly(dt)


func _live(dt: float) -> void:
	super._live(dt)
	_rolling(dt)
	_bits_fly(dt)
	pond_n = ponds.find(in_pond) if in_pond != null else -1
	if mood == "fight" and in_pond == null:
		var p := on_ice()
		if p:
			_creak_t -= dt
			if _creak_t <= 0.0:
				_creak_t = 1.1
				game.sound("break/glass", p.global_position, 2.0, 0.45)
				game.mission.on_the_ice(p)
	var want := DEEP if in_pond != null and mood == "stun" else 0.0
	_sink = move_toward(_sink, want, dt * (7.5 if want > _sink else 3.4))


## On the ice he walks like somebody who knows what he weighs. That gives you time for a grenade.
func pace() -> float:
	return 0.5 if in_pond == null and on_ice() != null else 1.0


func ice_goes() -> void:
	var p := on_ice()
	if p == null or mood != "fight" or calm_t > 0.0:
		return
	in_pond = p
	game.mission.pond(p, "break_up")
	trick({"easy": 0.26, "normal": 0.28, "hard": 0.36}[game.difficulty], float(row["stun"]))
	game.mission.on_ice_broke(p)


func stun(secs: float) -> void:
	super.stun(secs)
	ask("stun", 0.0, 0.01)
	if in_pond != null:
		ask("stuck", 1.0, 0.7)
		game.big_sound("roar_golem", eye(), 3.0, 1.15)


func throat() -> Vector3:
	return weak_point()


func counts(h: Dictionary) -> bool:
	return h["weak"] and (open_t > 0.0 or mood == "stun")


func _on_ground(dt: float) -> void:
	if in_pond != null and dt > 0.0:
		var c: Vector3 = in_pond.global_position
		if mood == "stun":
			global_position.x = lerpf(global_position.x, c.x, minf(1.0, dt * 2.0))
			global_position.z = lerpf(global_position.z, c.z, minf(1.0, dt * 2.0))
		global_position.y = c.y - _sink
		_tilt = 0.0
		rotation.x = 0.0
		return
	super._on_ground(dt)


## Out he climbs, on the side where you are.
func _stun_over() -> void:
	ask("stuck", 0.0, 1.2)
	if in_pond == null:
		_begin_roar()
		return
	get_out(func() -> void:
		mood = "fight"
		_begin_roar())


func get_out(then: Callable) -> void:
	ask("stuck", 0.0, 1.2)
	if in_pond == null:
		then.call()
		return
	var c: Vector3 = in_pond.global_position
	var me: Vector3 = near_you().global_position
	var out := me - c
	out.y = 0.0
	var best := Vector3.INF
	for i in 12:
		var a := (i + 1) / 2 * 0.52 * (1.0 if i % 2 == 0 else -1.0)
		var q := c + out.normalized().rotated(Vector3.UP, a) * (float(in_pond.r) + 3.6)
		if ways.stands(q):
			best = ways.ground(q)
			break
	if best == Vector3.INF:
		best = ways.near(c + out.normalized() * (float(in_pond.r) + 4.0))
	mood = "own"
	var p := in_pond
	leap(best, 1.5, 1.6, {"r": 5.0, "dmg": 120.0, "push": 6.0}, func() -> void:
		in_pond = null
		_sink = 0.0
		then.call())
	game.mission.on_out(p)


# ---------------------------------------------------------------- what he does
## It's nearly always you he's after: you have to be able to lead him somewhere.
func _choose() -> void:
	super._choose()
	var you: Array = game.people().filter(func(u): return u.active())
	if not you.is_empty() and randf() < 0.8:
		target = you.pick_random()


## After every blow he comes after you for a while: that's how you get him onto the ice.
func _act_over(_id: String) -> void:
	_wait = maxf(_wait, {"easy": 3.2, "normal": 2.9, "hard": 2.6}[game.difficulty])


func begin(id: String, at := Vector3.INF) -> void:
	super.begin(id, at)
	if id == "quake":                     # the foot goes up, and the crystal flares
		open_up(act_wind + 0.5)
		game.mission.on_foot_up()
	elif id == "roll":
		game.big_sound("rock_throw", eye(), 2.0, 0.8)


func _own_pose(st: Dictionary) -> void:
	if action == "roll":
		st["action"] = "throw"


func _lands() -> bool:
	match action:
		"slam", "quake":
			var p: Vector3 = _danger["pos"]
			game.big_sound("monster_slam", p, 5.0, 0.8)
			game.shake(p, 13.0)
			if game.fx:
				dust(p, 5.0, 20, Color(0.92, 0.94, 0.98, 0.55))
			if action == "quake":
				wave(global_position, float(act["reach"]), float(act["reach"]) / 13.0, float(act["dmg"]) * 0.45, 5.0)
			var ice := on_ice()
			if ice and calm_t <= 0.0:
				ice_goes.call_deferred()
			return false
		"throw":
			var n := int((act["n"] as Array)[phase - 1])
			for i in n:
				var to: Vector3 = target.global_position if is_instance_valid(target) else act_point
				if i > 0:
					to += Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
				to.y = game.level.ground_at(to.x, to.z)
				var from: Vector3 = (model.get_node("HandR") as Node3D).global_position
				lob(rock_node(1.15, Color(0.46, 0.46, 0.49)), from, to, clampf(from.distance_to(to) / 20.0, 1.2, 2.5) + 0.3 * i, act)
			game.big_sound("rock_throw", eye(), 5.0, 0.9)
			return true
		"roll":
			var r := rock_node(1.55, Color(0.46, 0.46, 0.49))
			game.add_child(r)
			var d: Vector3 = _danger["dir"]
			_danger["stay"] = float(_danger["r"]) / 17.0 + 0.4
			if game.wire:
				game.wire.did("beast", "_roll_look", [_danger["pos"], d, float(_danger["r"])], false)
			_rolls.append({"node": r, "p": _danger["pos"], "dir": d, "left": float(_danger["r"]), "a": act, "hit": {}, "d": _danger, "turn": 0.0})
			game.mission.dangers.append(_danger)          # it stays red until the stone has gone by
			_danger = {}
			return true
	return false


## (a sound that every computer makes by itself)
func _here(key: String, p: Vector3, db: float, pitch: float) -> void:
	if game.wire:
		game.wire.mute += 1
	game.bank.play(key, p, db, pitch)
	if game.wire:
		game.wire.mute = maxi(0, game.wire.mute - 1)


func _roll_look(p: Vector3, d: Vector3, far: float) -> void:
	if not only_seen() or _rolls.size() > 6:
		return
	var r := rock_node(1.55, Color(0.46, 0.46, 0.49))
	game.add_child(r)
	_rolls.append({"node": r, "p": p, "dir": d, "left": clampf(far, 0.0, 80.0), "a": {}, "hit": {}, "d": {}, "turn": 0.0})


func _rolling(dt: float) -> void:
	for q in _rolls.duplicate():
		var n: Node3D = q["node"]
		var step := 17.0 * dt
		q["left"] = float(q["left"]) - step
		var p: Vector3 = (q["p"] as Vector3) + (q["dir"] as Vector3) * step
		var y: float = game.level.ground_at(p.x, p.z)
		var wall := not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, 2.0, 0) + (q["dir"] as Vector3) * 1.8, 1)).is_empty()
		p.y = y
		q["p"] = p
		q["turn"] = float(q["turn"]) + step / 1.5
		n.global_position = p + Vector3(0, 1.45, 0)
		n.basis = Basis((q["dir"] as Vector3).cross(Vector3.UP).normalized(), -float(q["turn"]))
		if game.fx and randf() < dt * 25.0:
			_dust(p, 1.6, 2, Color(0.92, 0.94, 0.98, 0.5))
		if int(float(q["turn"]) * 2.0) != int((float(q["turn"]) - step / 1.5) * 2.0):
			_here("break/rock", p, -2.0, 0.6)
		var b = game.level.get("breakables")
		if b != null and not only_seen():
			b.trample(p + Vector3(0, 0.6, 0), 1.4, null)
		for u in ([game.me] + game.squad() if not only_seen() else []):
			if u.active() and not (q["hit"] as Dictionary).has(u.uid) and u.global_position.distance_to(p) < 2.3:
				q["hit"][u.uid] = true
				hurt(u, float(q["a"]["dmg"]), p - (q["dir"] as Vector3) * 1.5, float(q["a"]["push"]), "roll")
		if float(q["left"]) <= 0.0 or wall:
			_rolls.erase(q)
			game.mission.dangers.erase(q["d"])
			if not only_seen():
				if wall:
					smash(p, 4.5, 420.0)
				game.big_sound("rock_smash", p, 4.0)
				game.shake(p, 6.0)
				if game.fx:
					dust(p, 3.0, 10, Color(0.8, 0.82, 0.86, 0.5))
			n.queue_free()


func _lob_lands(p: Vector3, a: Dictionary) -> void:
	super._lob_lands(p, a)
	game.big_sound("rock_smash", p, 4.0)
	game.shake(p, 6.0)
	if game.fx:
		dust(p, 3.2, 12, Color(0.90, 0.92, 0.96, 0.55))
	for q in ponds:                       # a stone on the ice he's standing on
		if q.has(p) and on_ice() == q:
			ice_goes()


# ---------------------------------------------------------------- falling apart
func crumble() -> void:
	_stop_act()
	goal = Vector3.INF
	mood = "own"
	downed = true
	open_t = 0.0
	everywhere("_crumble")


func _crumble() -> void:
	for h in _hits:
		h["off"] = true
		(h["cs"] as CollisionShape3D).set_deferred("disabled", true)
	var c := global_position
	var i := 0
	for h in _hits:
		if h["part"] == "Crystal":
			continue
		var t: Transform3D = (h["node"] as Node3D).global_transform
		for k in 2 + (1 if float(h["r"]) > 1.9 else 0):
			var r := float(h["r"]) * randf_range(0.62, 0.92)
			var n := rock_node(r, Color(0.45, 0.45, 0.48).lightened(randf_range(-0.05, 0.12)))
			game.add_child(n)
			var from := t.origin + t.basis.y.normalized() * float(h["h"]) * randf_range(-1, 1) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)) * r
			n.global_position = from
			n.rotation = Vector3(randf(), randf(), randf()) * TAU
			var a := TAU * i / 13.0 + randf()
			var d := sqrt(randf()) * 4.4
			var home := c + Vector3(cos(a) * d, 0, sin(a) * d)
			home.y = game.level.ground_at(home.x, home.z) + r * 0.62 + maxf(0.0, 2.6 - d) * randf_range(0.0, 0.8)
			_bits.append({"node": n, "from": from, "home": home, "wait": randf_range(0.0, 0.7), "t": 0.0, "secs": 0.55 + 0.05 * (from.y - home.y), "spin": Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), "r": r, "down": false})
			i += 1
	heart = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.62
	s.height = 1.5
	s.radial_segments = 6
	s.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.45, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.15, 0.55, 1.0)
	m.emission_energy_multiplier = 3.0
	s.material = m
	heart.mesh = s
	game.add_child(heart)
	heart.global_position = c + look() * 2.6 + Vector3(0, 2.1, 0)
	heart.rotation = Vector3(0.5, 0.3, 0.9)
	var l := OmniLight3D.new()
	l.light_color = Color(0.3, 0.6, 1.0)
	l.omni_range = 7.0
	l.light_energy = 2.0
	heart.add_child(l)
	model.visible = false
	_bits_t = 0.0
	game.big_sound("monster_death", c + Vector3(0, 6, 0), 3.0)
	game.big_sound("rock_smash", c, 6.0, 0.7)
	game.shake(c, 12.0)


func dim(k: float) -> void:
	if is_instance_valid(heart):
		var m := (heart.mesh as SphereMesh).material as StandardMaterial3D
		m.emission_energy_multiplier = 3.0 * k
		m.albedo_color = Color(0.16, 0.19, 0.24).lerp(Color(0.1, 0.45, 1.0), k)
		(heart.get_child(0) as OmniLight3D).light_energy = 2.0 * k


## The rocks roll back to where they belong, and he stands up again.
func gather(then: Callable) -> void:
	_together = then
	everywhere("_gather_look")
	rumble(2.2, 5.0)


func _gather_look() -> void:
	_goes_on = true
	_bits_t = 0.0
	for b in _bits:
		b["back"] = true
		b["wait"] = randf_range(0.0, 0.9)
		b["t"] = 0.0
		b["secs"] = 1.0


func _bits_fly(dt: float) -> void:
	if _bits.is_empty():
		return
	_bits_t += dt
	var all := true
	for b in _bits:
		var n: Node3D = b["node"]
		b["wait"] = float(b["wait"]) - dt
		if float(b["wait"]) > 0.0:
			all = false
			continue
		if bool(b["down"]) and not b.has("back"):
			continue
		all = false
		b["t"] = float(b["t"]) + dt / float(b["secs"])
		var k := minf(1.0, float(b["t"]))
		var a: Vector3 = b["from"]
		var h: Vector3 = b["home"]
		if b.has("back"):
			var e := k * k * (3.0 - 2.0 * k)
			n.global_position = h.lerp(a, e) + Vector3(0, sin(PI * e) * 1.0, 0)
			n.rotation += (b["spin"] as Vector3) * dt * 0.5
			continue
		n.global_position = Vector3(lerpf(a.x, h.x, k), lerpf(a.y, h.y, k * k), lerpf(a.z, h.z, k))
		n.rotation += (b["spin"] as Vector3) * dt * (1.0 - k)
		if k >= 1.0:
			b["down"] = true
			_here("break/rock", h, 0.0, randf_range(0.5, 0.8))
			if game.fx and randf() < 0.6:
				_dust(h, float(b["r"]) * 1.3, 4, Color(0.92, 0.94, 0.98, 0.5))
	if _goes_on and _bits_t > 2.0:
		_goes_on = false
		var then := _together
		_together = Callable()
		for b in _bits:
			(b["node"] as Node).queue_free()
		_bits = []
		if is_instance_valid(heart):
			heart.queue_free()
		heart = null
		model.visible = true
		for h in _hits:
			h["off"] = false
			(h["cs"] as CollisionShape3D).set_deferred("disabled", false)
		if not only_seen():
			downed = false
			then.call()


func again(calm := 6.0) -> void:
	if not _bits.is_empty():              # he's a heap of rocks just now: that goes on
		return
	super.again(calm)
	ask("stuck", 0.0)
	if in_pond != null:
		global_position = ways.near(in_pond.global_position + Vector3(float(in_pond.r) + 4.0, 0, 0))
		in_pond = null
	_hop = {}
	_sink = 0.0


func state_line() -> String:
	return " %s%s" % ["ice " if on_ice() else "", "in it" if in_pond else ""]
