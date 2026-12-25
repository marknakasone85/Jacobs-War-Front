extends "res://scripts/line/place_base.gd"
## Level 8, "The Big Dig": a copper mine four hundred metres deep in the Atacama desert, at sunset, built from design/bigdig.json.
## What's general is in place_base.gd; its own:
##   place_bigdig_ground.gd   the terraces, the haul road's ramps, banks and loose rock   place_bigdig_look.gd   how rock and dust look
##   place_bigdig_far.gd      the pit below and beyond, the desert, the dust in the air    light_bigdig.gd        sun and sky
##   place_bigdig_house.gd    the miners' houses; _crusher and _office build those two on it
##   place_bigdig_props.gd    track, belts, lift, stairs, trucks, heaps, edges             place_bigdig_steel.gd  stairs and railings
##   place_bigdig_digger.gd   the great digger
##
##   lift(down)               the lift's cage goes down from the top, or comes up. (Until then it waits at the bottom.)
##   fell("crusher0".."2")    a motor burns out; when all three have, the belts stand still
##   fell("store0")           the explosives store is gone: black stumps of walls
##   fell("digger0" / "1")    a foot buckles, the digger leans; when both have, it topples
##   topple()                 it goes over, slowly, half over the edge, and stays there. (Again: nothing happens.)
##   props: digger, cage, motors, store
## After changing its shape in code raise nav_version() and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=bigdig --bake
## The walking map file has two maps in it: with the digger standing, and ("after") lying there.

const OwnGround := preload("res://scripts/line/place_bigdig_ground.gd")
const OwnProps := preload("res://scripts/line/place_bigdig_props.gd")
const Stone := preload("res://scripts/line/place_bigdig_look.gd")
const Far := preload("res://scripts/line/place_bigdig_far.gd")
const Digger := preload("res://scripts/line/place_bigdig_digger.gd")
const MAKES := {"mine": preload("res://scripts/line/place_bigdig_house.gd"), "crusher": preload("res://scripts/line/place_bigdig_crusher.gd"), "office": preload("res://scripts/line/place_bigdig_office.gd")}

const LEAN := 0.045                     # radians, with one foot gone
const OVER := 1.655                     # lying on its side

var _far := Far.new()
var _far_job := -1
var _for_nav := false
var _lying := false                     # work out the walking map with the digger on its side
var _after: NavigationMesh = null
var _dig: Digger
var _dig_node: Node3D
var _dig_wheel: Node3D
var _dig_feet := [true, true]
var _toppled := false
var _cage: Node3D
var _cage_tween: Tween
var _belts_run := 1.0                   # how fast the belts go
var _belt_s := 0.0
var _wheel_v := 0.35
var _motors: Array = []


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func build(p: Dictionary, q: int) -> void:
	var w: Array = p.get("wind", [0.8, 0.6, 0.4])                      # (weather.gd only tells town_kit.gd's own material)
	var to := Vector2(w[0], w[1]).normalized()
	Stone.solid().set_shader_parameter("breeze", Vector3(to.x, to.y, float(w[2])))
	super.build(p, q)


func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var make_ := str((_houses[k] as House).cfg.get("make", "mine"))
		var own: House = (MAKES[make_] as GDScript).new()
		own.setup(_g, lines[k][0], k, false)
		_houses[k] = own
		for e: Dictionary in plan["motors"]:                          # nothing else stands where the motors go
			if e["in"] == own.nm:
				own.keep[int(e["floor"])].append(Rect2(float(e["u"]) - 1.7, float(e["v"]) - 2.6, 3.4, 5.2))
	if DisplayServer.get_name() != "headless":
		_far_job = WorkerThreadPool.add_task(_far.make.bind(_g), true, "the far side of the pit")


## Railings and high windows inside houses stop people like the ones outside do.
func _commit() -> void:
	for h: House in _houses:
		_out.walls.append_array(h.get("edges_out"))
	super._commit()


func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	return super._add_mesh(parent, nm, geo, Stone.solid() if mat == Kit.material() else mat, far, shadow)


func _own_nodes() -> void:
	var out := _out as OwnProps
	for l: Array in out.labels:
		_sign(self, l)
		(get_child(-1) as Label3D).modulate = l[4]
	for h: House in _houses:                                        # their lit rooms are seen from across the pit
		if h.nm in ["Crusher", "Pit Office"]:
			for nm: String in ["Inside", "Glass"]:
				var mi := (_nodes[h.id] as Node3D).get_node_or_null(nm) as MeshInstance3D
				if mi:
					mi.visibility_range_end = [90.0, 150.0, 190.0][quality]
	var b := MeshInstance3D.new()
	b.name = "Belts"
	b.mesh = out.belt.mesh(Stone.belt())
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	_make_digger(out.digger)
	_make_cage()
	_make_motors()
	_make_ruin()
	if _far_job >= 0:
		WorkerThreadPool.wait_for_task_completion(_far_job)
		var n := Node3D.new()
		n.name = "Far"
		add_child(n)
		for e: Array in [["Pit", _far.pit], ["Desert", _far.desert]]:
			var mi := _add_mesh(n, e[0], e[1], Kit.material(), 0.0, false)
			mi.extra_cull_margin = 10.0
			(e[1] as Kit.Geo).wipe()
		var water := StandardMaterial3D.new()
		water.albedo_color = Color(0.05, 0.46, 0.44)
		water.roughness = 0.12
		water.metallic_specular = 0.7
		water.emission_enabled = true
		water.emission = Color(0.03, 0.24, 0.23)
		var lake := MeshInstance3D.new()
		lake.name = "Lake"
		lake.mesh = _far.lake.mesh(water)
		lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(lake)
		add_child(Far.sheets(_g, quality))


func _mesh(parent: Node3D, nm: String, geo: Kit.Geo, far: float = 0.0) -> MeshInstance3D:
	var mi := _add_mesh(parent, nm, geo, Kit.material(), far)
	if not keep_shapes:
		geo.wipe()
	return mi


func _barriers(list: Array, parent: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = "Rails"
	b.collision_layer = BARRIER
	b.collision_mask = 0
	b.set_meta("surface", "none")
	for w: Array in list:
		var ow := b.create_shape_owner(b)
		b.shape_owner_set_transform(ow, Transform3D(Basis(Vector3.UP, w[2]), w[0]))
		b.shape_owner_add_shape(ow, Kit.box_shape(w[1]))
	parent.add_child(b)
	return b


func _process(dt: float) -> void:
	super._process(dt)
	if _belts_run > 0.0:
		_belt_s = fposmod(_belt_s + _belts_run * 1.9 * dt, 4600.0)
		Stone.belt().set_shader_parameter("run", _belt_s)
	if _dig_wheel and _wheel_v > 0.0:
		_dig_wheel.rotate_x(_wheel_v * dt)
		if not (_dig_feet[0] and _dig_feet[1]):
			_wheel_v = maxf(0.0, _wheel_v - dt * 0.09)
	for m: Dictionary in _motors:
		if float(m["v"]) > 0.0:
			(m["wheel"] as Node3D).rotate_z(float(m["v"]) * dt)
			if not m["on"]:
				m["v"] = maxf(0.0, float(m["v"]) - dt * 3.0)


# ================================================================ the lift
func _make_cage() -> void:
	var e: Dictionary = plan["lift"]
	_cage = OwnProps.cage_node(e["w"], e["d"])
	_cage.name = "Cage"
	add_child(_cage)
	_cage.position = _g.W(float(e["x"]) + float(e["w"]) * 0.5, float(e["y"]) + float(e["d"]) * 0.5, float(e["low"]))
	props["cage"] = _cage


func lift(down: bool) -> void:
	var e: Dictionary = plan["lift"]
	if _cage_tween:
		_cage_tween.kill()
	if down:
		_cage.position.y = float(e["high"])
	var to := float(e["low"]) if down else float(e["high"])
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_cage.position.y = to
		return
	_cage_tween = create_tween()
	_cage_tween.tween_property(_cage, "position:y", to, absf(_cage.position.y - to) / 2.6 + 0.6).set_trans(Tween.TRANS_SINE)


# ================================================================ the crusher's motors
func _make_motors() -> void:
	props["motors"] = []
	for k in (plan["motors"] as Array).size():
		var e: Dictionary = plan["motors"][k]
		var h := house(e["in"])
		var n := Node3D.new()
		n.name = "Motor%d" % k
		add_child(n)
		n.position = h.P(e["u"], e["v"], float(e["floor"]) * h.fh)
		n.rotation.y = deg_to_rad(float(e.get("turn", 0.0)))
		var geos := _motor_geo(k)
		_mesh(n, "Mesh", geos[0])
		var wr := _mesh(n, "Wreck", geos[2])
		wr.visible = false
		var w := Node3D.new()
		w.name = "Wheel"
		w.position = Vector3(0, 1.05, 1.35)
		n.add_child(w)
		_mesh(w, "Mesh", geos[1])
		var s := Kit.Sol.new()
		s.cbox(Vector3(0, 0.85, 0), Vector3(1.6, 1.7, 3.0), 0.0, "metal")
		Kit.bodies(s, n, 1, {})
		_motors.append({"node": n, "wheel": w, "v": 9.0 - k, "on": true})
		props["motors"].append(n)


static func _motor_geo(k: int) -> Array:                             # its shaft runs along z; the flywheel is at +z
	var m := Kit.Geo.new()
	m.day = Vector2(0.62, 0.55)
	var body := Color(0.10, 0.30, 0.34, 7 / 255.0)
	var iron := Color(0.25, 0.24, 0.23, 7 / 255.0)
	var gold := Color(0.74, 0.44, 0.05, 7 / 255.0)
	m.box(-0.8, 0.0, -1.5, 0.8, 0.28, 1.5, Color(0.50, 0.44, 0.37, 5 / 255.0), 1)
	m.box(-0.6, 0.28, -1.2, 0.6, 0.5, 0.8, iron, 1)
	m.tube(Vector3(0, 1.05, -1.2), Vector3(0, 1.05, 0.75), 0.66, 0.66, 24, body, false, false)
	m.tube(Vector3(0, 1.05, -1.42), Vector3(0, 1.05, -1.2), 0.42, 0.68, 24, iron, true, false)
	m.tube(Vector3(0, 1.05, 0.75), Vector3(0, 1.05, 0.95), 0.68, 0.34, 24, iron, false, true)
	for q in 18:                                                     # cooling fins
		var a := TAU * q / 18.0
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), a), Vector3(0, 1.05, -0.22) + Vector3(-sin(a), cos(a), 0) * 0.71), Vector3(0.035, 0.12, 1.8), body, 0)
	m.box(-0.28, 1.66, -0.6, 0.28, 2.02, 0.2, gold)
	m.box(-0.20, 1.74, -0.61, 0.20, 1.94, -0.60, Color(0.2, 0.8, 0.3, 13 / 255.0))
	m.tube(Vector3(0, 1.05, 0.95), Vector3(0, 1.05, 1.6), 0.10, 0.10, 10, iron, false, true)
	for q in 3:
		m.tube(Vector3(-0.2 + q * 0.2, 2.0, -0.2), Vector3(-0.2 + q * 0.2, 3.4, -0.2), 0.04, 0.04, 6, Color(0.05, 0.05, 0.05, 16 / 255.0), false, false)
	var w := Kit.Geo.new()
	w.day = Vector2(0.62, 0.55)
	w.tube(Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.98, 0.98, 28, gold, false, false)
	w.tube(Vector3(0, 0, 0.12), Vector3(0, 0, -0.12), 0.80, 0.80, 28, gold, false, false)
	for f: float in [-0.12, 0.12]:
		for q in 28:
			var a0 := TAU * q / 28.0
			var a1 := TAU * (q + 1) / 28.0
			w.face(Vector3(cos(a0), sin(a0), 0) * 0.80 + Vector3(0, 0, f), Vector3(cos(a1), sin(a1), 0) * 0.80 + Vector3(0, 0, f), Vector3(cos(a1), sin(a1), 0) * 0.98 + Vector3(0, 0, f), Vector3(cos(a0), sin(a0), 0) * 0.98 + Vector3(0, 0, f), gold, Vector3(0, 0, f))
	for q in 3:
		w.obox(Transform3D(Basis(Vector3(0, 0, 1), TAU * q / 6.0), Vector3.ZERO), Vector3(1.66, 0.13, 0.10), iron, 0)
	w.tube(Vector3(0, 0, -0.16), Vector3(0, 0, 0.18), 0.2, 0.2, 14, iron, true, true)
	var b := Kit.Geo.new()                                           # burnt out
	b.day = Vector2(0.55, 0.20)
	var soot := Color(0.055, 0.048, 0.045, 7 / 255.0)
	b.box(-0.8, 0.0, -1.5, 0.8, 0.28, 1.5, Color(0.16, 0.13, 0.11, 5 / 255.0), 1)
	b.tube(Vector3(-0.08, 0.92, -1.2), Vector3(0.1, 1.02, 0.1), 0.62, 0.70, 18, soot, true, false)
	b.tube(Vector3(0.1, 1.02, 0.1), Vector3(0.18, 0.96, 0.7), 0.52, 0.66, 18, soot, false, true)
	var r := RandomNumberGenerator.new()
	r.seed = 40 + k
	for q in 9:
		var a := r.randf() * TAU
		b.obox(Transform3D(Basis(Vector3(r.randf(), r.randf(), 1).normalized(), a), Vector3(cos(a) * 0.62, 1.05 + sin(a) * 0.62, r.randf_range(-0.9, 0.6))), Vector3(0.05, 0.5, 0.28), soot, 0)
	for q in 6:
		b.obox(Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(r.randf_range(-0.9, 0.9), 0.05, r.randf_range(-1.7, 1.7))), Vector3(0.3, 0.08, 0.2), soot, 1)
	return [m, w, b]


# ================================================================ what the mission blows up
func fell(id: String) -> void:
	if id.begins_with("crusher"):
		var k := int(id.trim_prefix("crusher"))
		if k >= _motors.size() or not _motors[k]["on"]:
			return
		_motors[k]["on"] = false
		(_motors[k]["node"].get_node("Mesh") as Node3D).visible = false
		(_motors[k]["node"].get_node("Wreck") as Node3D).visible = true
		if not _motors.any(func(m: Dictionary) -> bool: return m["on"]):
			if is_inside_tree():
				create_tween().tween_property(self, "_belts_run", 0.0, 4.0)
			else:
				_belts_run = 0.0
	elif id == "store0":
		_blow_store()
	elif id.begins_with("digger"):
		var k := int(id.trim_prefix("digger"))
		if k > 1 or not _dig_feet[k]:
			return
		_dig_feet[k] = false
		if _dig_feet[0] or _dig_feet[1]:
			_buckle(k)
		else:
			topple.call_deferred()


# ---- the explosives store
var _ruin: Node3D

func _make_ruin() -> void:                                           # what will be left of it, made now so the bang doesn't stutter
	var h := house("Explosives Store")
	if h == null:
		return
	var m := Kit.Geo.new()
	var s := Kit.Sol.new()
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var soot := Kit.C(Kit.CONCRETE, 0.13, 0.11, 0.10)
	var raw := Kit.C(Kit.RUBBLE, 0.34, 0.29, 0.25)
	var y0 := h.z0
	m.quad(h.P(0, h.d, 0.02), h.P(h.w, h.d, 0.02), h.P(h.w, 0, 0.02), h.P(0, 0, 0.02), Vector3.UP, Kit.C(Kit.CONCRETE, 0.10, 0.085, 0.08))
	s.box(h.o.x, y0 - 1.0, h.o.z - h.d, h.o.x + h.w, y0, h.o.z, "concrete")
	for side: String in ["S", "N", "W", "E"]:
		var f := h._frame(side)
		var ln := h.w if side in ["S", "N"] else h.d
		var a := 0.0
		while a < ln - 0.05:
			var b := minf(a + r.randf_range(0.5, 1.1), ln)
			var open := false
			for e: Dictionary in h.openings[0]:
				if e["side"] == side and e["kind"] in ["door", "wide", "gate"] and b > float(e["at"]) - float(e["w"]) * 0.5 and a < float(e["at"]) + float(e["w"]) * 0.5:
					open = true
			if not open:
				var tall := r.randf_range(0.5, 1.7)
				House.fbox(m, f, a, b, 0.0, tall, 0.0, 0.3, soot, 1)
				House.fbox(m, f, a + 0.05, b - 0.05, tall, tall + r.randf_range(0.05, 0.3), 0.04, 0.24, raw, 1)
				var p := House.fp(f, a, 0.0, 0.0)
				var q := House.fp(f, b, tall, 0.3)
				s.box(minf(p.x, q.x), p.y, minf(p.z, q.z), maxf(p.x, q.x), q.y, maxf(p.z, q.z), "concrete")
			a = b
	for q in 60:                                                     # rubble: flat enough to run over
		var u := r.randf_range(-3.0, h.w + 3.0)
		var v := r.randf_range(-3.0, h.d + 3.0)
		var z := r.randf_range(0.15, 0.55)
		m.obox(Transform3D(Basis(Vector3(r.randf(), 1, r.randf()).normalized(), r.randf() * TAU), h.P(u, v, 0.02)), Vector3(z, z * 0.4, z * 0.8), soot if q % 3 else raw, 1)
	for q in 5:                                                      # roof beams
		var a := h.P(r.randf_range(1.0, h.w - 1.0), r.randf_range(1.0, h.d - 1.0), 0.10)
		var t := r.randf() * TAU
		m.obox(Transform3D(Basis(Vector3.UP, t), a), Vector3(0.16, 0.14, r.randf_range(2.0, 4.0)), Kit.C(Kit.WOOD, 0.05, 0.04, 0.035), 0)
	_ruin = Node3D.new()
	_ruin.name = "Ruin"
	add_child(_ruin)
	_mesh(_ruin, "Mesh", m)
	_ruin.visible = false
	Kit.bodies(s, _ruin, 0, {})
	props["store"] = _nodes[h.id]


func _blow_store() -> void:
	var h := house("Explosives Store")
	if h == null or _ruin == null or _ruin.visible:
		return
	for pd: Dictionary in h.panels:
		pd["broken"] = true
	for pn: Dictionary in h.panes:
		pn["broken"] = true
	_glass_bodies.erase(h.id)
	_broken_bodies.erase(h.id)                                       # (somebody may have blown a hole in it before)
	_todo = _todo.filter(func(e: Array) -> bool: return e[0] != h)
	for n in (_nodes[h.id] as Node3D).get_children():
		n.queue_free()
	_ruin.visible = true
	for b in _ruin.get_children():
		if b is StaticBody3D:
			(b as StaticBody3D).collision_layer = 1
	_cloud(h.P(h.w * 0.5, h.d * 0.5, 3.0), 16.0, 0.75)


# ---- the great digger
func _make_digger(d: Digger) -> void:
	_dig = d
	_dig_node = Node3D.new()
	_dig_node.name = "Digger"
	add_child(_dig_node)
	_mesh(_dig_node, "Mesh", d.geo)
	Kit.bodies(d.sol, _dig_node, 1, {})
	_barriers(d.walls, _dig_node)
	_dig_wheel = Node3D.new()
	_dig_wheel.name = "Wheel"
	_dig_node.add_child(_dig_wheel)
	_dig_wheel.position = d.hub
	_mesh(_dig_wheel, "Mesh", d.wheel)
	var s := Kit.Sol.new()
	for e: Vector2 in [Vector2(9.6, 5.2), Vector2(5.2, 9.6), Vector2(7.6, 7.6)]:      # (round: three boxes)
		s.cbox(Vector3.ZERO, Vector3(2.2, e.x, e.y), 0.0, "metal")
	var still := Node3D.new()
	still.name = "WheelSolid"
	still.position = d.hub
	_dig_node.add_child(still)
	Kit.bodies(s, still, 1, {})
	props["digger"] = _dig_node


## Rolled by `angle` round the outer edge of its west (or east) crawler. More than 0 = over to the west.
func _dig_pose(angle: float) -> Transform3D:
	var pivot := _dig.o + Vector3(-6.8 if angle >= 0.0 else 6.8, 0, 0)
	return Transform3D(Basis(), pivot) * Transform3D(Basis(Vector3(0, 0, 1), angle), Vector3.ZERO) * Transform3D(Basis(), -pivot)


var _dig_angle := 0.0

func _dig_turn(a: float) -> void:
	_dig_angle = a
	_dig_node.transform = _dig_pose(a)


func _buckle(k: int) -> void:
	var to := -LEAN if k == 0 else LEAN
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_dig_turn(to)
		return
	var tw := create_tween()
	tw.tween_method(_dig_turn, 0.0, to * 1.25, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(_dig_turn, to * 1.25, to, 0.35)
	_cloud(_dig.feet[k], 7.0, 0.6)


func topple() -> void:
	if _toppled:
		return
	_toppled = true
	_dig_feet = [false, false]
	for b in _dig_node.find_children("*", "StaticBody3D", true, false):
		if (b as Node).name == "Rails":
			b.queue_free()
		else:
			(b as StaticBody3D).collision_layer = 0
	_clear_the_way()
	if _after:
		NavigationServer3D.region_set_navigation_mesh(_region, _after)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		_dig_turn(OVER)
		_landed()
		return
	var tw := create_tween()
	tw.tween_method(_dig_turn, _dig_angle, 0.10, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_dig_turn, 0.10, OVER + 0.02, 3.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_landed)
	tw.tween_method(_dig_turn, OVER + 0.02, OVER - 0.05, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(_dig_turn, OVER - 0.05, OVER, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _landed() -> void:
	_clear_the_way()
	for b in _dig_node.find_children("*", "StaticBody3D", true, false):
		if not b.is_queued_for_deletion():
			(b as StaticBody3D).collision_layer = 1
	for q in 7:
		_cloud(_dig.L(-14.0 + (q % 2) * -8.0, -18.0 + q * 7.0, 3.0), 13.0, 0.8)


## Nobody is under it, or on it, when it comes down: whoever is stands beside it a moment later.
func _clear_the_way() -> void:
	var up := get_parent()
	var all: Variant = up.get("fighters") if up else null
	if not all is Array:
		return
	var n := 0
	for u: Variant in all:
		if not is_instance_valid(u) or not u is Node3D:
			continue
		var p := _dig.o - (u as Node3D).global_position
		if p.x > -9.5 and p.x < 36.0 and p.z > -32.0 and p.z < 36.0 and p.y < 2.0:
			var to := near(_dig.L(17.0 + (n % 3) * 1.6, -2.0 + (n / 3) * 1.6, 0.0))
			(u as Node3D).global_position = to + Vector3(0, 0.15, 0)
			if "velocity" in u:
				u.velocity = Vector3.ZERO
			n += 1


## A cloud of dust that rolls out and settles.
func _cloud(p: Vector3, size: float, thick: float) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	for q in 3:
		var m := Far.sheet(p + Vector3(_rng.randf_range(-0.3, 0.3), 0.1 + q * 0.12, _rng.randf_range(-0.3, 0.3)) * size, Vector2(size, size * 0.7) * 0.5, thick, _cloud_mat())
		add_child(m)
		var tw := create_tween()
		tw.set_parallel()
		tw.tween_property(m, "scale", Vector3(size * (2.4 + q * 0.5), size * (1.3 + q * 0.3), 1.0), 7.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "transparency", 1.0, 5.5).set_delay(2.5)
		tw.chain().tween_callback(m.queue_free)


func _cloud_mat() -> ShaderMaterial:
	return Stone.dust()


# ================================================================ the walking map
func _all_solids() -> Array:
	var out := super._all_solids()
	if not _lying:
		out.append((_out as OwnProps).digger.sol)
	if _for_nav:
		out[0] = (_g as OwnGround).nav
	return out


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var e: Dictionary = plan["lift"]
	src.add_faces(OwnProps.cage_solid(e["w"], e["d"]).nav_faces(), Transform3D(Basis(), _g.W(float(e["x"]) + float(e["w"]) * 0.5, float(e["y"]) + float(e["d"]) * 0.5, float(e["low"]))))
	for m: Dictionary in _motors:
		var s := Kit.Sol.new()
		s.cbox(Vector3(0, 0.85, 0), Vector3(1.6, 1.7, 3.0), 0.0, "metal")
		src.add_faces(s.nav_faces(), (m["node"] as Node3D).transform)
	var ends := Kit.Sol.new()
	(_g as OwnGround).gap_posts(ends)
	src.add_faces(ends.nav_faces(), Transform3D.IDENTITY)
	var d: Digger = (_out as OwnProps).digger
	if _lying:
		src.add_faces(_both_ways(d.sol.nav_faces()), _dig_pose(OVER))
		return
	var r := Kit.Sol.new()
	for w: Array in d.walls:
		r.cbox(w[0], w[1], w[2], "metal")
	r.cbox(d.hub, Vector3(2.2, 9.6, 7.0), 0.0, "metal")
	src.add_faces(r.nav_faces(), Transform3D.IDENTITY)


## Lying on its side, what was a wall is a floor.
static func _both_ways(f: PackedVector3Array) -> PackedVector3Array:
	var out := f.duplicate()
	for k in range(0, f.size(), 3):
		out.append_array(PackedVector3Array([f[k], f[k + 2], f[k + 1]]))
	return out


func _bake() -> NavigationMesh:
	_for_nav = true
	var nm := super._bake()
	_lying = true
	_after = super._bake()
	_lying = false
	_for_nav = false
	nm.set_meta("after", _after)
	return nm


func _navigation() -> void:
	super._navigation()
	if _after == null:
		for f: String in [nav_file(), _nav_user()]:
			if ResourceLoader.exists(f):
				var nm := ResourceLoader.load(f) as NavigationMesh
				if nm and nm.get_meta("key", "") == _nav_key():
					_after = nm.get_meta("after", null)
					return


# ================================================================ names, spots, the map
func _own_spots() -> void:
	spots["rails"] = (plan["rails"] as Array).map(func(e: Array) -> Vector3: return _g.W(e[0], e[1], e[2]))
	spots["digger"] = (_out as OwnProps).digger.feet.duplicate()


func _fill_grounds() -> void:
	for z: Array in plan["zones"]:
		var h := _g.ground(float(z[1]) + float(z[3]) * 0.5, float(z[2]) + float(z[4]) * 0.5)
		_place(z[0], str(z[5]) if z.size() > 5 else "yard", z[1], z[2], float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), h - 0.5, h + 5.0)
	var g := _g as OwnGround
	for k in range(1, 6):
		_place(OwnGround.NAMES[k], "terrace", g.edge(k, 130.0), 4.0, g.edge(k - 1, 130.0), 256.0, float(g.levels[k]) - 0.5, float(g.levels[k]) + 5.0)
	for r: Dictionary in g.ramps:
		var y := (float(r["y0"]) + float(r["y1"])) * 0.5
		_place(r["name"], "street", g.ramp_edge(r, y), minf(r["y0"], r["y2"]), g.edge(int(r["k"]), y), maxf(r["y0"], r["y2"]), r["lo"], float(r["hi"]) + 3.0)


const MAP_LEVELS := [Color(0.150, 0.105, 0.085), Color(0.440, 0.330, 0.235), Color(0.390, 0.250, 0.165), Color(0.330, 0.190, 0.135), Color(0.275, 0.150, 0.145), Color(0.215, 0.140, 0.165), Color(0.060, 0.120, 0.130)]
const MAP_WALL := Color(0.105, 0.065, 0.055)
const MAP_ROAD := Color(0.560, 0.460, 0.340)

func map_shapes() -> Array:
	var g := _g as OwnGround
	var all := map_rect().grow(50.0)
	var y0 := maxf(all.position.y, -56.0)
	var y1 := minf(all.end.y, 316.0)
	var out := [{"kind": "poly", "pts": [[all.position.x, all.position.y], [all.end.x, all.position.y], [all.end.x, all.end.y], [all.position.x, all.end.y]], "color": MAP_LEVELS[0]}]
	var line := func(k: int, off: float) -> Array:
		var l := []
		for q in 63:
			var y := lerpf(y0, y1, q / 62.0)
			l.append([g.edge(k, y) + off, y])
		return l
	for k in 6:                                                      # each one over the one above it, from its edge to the west
		var pts: Array = line.call(k, 0.0)
		pts.append_array([[all.position.x, y1], [all.position.x, y0]])
		out.append({"kind": "poly", "pts": pts, "color": MAP_LEVELS[k + 1]})
		out.append({"kind": "line", "pts": line.call(k, -1.3), "w": 2.6, "color": MAP_WALL, "steps": false})
	for e: Array in plan["roads"]:
		out.append({"kind": "line", "pts": e[1], "w": float(e[0]) * 0.7, "color": MAP_ROAD.darkened(0.25), "steps": false})
	for r: Dictionary in g.ramps:
		var pts := []
		for q in 9:
			var y := lerpf(r["y0"], r["y2"], q / 8.0)
			pts.append([g.ramp_edge(r, y) + float(r["w"]) * 0.5 + 0.8, y])
		out.append({"kind": "line", "pts": pts, "w": float(r["w"]) - 1.0, "color": MAP_ROAD, "steps": true})
	out.append({"kind": "line", "pts": (plan["rails"] as Array).map(func(e: Array) -> Array: return [e[0], e[1]]), "w": 1.3, "color": Color(0.70, 0.62, 0.52), "steps": false})
	for e: Dictionary in plan["belts"]:
		out.append({"kind": "line", "pts": [[e["from"][0], e["from"][1]], [e["to"][0], e["to"][1]]], "w": 1.5, "color": Color(0.46, 0.40, 0.34), "steps": false})
	for e: Array in plan["heaps"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": (float(e[2]) + float(e[3])) * 0.42, "color": MAP_WALL.lightened(0.10)})
	var l: Dictionary = plan["lift"]
	out.append({"kind": "poly", "pts": [[l["x"], l["y"]], [float(l["x"]) + float(l["w"]), l["y"]], [float(l["x"]) + float(l["w"]), float(l["y"]) + float(l["d"])], [l["x"], float(l["y"]) + float(l["d"])]], "color": Color(0.66, 0.44, 0.12)})
	var d: Array = plan["digger"]
	for e: Array in [[[0, -17], [0, 24], 7.0], [[0, -30], [0, 33], 2.6]]:
		out.append({"kind": "line", "pts": [[float(d[0]) + float(e[0][0]), float(d[1]) + float(e[0][1])], [float(d[0]) + float(e[1][0]), float(d[1]) + float(e[1][1])]], "w": e[2], "color": Color(0.66, 0.40, 0.10), "steps": false})
	for h: House in _houses:
		out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	return out


func map_names() -> Array:
	var out := super.map_names()
	for e: Array in plan.get("map_words", []):                       # [text, x, y, metres it may take]
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
