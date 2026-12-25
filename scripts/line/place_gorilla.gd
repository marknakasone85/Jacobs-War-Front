extends "res://scripts/line/place_base.gd"
## Level 5, "Gorilla Country": the Congo rainforest on a misty morning and the Marshal's fortress on its hill, built from
## design/gorilla.json. What's general is in place_base.gd; its own:
##   place_gorilla_ground.gd    the forest floor, the river, the brook, the hill          place_gorilla_look.gd   how it looks
##   place_gorilla_walls.gd     the three walls, and what weak places are made of        place_gorilla_plants.gd  what grows
##   place_gorilla_props.gd     firing steps, towers, trees, logs, jetty, camps          light_gorilla.gd         sun and mist
##   place_gorilla_house.gd     huts and stone houses, the Marshal's room; _tent, _treehouse
##
## WALLS THAT BREAK
##   weak: Array of {id, ring, name, pos, look, from, wide, broken, stage}      ring: 0 outer, 1 middle, 2 inner (as mission_gorilla.gd counts)
##       pos = the ground in front of it, outside, where a gorilla stands to push; look = into the wall; from = 12 m back, where
##       it can charge from in a straight line; wide = metres of wall that come down
##   crack(id, 1 or 2)      cracks, stones or logs hanging out (stage 0 = as at the start)
##   break_wall(id)         it falls inwards in pieces; a low heap to walk over; path() goes through it a moment later
##                          (signal wall_broke(where, which way) for dust and sound)
## GATES   open_gate("gate_outer" / "gate_middle" / "gate_inner"): they swing open, for trucks too. Until then the three walls
##         are shut: nobody gets from one ring to the next. They also open by themselves when a truck or a car drives up.
## THINGS  props: bunches [Node3D] (at spots.bananas, hidden: finds.gd hangs its own there), cupboard (open_cupboard(true)),
##         gates {id: Node3D}      shake("Tree House 1"): a tree house trembles (looks only)
## SPOTS   of its own: bananas (where a bunch hangs, 1.95 m up) + banana_feet (where you stand under it), chair + chair_look, cupboard (in front of it) + cupboard_in +
##         cupboard_look, lookouts [{id, pos, foot, tree}], machine_guns (one on each wall), weak
## The check opens everything first when asked with --open. After changing the shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=gorilla --bake

const OwnGround := preload("res://scripts/line/place_gorilla_ground.gd")
const OwnProps := preload("res://scripts/line/place_gorilla_props.gd")
const Walls := preload("res://scripts/line/place_gorilla_walls.gd")
const Plants := preload("res://scripts/line/place_gorilla_plants.gd")
const Forest := preload("res://scripts/line/place_gorilla_look.gd")
const MAKES := {
	"shed": preload("res://scripts/line/place_gorilla_house.gd"), "keep": preload("res://scripts/line/place_gorilla_house.gd"),
	"tent": preload("res://scripts/line/place_gorilla_tent.gd"), "lookout": preload("res://scripts/line/place_airfield_lookout.gd"),
	"treehouse": preload("res://scripts/line/place_gorilla_treehouse.gd"),
}
const PUSH := 1.5                          # a gorilla stands this far from the wall it pushes
const CHARGE := 12.0

var weak: Array = []
var garden: Plants
var _w := {}                               # id -> {xf, thick, make, seed, list, node, body}
var _tasks: Array = []
var _baking := false


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func _house_lines() -> Array:
	return (plan["buildings"] as Array).map(func(b: Array) -> Array: return [b, b.size() > 7 and b[7] is Dictionary and str(b[7].get("style", "")) == "keep"])


## One spot in the forest, one in each ring: the walls between them are shut at first.
func _home_spots() -> Array:
	return [place_of(plan["route"][0]), at(166, 120), at(190, 133), at(222, 108)]


func build(p: Dictionary, q: int) -> void:
	super.build(p, q)
	if "--open" in OS.get_cmdline_user_args():
		for e: Dictionary in weak:
			break_wall(e["id"])
		for e: Array in plan["gates"]:
			open_gate(e[0])
		NavigationServer3D.map_set_use_async_iterations(_map, false)
		NavigationServer3D.map_force_update(_map)
		NavigationServer3D.map_set_use_async_iterations(_map, true)


func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var h: House = _houses[k]
		var make_ := str(h.cfg.get("make", ""))
		if MAKES.has(make_):
			var own: House = (MAKES[make_] as GDScript).new()
			own.setup(_g, lines[k][0], k, lines[k][1])
			_houses[k] = own


# ================================================================ nodes
func _own_nodes() -> void:
	var land: Node3D = get_node("Land")
	var seen := DisplayServer.get_name() != "headless"
	var tiles: Dictionary = (_g as OwnGround).tiles
	var mat: Material = Forest.floor_material(_g) if seen else Kit.material()
	for key: Vector2i in tiles:
		_add_mesh(land, "Floor_%d_%d" % [key.x, key.y], tiles[key], mat, 0.0, false)
		if not keep_shapes:
			(tiles[key] as Kit.Geo).wipe()
	var far := land.get_node_or_null("Hills") as MeshInstance3D
	if far:
		far.material_override = Forest.far_material() if seen else null
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for h: House in _houses:                                        # (furniture throws no shadows: it would be drawn again for each shadow map)
		var things := (_nodes[h.id] as Node3D).get_node_or_null("Things") as MeshInstance3D
		if things:
			things.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for e: Dictionary in plan["weak"]:
		_make_weak(e)
	props["gates"] = {}
	for e: Array in plan["gates"]:
		_make_gate(e)
	var out := _out as OwnProps
	props["bunches"] = []
	for e: Array in out.bunches:
		var b := MeshInstance3D.new()
		b.name = "Bunch%d" % ((props["bunches"] as Array).size() + 1)
		if seen:
			b.mesh = Plants.bunch()
			b.visibility_range_end = 70.0
		add_child(b)
		b.position = e[0]
		b.rotation.y = float((props["bunches"] as Array).size()) * 1.3
		b.scale = Vector3.ONE * 1.35
		b.visible = Array(OS.get_cmdline_user_args()).any(func(s: String) -> bool: return s.begins_with("--shots"))
		props["bunches"].append(b)
	_make_cupboard()
	if seen:
		garden = Plants.new()
		garden.name = "Garden"
		add_child(garden)
		garden.ground = _g
		var n: Array = garden.plant(out.plants, quality)
		stats["trees"] = n[0]
		stats["tree_groups"] = n[1]
		var keep := out.keep_soft.duplicate()
		for h: House in _houses:                                    # nothing grows through a floor
			var u := 1.0
			while u < h.w:
				var v := 1.0
				while v < h.d:
					keep.append([h.x + u, h.y + v, 1.75])
					v += 2.0
				u += 2.0
		garden.setup(_g, keep, quality, Array(OS.get_cmdline_user_args()).any(func(s: String) -> bool: return s.begins_with("--shots")))
		if quality > 0:
			_mist()


## Morning mist lying in the hollows and over the river.
func _mist() -> void:
	for e: Array in [[79.0, 120.0, 164.0, 250.0, 0.0024], [226.0, 26.0, 134.0, 60.0, 0.0018], [226.0, 214.0, 134.0, 54.0, 0.0018]]:      # the air under the trees: it shows the sun's rays
		var f := FogVolume.new()
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		f.size = Vector3(e[2], 34.0, e[3])
		var m := FogMaterial.new()
		m.density = float(e[4])
		m.albedo = Color(1.0, 0.95, 0.80)
		m.edge_fade = 0.25
		f.material = m
		add_child(f)
		f.position = _g.W(e[0], e[1], 13.0)
	for e: Array in plan.get("mist", []):                            # [x, y, how wide, how long, turned, how high, how thick]
		var f := FogVolume.new()
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		f.size = Vector3(e[2], e[5], e[3])
		var m := FogMaterial.new()
		m.density = float(e[6])
		m.albedo = Color(0.93, 0.95, 0.90)
		m.edge_fade = 0.45
		m.height_falloff = 0.0
		f.material = m
		add_child(f)
		f.position = _g.W(e[0], e[1], _g.nature(e[0], e[1]) + float(e[5]) * 0.12)
		f.rotation.y = deg_to_rad(float(e[4]))


# ================================================================ walls that break
func _make_weak(e: Dictionary) -> void:
	var out := _out as OwnProps
	var ring := int(e["ring"])
	var l: PackedVector2Array = out.loops[ring]
	var s := Walls.near_s(l, Vector2(e["at"][0], e["at"][1]))
	var c := Walls.at_s(l, s)
	var d := (Walls.at_s(l, s + 2.5) - Walls.at_s(l, s - 2.5)).normalized()
	var along := Vector3(d.x, 0, -d.y)
	var o := Vector3(d.y, 0, d.x)
	var xf := Transform3D(Basis(along, Vector3.UP, o), _g.W(c.x, c.y, _g.nature(c.x, c.y)))
	var thick: float = Walls.THICK[ring]
	var make_ := str(e["make"])
	var h: float = Walls.WEAK_H[make_]
	var wide := 5.0
	var rec := {"xf": xf, "thick": thick, "make": make_, "seed": hash(str(e["id"])) & 0xffff, "wide": wide}
	rec["list"] = Walls.pieces(make_, wide, thick, rec["seed"])
	var ends := []                                                    # how much higher or lower the ground is where the heap ends: outside, inside
	for z: float in [thick * 0.5 + 1.5, -thick * 0.5 - 1.5]:
		var p := xf * Vector3(0, 0, z)
		ends.append(minf(ground_at(p.x, p.z) - xf.origin.y, 0.25))
	rec["slope"] = ends
	var node := Node3D.new()
	node.name = "Weak_%s" % e["id"]
	add_child(node)
	node.transform = xf
	rec["node"] = node
	var body := StaticBody3D.new()
	body.name = "Whole"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "wood" if make_ == "logs" else "stone")
	body.set_meta("weak", e["id"])
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(wide + 0.2, h + 0.8, thick))
	cs.position.y = h * 0.5 - 0.4
	body.add_child(cs)
	node.add_child(body)
	rec["body"] = body
	_w[e["id"]] = rec
	var front := xf * Vector3(0, 0, thick * 0.5 + PUSH)
	var back := xf * Vector3(0, 0, thick * 0.5 + CHARGE)
	front.y = ground_at(front.x, front.z)
	back.y = ground_at(back.x, back.z)
	weak.append({"id": e["id"], "ring": ring - 1, "name": e["name"], "pos": front, "look": -o, "from": back, "wide": wide, "broken": false, "stage": 0})
	_draw_weak(e["id"], 0)
	if not keep_shapes or DisplayServer.get_name() != "headless":
		rec["task"] = WorkerThreadPool.add_task(_prepare.bind(rec), false, "a weak wall")


## The looks of a wall's stages, of its pieces and of the heap, worked out beforehand so nothing stutters when it falls.
func _prepare(rec: Dictionary) -> void:
	var made := {"bits": []}
	for stage in [1, 2]:
		made[stage] = Walls.draw_pieces(rec["list"], stage, rec["make"], rec["wide"], rec["thick"], rec["seed"])
	made["heap"] = Walls.rubble(rec["make"], rec["wide"], rec["thick"], rec["seed"], rec["slope"])
	for e: Array in rec["list"]:
		var geo := Kit.Geo.new()
		Walls._piece(geo, Transform3D(), e)
		made["bits"].append(geo)
	rec["made"] = made


func _prepared(rec: Dictionary) -> Dictionary:
	if int(rec.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_task_completion(rec["task"])
		rec["task"] = -1
	if not rec.has("made"):
		_prepare(rec)
	return rec["made"]


func _exit_tree() -> void:
	for id: String in _w:
		if int(_w[id].get("task", -1)) >= 0:
			WorkerThreadPool.wait_for_task_completion(_w[id]["task"])
			_w[id]["task"] = -1
	for t: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()
	super._exit_tree()


func _draw_weak(id: String, stage: int) -> void:
	var rec: Dictionary = _w[id]
	var node: Node3D = rec["node"]
	var old := node.get_node_or_null("Look")
	if old:
		node.remove_child(old)
		old.queue_free()
	if DisplayServer.get_name() == "headless" and stage == 0:
		return
	var geo: Kit.Geo = Walls.draw_pieces(rec["list"], 0, rec["make"], rec["wide"], rec["thick"], rec["seed"]) if stage == 0 else _prepared(rec)[stage]
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = geo.mesh(Kit.material())
	node.add_child(mi)
	if stage == 0:
		stats["tris"] = int(stats.get("tris", 0)) + geo.tris()


func weak_place(id: String) -> Dictionary:
	for e: Dictionary in weak:
		if e["id"] == id:
			return e
	return {}


## Stage 1: cracks, a few stones or logs pushed out. Stage 2: it hangs by a thread. Nobody gets through yet.
func crack(id: String, stage: int) -> void:
	var e := weak_place(id)
	if e.is_empty() or e["broken"] or int(e["stage"]) == stage:
		return
	e["stage"] = clampi(stage, 0, 2)
	_draw_weak(id, e["stage"])
	var rec: Dictionary = _w[id]
	var xf: Transform3D = rec["xf"]
	for s: float in [-1.0, 1.0]:
		_splinters(xf * Vector3(0, 1.8, s * (minf(rec["thick"], 1.25) * 0.5 + 0.2)), xf.basis.z * s, Vector3(1.8, 1.4, 0.1), false)


## Down it comes, inwards. The way through is open from the next physics step; the walking map follows in a moment.
func break_wall(id: String) -> void:
	var e := weak_place(id)
	if e.is_empty() or e["broken"]:
		return
	e["broken"] = true
	e["stage"] = 3
	var rec: Dictionary = _w[id]
	var node: Node3D = rec["node"]
	var xf: Transform3D = rec["xf"]
	var thick: float = rec["thick"]
	(rec["body"] as Node).queue_free()
	rec["body"] = null
	var old := node.get_node_or_null("Look")
	if old:
		old.queue_free()
	var mi := MeshInstance3D.new()                                   # the heap in the gap, and what's left standing beside it
	mi.name = "Heap"
	mi.mesh = (_prepared(rec)["heap"] as Kit.Geo).mesh(Kit.material())
	node.add_child(mi)
	var foot := StaticBody3D.new()
	foot.name = "HeapBody"
	foot.collision_layer = 1
	foot.collision_mask = 0
	foot.set_meta("surface", "wood" if rec["make"] == "logs" else "gravel")
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = Walls.ramp(rec["wide"], thick, rec["slope"])
	cs.shape = hull
	foot.add_child(cs)
	node.add_child(foot)
	_fall(rec)
	for off: float in [-1.5, -0.5, 0.5, 1.5]:
		var a := xf * Vector3(off, 0, thick * 0.5 + 1.0)
		var b := xf * Vector3(off, 0, -thick * 0.5 - 1.0)
		a.y = ground_at(a.x, a.z)
		b.y = ground_at(b.x, b.z)
		_add_link(near(a), near(b))
	wall_broke.emit(xf * Vector3(0, 1.6, 0), -xf.basis.z)


## The pieces as real falling things. After a few seconds they lie still; then they're one still picture without bodies.
func _fall(rec: Dictionary) -> void:
	if not is_inside_tree():
		return
	var xf: Transform3D = rec["xf"]
	var thick: float = rec["thick"]
	var chunks := []
	var stuff := PhysicsMaterial.new()
	stuff.friction = 0.9
	stuff.bounce = 0.05
	var bits: Array = _prepared(rec)["bits"]
	for e: Array in rec["list"]:
		var s: Vector3 = e[1]
		var b := RigidBody3D.new()
		b.collision_layer = 0                                        # nobody trips over them
		b.collision_mask = 1
		b.physics_material_override = stuff
		b.mass = 40.0
		b.can_sleep = true
		var cs := CollisionShape3D.new()
		if e[3]:
			var cy := CylinderShape3D.new()
			cy.radius = s.x
			cy.height = s.y
			cs.shape = cy
		else:
			cs.shape = Kit.box_shape(s * 0.92)
		b.add_child(cs)
		if DisplayServer.get_name() != "headless":
			var mi := MeshInstance3D.new()
			mi.mesh = (bits[chunks.size()] as Kit.Geo).mesh(Kit.material())
			b.add_child(mi)
		add_child(b)
		b.global_transform = xf * (e[0] as Transform3D)
		var high := b.global_position.y - xf.origin.y
		var side: float = (e[0] as Transform3D).origin.x
		b.linear_velocity = xf.basis * Vector3(side * _rng.randf_range(0.2, 0.9), _rng.randf_range(0.2, 2.2), -_rng.randf_range(1.6, 3.4) - high * 0.55)
		b.angular_velocity = xf.basis * Vector3(-_rng.randf_range(0.4, 2.4), _rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.0, 1.0))
		chunks.append([b, e])
	get_tree().create_timer(4.2).timeout.connect(_settle_chunks.bind(chunks, xf, thick))


func _settle_chunks(chunks: Array, xf: Transform3D, thick: float) -> void:
	var stay := []
	var inv := xf.affine_inverse()
	for c: Array in chunks:
		var b: RigidBody3D = c[0]
		if not is_instance_valid(b):
			continue
		var p := inv * b.global_position
		var s: Vector3 = c[1][1]
		var size := maxf(s.x, s.z) if not c[1][3] else 0.3
		b.freeze = true
		if absf(p.x) < 2.2 and (p.y + size * 0.3 > 0.42 or absf(p.z) > thick * 0.5 + 1.4 and size > 0.45) or p.y < -1.5:
			var tw := b.create_tween()                               # what lies in the way (or looks as if it did) sinks into the ground
			tw.tween_property(b, "global_position:y", b.global_position.y - 1.5, 1.4).set_ease(Tween.EASE_IN)
			tw.tween_callback(b.queue_free)
		else:
			stay.append([b, inv * b.global_transform, c[1]])
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var geo := Kit.Geo.new()
		for e: Array in stay:
			Walls._piece(geo, e[1], e[2])
		_lie_still.call_deferred(geo, stay, xf), false, "what's left of a wall"))


func _lie_still(geo: Kit.Geo, stay: Array, xf: Transform3D) -> void:
	for e: Array in stay:
		if is_instance_valid(e[0]):
			(e[0] as Node).queue_free()
	if geo.i.size() > 0 and DisplayServer.get_name() != "headless":
		var mi := MeshInstance3D.new()
		mi.name = "Fallen"
		mi.mesh = geo.mesh(Kit.material())
		add_child(mi)
		mi.global_transform = xf


# ================================================================ gates
func _make_gate(e: Array) -> void:
	var out := _out as OwnProps
	var ring := int(e[1])
	var l: PackedVector2Array = out.loops[ring]
	var s := Walls.near_s(l, Vector2(e[2], e[3]))
	var c := Walls.at_s(l, s)
	var d := (Walls.at_s(l, s + 2.0) - Walls.at_s(l, s - 2.0)).normalized()
	var wide := float(e[4])
	var high := float(e[5])
	var n := Node3D.new()
	n.name = str(e[0])
	add_child(n)
	n.transform = Transform3D(Basis(Vector3(d.x, 0, -d.y), Vector3.UP, Vector3(d.y, 0, d.x)), _g.W(c.x, c.y, _g.nature(c.x, c.y)))
	for q in 2:
		var sg := -1.0 if q == 0 else 1.0
		var leaf := Node3D.new()
		leaf.name = "Leaf%d" % (q + 1)
		n.add_child(leaf)
		leaf.position = Vector3(sg * wide * 0.5, 0, 0)
		var m := Kit.Geo.new()
		var w := wide * 0.5 - 0.03
		for k in 7:
			var r := _rng.randf_range(0.8, 1.2)
			var x := -sg * (k + 0.5) / 7.0 * w
			var top := high + (0.0 if k % 2 else 0.14)
			m.obox(Transform3D(Basis(), Vector3(x, top * 0.5 + 0.05, 0)), Vector3(w / 7.0 - 0.012, top, 0.11), Walls._shade(Walls.LOG, r), 0)
		for hh: float in [0.55, high * 0.5, high - 0.5]:
			m.obox(Transform3D(Basis(), Vector3(-sg * w * 0.5, hh, -0.10)), Vector3(w - 0.05, 0.20, 0.09), Walls.LOG2, 0)
			m.obox(Transform3D(Basis(), Vector3(-sg * w * 0.42, hh, 0.07)), Vector3(w * 0.8, 0.09, 0.03), Kit.C(Kit.METAL, 0.16, 0.14, 0.12), 0)
		var a := Vector3(-sg * 0.15, 0.6, -0.10)
		var b := Vector3(-sg * (w - 0.15), high - 0.55, -0.10)
		m.obox(Transform3D(Basis(Vector3(0, 0, 1), atan2(b.y - a.y, b.x - a.x)), (a + b) * 0.5), Vector3(a.distance_to(b), 0.18, 0.07), Walls.LOG2, 0)
		if DisplayServer.get_name() != "headless":
			var mi := MeshInstance3D.new()
			mi.mesh = m.mesh(Kit.material())
			leaf.add_child(mi)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surface", "wood")
		var cs := CollisionShape3D.new()
		cs.shape = Kit.box_shape(Vector3(w, high + 0.2, 0.18))
		cs.position = Vector3(-sg * w * 0.5, high * 0.5, 0)
		body.add_child(cs)
		leaf.add_child(body)
	if ring < 3:                                                     # a beam over it, with a tin roof
		var m := Kit.Geo.new()
		m.obox(Transform3D(Basis(), Vector3(0, high + 0.42, 0)), Vector3(wide + 1.2, 0.34, 0.38), Walls.LOG2, 0)
		for sg: float in [-1.0, 1.0]:
			Walls.sheet(m, Vector3(0, high + 0.98, sg * 0.42), Vector3(1, 0, 0), Vector3(0, 0.55, sg).normalized(), wide + 1.6, 0.95, 0.0, Walls.TIN)
		if DisplayServer.get_name() != "headless":
			var mi := MeshInstance3D.new()
			mi.mesh = m.mesh(Kit.material())
			n.add_child(mi)
	_gates[e[0]] = n
	props["gates"][e[0]] = n
	var watch := Area3D.new()                                        # somebody opens up when a truck comes; for nobody else
	watch.name = "Watch"
	watch.collision_layer = 0
	watch.collision_mask = 4 | 512
	watch.monitorable = false
	var ws := CollisionShape3D.new()
	ws.shape = Kit.box_shape(Vector3(7.0, 4.0, 26.0))
	ws.position.y = 2.0
	watch.add_child(ws)
	n.add_child(watch)
	watch.body_entered.connect(func(b: Node3D) -> void:
		if str(b.get("kit_id")) in ["e_truck", "e_car"]:
			open_gate.call_deferred(e[0]))


func open_gate(which: String) -> void:
	var n = _gates.get(which)
	if n == null or not is_instance_valid(n):
		return
	_gates.erase(which)
	var gate := n as Node3D
	var watch := gate.get_node_or_null("Watch")
	if watch:
		watch.queue_free()
	var ring := 3
	for e: Array in plan["gates"]:
		if e[0] == which:
			ring = int(e[1])
	var turn := deg_to_rad(90.0 if ring == 3 else 98.0)
	for q in 2:
		var leaf: Node3D = gate.get_node("Leaf%d" % (q + 1))
		var to := turn * (1.0 if q == 0 else -1.0)
		for c in leaf.get_children():                                # (once open they stop nobody: the walking map doesn't know about them)
			if c is StaticBody3D:
				(c as StaticBody3D).collision_layer = 0
		if keep_shapes or not is_inside_tree():
			leaf.rotation.y = to
		else:
			create_tween().tween_property(leaf, "rotation:y", to, 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for off: float in [-1.5, -0.5, 0.5, 1.5]:
		var a := gate.transform * Vector3(off, 0, 1.0)
		var b := gate.transform * Vector3(off, 0, -1.0)
		_add_link(near(Vector3(a.x, ground_at(a.x, a.z), a.z)), near(Vector3(b.x, ground_at(b.x, b.z), b.z)))


# ================================================================ the cupboard, the tree houses
func _keep() -> House:
	return house("The Keep")


func _make_cupboard() -> void:
	var h := _keep()
	if h == null or h.get("cupboard") == null:
		return
	var xf: Transform3D = h.get("cupboard")
	var n := Node3D.new()
	n.name = "Cupboard"
	add_child(n)
	n.transform = xf
	for q in 2:
		var sg := -1.0 if q == 0 else 1.0
		var leaf := Node3D.new()
		leaf.name = "Door%d" % (q + 1)
		n.add_child(leaf)
		leaf.position = Vector3(sg * 0.95, 0.07, 0.42)
		if DisplayServer.get_name() != "headless":
			var m := Kit.Geo.new()
			m.day = Vector2(0.55, 0.12)
			m.obox(Transform3D(Basis(), Vector3(-sg * 0.47, 1.14, 0)), Vector3(0.93, 2.26, 0.045), Rooms.DARKOAK, 0)
			for y: float in [0.62, 1.68]:
				m.obox(Transform3D(Basis(), Vector3(-sg * 0.47, y, 0.03)), Vector3(0.66, 0.84, 0.02), Rooms.OAK, 0)
			m.dome(Vector3(-sg * 0.86, 1.1, 0.05), Vector3(0.03, 0.03, 0.03), 7, 4, Kit.C(Kit.METAL, 0.6, 0.45, 0.15), -1.2)
			var mi := MeshInstance3D.new()
			mi.mesh = m.mesh(Kit.material())
			mi.visibility_range_end = 60.0
			leaf.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Shut"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "wood")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(1.9, 2.4, 0.06))
	cs.position = Vector3(0, 1.2, 0.42)
	body.add_child(cs)
	n.add_child(body)
	props["cupboard"] = n


## The Marshal's cupboard: its two doors swing open (or shut again).
func open_cupboard(yes: bool = true) -> void:
	var n: Node3D = props.get("cupboard")
	if n == null:
		return
	(n.get_node("Shut") as StaticBody3D).collision_layer = 0 if yes else 1
	for q in 2:
		var to := (1.0 if q == 0 else -1.0) * (-1.9 if yes else 0.0)
		create_tween().tween_property(n.get_node("Door%d" % (q + 1)), "rotation:y", to, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Somebody strong has hold of the tree: the house up there trembles (looks only).
func shake(nm: String, secs: float = 1.2) -> void:
	var h := house(nm)
	if h == null:
		return
	var n: Node3D = _nodes[h.id]
	var tw := create_tween()
	var steps := int(secs / 0.08)
	for k in steps:
		var a := (1.0 - float(k) / steps) * 0.07 * (1.0 if k % 2 == 0 else -1.0)
		tw.tween_method(func(v: float) -> void:
			for c in n.get_children():
				if c is MeshInstance3D:
					var o := Vector3(h.o.x + h.w * 0.5, h.z0, h.o.z - h.d * 0.5)
					var bs := Basis(Vector3(0, 0, 1), v) * Basis(Vector3(1, 0, 0), v * 0.6)
					(c as MeshInstance3D).transform = Transform3D(bs, o - bs * o), 0.0 if k == 0 else -a, a if k < steps - 1 else 0.0, 0.08)


# ================================================================ the walking map
func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var s := Kit.Sol.new()
	for id: String in _w:
		var rec: Dictionary = _w[id]
		var xf: Transform3D = rec["xf"]
		var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
		s.cbox(xf * Vector3(0, 2.0, 0), Vector3(float(rec["wide"]) + 0.2, 5.6, rec["thick"]), yaw, "stone")
	for id: String in _gates:
		var n: Node3D = _gates[id]
		s.cbox(n.transform * Vector3(0, 2.0, 0), Vector3(5.3, 4.6, 0.3), atan2(n.basis.z.x, n.basis.z.z), "wood")
	var h := _keep()
	if h and h.get("cupboard") != null:
		var xf: Transform3D = h.get("cupboard")
		s.cbox(xf * Vector3(0, 1.2, 0), Vector3(2.0, 2.4, 0.9), xf.basis.get_euler().y, "wood")
	src.add_faces(s.nav_faces(), Transform3D.IDENTITY)


## Nobody walks on the river's bed, nor outside the edges: leave that ground out.
func _all_solids() -> Array:
	var out := super._all_solids()
	if _baking:
		var land := Kit.Sol.new()
		for nm: String in _sol_nature.faces:
			var f: PackedVector3Array = _sol_nature.faces[nm]
			var kept := PackedVector3Array()
			for k in range(0, f.size(), 3):
				var c := (f[k] + f[k + 1] + f[k + 2]) / 3.0
				if c.y > -0.52 and absf(c.x) < _g.half.x - 3.0 and absf(c.z) < _g.half.y - 3.0:
					kept.append_array(PackedVector3Array([f[k], f[k + 1], f[k + 2]]))
			land.add_faces(nm, kept)
		out[1] = land
	return out


func _bake() -> NavigationMesh:
	_baking = true
	var nm := super._bake()
	_baking = false
	return nm


## Places where somebody could get past the edge into the river (and never out again): looks from the middle of the river to
## both sides, every 30 cm. Should be none; the check asks.
func bank_leaks() -> Array:
	var out := []
	var pts: PackedVector2Array = (_g as OwnGround).river["pts"]
	var space := get_world_3d().direct_space_state
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		var n := int(a.distance_to(b) / 0.3)
		var side := (b - a).normalized().orthogonal()
		for q in n:
			var c := a.lerp(b, float(q) / n)
			if c.y < 2.0 or c.y > _g.half.y * 2.0 - 2.0:
				continue
			for s: float in [-1.0, 1.0]:
				var to := c + side * s * 15.0
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(_g.W(c.x, c.y, 2.0), _g.W(to.x, to.y, 2.0), 1 | BARRIER))
				if hit.is_empty() or (hit["position"] as Vector3).distance_to(_g.W(c.x, c.y, 2.0)) > 12.6:
					out.append("(%.1f, %.1f)" % [c.x + side.x * s * 9.4, c.y + side.y * s * 9.4])
	return out


# ================================================================ spots
func _own_spots() -> void:
	var out := _out as OwnProps
	spots["bananas"] = out.bunches.map(func(e: Array) -> Vector3: return e[0])
	spots["banana_feet"] = out.bunches.map(func(e: Array) -> Vector3: return e[1])
	spots["machine_guns"] = out.steps_mg.map(func(e: Array) -> Dictionary: return {"pos": e[0], "look": e[1], "place": e[2], "floor": 1})
	spots["weak"] = weak.map(func(e: Dictionary) -> Vector3: return e["pos"])
	spots["charge_from"] = weak.map(func(e: Dictionary) -> Vector3: return e["from"])
	spots["lookouts"] = []
	for h: House in _houses:
		if str(h.cfg.get("make", "")) != "treehouse":
			continue
		var north := str((h.cfg["stairs"] as Array)[1]) == "s"       # the tree is on the side away from the steps' top
		var tree := _g.W(h.x + h.w * 0.5, h.y + (h.d + 1.35 if north else -1.35), h.z0)
		var foot := near(h.P(h.w * 0.5, -1.2 if north else h.d + 1.2, 0.0))
		spots["lookouts"].append({"id": h.nm, "pos": h.P(h.w * 0.5, h.d * 0.42, h.fh), "foot": foot, "tree_at": tree})
	var k := _keep()
	if k:
		spots["chair"] = k.get("chair")
		spots["chair_look"] = k.get("chair_look")
		var xf: Transform3D = k.get("cupboard")
		spots["cupboard"] = xf * Vector3(0, 0, 1.35)
		spots["cupboard_in"] = xf * Vector3(0, 0.07, 0.0)
		spots["cupboard_look"] = xf.basis.z


# ================================================================ names and the map (M)
func _fill_grounds() -> void:
	var g := _g as OwnGround
	for e: Array in plan["clear"]:
		if e[0] != "":
			_place(e[0], "yard", float(e[1]) - float(e[3]), float(e[2]) - float(e[3]), float(e[1]) + float(e[3]), float(e[2]) + float(e[3]), 0.5, 9.0)
	for e: Array in [["the courtyard", 17.0], ["the middle ring", g.r2], ["the outer ring", 62.0]]:
		_place(e[0], "fort" if e[0] != "the courtyard" else "square", g.mid.x - float(e[1]), g.mid.y - float(e[1]), g.mid.x + float(e[1]), g.mid.y + float(e[1]), 4.0, 14.0)
	for t: Dictionary in g.roads + g.trails:
		var b := Rect2((t["pts"] as PackedVector2Array)[0], Vector2.ZERO)
		for p: Vector2 in t["pts"]:
			b = b.expand(p)
		_place(t["name"], "street", b.position.x, maxf(b.position.y, 0.0), b.end.x, b.end.y, 0.5, 7.0)


const MAP_FOREST := Color(0.115, 0.185, 0.105)
const MAP_OPEN := Color(0.205, 0.255, 0.140)
const MAP_EARTH := Color(0.36, 0.29, 0.20)
const MAP_WALL := Color(0.60, 0.54, 0.42)

func map_shapes() -> Array:
	var out := super.map_shapes()
	var g := _g as OwnGround
	var own := []
	var line := func(t: Dictionary, w: float, c: Color) -> Dictionary:
		return {"kind": "line", "pts": Array(t["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": w, "color": c, "steps": false}
	out[0]["color"] = MAP_FOREST
	for e: Array in plan["clear"]:
		own.append({"kind": "circle", "at": [e[1], e[2]], "r": e[3], "color": MAP_OPEN})
	own.append(line.call(g.brook, 3.0, MAP_WATER))
	own.append(line.call(g.river, 18.6, Color(0.20, 0.165, 0.105)))
	for t: Dictionary in g.trails:
		own.append(line.call(t, 1.3, MAP_OPEN.lightened(0.14)))
	var out_ := _out as OwnProps
	for ring in [1, 2, 3]:
		var l: PackedVector2Array = out_.loops[ring]
		own.append({"kind": "poly", "pts": Array(l).map(func(v: Vector2) -> Array: return [v.x, v.y]), "color": [MAP_EARTH.darkened(0.30), MAP_EARTH.darkened(0.14), MAP_STONE.darkened(0.15)][ring - 1]})
	for t: Dictionary in g.roads:
		own.append(line.call(t, t["w"], MAP_EARTH))
	for ring in [1, 2, 3]:
		var l: PackedVector2Array = out_.loops[ring]
		for st: Array in Walls.stretches(l, out_.open[ring]):
			var pts := []
			var n := maxi(1, int((float(st[1]) - float(st[0])) / 3.0))
			for q in n + 1:
				var p := Walls.at_s(l, lerpf(st[0], st[1], float(q) / n))
				pts.append([p.x, p.y])
			own.append({"kind": "line", "pts": pts, "w": [0.9, 1.1, 2.6][ring - 1], "color": MAP_WALL.darkened(0.12 * (3 - ring)), "steps": false})
	for e: Dictionary in weak:                                       # the weak places, in gold
		var p := to_plan((_w[e["id"]]["xf"] as Transform3D).origin)
		var d := to_plan((_w[e["id"]]["xf"] as Transform3D) * Vector3(1, 0, 0)) - p
		own.append({"kind": "line", "pts": [[p.x - d.x * 2.5, p.y - d.y * 2.5], [p.x + d.x * 2.5, p.y + d.y * 2.5]], "w": 1.5, "color": Color(0.80, 0.60, 0.16) if not e["broken"] else MAP_EARTH, "steps": false})
	var a: Array = plan["log_bridge"]
	own.append({"kind": "line", "pts": [a[0], a[1]], "w": 2.0, "color": MAP_LIKE["wood"], "steps": false})
	var at_ := out.size()
	for k in out.size():
		if out[k]["kind"] == "house" or k > 0 and out[k]["color"] == MAP_LIKE["wood"]:
			at_ = k
			break
	return out.slice(0, at_) + own + out.slice(at_)


func map_names() -> Array:
	var out := super.map_names()
	for e: Array in [["the courtyard", 222, 110, 34], ["the clearing", 114, 126, 24], ["the snare camp", 128, 47, 26], ["the landing", 74, 122, 16]]:
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
