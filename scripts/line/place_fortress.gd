extends "res://scripts/line/place_base.gd"
## Level 13, "The Fortress": Scorn's volcano island at half past four in the morning, and his fortress in three rings up the mountain, built
## from design/fortress.json. What's general is in place_base.gd; its own:
##   place_fortress_ground.gd   the island: cliffs, beach, hill, volcano, the five roads   place_fortress_look.gd   rock, concrete, lava, smoke
##   place_fortress_walls.gd    the first wall, big fronts, gates, tunnels                 place_fortress_props.gd  everything that stands about
##   place_fortress_house.gd    the buildings of the rings; _keep.gd builds the Keep on it  place_fortress_boats.gd  the boats of those who help
##   place_fortress_far.gd      lava, smoke, fleet, searchlights, steam (looks only)        light_fortress.gd        night to sunrise
##
## THE THREE RINGS
##   ring 1   black stone by the sea. weak: two places in the first wall ({id, ring 0, name, pos, look, from, wide, broken, stage}):
##            crack(id, 1 or 2), break_wall(id), as in place_gorilla.gd
##   ring 2   barracks and the gun terrace. open_gate("gate2"): the two leaves are pushed in and lie flat; the great ramp starts behind them
##   ring 3   the machines that live on the volcano's steam. open_gate("gate3"): one block of steel slides aside; behind it the grand stair
##   Then the upper court, the Keep (scorn: beside the chair in the control room) and, level with its roof, the landing pad.
## THE END
##   mountain(true)      the five tunnels in the mountain open (by itself when the mission's army comes: spots.horde_ways)
##   dawn(k, seconds)    how far the night is: 0 = half past four ... 1 = the sun stands on the sea. By itself it follows the mission: step by
##                       step a little lighter, and the sun comes up with the jets. Whoever calls dawn() decides from then on.
##   fell("day70"), fell("gate2"), fell("gate3"), fell("mountain")     the same for pictures (place_check --fell=...)
## path() leads Lotus and Duchess down the middle of the road: they're wide.
## After changing its shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=fortress --bake

const OwnGround := preload("res://scripts/line/place_fortress_ground.gd")
const OwnProps := preload("res://scripts/line/place_fortress_props.gd")
const Black := preload("res://scripts/line/place_fortress_look.gd")
const Gates := preload("res://scripts/line/place_fortress_walls.gd")
const Old := preload("res://scripts/line/place_gorilla_walls.gd")
const Far := preload("res://scripts/line/place_fortress_far.gd")
const Keep := preload("res://scripts/line/place_fortress_keep.gd")
const Plain := preload("res://scripts/line/place_fortress_house.gd")
const Dawn := preload("res://scripts/line/light_fortress.gd")
const Models := preload("res://scripts/battle/models.gd")

const PUSH := 1.5                          # a gorilla stands this far from the wall it pushes
const CHARGE := 12.0
const THICK := 1.6                         # the weak places
const WIDE := 5.0

var weak: Array = []
var far_: Far
var _far_job := -1
var _w := {}                               # id -> {xf, list, seed, slope, node, body}
var _tasks: Array = []
var _for_nav := false
var _doors: Array = []                     # the tunnels' doors: [left half, right half, body, Transform3D]
var _open_mountain := false
var _day := 0.0                            # what the sky shows
var _shown := -1.0
var _want := 0.0
var _haste := 0.0                          # how fast _day follows (0 = by itself)
var _mine := false                         # somebody called dawn()
var _watch_t := 0.0
var _dish: Node3D


func nav_version() -> int:
	return 2


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


## One spot in each ring: the walls between them are shut at first.
func _home_spots() -> Array:
	return (plan["homes"] as Array).map(func(e: Array) -> Vector3: return place_of(e))


func build(p: Dictionary, q: int) -> void:
	var w: Array = p.get("wind", [0.8, 0.6, 0.4])                      # (weather.gd only tells town_kit.gd's own material)
	var to := Vector2(float(w[0]), float(w[1])).normalized()
	Black.solid().set_shader_parameter("breeze", Vector3(to.x, to.y, float(w[2])))
	var mid: Array = p["spots"]["pickup"]
	Black.solid().set_shader_parameter("pad_mid", Vector2(float(mid[0]) - float(p["size"][0]) * 0.5, float(p["size"][1]) * 0.5 - float(mid[1])))
	super.build(p, q)
	if "--open" in OS.get_cmdline_user_args():                         # wall_check: every way is free
		for e: Dictionary in weak:
			break_wall(str(e["id"]))
		for e: Array in plan["gates"]:
			open_gate(str(e[0]))
		NavigationServer3D.map_set_use_async_iterations(_map, false)
		NavigationServer3D.map_force_update(_map)
		NavigationServer3D.map_set_use_async_iterations(_map, true)


func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var h: House = _houses[k]
		var own: House = Keep.new() if str(h.cfg.get("make", "")) == "keep" else Plain.new()
		own.setup(_g, lines[k][0], k, false)
		_houses[k] = own
		for q: Vector3 in own.call("lamp_spots"):
			(_g as OwnGround).lamps.add(q, 0.9, 8.5)
	if DisplayServer.get_name() != "headless":
		far_ = Far.new()
		_far_job = WorkerThreadPool.add_task(far_.prepare.bind(_g), true, "round the fortress")


## Railings and high windows stop people like the ones outside do; and nobody falls off the Keep's roof.
func _commit() -> void:
	for h: House in _houses:
		_out.walls.append_array(h.get("edges_out"))
	var k := _keep()
	if k:
		var top := k.floors * k.fh + 1.9
		for e: Array in [[Vector3(k.w * 0.5, 0.12, 0), Vector3(k.w, 0, 0.2)], [Vector3(0.12, k.d * 0.5, 0), Vector3(0.2, 0, k.d)], [Vector3(k.w - 0.12, k.d * 0.5, 0), Vector3(0.2, 0, k.d)]]:
			var c: Vector3 = e[0]
			_out.walls.append([k.P(c.x, c.y, top), (e[1] as Vector3) + Vector3(0, 3.8, 0), 0.0])
	super._commit()


func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, Black.solid() if mat == Kit.material() else mat, far, shadow)
	if mi and nm in ["Inside", "Things", "Detail"]:                    # walls and roofs throw the shadows: that's enough
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _keep() -> Keep:
	return house("The Keep") as Keep


# ================================================================ nodes
func _own_nodes() -> void:
	var seen := DisplayServer.get_name() != "headless"
	var g := _g as OwnGround
	var out := _out as OwnProps
	var land: Node3D = get_node("Land")
	for key: Vector2i in g.tiles:
		_add_mesh(land, "Rock_%d_%d" % [key.x, key.y], g.tiles[key], Kit.material())
		if not keep_shapes:
			(g.tiles[key] as Kit.Geo).wipe()
	_add_mesh(land, "Far", g.far, Kit.material(), 0.0, false)
	if not keep_shapes:
		g.far.wipe()
	for l: Array in out.labels:
		_sign(self, l)
		(get_child(-1) as Label3D).modulate = l[4]
	for e: Dictionary in plan["weak"]:
		_make_weak(e)
	props["gates"] = {}
	for e: Array in plan["gates"]:
		_make_gate(e)
	for xf: Transform3D in out.mouths:
		_make_door(xf)
	_keep_things(seen)
	if quality > 0:
		for l: Array in out.reds:
			_lamp(self, l[0], float(l[1]), float(l[2]), Color(1.0, 0.16, 0.08))
		for l: Array in out.real:
			_lamp(self, l[0], float(l[1]), float(l[2]), Color(1.0, 0.68, 0.38))
	for e: Array in [[153.6, 15.0, 2.4, 19.0], [163.6, 14.6, 2.4, 19.0], [137.0, 17.0, 1.5, 12.0], [184.0, 18.0, 1.5, 13.0]]:      # the landing craft light the beach: look who came along
		_lamp(self, _g.W(float(e[0]), float(e[1]), _g.ground(float(e[0]), float(e[1])) + 3.6), float(e[2]), float(e[3]), Color(1.0, 0.80, 0.55))
	_radar()
	if seen and far_:
		WorkerThreadPool.wait_for_task_completion(_far_job)
		_far_job = -1
		far_.name = "Round"
		add_child(far_)
		far_.setup(self, plan, quality)
	_show_day(_day)


## What only the Keep has: its wall of screens, small copies of Scorn's machines in the hall. Its lit rooms are seen
## from the beach.
func _keep_things(seen: bool) -> void:
	var k := _keep()
	if k == null or not seen:
		return
	var n: Node3D = _nodes[k.id]
	for nm: String in ["Inside", "Glass"]:
		var mi := n.get_node_or_null(nm) as MeshInstance3D
		if mi:
			mi.visibility_range_end = [150.0, 230.0, 290.0][quality]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	for e: Array in k.screens:
		var b := v.size()
		for q in 4:
			v.append(e[q])
			uv.append([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][q])
			uv2.append(Vector2(float(e[4]), 0.0))
		var face := ((e[2] as Vector3) - (e[0] as Vector3)).cross((e[1] as Vector3) - (e[0] as Vector3)).normalized()
		for q in 4:
			nn.append(face)
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	if not v.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, Black.screens())
		var mi := MeshInstance3D.new()
		mi.name = "Screens"
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 110.0
		n.add_child(mi)
	if quality > 0:
		for e: Array in k.plinths:
			var toy: Node3D = Models.build_vehicle(str(e[2]), 0, "black")
			if toy == null:
				continue
			toy.name = "Toy_%s" % e[2]
			n.add_child(toy)
			toy.position = e[0]
			toy.rotation.y = float(e[1])
			toy.scale = Vector3.ONE * 0.21
			for m: Node in toy.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(m as GeometryInstance3D).visibility_range_end = 34.0


func _radar() -> void:
	if not plan.has("radar_at"):
		return
	var e: Array = plan["radar_at"]                                    # [x, y, degrees]
	var r: Node3D = Props.radar_node()
	r.name = "Radar"
	add_child(r)
	r.position = _g.W(float(e[0]), float(e[1]), _g.ground(float(e[0]), float(e[1])) - 0.02)
	r.rotation.y = deg_to_rad(float(e[2]))
	_dish = r.get_node("Dish")
	for nm: String in ["Mesh", "Dish"]:
		(r.get_node(nm) as MeshInstance3D).material_override = Black.solid()
	props["radar"] = r


# ================================================================ the first wall's weak places (like place_gorilla.gd)
func _make_weak(e: Dictionary) -> void:
	var at_: Array = e["at"]                                          # [x, y of the wall's middle]
	var h := _g.nature(float(at_[0]), float(at_[1]) - 2.0)
	var xf := Transform3D(Basis(), _g.W(float(at_[0]), float(at_[1]), h))
	var rec := {"xf": xf, "seed": hash(str(e["id"])) & 0xffff}
	rec["list"] = Old.pieces("stone", WIDE, THICK, rec["seed"])
	var ends := []                                                    # how much higher or lower the ground is where the heap ends: outside, inside
	for z: float in [THICK * 0.5 + 1.5, -THICK * 0.5 - 1.5]:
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
	body.set_meta("surface", "stone")
	body.set_meta("weak", e["id"])
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(WIDE + 0.3, 7.0, THICK))
	cs.position.y = 3.1
	body.add_child(cs)
	node.add_child(body)
	rec["body"] = body
	_w[e["id"]] = rec
	var front := xf * Vector3(0, 0, THICK * 0.5 + PUSH)
	var back := xf * Vector3(0, 0, THICK * 0.5 + CHARGE)
	front.y = ground_at(front.x, front.z)
	back.y = ground_at(back.x, back.z)
	weak.append({"id": e["id"], "ring": 0, "name": e["name"], "pos": front, "look": Vector3(0, 0, -1), "from": back, "wide": WIDE, "broken": false, "stage": 0})
	_draw_weak(str(e["id"]), 0)
	if not keep_shapes or DisplayServer.get_name() != "headless":
		rec["task"] = WorkerThreadPool.add_task(_prepare.bind(rec), false, "a weak wall")


## The looks of a wall's stages, of its pieces and of the heap, worked out beforehand so nothing stutters when it falls.
func _prepare(rec: Dictionary) -> void:
	var made := {"bits": []}
	for stage: int in [1, 2]:
		made[stage] = Gates.dark(Old.draw_pieces(rec["list"], stage, "stone", WIDE, THICK, rec["seed"]))
	made["heap"] = Gates.dark(Old.rubble("stone", WIDE, THICK, rec["seed"], rec["slope"]))
	for e: Array in rec["list"]:
		var geo := Kit.Geo.new()
		Old._piece(geo, Transform3D(), e)
		(made["bits"] as Array).append(Gates.dark(geo))
	rec["made"] = made


func _prepared(rec: Dictionary) -> Dictionary:
	if int(rec.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(rec["task"]))
		rec["task"] = -1
	if not rec.has("made"):
		_prepare(rec)
	return rec["made"]


func _exit_tree() -> void:
	for id: String in _w:
		if int(_w[id].get("task", -1)) >= 0:
			WorkerThreadPool.wait_for_task_completion(int(_w[id]["task"]))
			_w[id]["task"] = -1
	for t: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()
	if _far_job >= 0:
		WorkerThreadPool.wait_for_task_completion(_far_job)
		_far_job = -1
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
	var geo: Kit.Geo = Gates.dark(Old.draw_pieces(rec["list"], 0, "stone", WIDE, THICK, rec["seed"])) if stage == 0 else _prepared(rec)[stage]
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = geo.mesh(Black.solid())
	node.add_child(mi)


func weak_place(id: String) -> Dictionary:
	for e: Dictionary in weak:
		if e["id"] == id:
			return e
	return {}


## Stage 1: cracks, a few stones pushed out. Stage 2: it hangs by a thread. Nobody gets through yet.
func crack(id: String, stage: int) -> void:
	var e := weak_place(id)
	if e.is_empty() or e["broken"] or int(e["stage"]) == stage:
		return
	e["stage"] = clampi(stage, 0, 2)
	_draw_weak(id, int(e["stage"]))
	var xf: Transform3D = _w[id]["xf"]
	for s: float in [-1.0, 1.0]:
		_splinters(xf * Vector3(0, 1.8, s * (THICK * 0.5 + 0.1)), xf.basis.z * s, Vector3(1.8, 1.4, 0.1), false)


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
	(rec["body"] as Node).queue_free()
	rec["body"] = null
	var old := node.get_node_or_null("Look")
	if old:
		old.queue_free()
	var mi := MeshInstance3D.new()                                   # the heap in the gap, and what's left standing beside it
	mi.name = "Heap"
	mi.mesh = (_prepared(rec)["heap"] as Kit.Geo).mesh(Black.solid())
	node.add_child(mi)
	var foot := StaticBody3D.new()
	foot.name = "HeapBody"
	foot.collision_layer = 1
	foot.collision_mask = 0
	foot.set_meta("surface", "gravel")
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = Old.ramp(WIDE, THICK, rec["slope"])
	cs.shape = hull
	foot.add_child(cs)
	node.add_child(foot)
	_fall(rec)
	for off: float in [-1.5, -0.5, 0.5, 1.5]:
		var a := xf * Vector3(off, 0, THICK * 0.5 + 1.0)
		var b := xf * Vector3(off, 0, -THICK * 0.5 - 1.0)
		a.y = ground_at(a.x, a.z)
		b.y = ground_at(b.x, b.z)
		_add_link(near(a), near(b))
	wall_broke.emit(xf * Vector3(0, 1.6, 0), -xf.basis.z)


## The pieces as real falling things. After a few seconds they lie still; then they're one still picture without bodies.
func _fall(rec: Dictionary) -> void:
	if not is_inside_tree():
		return
	var xf: Transform3D = rec["xf"]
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
		cs.shape = Kit.box_shape(s * 0.92)
		b.add_child(cs)
		if DisplayServer.get_name() != "headless":
			var mi := MeshInstance3D.new()
			mi.mesh = (bits[chunks.size()] as Kit.Geo).mesh(Black.solid())
			b.add_child(mi)
		add_child(b)
		b.global_transform = xf * (e[0] as Transform3D)
		var high := b.global_position.y - xf.origin.y
		var side: float = (e[0] as Transform3D).origin.x
		b.linear_velocity = xf.basis * Vector3(side * _rng.randf_range(0.2, 0.9), _rng.randf_range(0.2, 2.2), -_rng.randf_range(1.6, 3.4) - high * 0.55)
		b.angular_velocity = xf.basis * Vector3(-_rng.randf_range(0.4, 2.4), _rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.0, 1.0))
		chunks.append([b, e])
	get_tree().create_timer(4.2).timeout.connect(_settle_chunks.bind(chunks, xf))


func _settle_chunks(chunks: Array, xf: Transform3D) -> void:
	var stay := []
	var inv := xf.affine_inverse()
	for c: Array in chunks:
		if not is_instance_valid(c[0]):
			continue
		var b: RigidBody3D = c[0]
		var p := inv * b.global_position
		var s: Vector3 = c[1][1]
		var size := maxf(s.x, s.z)
		b.freeze = true
		if absf(p.x) < 2.2 and (p.y + size * 0.3 > 0.42 or absf(p.z) > THICK * 0.5 + 1.4 and size > 0.45) or p.y < -1.5:
			var tw := b.create_tween()                               # what lies in the way (or looks as if it did) sinks into the ground
			tw.tween_property(b, "global_position:y", b.global_position.y - 1.5, 1.4).set_ease(Tween.EASE_IN)
			tw.tween_callback(b.queue_free)
		else:
			stay.append([b, inv * b.global_transform, c[1]])
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		var geo := Kit.Geo.new()
		for e: Array in stay:
			Old._piece(geo, e[1], e[2])
		_lie_still.call_deferred(Gates.dark(geo), stay, xf), false, "what's left of a wall"))


func _lie_still(geo: Kit.Geo, stay: Array, xf: Transform3D) -> void:
	for e: Array in stay:
		if is_instance_valid(e[0]):
			(e[0] as Node).queue_free()
	if geo.i.size() > 0 and DisplayServer.get_name() != "headless":
		var mi := MeshInstance3D.new()
		mi.name = "Fallen"
		mi.mesh = geo.mesh(Black.solid())
		add_child(mi)
		mi.global_transform = xf


# ================================================================ gates
## ["gate2", x, y, wide, high, height of the ground]: two leaves that will be pushed over; ["gate3", ...]: a block that slides west.
func _make_gate(e: Array) -> void:
	var id := str(e[0])
	var w := float(e[3])
	var h := float(e[4])
	var n := Node3D.new()
	n.name = id
	add_child(n)
	n.position = _g.W(float(e[1]), float(e[2]), float(e[5]))
	var seen := DisplayServer.get_name() != "headless"
	if id == "gate2":
		for q in 2:
			var s := -1.0 if q == 0 else 1.0
			var leaf := Node3D.new()
			leaf.name = "Leaf%d" % (q + 1)
			n.add_child(leaf)
			leaf.position = Vector3(s * w * 0.25, 0, 0)
			if seen:
				var m := Kit.Geo.new()
				m.day = Vector2(1.0, 0.45)
				Gates.leaf(m, w * 0.5 - 0.04, h, 0.30, s)
				_leaf_mesh(leaf, m)
	else:
		var slab := Node3D.new()
		slab.name = "Leaf1"
		n.add_child(slab)
		if seen:
			var m := Kit.Geo.new()
			m.day = Vector2(1.0, 0.60)
			Gates.block(m, w + 0.4, h + 0.1)
			_leaf_mesh(slab, m)
	var body := StaticBody3D.new()
	body.name = "Shut"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(w + 0.2, h + 0.4, 0.5))
	cs.position.y = h * 0.5
	body.add_child(cs)
	n.add_child(body)
	_gates[id] = n
	(props["gates"] as Dictionary)[id] = n


func _leaf_mesh(n: Node3D, m: Kit.Geo) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Black.solid())
	n.add_child(mi)
	stats["tris"] = int(stats.get("tris", 0)) + m.tris()


func open_gate(which: String) -> void:
	if not _gates.has(which):
		return
	var n: Node3D = _gates[which]
	_gates.erase(which)
	if not is_instance_valid(n):
		return
	n.get_node("Shut").queue_free()
	var live := is_inside_tree() and not keep_shapes and DisplayServer.get_name() != "headless"
	if which == "gate2":                                               # they go over like doors in a storm, bounce once and lie there
		for q in 2:
			var leaf: Node3D = n.get_node("Leaf%d" % (q + 1))
			var turn := (0.05 if q == 0 else -0.09)
			var down := Vector3(-PI * 0.5 + 0.012, turn, 0.0)
			if not live:
				leaf.rotation = down
				leaf.position.y = -0.07
				continue
			var tw := create_tween()
			tw.tween_property(leaf, "rotation:x", -PI * 0.5 + 0.01, 0.62 + 0.10 * q).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(leaf, "rotation:y", turn, 0.62)
			tw.tween_property(leaf, "rotation:x", -PI * 0.5 + 0.13, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(leaf, "rotation:x", -PI * 0.5 + 0.012, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(leaf, "position:y", -0.07, 0.10)
	else:
		var slab: Node3D = n.get_node("Leaf1")
		var to := -float((plan["gates"] as Array).filter(func(e: Array) -> bool: return str(e[0]) == which)[0][3]) - 0.6
		if live:
			create_tween().tween_property(slab, "position:x", to, 3.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		else:
			slab.position.x = to
	for off: float in [-2.7, -1.6, -0.5, 0.5, 1.6, 2.7]:
		var a := n.position + Vector3(off, 0.05, 1.1)
		var b := n.position + Vector3(off, 0.05, -1.1)
		_add_link(near(a), near(b))


# ================================================================ the mountain opens
func _make_door(xf: Transform3D) -> void:
	var n := Node3D.new()
	n.name = "Tunnel%d" % (_doors.size() + 1)
	add_child(n)
	n.transform = xf
	var row := []
	for q in 2:
		var s := -1.0 if q == 0 else 1.0
		var half := Node3D.new()
		half.name = "Half%d" % (q + 1)
		n.add_child(half)
		half.position = Vector3(s * OwnProps.TW * 0.25, 0, -0.35)
		if DisplayServer.get_name() != "headless":
			var m := Kit.Geo.new()
			m.day = Vector2(1.0, 0.35)
			Gates.half_door(m, OwnProps.TW * 0.5, OwnProps.TH, s)
			_leaf_mesh(half, m)
		row.append(half)
	var body := StaticBody3D.new()
	body.name = "Shut"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(OwnProps.TW, OwnProps.TH, 0.5))
	cs.position = Vector3(0, OwnProps.TH * 0.5, -0.35)
	body.add_child(cs)
	n.add_child(body)
	var edge_ := StaticBody3D.new()                                    # open or not: nobody of ours goes in there
	edge_.name = "Edge"
	edge_.collision_layer = BARRIER
	edge_.collision_mask = 0
	edge_.set_meta("surface", "none")
	var es := CollisionShape3D.new()
	var high := OwnProps.SKY - xf.origin.y
	es.shape = Kit.box_shape(Vector3(OwnProps.TW + 1.4, high, 0.4))
	es.position = Vector3(0, high * 0.5 - 0.5, 0.0)
	edge_.add_child(es)
	n.add_child(edge_)
	row.append_array([body, xf])
	_doors.append(row)


func mountain(open: bool) -> void:
	if open == _open_mountain:
		return
	_open_mountain = open
	for row: Array in _doors:
		(row[2] as StaticBody3D).collision_layer = 0 if open else 1
		for q in 2:
			var s := -1.0 if q == 0 else 1.0
			var to := s * OwnProps.TW * (0.76 if open else 0.25)
			if is_inside_tree() and DisplayServer.get_name() != "headless":
				create_tween().tween_property(row[q], "position:x", to, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			else:
				(row[q] as Node3D).position.x = to


# ================================================================ the night goes
func light(q: int) -> void:
	super.light(q)
	_shown = -1.0
	_show_day(_day)


func _show_day(k: float) -> void:
	if absf(k - _shown) < 0.0008:
		return
	_shown = k
	var we := get_node_or_null("Sky") as WorldEnvironment
	Dawn.apply(we.environment if we else null, get_node_or_null("Sun") as DirectionalLight3D, k)
	if far_ and far_.is_inside_tree():
		far_.day(k)
	else:
		Black.day(k)


func dawn(k: float, secs: float = 10.0) -> void:
	_mine = true
	_want = clampf(k, 0.0, 1.0)
	_haste = absf(_want - _day) / maxf(secs, 0.05)


const BY_WAY := [[20.0, 0.0], [54.0, 0.08], [96.0, 0.24], [136.0, 0.40], [168.0, 0.54], [192.0, 0.66]]      # how far north you've come -> how light it is
const BY_STEP := [0.0, 0.0, 0.08, 0.24, 0.40, 0.60, 0.68]                                                 # and at least so light at each step

func _follow_the_mission() -> void:
	var m: Node = null
	if get_parent() and get_parent().get("mission") is Node:
		m = get_parent().get("mission")
	if m == null:
		return
	var step := int(m.get("step"))
	var phase := int(m.get("_phase"))
	if step == 6 and phase >= 3:
		mountain(true)
	if _mine:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var k: float = BY_STEP[clampi(step, 0, 6)]
	if cam and step < 6:
		k = maxf(k, minf(Ground.along(BY_WAY, _g.py(cam.global_position.z)), 0.68))
	_haste = 0.006
	if step == 6:
		k = [0.70, 0.74, 0.79, 0.835, 0.845, 1.0, 1.0, 1.0][clampi(phase, 0, 7)]
		_haste = 0.010 if phase >= 5 else 0.0022
	elif step < 6 and k - _want > 0.18 and _want < 0.02:                # a test (or a checkpoint) starts further up
		_day = k
	if step == 6 and _want < 0.5:
		_day = k
	_want = maxf(_want, k)


func _process(dt: float) -> void:
	super._process(dt)
	_watch_t -= dt
	if _watch_t <= 0.0:
		_watch_t = 0.4
		_follow_the_mission()
		if absf(_want - _day) > 0.0001 and DisplayServer.get_name() != "headless":
			_day = move_toward(_day, _want, maxf(_haste, 0.0005) * 0.4)
			_show_day(_day)
	if far_ and far_.is_inside_tree():
		far_.life(dt)
	if _dish:
		_dish.rotate_y(dt * 0.7)


## For pictures: what a mission does, already done.
func fell(id: String) -> void:
	if id.begins_with("day"):
		_mine = true
		_day = clampf(float(id.trim_prefix("day")) / 100.0, 0.0, 1.0)
		_want = _day
		_show_day(_day)
	elif id == "mountain":
		mountain(true)
	elif id.begins_with("gate"):
		open_gate(id)
	elif not weak_place(id).is_empty():
		break_wall(id)


# ================================================================ the walking map
func _all_solids() -> Array:
	var out := super._all_solids()
	if _for_nav:
		out[1] = (_g as OwnGround).walk
	return out


func _bake() -> NavigationMesh:
	_for_nav = true
	var nm := super._bake()
	_for_nav = false
	return nm


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var s := Kit.Sol.new()
	for id: String in _w:
		var xf: Transform3D = _w[id]["xf"]
		s.cbox(xf * Vector3(0, 2.0, 0), Vector3(WIDE + 0.3, 5.6, THICK), 0.0, "stone")
	for id: String in _gates:
		var n: Node3D = _gates[id]
		s.cbox(n.position + Vector3(0, 2.5, 0), Vector3(8.4, 5.6, 0.5), 0.0, "metal")
	for row: Array in _doors:
		var xf: Transform3D = row[3]
		s.cbox(xf * Vector3(0, OwnProps.TH * 0.5, 0.0), Vector3(OwnProps.TW + 1.2, OwnProps.TH, 0.6), atan2(xf.basis.z.x, xf.basis.z.z), "metal")
	if props.has("radar"):
		var r: Node3D = props["radar"]
		s.cbox(r.position + Vector3(0, 1.3, 0), Vector3(4.8, 2.8, 4.8), r.rotation.y, "metal")
		s.cbox(r.transform * Vector3(4.1, 1.0, 0), Vector3(2.4, 2.4, 2.4), r.rotation.y, "metal")
	var k := _keep()
	if k != null:                                                      # nobody cuts the corner of the balustrade at the top of a flight
		for q in range(1, k.floors):
			s.cbox(k.P(k.su1 - 0.08, k.VS + k.run, q * k.fh + 0.5), Vector3(0.36, 1.0, 0.36), 0.0, "stone")
	src.add_faces(s.nav_faces(), Transform3D.IDENTITY)


## Lotus and Duchess take up the whole road: they go down the middle of it, through whichever wall is down.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var big := false
	for nm: String in ["lotus", "duchess"]:
		if spots.get(nm) is Vector3 and (spots[nm] as Vector3).distance_to(from) < 1.2:
			big = true
	if big and spots.get("gate2") is Vector3 and to.distance_to(spots["gate2"]) < 9.0:
		var out := PackedVector3Array([from])
		var door := {}
		for e: Dictionary in weak:
			if e["broken"] and (door.is_empty() or (e["pos"] as Vector3).distance_to(from) < (door["pos"] as Vector3).distance_to(from)):
				door = e
		if not door.is_empty():
			var p: Vector3 = door["pos"]
			out.append(p + Vector3(0, 0, 4.0))
			out.append(p - Vector3(0, 0, 4.6))
			for q: Array in plan["big_way"]:
				out.append(place_of(q))
			out.append(to)
			return out
	return super.path(from, to)


# ================================================================ spots
func _own_spots() -> void:
	var g := _g as OwnGround
	var k := _keep()
	if k:
		spots["scorn"] = k.seat
		spots["chair"] = k.chair
		spots["chair_look"] = k.chair_look
	spots["weak"] = weak.map(func(e: Dictionary) -> Vector3: return e["pos"])
	var ways := []
	for r: Dictionary in plan["island"]["roads"]:
		var l := []
		for q: Array in r["pts"]:
			l.append(_g.W(float(q[0]), float(q[1]), g.ground(float(q[0]), float(q[1]))))
		ways.append(l)
	if keep_shapes:                                                    # (the check walks to every spot: the army's roads begin inside the mountain,
		return                                                         #  and the cameras hang in the air)
	spots["horde_ways"] = ways
	spots["cams"] = (plan["cams"] as Array).map(func(e: Array) -> Vector3: return _g.W(float(e[0]), float(e[1]), float(e[2])))
	_film_spots(ways)


## What the camera shows at the end: [camera, what it looks at, zoom]; `strikes`: [from, to, camera, look, zoom] for every road, the
## first one straight out of the rising sun, and all of them in from over the sea (never through the mountain).
func _film_spots(ways: Array) -> void:
	var c: Array = spots["cams"]
	c[0] = _g.W(56, 196, 46)                                           # (from the plan's own places the bombs' flash filled the picture)
	c[1] = _g.W(290, 222, 42)
	c[2] = _g.W(14, 200, 44)
	c[9] = _g.W(171, 172.6, 54.0)                                      # (from the Keep's roof: you, the pad and the mountain. Over the west road it hung in the smoke, and 2 pictures a second were left)
	spots["film"] = [[_g.W(74, 236, 29.5), _g.W(38, 268, 21.0), 44.0], [_g.W(262, 253, 31.0), _g.W(300, 262, 20.0), 44.0]]      # the mountain opens
	spots["sun_cam"] = [_g.W(155, 199.5, 49.4), _g.W(458, 160, 66.0), 36.0]
	spots["bye"] = [[_g.W(166, 197, 49.4), Vector3.ZERO, 56.0], [_g.W(150, -70, 16), _g.W(168, 120, 42), 56.0]]      # (the first one follows the helicopter)
	var out := []
	for e: Array in [[4, false], [3, false], [1, false], [0, true], [2, false]]:
		var w: Array = ways[int(e[0])]
		var a: Vector3 = w[int(w.size() * 0.30)]
		var b: Vector3 = (w[w.size() - 1] as Vector3).lerp(w[w.size() - 2], 0.75)
		var cam: Vector3 = c[int(e[0])]
		out.append([b, a, cam, a.lerp(b, 0.5), 46.0] if bool(e[1]) else [a, b, cam, a.lerp(b, 0.5), 46.0])
	spots["strikes"] = out


# ================================================================ names and the map (M)
func _fill_grounds() -> void:
	super._fill_grounds()
	for z: Array in plan["zones"]:
		var h := _g.ground(float(z[1]) + float(z[3]) * 0.5, float(z[2]) + float(z[4]) * 0.5)
		_place(str(z[0]), "beach", float(z[1]), float(z[2]), float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), h - 3.0, h + 5.0)
	for r: Dictionary in (_g as OwnGround).roads:
		var b: Rect2 = r["box"]
		_place(str(r["name"]), "street", b.position.x + 8.0, b.position.y + 8.0, b.end.x - 8.0, b.end.y - 8.0, 10.0, 52.0)


const MAP_SEA := Color(0.060, 0.090, 0.135)
const MAP_ROCK := Color(0.140, 0.130, 0.130)
const MAP_SAND := Color(0.235, 0.215, 0.205)
const MAP_ROAD := Color(0.330, 0.300, 0.275)
const MAP_WALL := Color(0.520, 0.480, 0.440)

func map_shapes() -> Array:
	var all := map_rect().grow(60.0)
	var out := [{"kind": "poly", "pts": [[all.position.x, all.position.y], [all.end.x, all.position.y], [all.end.x, all.end.y], [all.position.x, all.end.y]], "color": MAP_SEA}]
	var shore := []
	var clip := PackedVector2Array([all.position, Vector2(all.end.x, all.position.y), all.end, Vector2(all.position.x, all.end.y)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons((_g as OwnGround)._shore, clip):
		shore = Array(part).map(func(v: Vector2) -> Array: return [v.x, v.y])
		out.append({"kind": "poly", "pts": shore, "color": MAP_ROCK})
	for z: Array in plan["zones"]:
		out.append({"kind": "poly", "pts": [[z[1], z[2]], [float(z[1]) + float(z[3]), z[2]], [float(z[1]) + float(z[3]), float(z[2]) + float(z[4])], [z[1], float(z[2]) + float(z[4])]], "color": MAP_SAND})
	for r: Dictionary in (_g as OwnGround).roads:
		out.append({"kind": "line", "pts": Array(r["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": 7.0, "color": MAP_ROAD, "steps": false})
	out.append_array(super.map_shapes().slice(1))
	for e: Array in plan["map_walls"]:                                 # [x0, y0, x1, y1, thick]
		out.append({"kind": "line", "pts": [[e[0], e[1]], [e[2], e[3]]], "w": e[4], "color": MAP_WALL, "steps": false})
	for e: Dictionary in weak:                                        # the weak places, in gold
		var p := to_plan((_w[e["id"]]["xf"] as Transform3D).origin)
		out.append({"kind": "line", "pts": [[p.x - WIDE * 0.5, p.y], [p.x + WIDE * 0.5, p.y]], "w": 2.4, "color": Color(0.80, 0.60, 0.16) if not e["broken"] else MAP_ROAD, "steps": false})
	return out


func map_names() -> Array:
	var out := super.map_names()
	for e: Array in plan.get("map_words", []):                         # [text, x, y, metres it may take]
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
