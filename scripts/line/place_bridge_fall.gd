extends Node3D
## The bridge of level 10 as it stands, and as it falls (its shapes: place_bridge_span.gd).
##   setup(place, pieces)      every piece becomes a node with its own mesh and body
##   on_it(p)                  is somebody at `p` on the bridge, or on the walk under it?
##   fall()                    from west to east: the middle of every arch drops first and pulls down the pieces beside it, the
##                             pillars break off and lean over downstream, brown water goes up everywhere, a wave runs down the
##                             river. Trucks and wrecks go down with the piece they stand on. Then it's quiet, and the east gate,
##                             the last thing standing over there, leans ... waits ... and goes too. About six seconds.
##                             Whatever floats drifts down the river afterwards, soldiers on planks among it, very wet and quite well.
## Nobody of ours falls with it: whoever is still on the bridge is put on the bank first.

const Kit := preload("res://scripts/line/town_kit.gd")
const Span := preload("res://scripts/line/place_bridge_span.gd")
const BHouse := preload("res://scripts/line/place_bridge_house.gd")
const FIRST := 0.30                     # seconds until the first piece goes
const NEXT := 0.19                      # and from one to the next
const DOWN := 9.8
const LAST := 3.4                       # when the east gate begins to lean

var place: Node3D
var g
var game: Node = null
var _only_seen := false
var down := false                       # it has fallen (or is falling)
var _t := 0.0
var _pieces: Array = []                 # {node, kind, i, at, t0, off, vel, rot, spin, rest, lie, wet, gone}
var _bodies: Array = []
var _load: Array = []                   # what rides on a piece: {node, piece, xf, hp}
var _afloat: Array = []                 # {node, s, u, v, turn, phase, up, st}
var _way: Array = []                    # the river downstream of the bridge: [point, across]
var _water: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _men := false


func setup(pl: Node3D, pieces: Array, water: ShaderMaterial, quality: int) -> void:
	place = pl
	g = pl._g
	_water = water
	_rng.seed = 12
	var seen := DisplayServer.get_name() != "headless"
	for d: Dictionary in pieces:
		var n := Node3D.new()
		n.name = d["name"]
		add_child(n)
		var at: Vector3 = d["at"]
		n.position = at
		var geo: Kit.Geo = d["geo"]
		var vs := geo.v
		for k in vs.size():
			vs[k] -= at
		geo.v = vs
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = geo.mesh(Kit.material())
		n.add_child(mi)
		pl.stats["tris"] = int(pl.stats.get("tris", 0)) + geo.tris()
		pl.stats["meshes"] = int(pl.stats.get("meshes", 0)) + 1
		var sol := Kit.Sol.new()                                    # the same boxes round its own middle
		for s: String in (d["sol"] as Kit.Sol).boxes:
			for b: Array in d["sol"].boxes[s]:
				sol.cbox((b[0] as Vector3) - at, b[1], b[2], s)
		for s: String in (d["sol"] as Kit.Sol).hulls:
			for b: Array in d["sol"].hulls[s]:
				var pts := PackedVector3Array()
				for v: Vector3 in b[0]:
					pts.append(v - at)
				sol.hull(pts, s)
		var made: Dictionary = Kit.bodies(sol, n, 1, {})
		if d["kind"] in ["deck", "top"]:
			_bodies.append_array(made.values())
		if seen and quality > 0:
			for p: Vector3 in d["lamps"]:
				if d["kind"] == "deck" and quality < 2:
					continue
				var o := OmniLight3D.new()
				o.position = p - at
				o.light_color = Color(1.0, 0.60, 0.28)
				o.light_energy = 1.25
				o.omni_range = 7.5
				o.light_specular = 0.35
				o.shadow_enabled = false
				o.distance_fade_enabled = true
				o.distance_fade_begin = 46.0
				o.distance_fade_length = 14.0
				n.add_child(o)
				pl.stats["lamps"] = int(pl.stats.get("lamps", 0)) + 1
		_pieces.append({"node": n, "kind": d["kind"], "i": int(d["i"]), "at": at, "off": Vector3.ZERO, "vel": Vector3.ZERO, "rot": Basis.IDENTITY, "spin": Vector3.ZERO, "wet": false, "gone": false})
	set_physics_process(false)


func on_it(p: Vector3) -> bool:
	var q: Vector2 = place.to_plan(p)
	var s: Dictionary = place.plan["span"]
	return q.x > float(s["x0"]) and q.x < float(s["x1"]) and q.y > float(s["y0"]) - 2.7 and q.y < float(s["y1"]) + 2.7 and p.y > float(s["walk"]) - 0.6


# ================================================================ now
func fall() -> void:
	if down:
		return
	down = true
	_t = 0.0
	var up := get_parent().get_parent()
	game = up if up != null and "hulls" in up and "me" in up else null
	_only_seen = game != null and game.wire != null and not game.wire.host          # Wi-Fi, a friend's computer: who stands where, and what blows up, the host says
	if not _only_seen:
		_everybody_off()
	var ln: float = (float(place.plan["span"]["x1"]) - float(place.plan["span"]["x0"])) / Span.N
	for e: Dictionary in _pieces:
		var i: int = e["i"]
		match e["kind"]:
			"deck":
				var part := i % 3                                    # 0 = beside the pillar to the west, 1 = the middle, 2 = beside the one to the east
				e["t0"] = FIRST + i * NEXT + (0.0 if part == 1 else 0.20)
				var tilt := [-1.0, 0.0, 1.0][part] as float
				e["kick"] = Vector3(-tilt * 0.6, 1.9 if part == 1 else 0.8, _rng.randf_range(-0.4, 0.9))
				e["spin0"] = Vector3(_rng.randf_range(-0.25, 0.35), _rng.randf_range(-0.15, 0.15), tilt * _rng.randf_range(0.50, 0.75) if part != 1 else _rng.randf_range(-0.25, 0.25))
				e["lie"] = Basis(Vector3(0, 0, 1), tilt * _rng.randf_range(0.28, 0.52) + _rng.randf_range(-0.08, 0.08)) * Basis(Vector3(1, 0, 0), _rng.randf_range(-0.30, 0.42)) * Basis(Vector3.UP, _rng.randf_range(-0.16, 0.16))
				e["rest"] = Vector3(-tilt * ln * 0.12, -7.0 + _rng.randf_range(-1.6, 0.7), _rng.randf_range(0.6, 3.4))
			"top":
				e["t0"] = FIRST + (i * 3 + 3) * NEXT + 0.55
			"gate":
				e["t0"] = LAST if i == 1 else 1.0e9
			_:
				e["t0"] = 1.0e9
	_who_rides()
	for n: Node in find_children("*", "CPUParticles3D", true, false):
		n.queue_free()
	if _water:
		_water.set_shader_parameter("broken", 0.0)
	_find_way()
	set_physics_process(true)


## People of ours and the animal: never on it when it goes.
func _everybody_off() -> void:
	if game == null:
		return
	var list: Array = [game.me] + game.squad()
	var pet = game.mission.get("animal") if game.mission else null
	if pet is Node3D and is_instance_valid(pet):
		list.append(pet)
	var k := 0
	for u: Node3D in list:
		if u != null and is_instance_valid(u) and on_it(u.global_position):
			var west: bool = place.to_plan(u.global_position).x < 150.0
			var home: Vector3 = place.spots["west" if west else "east"]
			var ends: Array = place.spots["bridge_ends"]
			var to: Vector3 = (ends[0 if west else 1] as Vector3).lerp(home, 0.55) + Vector3(0, 0, (k % 5) * 1.6 - 3.2)
			u.global_position = place.near(to) + Vector3(0, 0.15, 0)
			if "velocity" in u:
				u.velocity = Vector3.ZERO
			k += 1


## Trucks, cars and wrecks stand on a piece: they go where it goes.
func _who_rides() -> void:
	if game == null:
		return
	for h in game.hulls:
		if not is_instance_valid(h) or not h is Node3D or not on_it((h as Node3D).global_position):
			continue
		var best: Dictionary = {}
		for e: Dictionary in _pieces:
			if e["kind"] == "deck" and (best.is_empty() or absf((e["at"] as Vector3).x - h.global_position.x) < absf((best["at"] as Vector3).x - h.global_position.x)):
				best = e
		var o := {"node": h, "piece": best, "xf": (best["node"] as Node3D).global_transform.affine_inverse() * (h as Node3D).global_transform, "sunk": false}
		if h.get("alive") == true:                                   # it blows up when it's down there, not before: the fire stays where it started
			h.hp = 1.0e7
			h.speed = 0.0
			h.set_physics_process(false)
		_load.append(o)


# ================================================================ every step
func _physics_process(dt: float) -> void:
	_t += dt
	var busy := false
	for e: Dictionary in _pieces:
		match e["kind"]:
			"deck": busy = _deck(e, dt) or busy
			"top": busy = _top(e) or busy
			"gate":
				if int(e["i"]) == 1:
					busy = _last(e) or busy
	for o: Dictionary in _load:
		_ride(o)
	if _water:
		var far := maxf(0.0, _t - 1.1) * 10.5
		_water.set_shader_parameter("surge", Vector2(far, 1.05 * smoothstep(1.1, 1.9, _t) * exp(-far / 42.0)))
		_water.set_shader_parameter("broken", smoothstep(0.6, 2.4, _t) * lerpf(1.0, 0.42, smoothstep(6.0, 22.0, _t)))
	if not _men and _t > 3.9:
		_men = true
		_flotsam()
	_drift(dt)
	if not busy and _afloat.is_empty() and _t > 14.0:
		set_physics_process(false)


func _deck(e: Dictionary, dt: float) -> bool:
	var n: Node3D = e["node"]
	var t: float = _t - float(e["t0"])
	if t < 0.0:                                                      # it shivers, and groans
		n.position = (e["at"] as Vector3) + Vector3(0, sin(_t * 61.0 + int(e["i"]) * 1.7) * 0.022 - 0.06 * smoothstep(-0.5, 0.0, t), 0)
		return true
	if not e["gone"]:
		e["gone"] = true
		e["vel"] = e["kick"]
		e["spin"] = e["spin0"]
		_let_go(n)
		_noise("break/wood", n.position, 9.0, _rng.randf_range(0.42, 0.62))
		_dust(n.position)
	var off: Vector3 = e["off"]
	var vel: Vector3 = e["vel"]
	var rest: Vector3 = e["rest"]
	if not e["wet"]:
		vel.y -= DOWN * dt
		off += vel * dt
		var sp: Vector3 = e["spin"]
		sp.z += signf(sp.z) * 0.9 * dt
		e["spin"] = sp
		e["rot"] = (Basis(sp.normalized(), sp.length() * dt) * (e["rot"] as Basis)).orthonormalized()
		if off.y < -5.6:                                             # its lowest beams are in the water
			e["wet"] = true
			_splash(Vector3(n.position.x, 0.0, n.position.z + _rng.randf_range(-2.0, 2.0)), 5.2 if int(e["i"]) % 3 == 1 else 3.8)
	else:                                                            # brown water takes hold of it
		vel *= exp(-3.2 * dt)
		vel += (rest - off) * Vector3(2.0, 3.4, 2.0) * dt
		off += vel * dt
		e["rot"] = (e["rot"] as Basis).slerp(e["lie"], 1.0 - exp(-1.5 * dt)).orthonormalized()
	e["off"] = off
	e["vel"] = vel
	n.transform = Transform3D(e["rot"], (e["at"] as Vector3) + off)
	return not e["wet"] or vel.length() > 0.02


## A pillar breaks off above the water and lies down in the river, downstream.
func _top(e: Dictionary) -> bool:
	var n: Node3D = e["node"]
	var u: float = (_t - float(e["t0"])) / 2.1
	if u < 0.0:
		return true
	if not e["gone"]:
		e["gone"] = true
		_let_go(n)
		_noise("break/rock", n.position, 8.0, 0.55)
		_dust(n.position)
	var k := minf(u, 1.0)
	var a := 1.62 * pow(k, 2.3)
	var z := 3.6 * k * k
	var y := -5.6 * smoothstep(0.42, 1.0, k)
	var lean := 0.16 * k * (1.0 if int(e["i"]) != 1 else -1.0)
	n.transform = Transform3D(Basis(Vector3(1, 0, 0), a) * Basis(Vector3(0, 0, 1), lean), (e["at"] as Vector3) + Vector3(0, y, z))
	if not e["wet"] and k > 0.72:
		e["wet"] = true
		_splash(Vector3(n.position.x, 0.0, n.position.z + 5.0), 6.5)
	return u < 1.0


## The last one standing. Everybody looks at it. It thinks about it.
func _last(e: Dictionary) -> bool:
	var n: Node3D = e["node"]
	var t: float = _t - float(e["t0"])
	if t < 0.0:
		return true
	if not e["gone"]:
		e["gone"] = true
		_noise("door/metal_open", n.position, 6.0, 0.42)
	var a := 0.13 * smoothstep(0.0, 0.7, t) - 0.035 * smoothstep(0.75, 1.15, t)
	var f := maxf(0.0, t - 1.35)
	a += 1.85 * minf(1.0, pow(f / 1.05, 2.4))
	var y := -9.4 * smoothstep(0.55, 1.35, f)
	n.transform = Transform3D(Basis(Vector3(0, 0, 1), a), (e["at"] as Vector3) + Vector3(-2.6 * smoothstep(0.2, 1.2, f), y, 0))
	if f > 0.02 and not e.has("said"):
		e["said"] = true
		_let_go(n)
		_noise("break/wood", n.position, 9.0, 0.5)
	if not e["wet"] and f > 0.95:
		e["wet"] = true
		_splash(Vector3(n.position.x - 4.5, 0.0, n.position.z), 4.4)
	return f < 1.4


func _let_go(n: Node3D) -> void:
	for c in n.get_children():
		if c is StaticBody3D:
			(c as StaticBody3D).collision_layer = 0


func _ride(o: Dictionary) -> void:
	var h = o["node"]
	if not is_instance_valid(h):
		return
	var e: Dictionary = o["piece"]
	var xf := (e["node"] as Node3D).global_transform * (o["xf"] as Transform3D)
	if e["wet"]:                                                     # heavier than wood: it sinks deeper
		o["deep"] = move_toward(float(o.get("deep", 0.0)), 1.3, get_physics_process_delta_time() * 0.8)
		xf.origin.y -= float(o["deep"])
	(h as Node3D).global_transform = xf
	if e["wet"] and not o["sunk"]:
		o["sunk"] = true
		if h.get("alive") == true and not _only_seen:
			h.hp = 1.0
			h.take_hit(1.0e9, h.global_position + Vector3.UP, game.me.uid if game.me else 0, h.global_position + Vector3.UP, "blast")
			h.global_transform = xf


# ================================================================ water, dust, noise
func _noise(what: String, p: Vector3, db: float, pitch: float) -> void:
	if game and game.bank:
		game.bank.play(what, p, db, pitch)


func _dust(p: Vector3) -> void:
	if game == null or game.fx == null:
		return
	for k in 7:
		game.fx._puff(p + Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(-0.6, 0.4), _rng.randf_range(-3.2, 3.2)), Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(-0.5, 1.6), _rng.randf_range(-1.6, 1.6)), Color(0.50, 0.42, 0.32, 0.55), 0.7, 3.0, _rng.randf_range(0.9, 1.7), 0.1, 1.4, 0.0, 1.0)
	for k in 9:
		game.fx._chunk(p + Vector3(_rng.randf_range(-2.4, 2.4), 0.2, _rng.randf_range(-3.2, 3.2)), Vector3(_rng.randf_range(-4, 4), _rng.randf_range(2, 9), _rng.randf_range(-4, 4)), Color(0.34, 0.23, 0.14), Vector3(0.12, 0.05, _rng.randf_range(0.4, 1.1)), 2.6, 0.0, 0.1, 7.0)


## A brown column of river goes up.
func _splash(p: Vector3, size: float) -> void:
	_noise("boom/cannon", p, 2.0, 0.55)
	_noise("step/mud", p, 22.0, 0.32)
	if game:
		game.shake(p, size * 1.6)
	if game == null or game.fx == null:
		return
	var k := sqrt(size)
	var brown := Color(0.47, 0.37, 0.26)
	var pale := Color(0.72, 0.66, 0.56, 0.62)
	for i in int(34 * k):
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf())
		var v := Vector3(cos(a) * r * 3.4, _rng.randf_range(7.0, 15.0) * (1.05 - r * 0.5), sin(a) * r * 3.4) * (0.55 + 0.22 * k)
		game.fx._drop(p + Vector3(cos(a), 0, sin(a)) * r * 1.6 * k, v, brown * _rng.randf_range(0.8, 1.25), 3.4, _rng.randf_range(0.08, 0.24) * k, 1.0, 0.25)
	for i in int(9 * k):
		var a := _rng.randf() * TAU
		game.fx._puff(p + Vector3(cos(a), 0.2, sin(a)) * _rng.randf_range(0.2, 1.5) * k, Vector3(cos(a) * 1.6, _rng.randf_range(4.0, 12.0), sin(a) * 1.6) * (0.6 + 0.2 * k), pale, 0.7 * k, _rng.randf_range(2.0, 3.2) * k, _rng.randf_range(1.8, 3.2), -1.6, 1.3, 0.0, 2.0)
	for i in 12:                                                     # and spray rolls out over the water
		var a := TAU * (i + _rng.randf() * 0.6) / 12.0
		game.fx._puff(p + Vector3(cos(a), 0.3, sin(a)) * 1.6 * k, Vector3(cos(a), 0.06, sin(a)) * _rng.randf_range(3.5, 7.5) * k * 0.7, pale, 1.1 * k, 3.4 * k, _rng.randf_range(2.0, 3.4), 0.1, 1.7, 0.0, 2.5)


# ================================================================ what floats away
func _find_way() -> void:
	_way = []
	var pts: PackedVector2Array = g.river["pts"]
	var y := (float(place.plan["span"]["y0"]) + float(place.plan["span"]["y1"])) * 0.5
	var on := false
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		if not on and a.y >= y and b.y <= y:
			a = a.lerp(b, (a.y - y) / maxf(a.y - b.y, 0.01))
			on = true
		elif not on:
			continue
		if a.y < -160.0:
			break
		var m := maxi(1, roundi(a.distance_to(b) / 4.0))
		for q in m:
			var c := a.lerp(b, float(q) / m)
			_way.append(g.W(c.x, c.y, 0.0))


func _at(s: float, u: float) -> Vector3:
	if _way.size() < 3:
		return Vector3.ZERO
	var k := clampi(int(s / 4.0), 0, _way.size() - 2)
	var a: Vector3 = _way[k]
	var b: Vector3 = _way[k + 1]
	var f := (b - a).normalized()
	return a.lerp(b, clampf(s / 4.0 - k, 0.0, 1.0)) + Vector3(-f.z, 0, f.x) * u


func _thing(geo: Kit.Geo, s: float, u: float, up: float, turn: float) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var mi := MeshInstance3D.new()
	mi.mesh = geo.mesh(Kit.material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var o := {"node": n, "s": s, "u": u, "v": _rng.randf_range(2.3, 3.3), "turn": turn, "yaw": _rng.randf() * TAU, "phase": _rng.randf() * TAU, "up": up, "born": _t, "man": null, "st": {}}
	_afloat.append(o)
	return o


func _flotsam() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for k in 15:                                                     # planks and beams
		var m := Kit.Geo.new()
		m.obox(Transform3D(Basis(), Vector3.ZERO), Vector3(_rng.randf_range(0.18, 0.34), 0.08, _rng.randf_range(1.4, 4.2)), Span.sh(Span.WORN, _rng.randf_range(0.7, 1.0)), 0)
		_thing(m, _rng.randf_range(2.0, 15.0), _rng.randf_range(-15.0, 15.0), 0.02, _rng.randf_range(-0.4, 0.4))
	for k in 5:                                                      # barrels (brown ones: nothing red that doesn't explode)
		var m := Kit.Geo.new()
		m.tube(Vector3(-0.46, 0, 0), Vector3.ZERO, 0.27, 0.33, 12, Kit.C(Kit.WOOD, 0.42, 0.31, 0.20), true, false)
		m.tube(Vector3.ZERO, Vector3(0.46, 0, 0), 0.33, 0.27, 12, Kit.C(Kit.WOOD, 0.42, 0.31, 0.20), false, true)
		_thing(m, _rng.randf_range(3.0, 12.0), _rng.randf_range(-13.0, 13.0), 0.05, _rng.randf_range(-0.9, 0.9))
	for k in 6:                                                      # paper lamps, still lit
		var m := Kit.Geo.new()
		BHouse._paper_lamp(m, Vector3(0, 0.36, 0), 0.0, 0.18, BHouse.PAPER[k % 4])
		_thing(m, _rng.randf_range(3.0, 14.0), _rng.randf_range(-12.0, 12.0), 0.06, _rng.randf_range(-0.5, 0.5))
	var um := Kit.Geo.new()                                          # and an umbrella, sailing along the right way up
	BHouse._umbrella(um, Vector3(0, 0.42, 0), 0.8, BHouse.DYES[0], false, Vector3(0.25, 1.0, 0.1))
	_thing(um, 6.0, 6.5, 0.05, 1.1)
	var Soldiers: GDScript = load("res://scripts/line/soldier_model.gd")
	for k in 5:
		var m := Kit.Geo.new()
		for q in 4:
			m.obox(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.04, 0.04)), Vector3(-0.42 + q * 0.28, 0, _rng.randf_range(-0.2, 0.2))), Vector3(0.26, 0.09, _rng.randf_range(1.7, 2.6)), Span.sh(Span.WORN, _rng.randf_range(0.7, 1.05)), 0)
		m.obox(Transform3D(Basis(), Vector3(0, -0.09, 0.3)), Vector3(1.2, 0.10, 0.14), Span.TEAK, 0)
		var o := _thing(m, 4.0 + k * 2.7, [-7.0, 3.5, 9.0, -2.5, 6.0][k], 0.03, [0.35, -0.5, 0.25, 0.6, -0.3][k])
		var man: Node3D = Soldiers.build("assault", 0, "scorn", k + 1)
		(o["node"] as Node3D).add_child(man)
		man.position = Vector3(0, 0.05, 0.1)
		o["man"] = man
		o["st"] = {"speed": 0.0, "aim": 0.0, "slung": true, "weapon": "rifle", "kneel": true, "crouch": 1.0, "wave": k in [1, 3]}


func _drift(dt: float) -> void:
	for o: Dictionary in _afloat.duplicate():
		var n: Node3D = o["node"]
		o["s"] = float(o["s"]) + float(o["v"]) * dt * smoothstep(0.0, 1.5, _t - float(o["born"]) + 0.3)
		if float(o["s"]) > 205.0:
			n.queue_free()
			_afloat.erase(o)
			continue
		o["yaw"] = float(o["yaw"]) + float(o["turn"]) * dt
		var ph: float = o["phase"]
		var p := _at(o["s"], float(o["u"]) + sin(_t * 0.23 + ph) * 1.6)
		var rise := smoothstep(0.0, 1.1, _t - float(o["born"]) - fmod(ph, 0.7))          # they bob up one after the other
		p.y = float(o["up"]) + sin(_t * 2.1 + ph) * 0.06 - 1.6 * (1.0 - rise)
		n.transform = Transform3D(Basis(Vector3.UP, o["yaw"]) * Basis(Vector3(1, 0, 0), sin(_t * 1.7 + ph) * 0.07) * Basis(Vector3(0, 0, 1), sin(_t * 1.3 + ph) * 0.09), p)
		if o["man"]:
			(load("res://scripts/line/soldier_model.gd") as GDScript).animate(o["man"], o["st"], dt)
