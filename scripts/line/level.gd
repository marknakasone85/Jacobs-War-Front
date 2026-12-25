extends Node3D
## The first town of Hold the Line: a Greek island harbour at sunrise, built from design/harbour_town.json.
## CONTRACT.md has the interface. Beyond it:
##   signal wall_broke(p, n), signal glass_broke(p)      for dust, splinters and sounds
##   props: guns [Node3D x3, child "Muzzle"], radar (Node3D, child "Dish"), main_gate, back_gate (gone once blown open)
##   wreck("radar") / wreck("gun", 0..2)                 leaves it broken (looks only: the game makes the bang)
##   near(p) -> the closest spot somebody can stand on
##   BARRIER (bit 256): invisible edges (sea, cliffs, map ends). Fighters' collision_mask must have it; bullets' must not.
##   stats: what was built and how long it took
## The walking map, the posts and the covers are worked out once and kept in scenes/line/harbour_nav.res; build() makes
## them again when that file is missing or belongs to another plan (slow: 20 s or more). After changing the town's shape
## in code, raise NAV_VERSION and run harbour_check with --bake.

signal wall_broke(p: Vector3, n: Vector3)
signal glass_broke(p: Vector3)

const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/town_ground.gd")
const House := preload("res://scripts/line/town_house.gd")
const Props := preload("res://scripts/line/town_props.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const Sunrise := preload("res://scripts/line/town_light.gd")
const Look := preload("res://scripts/battle/look.gd")

const NAV_FILE := "res://scenes/line/harbour_nav.res"
const NAV_USER := "user://harbour_nav.res"
const NAV_VERSION := 2
const NAV_CELL := 0.125
const NAV_CELL_H := 0.05
const BARRIER := 256
const WALL_HP := {"concrete": 195.0, "stone": 300.0, "inner": 110.0}      # damage that knocks a wall bay out (it adds up)

var places: Array = []
var posts: Array = []
var covers: Array = []
var spots: Dictionary = {}
var props: Dictionary = {}
var stats: Dictionary = {}
var plan: Dictionary = {}

var quality := 1
var force_bake := false                 # harbour_check --bake
var keep_shapes := false                # harbour_check looks at the triangles afterwards; the game doesn't need them
var _g: Ground
var _houses: Array = []
var _out: Props
var _geo_ground := Kit.Geo.new()
var _geo_nature := Kit.Geo.new()
var _geo_paths := Kit.Geo.new()
var _sol_ground := Kit.Sol.new()
var _sol_nature := Kit.Sol.new()
var _owners := {}                       # wall panel tag -> its shapes
var _meshes := {}                       # house id -> [shell, inside, detail, glass] ArrayMesh
var _glass_bodies := {}                 # house id -> body
var _nodes := {}                        # house id -> Node3D
var _broken_bodies := {}
var _map := RID()
var _region := RID()
var _links: Array = []
var _ask: NavigationPathQueryParameters3D
var _gates := {}
var _dish: Node3D
var _part_us := PackedInt64Array()
var _rng := RandomNumberGenerator.new()


# ================================================================ building it
func build(p: Dictionary, q: int) -> void:
	var t0 := Time.get_ticks_usec()
	plan = p
	quality = clampi(q, 0, 2)
	_rng.seed = 99
	_g = Ground.new()
	_g.setup(plan)
	var lines := []
	for b: Array in plan["buildings"]:
		lines.append([b, false])
	for b: Array in plan["fort"]["buildings"]:
		lines.append([b, true])
	for e: Array in lines:
		var b: Array = e[0]
		_g.houses.append([float(b[1]), float(b[2]), float(b[1]) + float(b[3]), float(b[2]) + float(b[4])])
	for k in lines.size():
		var h := House.new()
		h.setup(_g, lines[k][0], k, lines[k][1])
		_houses.append(h)
	_out = Props.new()
	_out.g = _g
	_out.plan = plan
	_out.quality = quality
	for h: House in _houses:
		for k in h.floors:
			for e: Dictionary in h.openings[k]:
				if e["kind"] in ["door", "wide", "gate"]:
					_out.doors.append(h._outside(e["side"], e["at"], 0.9))
		for gp: Array in h.gaps:
			_out.doors.append(h._outside(gp[0], gp[1], 0.9))
	Kit.material()                      # the shared textures and materials belong to the main thread
	Kit.glass_material()
	var t1 := Time.get_ticks_usec()
	_part_us.resize(_houses.size() + 3)
	var job := WorkerThreadPool.add_group_task(_work, _houses.size() + 3, -1, true, "harbour town")
	WorkerThreadPool.wait_for_group_task_completion(job)
	var t2 := Time.get_ticks_usec()
	_commit()
	var t3 := Time.get_ticks_usec()
	_fill_places()
	_navigation()
	_fill_spots()
	if not keep_shapes:                 # the graphics card and the physics have their own copies now
		for h: House in _houses:
			for geo: Kit.Geo in [h.shell, h.inn, h.things, h.det, h.glass]:
				geo.wipe()
		for d: Dictionary in [_out.big, _out.small]:
			for geo: Kit.Geo in d.values():
				geo.wipe()
		_geo_ground.wipe()
		_geo_nature.wipe()
		_geo_paths.wipe()
		_box_grid.clear()
		_tri_grid.clear()
	var t4 := Time.get_ticks_usec()
	stats["ms"] = {"plan": (t1 - t0) / 1000, "shape": (t2 - t1) / 1000, "nodes": (t3 - t2) / 1000, "paths": (t4 - t3) / 1000, "all": (t4 - t0) / 1000}


func _work(i: int) -> void:
	var t := Time.get_ticks_usec()
	_shape_part(i)
	_part_us[i] = Time.get_ticks_usec() - t


func _shape_part(i: int) -> void:
	match i:
		0: _g.build_town(_geo_ground, _sol_ground)
		1:
			_g.build_nature(_geo_nature, _sol_nature)
			_g.build_paths(_geo_paths)
		2: _out.make()
		_: (_houses[i - 3] as House).make()


func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	if geo.i.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = geo.mesh(mat)
	if far > 0.0:
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 4.0
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	stats["tris"] = int(stats.get("tris", 0)) + geo.tris()
	stats["meshes"] = int(stats.get("meshes", 0)) + 1
	var by: Dictionary = stats.get("tris_by", {})
	var key := nm.split("_")[0]
	by[key] = int(by.get(key, 0)) + geo.tris()
	stats["tris_by"] = by
	return mi


func _commit() -> void:
	var mat := Kit.material()
	var shapes := 0
	var land := Node3D.new()
	land.name = "Land"
	add_child(land)
	_add_mesh(land, "Ground", _geo_ground, mat)
	_add_mesh(land, "Hills", _geo_nature, mat)
	_add_mesh(land, "Paths", _geo_paths, mat)
	Kit.bodies(_sol_ground, land, 1, _owners)
	Kit.bodies(_sol_nature, land, 1, _owners)
	shapes += _sol_ground.count() + _sol_nature.count()
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = Look.water_plane_mesh()
	sea.scale = Vector3(4, 1, 4)
	sea.material_override = Sunrise.sea_material()
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(sea)
	# the houses
	var inside_far: float = [45.0, 75.0, 95.0][quality]
	var detail_far: float = [60.0, 100.0, 160.0][quality]
	for h: House in _houses:
		var n := Node3D.new()
		n.name = h.nm.replace("'", "").replace(" ", "")
		add_child(n)
		_nodes[h.id] = n
		var shell := _add_mesh(n, "Shell", h.shell, mat)
		var inn := _add_mesh(n, "Inside", h.inn, mat, inside_far, quality > 0)
		var thg := _add_mesh(n, "Things", h.things, mat, inside_far * 0.62, quality > 1)
		var det := _add_mesh(n, "Detail", h.det, mat, detail_far, quality > 0)
		var gl := _add_mesh(n, "Glass", h.glass, Kit.glass_material(), detail_far, false)
		var mid := Vector3(h.o.x + h.w * 0.5, h.o.y, h.o.z - h.d * 0.5)
		for mi: MeshInstance3D in [shell, inn, thg, det, gl]:
			if mi:
				# visibility ranges count from the middle of the mesh's box, so big houses start fading later
				if mi.visibility_range_end > 0.0:
					mi.visibility_range_end += maxf(h.w, h.d) * 0.5
		_meshes[h.id] = [shell.mesh if shell else null, inn.mesh if inn else null, det.mesh if det else null, gl.mesh if gl else null]
		var bodies := Kit.bodies(h.sol, n, 1, _owners)
		for s: String in bodies:
			bodies[s].set_meta("house", h.id)
		shapes += h.sol.count()
		if not h.panes.is_empty():
			var gb := StaticBody3D.new()
			gb.name = "GlassBody"
			gb.collision_layer = 64
			gb.collision_mask = 0
			gb.set_meta("surface", "glass")
			gb.set_meta("house", h.id)
			for pn: Dictionary in h.panes:
				var ow := gb.create_shape_owner(gb)
				gb.shape_owner_set_transform(ow, Transform3D(Basis(), pn["c"]))
				gb.shape_owner_add_shape(ow, Kit.box_shape(pn["size"]))
				pn["owner"] = ow
			n.add_child(gb)
			_glass_bodies[h.id] = gb
			shapes += h.panes.size()
		for l: Array in h.labels:
			_sign(n, l)
		if quality > 0:
			for l: Array in h.lamps_real:
				_lamp(n, l[0], l[1], l[2], l[3])
			if h.nm in ["Taverna", "Hotel Aegean", "Bakery", "Headquarters", "Town Hall", "Café", "Police Station", "Fish Market"]:
				_lamp(n, mid + Vector3(0, 2.2, 0), 0.7, 7.0, Color(1.0, 0.66, 0.36))
	# out of doors
	var yard := Node3D.new()
	yard.name = "Outside"
	add_child(yard)
	for key in _out.big:
		_add_mesh(yard, "Outside_%d_%d" % [key.x, key.y], _out.big[key], mat)
	for key in _out.small:
		_add_mesh(yard, "Small_%d_%d" % [key.x, key.y], _out.small[key], mat, detail_far * 0.8, quality > 1)
	Kit.bodies(_out.sol, yard, 1, _owners)
	shapes += _out.sol.count()
	_plant(yard)
	var edges := StaticBody3D.new()
	edges.name = "Edges"
	edges.collision_layer = BARRIER
	edges.collision_mask = 0
	edges.set_meta("surface", "none")
	for w: Array in _out.walls:
		var ow := edges.create_shape_owner(edges)
		edges.shape_owner_set_transform(ow, Transform3D(Basis(Vector3.UP, w[2]), w[0]))
		edges.shape_owner_add_shape(ow, Kit.box_shape(w[1]))
	yard.add_child(edges)
	shapes += _out.walls.size()
	# and the end of the sea bed and the hills, far outside: whoever gets past the edges can't fall off the world
	var rim := StaticBody3D.new()
	rim.name = "Rim"
	rim.collision_layer = 1
	rim.collision_mask = 0
	rim.set_meta("surface", "water")
	for w: Array in [[Vector3(-143, 20, 0), Vector3(0.5, 70, 260)], [Vector3(141, 20, 0), Vector3(0.5, 70, 260)], [Vector3(0, 20, 115.5), Vector3(300, 70, 0.5)], [Vector3(0, 20, -122.5), Vector3(300, 70, 0.5)]]:
		var ow := rim.create_shape_owner(rim)
		rim.shape_owner_set_transform(ow, Transform3D(Basis(), w[0]))
		rim.shape_owner_add_shape(ow, Kit.box_shape(w[1]))
	yard.add_child(rim)
	shapes += 4
	# what the mission moves or blows up
	props["guns"] = []
	for p: Array in plan["fort"]["guns"]:
		var gn := Props.gun_node(quality)
		gn.name = "Gun%d" % ((props["guns"] as Array).size() + 1)
		add_child(gn)
		gn.position = Ground.W(p[0], p[1], 22.0)
		gn.rotation.y = PI - 0.24
		props["guns"].append(gn)
	var rd := Props.radar_node()
	rd.name = "Radar"
	add_child(rd)
	rd.position = Ground.W(plan["radar"]["at"][0], plan["radar"]["at"][1], float(plan["radar"]["h"]))
	props["radar"] = rd
	_dish = rd.get_node("Dish")
	for e: Array in [["main_gate", 131.0, 184.4, 4.4, 3.2, 0.0], ["back_gate", 80.5, 206.0, 2.6, 2.75, PI * 0.5]]:
		var gt := Props.gate_node(e[3], e[4])
		gt.name = e[0]
		add_child(gt)
		gt.position = Ground.W(e[1], e[2], 22.0)
		gt.rotation.y = e[5]
		_gates[e[0]] = gt
		props[e[0]] = gt
	shapes += 24
	stats["shapes"] = shapes
	stats["houses"] = _houses.size()


func _sign(n: Node3D, l: Array) -> void:
	var t := Label3D.new()
	t.text = l[0]
	t.font_size = 96
	t.pixel_size = float(l[3]) / 96.0
	t.modulate = Color(0.80, 0.76, 0.68)
	t.outline_size = 0
	t.shaded = false
	t.double_sided = false
	t.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	t.visibility_range_end = 90.0
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(t)
	t.position = l[1]
	var look: Vector3 = l[2]
	t.rotation.y = atan2(look.x, look.z)
	stats["labels"] = int(stats.get("labels", 0)) + 1


func _lamp(n: Node3D, p: Vector3, energy: float, reach: float, col: Color) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = col
	o.light_energy = energy
	o.omni_range = reach
	o.light_specular = 0.2
	o.shadow_enabled = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 35.0
	o.distance_fade_length = 12.0
	n.add_child(o)
	stats["lamps"] = int(stats.get("lamps", 0)) + 1


func _plant(parent: Node3D) -> void:
	for kind: String in _out.trees:
		var mesh := Props.tree_mesh(kind)
		var chunks := {}
		for xf: Transform3D in _out.trees[kind]:
			var key := Vector2i(floori(xf.origin.x / 170.0), floori(xf.origin.z / 170.0))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(xf)
		for key in chunks:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = chunks[key].size()
			for k in chunks[key].size():
				mm.set_instance_transform(k, chunks[key][k])
			var mi := MultiMeshInstance3D.new()
			mi.name = "Trees_%s_%d_%d" % [kind, key.x, key.y]
			mi.multimesh = mm
			if kind == "scrub":
				mi.visibility_range_end = [130.0, 220.0, 320.0][quality]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
			stats["tree_groups"] = int(stats.get("tree_groups", 0)) + 1
		stats["trees"] = int(stats.get("trees", 0)) + _out.trees[kind].size()


## The sunrise: the WorldEnvironment and the sun, as children. Call it once (again = replaced).
func light(q: int) -> void:
	for nm in ["Sky", "Sun"]:
		var old := get_node_or_null(nm)
		if old:
			remove_child(old)
			old.queue_free()
	var we := WorldEnvironment.new()
	we.name = "Sky"
	we.environment = Sunrise.environment(q)
	add_child(we)
	var s := Sunrise.sun(q)
	s.name = "Sun"
	add_child(s)


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < 2500:
		var e: Array = _todo.pop_front()
		_dress_hole(e[0], e[1], e[2])
	if _dish and is_instance_valid(_dish) and _dish.is_visible_in_tree():
		_dish.rotate_y(dt * 0.7)


## After the bang: the dish hangs off its mast and stops turning; a gun slumps on its mount.
func wreck(what: String, i: int = 0) -> void:
	if what == "radar" and _dish and is_instance_valid(_dish):
		var d := _dish
		_dish = null
		if is_inside_tree():
			var tw := create_tween().set_parallel(true)
			tw.tween_property(d, "position", d.position + Vector3(0.9, -1.3, 0.3), 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_property(d, "rotation:z", -1.15, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	elif what == "gun" and i >= 0 and i < (props["guns"] as Array).size():
		var gn: Node3D = props["guns"][i]
		var m: Node3D = gn.get_node("Mesh")
		m.rotation = Vector3(-0.20, 0.12, 0.16)
		m.position = Vector3(0.1, -0.12, 0.2)


func _exit_tree() -> void:
	for l: RID in _links:
		NavigationServer3D.free_rid(l)
	_links.clear()
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
		_region = RID()
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)
		_map = RID()


# ================================================================ names and heights
func _fill_places() -> void:
	for h: House in _houses:
		places.append({"name": h.nm, "kind": "building", "box": AABB(Vector3(h.o.x, h.z0, h.o.z - h.d), Vector3(h.w, h.floors * h.fh + (1.0 if h.roof else 2.5), h.d)), "floors": h.floors, "roof": h.roof, "z0": h.z0, "floor_h": h.fh})
	for s in _g.streets:
		var r: Array = s["r"]
		var lo := minf(_g.ground(r[0] + 0.1, r[1] + 0.1), _g.ground(r[2] - 0.1, r[3] - 0.1))
		var hi := maxf(_g.ground(r[0] + 0.1, r[1] + 0.1), _g.ground(r[2] - 0.1, r[3] - 0.1))
		places.append({"name": s["name"], "kind": "street", "box": AABB(Vector3(float(r[0]) - 130.0, lo, 116.0 - float(r[3])), Vector3(float(r[2]) - float(r[0]), hi - lo + 3.0, float(r[3]) - float(r[1]))), "floors": 0, "roof": false})
	for p in _g.paths:
		var b := AABB()
		for k in (p["pts"] as PackedVector2Array).size():
			var q: Vector2 = p["pts"][k]
			var v := Ground.W(q.x, q.y, _g.ground(q.x, q.y))
			b = AABB(v, Vector3.ZERO) if k == 0 else b.expand(v)
		places.append({"name": p["name"], "kind": "street", "box": b.grow(1.5), "floors": 0, "roof": false})
	var box := func(x0: float, y0: float, x1: float, y1: float, h0: float, h1: float) -> AABB:
		return AABB(Vector3(x0 - 130.0, h0, 116.0 - y1), Vector3(x1 - x0, h1 - h0, y1 - y0))
	places.append({"name": "the square", "kind": "square", "box": box.call(106, 112.5, 155, 143.5, 7, 14), "floors": 0, "roof": false})
	places.append({"name": "the fort", "kind": "fort", "box": box.call(76.4, 180.4, 203.6, 230.6, 15, 36), "floors": 0, "roof": false})
	places.append({"name": "the beach", "kind": "beach", "box": box.call(0, 36, 56, 63, 0, 5), "floors": 0, "roof": false})
	places.append({"name": "the quay", "kind": "quay", "box": box.call(56, 50, 232, 66, 2, 6), "floors": 0, "roof": false})
	for p: Array in plan["piers"]:
		places.append({"name": "the pier", "kind": "pier", "box": box.call(p[0], p[1], float(p[0]) + float(p[2]), 50, 2, 5), "floors": 0, "roof": false})


func ground_at(x: float, z: float) -> float:
	return _g.ground(x + 130.0, 116.0 - z)


func _house_at(p: Vector3, grow: float = 0.0) -> House:
	for h: House in _houses:
		if p.x > h.o.x - grow and p.x < h.o.x + h.w + grow and p.z < h.o.z + grow and p.z > h.o.z - h.d - grow:
			if p.y > h.z0 - 0.6 and p.y < h.z0 + h.floors * h.fh + 9.0:
				return h
	return null


func place_name(p: Vector3) -> String:
	var h := _house_at(p, 0.2)
	if h:
		return h.nm
	return _g.place_at(p.x + 130.0, 116.0 - p.z)


func floor_of(p: Vector3) -> int:
	var h := _house_at(p)
	if h == null:
		return -1
	return clampi(floori((p.y - h.z0 + 0.35) / h.fh), 0, h.floors)


func _fill_spots() -> void:
	var on := func(a: Array) -> Vector3:
		return Ground.W(a[0], a[1], _g.ground(a[0], a[1]))
	var list := func(a: Array) -> Array:
		return a.map(func(e: Array) -> Vector3: return Ground.W(e[0], e[1], _g.ground(e[0], e[1])))
	var fort: Dictionary = plan["fort"]
	spots["landing"] = on.call(plan["route"][0])
	spots["boats"] = (plan["boats"] as Array).map(func(e: Array) -> Vector3: return Ground.W(e[0], e[1], 0.0))
	var ft: Array = plan["square"]["fountain"]
	spots["fountain"] = on.call([ft[0], float(ft[1]) - 3.2])            # beside it, where somebody can stand (the plan has its middle)
	spots["square"] = on.call([131.0, 124.0])
	spots["stables"] = on.call([38.0, 149.5])
	spots["back_gate"] = Ground.W(fort["back_gate"][0], fort["back_gate"][1], 22.0)
	spots["main_gate"] = Ground.W(fort["main_gate"][0], fort["main_gate"][1], 22.0)
	spots["fort"] = Ground.W(131.0, 194.0, 22.0)
	spots["radar"] = Ground.W(plan["radar"]["at"][0], plan["radar"]["at"][1], float(plan["radar"]["h"]))
	spots["safe"] = Ground.W(fort["safe"][0], fort["safe"][1], 22.0)         # where you stand to crack it (safe_look = towards it)
	spots["safe_look"] = Vector3.FORWARD
	for h: House in _houses:
		if h.nm == "Headquarters" and h.cfg_safe_set:
			spots["safe"] = h.safe_at
			spots["safe_look"] = h.safe_look
	spots["guns"] = list.call(fort["guns"])
	spots["drums"] = list.call(plan["drums"])
	spots["sandbags"] = list.call(plan["sandbags"])
	spots["route"] = list.call(plan["route"])
	spots["car"] = list.call(plan["car"])
	spots["lighthouse"] = on.call(plan["lighthouse"])
	spots["waves"] = (plan["waves"] as Array).map(func(e: Dictionary) -> Dictionary: return {"from": on.call(e["from"]), "to": on.call(e["to"]), "roof": e.get("roof", false)})
	spots["steps"] = (plan["steps"] as Array).map(func(e: Dictionary) -> Dictionary: return {"n": e["n"], "pos": on.call(e["at"]), "title": e["title"], "enemies": e["enemies"]})
	var mgs := []
	var hotel := Ground.W(139.0, 68.0, 2.0 + 9.0)
	var best := 1.0e9
	var pick := {}
	for p: Dictionary in posts:
		if p["place"] == "Hotel Aegean" and int(p["floor"]) == 3 and p["kind"] == "window":
			var d := (p["pos"] as Vector3).distance_to(hotel)
			if d < best:
				best = d
				pick = p
	mgs.append({"pos": pick.get("pos", hotel), "look": pick.get("look", Vector3(0, 0, 1)), "place": "Hotel Aegean", "floor": 3})
	mgs.append({"pos": Ground.W(131.0, 188.1, 22.0), "look": Vector3(0, 0, 1), "place": "the main gate", "floor": 0})
	spots["machine_guns"] = mgs


# ================================================================ finding the way
func _nav_key() -> String:
	return "%d|%d" % [JSON.stringify(plan, "", true).hash(), NAV_VERSION]


func shape_hash() -> int:
	var a := PackedInt32Array()
	for s: Kit.Sol in _all_solids():
		for surf in s.boxes:
			for b: Array in s.boxes[surf]:
				var c: Vector3 = b[0]
				var z: Vector3 = b[1]
				a.append_array(PackedInt32Array([roundi(c.x * 50), roundi(c.y * 50), roundi(c.z * 50), roundi(z.x * 50), roundi(z.y * 50), roundi(z.z * 50)]))
		for surf in s.faces:
			for v: Vector3 in s.faces[surf]:
				a.append(roundi(v.x * 20 + v.y * 700 + v.z * 9000))
	for w: Array in _out.walls:
		var c: Vector3 = w[0]
		a.append_array(PackedInt32Array([roundi(c.x * 50), roundi(c.z * 50), roundi((w[1] as Vector3).z * 50)]))
	return hash(a)


func _all_solids() -> Array:
	var out := [_sol_ground, _sol_nature, _out.sol]
	for h: House in _houses:
		out.append(h.sol)
	return out


func _navigation() -> void:
	var nm: NavigationMesh = null
	var key := _nav_key()
	if not force_bake:
		for path_ in [NAV_FILE, NAV_USER]:
			if ResourceLoader.exists(path_):
				var r = ResourceLoader.load(path_, "", ResourceLoader.CACHE_MODE_REUSE)
				if r is NavigationMesh and r.get_meta("key", "") == key:
					nm = r
					break
	var fresh := nm == null
	if fresh:
		var tb := Time.get_ticks_msec()
		nm = _bake()
		stats["bake_ms"] = Time.get_ticks_msec() - tb
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.map_set_cell_size(_map, NAV_CELL)
	NavigationServer3D.map_set_cell_height(_map, NAV_CELL_H)
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(_map, 0.2)
	NavigationServer3D.map_set_use_edge_connections(_map, false)
	NavigationServer3D.map_set_link_connection_radius(_map, 0.7)
	NavigationServer3D.map_set_active(_map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(_region, false)
	NavigationServer3D.region_set_map(_region, _map)
	NavigationServer3D.region_set_navigation_mesh(_region, nm)
	NavigationServer3D.map_force_update(_map)
	NavigationServer3D.map_set_use_async_iterations(_map, true)          # later changes (gates, holes) are worked in quietly
	stats["nav_polygons"] = nm.get_polygon_count()
	stats["nav_vertices"] = nm.get_vertices().size()
	if fresh:
		_find_posts(nm)
		nm.set_meta("key", key)
		nm.set_meta("shapes", shape_hash())
		nm.set_meta("posts", posts)
		nm.set_meta("covers", covers)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/line") if OS.has_feature("editor") else OS.get_user_data_dir())
		var err := ResourceSaver.save(nm, NAV_FILE if OS.has_feature("editor") else NAV_USER, ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_warning("harbour town: couldn't save the walking map (%d)" % err)
	else:
		posts = nm.get_meta("posts", [])
		covers = nm.get_meta("covers", [])
	stats["nav_fresh"] = fresh
	stats["nav_shapes"] = nm.get_meta("shapes", 0)


func _bake() -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.cell_size = NAV_CELL
	nm.cell_height = NAV_CELL_H
	nm.agent_radius = 0.375
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.15
	nm.agent_max_slope = 44.0
	nm.region_min_size = 9.0
	nm.region_merge_size = 20.0
	nm.edge_max_error = 1.0
	nm.edge_max_length = 0.0
	nm.detail_sample_distance = 14.0
	nm.detail_sample_max_error = 6.0
	nm.filter_baking_aabb = AABB(Vector3(-128, -1.6, -115), Vector3(248, 42, 222))
	var src := NavigationMeshSourceGeometryData3D.new()
	for s: Kit.Sol in _all_solids():
		src.add_faces(s.nav_faces(), Transform3D.IDENTITY)
	for e: Array in [["main_gate", 4.4], ["back_gate", 2.6]]:          # shut until somebody blows them open
		var gt: Node3D = _gates[e[0]]
		var gs := Kit.Sol.new()
		gs.cbox(gt.position + Vector3(0, 1.4, 0), Vector3(e[1], 2.8, 0.3), gt.rotation.y, "wood")
		src.add_faces(gs.nav_faces(), Transform3D.IDENTITY)
	for n: Node3D in (props["guns"] as Array):
		var gs := Kit.Sol.new()
		gs.cbox(n.position + Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 2.4), n.rotation.y, "metal")
		src.add_faces(gs.nav_faces(), Transform3D.IDENTITY)
	var rs := Kit.Sol.new()
	var rp: Vector3 = (props["radar"] as Node3D).position
	rs.cbox(rp + Vector3(0, 0.0, 0), Vector3(4.8, 0.36, 4.8), 0.0, "concrete")
	rs.cbox(rp + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 2.4), 0.0, "concrete")
	rs.cbox(rp + Vector3(4.1, 1.0, 0), Vector3(2.4, 2.4, 2.4), 0.0, "concrete")
	src.add_faces(rs.nav_faces(), Transform3D.IDENTITY)
	for w: Array in _out.walls:                                          # nobody plans a walk through the edge of the world
		var gs := Kit.Sol.new()
		gs.cbox(w[0], w[1], w[2], "stone")
		src.add_faces(gs.nav_faces(), Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	return nm


## A walk from one place to another: corner points on the ground, stairs and roofs. Empty when there's no way.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not _map.is_valid():
		return PackedVector3Array()
	if _ask == null:
		_ask = NavigationPathQueryParameters3D.new()
		_ask.map = _map
		_ask.path_search_max_polygons = 0                     # the whole town, not just the nearest streets
		_ask.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_NONE
	_ask.start_position = from
	_ask.target_position = to
	var answer := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(_ask, answer)
	var p := answer.path
	if p.is_empty():
		return p
	var goal := NavigationServer3D.map_get_closest_point(_map, to)
	var e := p[p.size() - 1]
	if Vector2(e.x - goal.x, e.z - goal.z).length() > 0.6 or absf(e.y - goal.y) > 0.7:
		return PackedVector3Array()
	return p


## The nearest spot somebody can stand on (for scattering people about).
func near(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_map, p) if _map.is_valid() else p


func _add_link(a: Vector3, b: Vector3) -> void:
	var l := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(l, _map)
	NavigationServer3D.link_set_bidirectional(l, true)
	NavigationServer3D.link_set_start_position(l, a)
	NavigationServer3D.link_set_end_position(l, b)
	NavigationServer3D.link_set_enabled(l, true)
	_links.append(l)


func open_gate(which: String) -> void:
	var gt = _gates.get(which)
	if gt == null or not is_instance_valid(gt):
		return
	_gates.erase(which)
	var c: Vector3 = (gt as Node3D).position
	var n := (gt as Node3D).basis.z.normalized()
	for s in [-1.0, 1.0]:                                    # splintered planks left hanging
		var m := MeshInstance3D.new()
		var geo := Kit.Geo.new()
		var side := (gt as Node3D).basis.x.normalized() * float(s)
		var half := 2.2 if which == "main_gate" else 1.3
		for k in 5:
			var p := side * (half - 0.12 - k * 0.09) + Vector3(0, 0.5 + _rng.randf() * 1.9, 0)
			geo.obox(Transform3D(Basis(n, _rng.randf_range(-0.7, 0.7)), p), Vector3(_rng.randf_range(0.12, 0.45), 0.16, 0.12), Kit.C(Kit.WOOD, 0.22, 0.15, 0.09), 0)
			var q := n * _rng.randf_range(-3.5, 3.5) + side * _rng.randf_range(0.2, half) + Vector3(0, 0.06, 0)
			geo.obox(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), q), Vector3(_rng.randf_range(0.4, 1.3), 0.07, 0.16), Kit.C(Kit.WOOD, 0.26, 0.18, 0.11), 0)
		m.mesh = geo.mesh(Kit.material())
		add_child(m)
		m.position = c
	(gt as Node3D).queue_free()
	for k in ([-1.3, 0.0, 1.3] if which == "main_gate" else [0.0]):
		var side := (n.cross(Vector3.UP)) * float(k)
		_add_link(near(c + side + n * 0.95), near(c + side - n * 0.95))


# ================================================================ where to stand and shoot
## Which joined-up piece of the walking map a spot belongs to (only used while baking: much faster than asking for paths).
var _tri_grid := {}
var _tri_group := PackedInt32Array()
var _tri_mesh: NavigationMesh

func _group_map(nm: NavigationMesh) -> void:
	_tri_mesh = nm
	_tri_grid = {}
	var n := nm.get_polygon_count()
	var vs := nm.get_vertices()
	_tri_group.resize(n)
	for k in n:
		_tri_group[k] = k
	var find := func(a: int) -> int:
		while _tri_group[a] != a:
			_tri_group[a] = _tri_group[_tri_group[a]]
			a = _tri_group[a]
		return a
	var edges_ := {}
	for k in n:
		var p := nm.get_polygon(k)
		var lo := Vector2(1.0e9, 1.0e9)
		var hi := -lo
		for j in p.size():
			var a := p[j]
			var b := p[(j + 1) % p.size()]
			var key := (mini(a, b) << 20) | maxi(a, b)
			if edges_.has(key):
				var ra: int = find.call(k)
				var rb: int = find.call(edges_[key])
				_tri_group[ra] = rb
			else:
				edges_[key] = k
			lo = lo.min(Vector2(vs[a].x, vs[a].z))
			hi = hi.max(Vector2(vs[a].x, vs[a].z))
		for gx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
			for gz in range(floori(lo.y / 2.0), floori(hi.y / 2.0) + 1):
				var c := Vector2i(gx, gz)
				if not _tri_grid.has(c):
					_tri_grid[c] = PackedInt32Array()
				var l: PackedInt32Array = _tri_grid[c]
				l.append(k)
				_tri_grid[c] = l
	for k in n:
		_tri_group[k] = find.call(k)


## The nearest walkable spot to p within `reach` metres: [position, piece], or [] when there's none.
func _stand(p: Vector3, reach: float) -> Array:
	var vs := _tri_mesh.get_vertices()
	var best := []
	var bd := reach
	for gx in range(floori((p.x - reach) / 2.0), floori((p.x + reach) / 2.0) + 1):
		for gz in range(floori((p.z - reach) / 2.0), floori((p.z + reach) / 2.0) + 1):
			for k: int in _tri_grid.get(Vector2i(gx, gz), PackedInt32Array()):
				var poly := _tri_mesh.get_polygon(k)
				for j in range(2, poly.size()):
					var fc := Geometry3D.get_triangle_barycentric_coords(p, vs[poly[0]], vs[poly[j - 1]], vs[poly[j]])
					var q: Vector3
					if fc.x >= 0.0 and fc.y >= 0.0 and fc.z >= 0.0:
						q = vs[poly[0]] * fc.x + vs[poly[j - 1]] * fc.y + vs[poly[j]] * fc.z
					else:
						q = Geometry3D.get_closest_point_to_segment(p, vs[poly[0]], vs[poly[j - 1]])
						for e: Array in [[j - 1, j], [j, 0]]:
							var q2 := Geometry3D.get_closest_point_to_segment(p, vs[poly[e[0]]], vs[poly[e[1]]])
							if q2.distance_squared_to(p) < q.distance_squared_to(p):
								q = q2
					var d := q.distance_to(p)
					if d < bd:
						bd = d
						best = [q, _tri_group[k]]
	return best


var _box_grid := {}

func _grid_boxes() -> void:
	_box_grid = {}
	for s: Kit.Sol in _all_solids():
		for surf in s.boxes:
			for b: Array in s.boxes[surf]:
				var c: Vector3 = b[0]
				var r := Vector2((b[1] as Vector3).x, (b[1] as Vector3).z).length() * 0.5 + 0.4
				if r > 30.0 and (b[1] as Vector3).y < 1.5:
					continue
				for gx in range(floori((c.x - r) / 4.0), floori((c.x + r) / 4.0) + 1):
					for gz in range(floori((c.z - r) / 4.0), floori((c.z + r) / 4.0) + 1):
						var key := Vector2i(gx, gz)
						if not _box_grid.has(key):
							_box_grid[key] = []
						_box_grid[key].append(b)


## Is there room for a fighter (a cylinder 0.37 m in radius, 0.2 to 1.8 m up) at p?
func _room(p: Vector3) -> bool:
	for b: Array in _box_grid.get(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0)), []):
		var h: Vector3 = (b[1] as Vector3) * 0.5
		var d := Basis(Vector3.UP, -float(b[2])) * (p - (b[0] as Vector3))
		if d.y + 1.8 < -h.y or d.y + 0.2 > h.y:
			continue
		if Vector2(maxf(absf(d.x) - h.x, 0.0), maxf(absf(d.z) - h.z, 0.0)).length() < 0.37:
			return false
	return true


## Only spots a fighter can stand on and walk to are kept.
func _find_posts(nm: NavigationMesh) -> void:
	posts = []
	covers = []
	_group_map(nm)
	_grid_boxes()
	var town := _stand(Ground.W(20.0, 48.0, _g.ground(20.0, 48.0)), 1.5)
	var fort_ := _stand(Ground.W(131.0, 192.0, 22.0), 1.5)
	var home := [town[1] if town else -1, fort_[1] if fort_ else -1]
	stats["town_piece"] = home
	var raw := []
	for h: House in _houses:
		raw.append_array(h.posts)
	raw.append_array(_out.posts)
	for p: Dictionary in raw:
		var q := _stand(p["pos"], 0.45)
		if q.is_empty() or not (q[1] in home):
			continue
		var d: Vector3 = (q[0] as Vector3) - (p["pos"] as Vector3)
		if Vector2(d.x, d.z).length() > 0.35 or not _room(q[0]):
			continue
		var e := p.duplicate()
		e["pos"] = _true_height(q[0])
		posts.append(e)
	var boxes := _out.cover_boxes.duplicate()
	for h: House in _houses:
		boxes.append_array(h.cover_boxes)
	for b: Array in boxes:
		var c: Vector3 = b[0]
		var s: Vector3 = b[1]
		if s.y < 0.7:
			continue
		var bs := Basis(Vector3.UP, b[2])
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var along := side.cross(Vector3.UP)
			var ln := absf(s.dot(along.abs()))
			var half := absf(s.dot(side.abs())) * 0.5
			if ln < 0.7:
				continue
			var n := maxi(1, int(ln / 1.35))
			for k in n:
				var a := ((k + 0.5) / n - 0.5) * ln
				var pos := c + bs * (side * (half + 0.5) + along * a)
				var other := c + bs * (side * -(half + 0.75) + along * a)
				_try_cover(pos, bs * -side, s.y >= 1.6, b[3], other, home)
	# round the corners of the houses: tall cover
	for h: House in _houses:
		for cu: float in [0.0, h.w]:
			for cv: float in [0.0, h.d]:
				var su := -1.0 if cu == 0.0 else 1.0
				var sv := -1.0 if cv == 0.0 else 1.0
				var corner := Vector3(h.o.x + cu, 0, h.o.z - cv)
				for q in 2:
					var out := Vector3(su, 0, 0) if q == 0 else Vector3(0, 0, -sv)
					var along := Vector3(0, 0, -sv) if q == 0 else Vector3(su, 0, 0)
					var pos := corner + out * 0.52 - along * 0.55
					pos.y = ground_at(pos.x, pos.z)
					var other := corner + along * 0.9 - out * 0.2
					other.y = ground_at(other.x, other.z)
					if absf(other.y - pos.y) < 1.2:
						_try_cover(pos, (along - out * 0.55).normalized(), true, _g.place_at(pos.x + 130.0, 116.0 - pos.z), other, home)


## The walking map's heights are a little rough: put a spot exactly on its floor or on the ground.
func _true_height(p: Vector3) -> Vector3:
	var h := _house_at(p + Vector3(0, 0.3, 0))
	var y := ground_at(p.x, p.z)
	if h:
		y = h.z0 + roundf((p.y - h.z0) / h.fh) * h.fh
	return Vector3(p.x, y, p.z) if absf(y - p.y) < 0.4 else p


func _try_cover(pos: Vector3, normal: Vector3, high: bool, place: String, other: Vector3, home: Array) -> void:
	var q := _stand(pos, 0.5)
	if q.is_empty() or not (q[1] in home):
		return
	var at: Vector3 = q[0]
	if Vector2(at.x - pos.x, at.z - pos.z).length() > 0.22 or not _room(at):
		return
	var o := _stand(other, 1.0)
	if o.is_empty():
		return
	if _house_at(at + Vector3(0, 0.3, 0)) == null and at.y < 25.0:             # not on a slope too steep to kneel on
		for e: Vector2 in [Vector2(0.35, 0), Vector2(0, 0.35), Vector2(0.9, 0), Vector2(0, 0.9), Vector2(0.65, 0.65), Vector2(0.65, -0.65)]:
			if absf(ground_at(at.x + e.x, at.z + e.y) - ground_at(at.x - e.x, at.z - e.y)) > (0.34 if e.length() < 0.5 else 0.72):
				return
	if absf(at.y - pos.y) > 0.22 and _house_at(at + Vector3(0, 0.3, 0)):      # on the stairs beside it
		return
	at = _true_height(at)
	covers.append({"pos": at, "normal": Vector3(normal.x, 0, normal.z).normalized(), "high": high, "place": place if place != "" else place_name(at)})


# ================================================================ breaking things
## power = the bomb's damage where it goes off, falling to nothing at `radius`: a grenade (190) breaks glass and inner walls, two
## of them an outer wall; a rocket, a fuel drum or a satchel charge opens one at once. Fort and stone walls take a satchel.
func blast(p: Vector3, radius: float, power: float) -> int:
	var broke := 0
	for h: House in _houses:
		var box := AABB(Vector3(h.o.x, h.z0 - 1.0, h.o.z - h.d), Vector3(h.w, h.floors * h.fh + 3.0, h.d)).grow(radius)
		if not box.has_point(p):
			continue
		var hit := []
		for pd: Dictionary in h.panels:
			if pd["broken"]:
				continue
			var d := ((p - (pd["c"] as Vector3)).abs() - (pd["half"] as Vector3)).max(Vector3.ZERO).length()
			if d >= radius:
				continue
			var hurt := power * (1.0 - d / radius)
			var need: float = WALL_HP["inner"] if pd["side"] == "" else WALL_HP[h._wall_surface()]
			pd["hurt"] = float(pd.get("hurt", 0.0)) + hurt
			if hurt > need * 0.35 and float(pd["hurt"]) >= need:
				hit.append(pd)
		var out_ := []
		if hit.size() > 0:                           # changing a shape rebuilds the whole body: do them all in one go
			for b in (_nodes[h.id] as Node3D).get_children():
				if b is StaticBody3D:
					out_.append([(b as StaticBody3D).get_rid(), PhysicsServer3D.body_get_space((b as StaticBody3D).get_rid())])
					PhysicsServer3D.body_set_space(out_[-1][0], RID())
		for k in h.panes.size():
			var pn: Dictionary = h.panes[k]
			if not pn["broken"] and (pn["c"] as Vector3).distance_to(p) < radius * 1.15:
				_break_pane(h, k)
				broke += 1
		for pd: Dictionary in hit:
			_break_wall(h, pd, p)
			broke += 1
		for e: Array in out_:
			PhysicsServer3D.body_set_space(e[0], e[1])
	return broke


func break_glass(body: Object, p: Vector3) -> void:
	if body == null or not is_instance_valid(body) or not body.has_meta("house"):
		return
	var h: House = _houses[int(body.get_meta("house"))]
	var best := -1
	var bd := 1.6
	for k in h.panes.size():
		var pn: Dictionary = h.panes[k]
		if pn["broken"]:
			continue
		var d := ((p - (pn["c"] as Vector3)).abs() - (pn["size"] as Vector3) * 0.5).max(Vector3.ZERO).length()
		if d < bd:
			bd = d
			best = k
	if best >= 0:
		_break_pane(h, best)


static func _blank(mesh: ArrayMesh, start: int, count: int) -> void:
	if mesh == null or count <= 0 or mesh.get_surface_count() == 0:
		return
	var stride := 2 if mesh.surface_get_array_len(0) < 65536 else 4
	var z := PackedByteArray()
	z.resize(count * stride)
	RenderingServer.mesh_surface_update_index_region(mesh.get_rid(), 0, start * stride, z)


func _break_pane(h: House, k: int) -> void:
	var pn: Dictionary = h.panes[k]
	if pn["broken"]:
		return
	pn["broken"] = true
	_blank(_meshes[h.id][3], pn["range"][0], pn["range"][1])
	var gb: StaticBody3D = _glass_bodies.get(h.id)
	if gb and int(pn["owner"]) >= 0:
		gb.shape_owner_set_disabled(pn["owner"], true)
	# jagged teeth left in the frame, and a glitter of splinters
	var geo := Kit.Geo.new()
	var c: Vector3 = pn["c"]
	var n: Vector3 = pn["n"]
	var a := Vector3.UP.cross(n)
	var s: Vector3 = pn["size"]
	var hw := absf(s.dot(a.abs())) * 0.5
	var hh := s.y * 0.5
	for q in 11:
		var t := _rng.randf()
		var on: Vector3
		var into: Vector3
		var al: Vector3
		match q % 4:
			0: on = a * lerpf(-hw, hw, t) - Vector3.UP * hh; into = Vector3.UP; al = a
			1: on = a * hw + Vector3.UP * lerpf(-hh, hh, t); into = -a; al = Vector3.UP
			2: on = a * lerpf(-hw, hw, t) + Vector3.UP * hh; into = -Vector3.UP; al = a
			_: on = -a * hw + Vector3.UP * lerpf(-hh, hh, t); into = a; al = Vector3.UP
		var w := _rng.randf_range(0.08, 0.22)
		var ln := _rng.randf_range(0.08, 0.34)
		geo.tri(c + on - al * w, c + on + al * w, c + on + into * ln + al * _rng.randf_range(-0.06, 0.06), n, Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.mesh = geo.mesh(Kit.glass_material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	(_nodes[h.id] as Node3D).add_child(mi)
	_splinters(c, n, Vector3(hw, hh, 0.05), true)
	glass_broke.emit(c)


var _todo: Array = []           # holes still to be dressed: [house, panel, blown outwards]

## Knock a hole through a wall bay: big enough to walk through. The wall goes at once; its ragged edge and the rubble
## are made in the next frames, so a big bang doesn't make the picture stutter.
func _break_wall(h: House, pd: Dictionary, from: Vector3) -> void:
	pd["broken"] = true
	for r: Array in pd["ranges"]:
		_blank(_meshes[h.id][r[0]], r[1], r[2])
	for e: Array in _owners.get(pd["tag"], []):
		(e[0] as StaticBody3D).shape_owner_set_disabled(e[1], true)
	for k in h.panes.size():
		var pn: Dictionary = h.panes[k]
		if not pn["broken"] and h.panels[int(pn["panel"])] == pd:
			_break_pane(h, k)
	var N: Vector3 = (pd["f"] as Dictionary)["N"]
	var away := (from - (pd["c"] as Vector3)).dot(N) < 0.0           # blown outwards or inwards
	var cc: Vector3 = pd["c"]
	_splinters(cc, N * (1.0 if away else -1.0), Vector3(1.0, 1.1, 0.2), false)
	wall_broke.emit(cc, N * (1.0 if away else -1.0))
	_todo.append([h, pd, away])


func _dress_hole(h: House, pd: Dictionary, away: bool) -> void:
	var f: Dictionary = pd["f"]
	var a0: float = pd["a0"]
	var a1: float = pd["a1"]
	var h0: float = pd["h0"]
	var h1: float = pd["top"]
	var th: float = pd["th"]
	var w := a1 - a0
	var c := (a0 + a1) * 0.5
	var hw := minf(w * 0.5 - 0.22, 1.25)
	var top := h0 + minf(2.55, h1 - h0 - 0.3)
	var geo := Kit.Geo.new()
	# the ragged edge of the hole, from the floor on the left, over the top, to the floor on the right
	var inner := []
	var outer := []
	var n := 13
	for q in n + 1:
		var t := float(q) / n
		var ang := PI * (1.0 - t)
		var rx := hw * _rng.randf_range(0.90, 1.12)
		var ry := (top - h0) * _rng.randf_range(0.92, 1.06)
		var px := c + cos(ang) * rx * (1.0 + 0.18 * sin(ang))
		var py := h0 + pow(sin(ang), 0.55) * ry if q > 0 and q < n else h0
		inner.append(Vector2(clampf(px, a0 + 0.12, a1 - 0.12), minf(py, h1 - 0.15)))
		var ox := c + cos(ang) * w
		var oy := h0 + sin(ang) * (h1 - h0) * 1.6
		outer.append(Vector2(clampf(ox, a0, a1), clampf(oy, h0, h1)))
	outer[0] = Vector2(a0, h0)
	outer[n] = Vector2(a1, h0)
	var raw := Kit.C(Kit.RUBBLE, 0.50, 0.42, 0.33)
	var N: Vector3 = f["N"]
	for side in 2:
		var t := 0.0 if side == 0 else th
		var s := 1.0 if side == 0 else -1.0
		var col: Color = pd["col_a"] if side == 0 else pd["col_b"]
		geo.lit = pd["la"] if side == 0 else pd["lb"]
		for q in n:
			var i0: Vector2 = inner[q]
			var i1: Vector2 = inner[q + 1]
			var o0: Vector2 = outer[q]
			var o1: Vector2 = outer[q + 1]
			# a rim of bare stone where the plaster has gone, then the wall as it was
			var m0 := i0.lerp(o0, 0.22)
			var m1 := i1.lerp(o1, 0.22)
			geo.face(House.fp(f, i0.x, i0.y, t), House.fp(f, i1.x, i1.y, t), House.fp(f, m1.x, m1.y, t), House.fp(f, m0.x, m0.y, t), raw, N * s)
			geo.face(House.fp(f, m0.x, m0.y, t), House.fp(f, m1.x, m1.y, t), House.fp(f, o1.x, o1.y, t), House.fp(f, o0.x, o0.y, t), col, N * s)
			if absf(o0.x - o1.x) > 0.01 and absf(o0.y - o1.y) > 0.01:      # the wall's own corner
				var cr := Vector2(a0 if o0.x < c else a1, h1)
				geo.tri(House.fp(f, o0.x, o0.y, t), House.fp(f, o1.x, o1.y, t), House.fp(f, cr.x, cr.y, t), N * s, col)
	geo.lit = pd["lb"]
	for q in n:                                                    # the thickness of the wall
		var i0: Vector2 = inner[q]
		var i1: Vector2 = inner[q + 1]
		var mid := (i0 + i1) * 0.5
		var to_c := (f["A"] as Vector3) * (c - mid.x) + Vector3.UP * (h0 + 0.9 - mid.y)
		geo.face(House.fp(f, i0.x, i0.y, 0), House.fp(f, i1.x, i1.y, 0), House.fp(f, i1.x, i1.y, th), House.fp(f, i0.x, i0.y, th), raw, to_c)
	geo.lit = null
	# the floor where the wall stood, and rubble on both sides (too low to trip over)
	geo.face(House.fp(f, a0 + 0.1, h0 + 0.004, 0), House.fp(f, a1 - 0.1, h0 + 0.004, 0), House.fp(f, a1 - 0.1, h0 + 0.004, th), House.fp(f, a0 + 0.1, h0 + 0.004, th), raw, Vector3.UP)
	for q in 16:
		var t := _rng.randf_range(-0.2, 2.1)
		var tt := (-t if away else th + t) if q % 4 != 0 else (th + t * 0.6 if away else -t * 0.6)
		var a := c + _rng.randf_range(-1.0, 1.0) * (hw + 0.4)
		var s := _rng.randf_range(0.08, 0.30)
		var at := House.fp(f, a, h0 + s * 0.22, tt)
		if pd["side"] != "" and tt < 0.0:
			at.y = ground_at(at.x, at.z) + s * 0.22
			if absf(at.y - (h.z0 + h0)) > 1.6:
				continue
		geo.obox(Transform3D(Basis(Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), _rng.randf() * TAU), at), Vector3(s, s * 0.55, s * 0.8), raw if q % 3 else pd["col_a"], 1)
	var mi := MeshInstance3D.new()
	mi.mesh = geo.mesh(Kit.material())
	(_nodes[h.id] as Node3D).add_child(mi)
	# what's left of the wall still stops bullets
	var body: StaticBody3D = _broken_bodies.get(h.id)
	if body == null:
		body = StaticBody3D.new()
		body.name = "Broken"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surface", "stone")
		(_nodes[h.id] as Node3D).add_child(body)
		_broken_bodies[h.id] = body
	for e: Array in [[a0, c - hw, h0, h1], [c + hw, a1, h0, h1], [c - hw, c + hw, top, h1]]:
		if float(e[1]) - float(e[0]) < 0.05 or float(e[3]) - float(e[2]) < 0.05:
			continue
		var p0 := House.fp(f, e[0], e[2], 0.0)
		var p1 := House.fp(f, e[1], e[3], th)
		var ow := body.create_shape_owner(body)
		body.shape_owner_set_transform(ow, Transform3D(Basis(), (p0 + p1) * 0.5))
		body.shape_owner_add_shape(ow, Kit.box_shape((p1 - p0).abs()))
	# a new way through for everybody (the walking map finds the nearest floor to each end itself)
	var ia := House.fp(f, c, h0, -0.95)
	var ib := House.fp(f, c, h0, th + 0.95)
	if pd["side"] != "":
		ia.y = ground_at(ia.x, ia.z)
	if absf(ia.y - ib.y) < 0.3:
		_add_link(ia, ib)


var _bits := {}

## A short burst of glass or stone bits (drawn only).
func _splinters(p: Vector3, n: Vector3, half: Vector3, glass: bool) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = 26 if glass else 34
	c.lifetime = 1.3
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = half
	c.direction = Vector3(0, 0.25, 1)
	c.spread = 40.0
	c.initial_velocity_min = 1.0 if glass else 2.0
	c.initial_velocity_max = 3.5 if glass else 7.5
	c.gravity = Vector3(0, -9.8, 0)
	c.angular_velocity_min = -500.0
	c.angular_velocity_max = 500.0
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.3
	if not _bits.has(glass):
		var b := BoxMesh.new()
		b.size = Vector3(0.05, 0.05, 0.006) if glass else Vector3(0.13, 0.10, 0.11)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.85, 0.88, 0.8) if glass else Color(0.55, 0.47, 0.38)
		m.roughness = 0.1 if glass else 0.95
		m.metallic_specular = 0.9 if glass else 0.3
		b.material = m
		_bits[glass] = b
	c.mesh = _bits[glass]
	add_child(c)
	c.global_transform = Transform3D(Basis.looking_at(-n, Vector3.UP), p)
	c.emitting = true
	get_tree().create_timer(2.0).timeout.connect(c.queue_free)
