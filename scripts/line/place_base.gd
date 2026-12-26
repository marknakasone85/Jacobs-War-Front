extends Node3D
## Any place of Hold the Line, built from its plan (design/<id>.json). level.gd (the harbour) and place_<id>.gd extend this
## and only add what is their own. CONTRACT.md has the interface the game uses; beyond it:
##   to_plan(p) -> [x, y] in the plan, at(x, y) -> that spot on the ground (missions, maps)
##   signal wall_broke(p, n), signal glass_broke(p)      for dust, splinters and sounds
##   props: things the mission moves or blows up, by name; wreck(what, i) leaves one broken (looks only)
##   near(p) -> the closest spot somebody can stand on
##   map_shapes(), map_names()                           what the map (M) draws
##   BARRIER (bit 256): invisible edges (sea, cliffs, map ends). Fighters' collision_mask must have it; bullets' must not.
##   stats: what was built and how long it took
##   breakables: the towers, stalls, fences ... that explosions and big animals bring down (breakables.gd)
##
## What a place can fill in (all of them have a working version here, driven by the plan):
##   nav_file(), nav_version()   its walking map. The posts, the covers and the map are worked out once and kept in that file;
##                               build() makes them again when it's missing or belongs to another plan (20 s or more). After
##                               changing the place's shape in CODE raise the version; then run its check with --bake.
##   _make_ground(), _make_props(), _house_lines()       what builds it (default: site_ground.gd, site_props.gd)
##   _own_plan()                 before the houses get their doors
##   _own_nodes()                things of its own, once everything stands (a radar, a tram ...): fill `props`, `_gates`
##   _own_solids(src)            their shapes, for the walking map
##   _own_links()                ways only people can use: _add_link(from, to, both ways)
##   _own_spots()                more `spots` than the plan's own (see _fill_spots)
##   _own_breaks()               more for `breakables` than the houses and the props put on its list
##   _home_spots()               where people start: only what can be reached from there counts as walkable
##   _light()                    the script with environment(q), sun(q), sea_material()

signal wall_broke(p: Vector3, n: Vector3)
signal glass_broke(p: Vector3)

const Crew := preload("res://scripts/crew.gd")
const Kit := preload("res://scripts/line/town_kit.gd")
const Ground := preload("res://scripts/line/place_ground.gd")
const House := preload("res://scripts/line/town_house.gd")
const Props := preload("res://scripts/line/site_props.gd")
const Rooms := preload("res://scripts/line/town_rooms.gd")
const Look := preload("res://scripts/battle/look.gd")
const Breaks := preload("res://scripts/line/breakables.gd")
const Cracks := preload("res://scripts/line/wall_cracks.gd")

const NAV_CELL := 0.125
const NAV_CELL_H := 0.05
const BARRIER := 256
## Damage that knocks a wall bay out (it adds up): one good grenade (190 where it goes off) for an inner wall, boards or tin; two
## for concrete; three for stone. A single hit harder than any grenade (a rocket, a bomb pack) counts for more: see _wall_hurt().
const WALL_HP := {"thin": 105.0, "inner": 110.0, "concrete": 235.0, "stone": 400.0}
const CRACKS := 20                      # never more cracked walls than this drawn at once

var places: Array = []
var posts: Array = []
var covers: Array = []
var spots: Dictionary = {}
var props: Dictionary = {}
var stats: Dictionary = {}
var plan: Dictionary = {}
var breakables: Breaks

var quality := 1
var force_bake := false                 # the check's --bake
var keep_shapes := false                # the check looks at the triangles afterwards; the game doesn't need them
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
var _ways: Array = []                   # from roof to roof (site_props.gd "ways")
var _part_us := PackedInt64Array()
var _rng := RandomNumberGenerator.new()


# ================================================================ what a place fills in
func nav_file() -> String:
	return "res://scenes/line/%s_nav.res" % str(plan.get("id", "place"))


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return (load("res://scripts/line/site_ground.gd") as GDScript).new()


func _make_props() -> Props:
	return Props.new()


## [plan row, stands in the fort] for every house.
func _house_lines() -> Array:
	return (plan["buildings"] as Array).map(func(b: Array) -> Array: return [b, false])


## light_<id>.gd. (The game asks for the light before it builds: the plan isn't here yet, so the name comes from this place's
## own file, place_<id>.gd.)
func _light() -> GDScript:
	var id := str((get_script() as Script).resource_path).get_file().get_basename().trim_prefix("place_")
	var own := "res://scripts/line/light_%s.gd" % id
	return load(own if ResourceLoader.exists(own) else "res://scripts/line/town_light.gd")


## Is there a sheet of water to the horizon ("water": its height)?
func _has_water() -> bool:
	return plan.has("water")


## Nobody puts a wardrobe or a chimney where the mission needs a spot: every place in the plan with a height that is a
## floor or a roof of some house stays free.
func _keep_clear() -> void:
	if not _g.plinths:
		return
	var all := []
	for k: String in ["route", "guards", "spots", "waves", "steps", "machine_guns"]:
		_points(plan.get(k, []), all)
	for p: Vector3 in all:                                      # x, y in the plan, height
		for h: House in _houses:
			var u := p.x - h.x
			var v := p.y - h.y
			if u < 0.0 or v < 0.0 or u > h.w or v > h.d:
				continue
			var k := roundi((p.z - h.z0) / h.fh)
			if k >= 0 and k <= h.floors and absf(h.z0 + k * h.fh - p.z) < 0.5:
				h.keep[k].append(Rect2(u - 0.7, v - 0.7, 1.4, 1.4))


func _points(v: Variant, out: Array) -> void:
	if v is Dictionary:
		if v.has("u"):
			var h := house(v["in"])
			if h:
				out.append(Vector3(h.x + float(v["u"]), h.y + float(v["v"]), h.z0 + float(v.get("floor", 0)) * h.fh))
			return
		for k: Variant in v:
			_points(v[k], out)
	elif v is Array and v:
		if (v[0] is float or v[0] is int) and v.size() == 3:
			out.append(Vector3(v[0], v[1], v[2]))
		elif v[0] is Array or v[0] is Dictionary:
			for e: Variant in v:
				_points(e, out)


## Every house has its place, but no doors yet: ways through walls and parapets can still be asked for (h.gaps, h.cfg).
func _own_plan() -> void:
	pass


func _own_nodes() -> void:
	pass


func _own_solids(_src: NavigationMeshSourceGeometryData3D) -> void:
	pass


func _own_links() -> void:
	pass


## The plan's "ways" from roof to roof: where they start and end, and gaps in the parapets (or doors) for them.
func _plan_ways() -> void:
	for e: Dictionary in plan.get("ways", []):
		var a := house(e["from"])
		var b := house(e["to"])
		if a == null or b == null:
			push_warning("a way from %s to %s: no such house" % [e["from"], e["to"]])
			continue
		var w := float(e.get("w", 1.4))
		var at_ := float(e["at"])
		var fl: Array = e.get("floor", [a.floors, b.floors])
		var side := ["S", "N"]                                 # of the first house, of the second
		var up := true
		var p0 := 0.0
		var p1 := 0.0
		if a.y >= b.y + b.d - 0.05:
			p0 = a.y
			p1 = b.y + b.d
		elif b.y >= a.y + a.d - 0.05:
			side = ["N", "S"]
			p0 = a.y + a.d
			p1 = b.y
		else:
			up = false
			side = ["W", "E"] if a.x > b.x else ["E", "W"]
			p0 = a.x if a.x > b.x else a.x + a.w
			p1 = b.x + b.w if a.x > b.x else b.x
		var hs := []
		for k in 2:
			var h: House = [a, b][k]
			var f := int(fl[k])
			hs.append(h.z0 + f * h.fh)
			var along := at_ - (h.x if up else h.y)
			if f >= h.floors:
				h.gaps.append([side[k], along, w + 0.3])
				if k == 1 and e["kind"] == "stairs":               # the flight stands on this roof
					var ln: float = (float(hs[0]) - float(hs[1])) / 0.62 + 1.7
					match side[1]:
						"S": h.keep[h.floors].append(Rect2(along - w * 0.5 - 0.5, 0.0, w + 1.0, ln))
						"N": h.keep[h.floors].append(Rect2(along - w * 0.5 - 0.5, h.d - ln, w + 1.0, ln))
						"W": h.keep[h.floors].append(Rect2(0.0, along - w * 0.5 - 0.5, ln, w + 1.0))
						_: h.keep[h.floors].append(Rect2(h.w - ln, along - w * 0.5 - 0.5, ln, w + 1.0))
			else:                                                  # out through a door
				var bay := int(along / (h.bw if up else h.bh))
				var open: Array = (h.cfg.get("open", []) as Array).duplicate()
				open.append([f, side[k], bay, "door"])
				h.cfg["open"] = open
				at_ = (h.x if up else h.y) + (bay + 0.5) * (h.bw if up else h.bh)
		_ways.append({"kind": str(e["kind"]), "a": [at_, p0, hs[0]] if up else [p0, at_, hs[0]], "b": [at_, p1, hs[1]] if up else [p1, at_, hs[1]], "w": w, "dir": {"S": Vector3(0, 0, 1), "N": Vector3(0, 0, -1), "W": Vector3(-1, 0, 0), "E": Vector3(1, 0, 0)}[side[0]]})


## Jumping down only works one way.
func _way_links() -> void:
	for e: Dictionary in _ways:
		if e["kind"] == "drop":
			var a := _g.W(e["a"][0], e["a"][1], e["a"][2])
			var b := _g.W(e["b"][0], e["b"][1], e["b"][2])
			var d: Vector3 = e["dir"]
			_add_link(a - d * 0.75, b + d * 1.35, false)


func _own_spots() -> void:
	pass


## More that explosions can bring down (breakables.add()), or what else has to happen when something falls (breakables.fell.connect()).
func _own_breaks() -> void:
	pass


func _home_spots() -> Array:
	return [place_of(plan["route"][0])]


## The part of the world the walking map covers: the plan's rectangle, from under its lowest to over its highest ground.
func _bake_box() -> AABB:
	var hh: Array = plan.get("heights", [-2.0, 60.0])
	return AABB(Vector3(-_g.half.x, hh[0], -_g.half.y), Vector3(_g.half.x * 2.0, float(hh[1]) - float(hh[0]), _g.half.y * 2.0))


# ================================================================ plan <-> world
func to_plan(p: Vector3) -> Vector2:
	return Vector2(_g.px(p.x), _g.py(p.z))


## A spot of the plan, standing on the ground there.
func at(x: float, y: float) -> Vector3:
	return _g.W(x, y, _g.ground(x, y))


## The same for what a plan writes down: [x, y] on the ground, [x, y, height].
func place_of(a: Array) -> Vector3:
	return _g.W(a[0], a[1], float(a[2]) if a.size() > 2 else _g.ground(a[0], a[1]))


# ================================================================ building it
func build(p: Dictionary, q: int) -> void:
	var t0 := Time.get_ticks_usec()
	plan = p
	quality = clampi(q, 0, 2)
	_rng.seed = 99
	_g = _make_ground()
	_g.setup(plan)
	var lines := _house_lines()
	for e: Array in lines:
		var b: Array = e[0]
		_g.houses.append([float(b[1]), float(b[2]), float(b[1]) + float(b[3]), float(b[2]) + float(b[4])])
	for k in lines.size():
		var h := House.new()
		h.setup(_g, lines[k][0], k, lines[k][1])
		_houses.append(h)
		if _g.plinths:                    # (shaped by the plan: windows look out over lower neighbours)
			_g.tops.append(h.z0 + h.floors * h.fh + (1.0 if h.roof else 0.0))
	_plan_ways()
	_own_plan()
	for h: House in _houses:
		h.plan_openings()
	_out = _make_props()
	_out.ways = _ways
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
	_keep_clear()
	_g.closed()
	Kit.material()                      # the shared textures and materials belong to the main thread
	Kit.glass_material()
	var t1 := Time.get_ticks_usec()
	_part_us.resize(_houses.size() + 3)
	var kinds := PackedInt32Array([0, 1, 2])          # the ground, what grows, what lies about; then the houses
	for i in _houses.size():
		kinds.append(3)
	var job := Crew.start(_work, _houses.size() + 3, "a place", true, kinds)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var t2 := Time.get_ticks_usec()
	_commit()
	var t3 := Time.get_ticks_usec()
	_fill_places()
	_navigation()
	_fill_spots()
	var tb := Time.get_ticks_msec()
	_set_breaks()
	stats["breaks_ms"] = Time.get_ticks_msec() - tb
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
	if _has_water():
		var sea := MeshInstance3D.new()
		sea.name = "Sea"
		sea.mesh = Look.water_plane_mesh()
		sea.scale = Vector3(4, 1, 4)
		sea.position.y = float(plan.get("water", 0.0))
		sea.material_override = _light().sea_material()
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
			if h.cfg.get("big_lamp", false):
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
		if w.size() > 3:                                       # (a fence that can be blown up)
			if not _owners.has(w[3]):
				_owners[w[3]] = []
			_owners[w[3]].append([edges, ow])
	yard.add_child(edges)
	shapes += _out.walls.size()
	# and the end of the sea bed and the hills, far outside: whoever gets past the edges can't fall off the world
	var rim := StaticBody3D.new()
	rim.name = "Rim"
	rim.collision_layer = 1
	rim.collision_mask = 0
	rim.set_meta("surface", "water")
	for w: Array in _rim():
		var ow := rim.create_shape_owner(rim)
		rim.shape_owner_set_transform(ow, Transform3D(Basis(), w[0]))
		rim.shape_owner_add_shape(ow, Kit.box_shape(w[1]))
	yard.add_child(rim)
	shapes += 4
	_own_nodes()
	shapes += 24
	stats["shapes"] = shapes
	stats["houses"] = _houses.size()


func _rim() -> Array:                      # [centre, size]
	var more := float(plan.get("rim", 12.0))             # how far outside the map (roads can start out there)
	var x := _g.half.x + more
	var z := _g.half.y + maxf(more, 8.0)
	return [[Vector3(-x, 20, 0), Vector3(0.5, 90, z * 2.0 + 8.0)], [Vector3(x, 20, 0), Vector3(0.5, 90, z * 2.0 + 8.0)], [Vector3(0, 20, z), Vector3(x * 2.0 + 8.0, 90, 0.5)], [Vector3(0, 20, -z), Vector3(x * 2.0 + 8.0, 90, 0.5)]]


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


## The sky and the sun of this place, as children. Call it once (again = replaced). Works before build().
func light(q: int) -> void:
	for nm in ["Sky", "Sun"]:
		var old := get_node_or_null(nm)
		if old:
			remove_child(old)
			old.queue_free()
	var we := WorldEnvironment.new()
	we.name = "Sky"
	we.environment = _light().environment(q)
	add_child(we)
	var s: DirectionalLight3D = _light().sun(q)
	s.name = "Sun"
	add_child(s)


func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < 2500:
		var e: Array = _todo.pop_front()
		if e.size() > 3:
			_draw_cracks(e[0], e[1], e[2], e[3])
		else:
			_dress_hole(e[0], e[1], e[2])


## After the bang: leaves one of the mission's props broken.
func wreck(_what: String, _i: int = 0) -> void:
	pass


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
		places.append({"name": s["name"], "kind": "street", "box": AABB(Vector3(_g.wx(r[0]), lo, _g.wz(r[3])), Vector3(float(r[2]) - float(r[0]), hi - lo + 3.0, float(r[3]) - float(r[1]))), "floors": 0, "roof": false})
	for p in _g.paths:
		var b := AABB()
		for k in (p["pts"] as PackedVector2Array).size():
			var q: Vector2 = p["pts"][k]
			var v := _g.W(q.x, q.y, _g.ground(q.x, q.y))
			b = AABB(v, Vector3.ZERO) if k == 0 else b.expand(v)
		places.append({"name": p["name"], "kind": "street", "box": b.grow(1.5), "floors": 0, "roof": false})
	_fill_grounds()


## Squares, quays, yards: every area of the plan that has a "kind" and a name.
func _fill_grounds() -> void:
	for a: Dictionary in plan.get("areas", []):
		if not (a.has("kind") and a.has("name")):
			continue
		var r: Array = a["rect"]
		var lo := 1.0e9
		var hi := -1.0e9
		for e: Vector2 in [Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.02, 0.98), Vector2(0.98, 0.98)]:
			var hh := _g.ground(float(r[0]) + float(r[2]) * e.x, float(r[1]) + float(r[3]) * e.y)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		_place(a["name"], a["kind"], r[0], r[1], float(r[0]) + float(r[2]), float(r[1]) + float(r[3]), lo, hi + 4.0)


func _place(nm: String, kind: String, x0: float, y0: float, x1: float, y1: float, h0: float, h1: float) -> void:
	places.append({"name": nm, "kind": kind, "box": AABB(Vector3(_g.wx(x0), h0, _g.wz(y1)), Vector3(x1 - x0, h1 - h0, y1 - y0)), "floors": 0, "roof": false})


func ground_at(x: float, z: float) -> float:
	return _g.ground(_g.px(x), _g.py(z))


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
	return _g.place_at(_g.px(p.x), _g.py(p.z))


func floor_of(p: Vector3) -> int:
	var h := _house_at(p)
	if h == null:
		return -1
	return clampi(floori((p.y - h.z0 + 0.35) / h.fh), 0, h.floors)


func house(nm: String) -> House:
	for h: House in _houses:
		if h.nm == nm:
			return h
	return null


## The spots a mission asks for. Out of the plan, whatever it has of these:
##   landing (default: the start of "route"), drums, sandbags, guns, route, car: lists of [x, y] or [x, y, height]
##   boats: [x, y] (they float); waves: a list or a table of {from, to, roof}; steps: {n, at, title, enemies}
##   trucks: {name: [[x, y], ...]} -> {name: Array of Vector3}
##   machine_guns: {at: [x, y, height], look: [x, y] (a direction in the plan), in: place, floor}
##   spots: {name: ...} anything else by name: [x, y] / [x, y, height] / a list of them / {"in": house, "floor": k, "u", "v"}
##          (u east, v north of the house's south-west corner; floor = its number of floors: the roof)
## and safe / safe_look from the house that has the safe.
func _fill_spots() -> void:
	var list := func(a: Array) -> Array:
		return a.map(func(e: Array) -> Vector3: return place_of(e))
	for k: String in ["drums", "sandbags", "guns", "route", "car"]:
		if plan.has(k):
			spots[k] = list.call(plan[k] if k != "sandbags" else (plan[k] as Array).map(func(e: Array) -> Array: return e.slice(0, 2)))      # (their third number is how they're turned)
	if plan.has("route"):
		spots["landing"] = spots["route"][0]
	if plan.has("boats"):
		spots["boats"] = (plan["boats"] as Array).map(func(e: Array) -> Vector3: return _g.W(e[0], e[1], float(plan.get("water", 0.0))))
	if plan.has("waves"):
		var wave := func(e: Dictionary) -> Dictionary: return {"from": place_of(e["from"]), "to": place_of(e["to"]), "roof": e.get("roof", false)}
		if plan["waves"] is Dictionary:
			spots["waves"] = {}
			for k: String in plan["waves"]:
				spots["waves"][k] = wave.call(plan["waves"][k])
		else:
			spots["waves"] = (plan["waves"] as Array).map(wave)
	if plan.has("steps"):
		spots["steps"] = (plan["steps"] as Array).map(func(e: Dictionary) -> Dictionary: return {"n": e["n"], "pos": place_of(e["at"]), "title": e["title"], "enemies": e["enemies"]})
	if plan.has("trucks"):
		var roads := {}
		for k: String in plan["trucks"]:
			roads[k] = list.call(plan["trucks"][k])
		spots["trucks"] = roads
	for h: House in _houses:
		if h.cfg_safe_set:
			spots["safe"] = h.safe_at
			spots["safe_look"] = h.safe_look
	for k: String in plan.get("spots", {}):
		spots[k] = _spot(plan["spots"][k])
	if plan.has("machine_guns") and plan.has("areas"):
		spots["machine_guns"] = (plan["machine_guns"] as Array).map(func(e: Dictionary) -> Dictionary:
			var l: Array = e.get("look", [0, -1])
			return {"pos": _spot(e["at"]), "look": Vector3(float(l[0]), 0.0, -float(l[1])).normalized(), "place": e.get("in", ""), "floor": int(e.get("floor", 0))})
	_own_spots()


func _spot(v: Variant) -> Variant:
	if v is Dictionary:
		var h := house(v["in"])
		return h.P(v["u"], v["v"], float(v.get("floor", 0)) * h.fh) if h else Vector3.ZERO
	var a: Array = v
	if a.is_empty() or a[0] is float or a[0] is int:
		return place_of(a) if a.size() >= 2 else Vector3.ZERO
	return a.map(func(e: Variant) -> Variant: return _spot(e))


# ================================================================ finding the way
## Parts of a plan that don't change its shape: new words or pictures need no new walking map.
const WORDS := ["about", "spoken", "views", "map", "missions", "cut"]          # (cut: trees a hunt took away; the walking map still goes round them)

func _nav_key() -> String:
	var p := plan.duplicate()
	for k in WORDS:
		p.erase(k)
	return "%d|%d" % [JSON.stringify(p, "", true).hash(), nav_version()]


func _nav_user() -> String:
	return "user://" + nav_file().get_file()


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
		for path_: String in [nav_file(), _nav_user()]:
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
	_nav = nm
	_way_links()
	_own_links()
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
		var err := ResourceSaver.save(nm, nav_file() if OS.has_feature("editor") else _nav_user(), ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_warning("couldn't save the walking map (%d)" % err)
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
	nm.filter_baking_aabb = _bake_box()
	var src := NavigationMeshSourceGeometryData3D.new()
	for s: Kit.Sol in _all_solids():
		src.add_faces(s.nav_faces(), Transform3D.IDENTITY)
	_own_solids(src)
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


func _add_link(a: Vector3, b: Vector3, both: bool = true) -> void:
	var l := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(l, _map)
	NavigationServer3D.link_set_bidirectional(l, both)
	NavigationServer3D.link_set_start_position(l, a)
	NavigationServer3D.link_set_end_position(l, b)
	NavigationServer3D.link_set_enabled(l, true)
	_links.append(l)


func open_gate(_which: String) -> void:
	pass


var _nav: NavigationMesh
var _nav_gone := {}                     # pieces of it that aren't there any more

## Which pieces of the walking map lie in a box (their middles).
static func ways_in(nm: NavigationMesh, boxes: Array) -> Array:
	var out := boxes.map(func(_b: AABB) -> PackedInt32Array: return PackedInt32Array())
	if boxes.is_empty():
		return out
	var all: AABB = boxes[0]
	for b: AABB in boxes:
		all = all.merge(b)
	var vs := nm.get_vertices()
	var near := PackedByteArray()
	near.resize(vs.size())
	for k in vs.size():
		near[k] = 1 if all.has_point(vs[k]) else 0
	for k in nm.get_polygon_count():
		var p := nm.get_polygon(k)
		if near[p[0]] == 0 and near[p[1]] == 0:
			continue
		var c := Vector3.ZERO
		for i: int in p:
			c += vs[i]
		c /= p.size()
		for q in boxes.size():
			if (boxes[q] as AABB).has_point(c):
				var l: PackedInt32Array = out[q]
				l.append(k)
				out[q] = l
	return out


## A floor that has come down (a watchtower's platform and its steps): nobody plans a walk over it any more. The map takes it in
## during the next moments.
func close_ways(pieces: PackedInt32Array) -> void:
	if _nav == null or not _region.is_valid() or pieces.is_empty():
		return
	for k: int in pieces:
		_nav_gone[k] = true
	var polys: Array = _nav.get("polygons")
	var ks := _nav_gone.keys()
	ks.sort()
	ks.reverse()
	for k: int in ks:
		polys.remove_at(k)
	var nm := NavigationMesh.new()                         # (the old one belongs to the file it came from)
	nm.cell_size = NAV_CELL
	nm.cell_height = NAV_CELL_H
	nm.set_vertices(_nav.get_vertices())
	nm.set("polygons", polys)
	NavigationServer3D.region_set_use_async_iterations(_region, true)
	NavigationServer3D.region_set_navigation_mesh(_region, nm)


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
	var home := []
	for p: Vector3 in _home_spots():
		var q := _stand(p, 1.5)
		home.append(q[1] if q else -1)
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
						_try_cover(pos, (along - out * 0.55).normalized(), true, _g.place_at(_g.px(pos.x), _g.py(pos.z)), other, home)


## Is this spot out of doors on ground that can slope (not on a wall or a roof)?
func _on_slopes(p: Vector3) -> bool:
	return absf(p.y - ground_at(p.x, p.z)) < 0.6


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
	if _house_at(at + Vector3(0, 0.3, 0)) == null and _on_slopes(at):      # not on a slope too steep to kneel on
		for e: Vector2 in [Vector2(0.35, 0), Vector2(0, 0.35), Vector2(0.9, 0), Vector2(0, 0.9), Vector2(0.65, 0.65), Vector2(0.65, -0.65)]:
			if absf(ground_at(at.x + e.x, at.z + e.y) - ground_at(at.x - e.x, at.z - e.y)) > (0.34 if e.length() < 0.5 else 0.72):
				return
	if absf(at.y - pos.y) > 0.22 and _house_at(at + Vector3(0, 0.3, 0)):      # on the stairs beside it
		return
	at = _true_height(at)
	covers.append({"pos": at, "normal": Vector3(normal.x, 0, normal.z).normalized(), "high": high, "place": place if place != "" else place_name(at)})


# ================================================================ breaking things
## Everything explosions can bring down: the houses that are one thing (a watchtower, a tent: their script has breaks()), and what the
## props have put on the list.
func _set_breaks() -> void:
	breakables = Breaks.new()
	breakables.name = "Breakables"
	breakables.place = self
	add_child(breakables)
	covers = covers.duplicate(true)                          # (those that go get changed: the file they came from may still be in use)
	for h: House in _houses:
		if not h.has_method("breaks"):
			continue
		var b: Dictionary = h.call("breaks")
		if b.is_empty():
			continue
		var keep: Array = b.get("keep", [])                 # what stays standing in it (furniture), by what it's made of
		b["house"] = h.nm
		b["foot"] = h.P(h.w * 0.5, h.d * 0.5, 0.0)
		b["inner"] = AABB(Vector3(h.o.x, h.z0, h.o.z - h.d), Vector3(h.w, 1.0, h.d))
		b["legs"] = h.fh
		b["nodes"] = []
		b["bodies"] = []
		var box := AABB()
		for c: Node in (_nodes[h.id] as Node3D).get_children():
			if c is StaticBody3D:
				if not str(c.get_meta("surface", "")) in keep:
					b["bodies"].append(c)
			elif c is VisualInstance3D and (keep.is_empty() or c.name != "Things"):
				b["nodes"].append(c)
				if c is MeshInstance3D:
					box = (c as MeshInstance3D).mesh.get_aabb() if box.size == Vector3.ZERO else box.merge((c as MeshInstance3D).mesh.get_aabb())
		var low: float = (b["foot"] as Vector3).y
		b["box"] = AABB(Vector3(box.position.x, low, box.position.z), Vector3(box.size.x, box.end.y - low, box.size.z))
		b["geos"] = []
		for geo: Kit.Geo in [h.shell, h.inn, h.things, h.det]:
			if not geo.i.is_empty():
				b["geos"].append([geo.v, geo.n, geo.c, geo.t, geo.i])
		breakables.add(b)
	var yard := get_node_or_null("Outside")
	for b: Dictionary in _out.breaks:
		for r: Array in b["ranges"]:                          # [chunk, only from close by, first corner, corners, first index, indices]
			var geo: Kit.Geo = (_out.small if r[1] else _out.big)[r[0]]
			var v0: int = r[2]
			var v1: int = v0 + int(r[3])
			b["geos"].append([geo.v.slice(v0, v1), geo.n.slice(v0, v1), geo.c.slice(v0, v1), geo.t.slice(v0, v1), geo.i.slice(r[4], int(r[4]) + int(r[5])), v0])
			var mi := yard.get_node_or_null("%s_%d_%d" % ["Small" if r[1] else "Outside", (r[0] as Vector2i).x, (r[0] as Vector2i).y]) as MeshInstance3D
			if mi:
				b["draws"].append([mi.mesh, r[4], r[5]])
		b["shapes"] = _owners.get(b["tag"], [])
		if b.get("edge", false) and not _both_sides(b["box"]):
			continue                                          # there's nothing for anybody behind it: it's the end of the map
		breakables.add(b)
	for h: House in _houses:
		if h.get("loose") == null:
			continue
		for b: Dictionary in h.get("loose"):                    # parts of a house: a porch
			b["draws"] = []
			b["geos"] = []
			for r: Array in b["ranges"]:                      # [which mesh, first corner, corners, first index, indices]
				var geo: Kit.Geo = [h.shell, h.inn, h.det][r[0]]
				var v0: int = r[1]
				var v1: int = v0 + int(r[2])
				if v1 > v0:
					b["geos"].append([geo.v.slice(v0, v1), geo.n.slice(v0, v1), geo.c.slice(v0, v1), geo.t.slice(v0, v1), geo.i.slice(r[3], int(r[3]) + int(r[4])), v0])
					if _meshes[h.id][r[0]]:
						b["draws"].append([_meshes[h.id][r[0]], r[3], r[4]])
			b["shapes"] = _owners.get(b["tag"], [])
			breakables.add(b)
	_own_breaks()
	breakables.prepare_all()


## Can people walk on both sides of a fence? (That there's a way round it as well, so that nothing leads off the map: break_check.gd.)
func _both_sides(box: AABB) -> bool:
	var c := box.get_center()
	var d := Vector3(1, 0, 0) if box.size.x < box.size.z else Vector3(0, 0, 1)
	for s: float in [-1.0, 1.0]:
		var p := c + d * s * (minf(box.size.x, box.size.z) * 0.5 + 0.8)
		p.y = ground_at(p.x, p.z)
		if near(p).distance_to(p) > 0.9:
			return false
	return true


static func _wall_takes(h: House, pd: Dictionary) -> float:
	if pd["side"] == "":
		return WALL_HP["inner"]
	var feel := str(h.cfg.get("feel", h._wall_surface()))
	return WALL_HP["thin" if feel in ["wood", "metal", "sand"] else ("stone" if h._wall_surface() == "stone" or feel == "stone" else "concrete")]


## A wall against a hillside or a terrace (those that have no windows for that reason): there's nothing behind it but earth, and whoever
## went through a hole in it would be under the ground. It stays, and doesn't look as if it wouldn't.
func _earth_behind(h: House, pd: Dictionary) -> bool:
	if not pd.has("earth"):
		pd["earth"] = false
		if pd["side"] != "":
			for k: float in [0.12, 0.5, 0.88]:
				for out: float in [0.3, 1.0]:
					var p := House.fp(pd["f"], lerpf(pd["a0"], pd["a1"], k), pd["h0"], -out)
					if ground_at(p.x, p.z) > h.z0 + float(pd["h0"]) + 0.55:
						pd["earth"] = true
	return pd["earth"]


## What a hit of so much does to a wall. No grenade gives more than 190; whatever hits harder than that (a rocket right on it, a bomb pack)
## goes deeper.
static func _wall_hurt(hurt: float) -> float:
	return hurt * (1.0 + 0.75 * clampf((hurt - 192.0) / 50.0, 0.0, 1.0))


## power = the bomb's damage where it goes off, falling to nothing at `radius`: a grenade (190) breaks glass, inner walls and boards, two of
## them concrete, three stone; a rocket or a bomb pack opens any of them at once. A wall that's hurt shows it (wall_cracks.gd).
func blast(p: Vector3, radius: float, power: float) -> int:
	var broke := breakables.blast(p, radius, power) if breakables else 0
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
			var hurt := _wall_hurt(power * (1.0 - d / radius))
			if hurt < 45.0 or _earth_behind(h, pd):        # too far away to do more than rattle it, or a cellar wall
				continue
			var need := _wall_takes(h, pd)
			pd["hurt"] = float(pd.get("hurt", 0.0)) + hurt
			if float(pd["hurt"]) >= need:
				hit.append(pd)
			elif float(pd["hurt"]) >= need * 0.3:
				var stage := 2 if float(pd["hurt"]) >= need * 0.55 else 1
				if stage > int(pd.get("cracks", 0)):
					pd["cracks"] = stage
					_todo.append([h, pd, p, stage])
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


var _cracked: Array = []                # walls with cracks drawn on them, the oldest first

func _draw_cracks(h: House, pd: Dictionary, p: Vector3, stage: int) -> void:
	if pd["broken"] or int(pd["cracks"]) != stage:
		return
	breakables.cracked(p)
	if DisplayServer.get_name() == "headless":
		return
	_no_cracks(pd)
	var mi := MeshInstance3D.new()
	mi.mesh = Cracks.draw(h, pd, p, stage, _rng).mesh(Kit.material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	(_nodes[h.id] as Node3D).add_child(mi)
	pd["crack_node"] = mi
	_cracked.append(pd)
	if _cracked.size() > CRACKS:
		_no_cracks(_cracked[0])


func _no_cracks(pd: Dictionary) -> void:
	_cracked.erase(pd)
	if pd.get("crack_node") != null and is_instance_valid(pd["crack_node"]):
		(pd["crack_node"] as Node).queue_free()
	pd["crack_node"] = null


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
	var pane = _glass_bodies.get(h.id)
	var gb: StaticBody3D = pane if is_instance_valid(pane) else null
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
	_no_cracks(pd)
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
	var had = _broken_bodies.get(h.id)          # (it may have gone with the house's old node)
	var body: StaticBody3D = had if is_instance_valid(had) else null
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
	# (if somebody fits through: a cupboard may stand behind it, and then your team walked against it for ten minutes)
	var play := maxf(0.0, hw - 0.42)
	for off: float in [0.0, -0.4, 0.4, -0.8, 0.8]:
		if absf(off) > play:
			continue
		var ia := House.fp(f, c + off, h0, -0.95)
		var ib := House.fp(f, c + off, h0, th + 0.95)
		if pd["side"] != "":
			ia.y = ground_at(ia.x, ia.z)
		if absf(ia.y - ib.y) < 0.3 and _fits_through(ia, ib):
			_add_link(ia, ib)
			break


## Can somebody walk straight from one place to the other?
func _fits_through(a: Vector3, b: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1 | 256
	for k in 7:
		q.transform = Transform3D(Basis(), a.lerp(b, k / 6.0) + Vector3(0, 1.08, 0))
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return false
	return true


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


# ================================================================ the map (M)
const MAP_LAND := Color(0.175, 0.2, 0.165)
const MAP_WATER := Color(0.075, 0.135, 0.185)
const MAP_STONE := Color(0.4, 0.39, 0.36)
const MAP_LIKE := {"stone": Color(0.4, 0.39, 0.36), "concrete": Color(0.36, 0.36, 0.35), "wood": Color(0.42, 0.34, 0.25), "gravel": Color(0.27, 0.255, 0.21), "sand": Color(0.5, 0.45, 0.33),
	"grass": Color(0.2, 0.235, 0.17), "metal": Color(0.33, 0.36, 0.37), "water": Color(0.075, 0.135, 0.185)}

## The part of the plan worth showing: "map": [x0, y0, x1, y1], or all of it.
func map_rect() -> Rect2:
	var m: Array = plan.get("map", [0.0, 0.0, plan["size"][0], plan["size"][1]])
	return Rect2(float(m[0]), float(m[1]), float(m[2]) - float(m[0]), float(m[3]) - float(m[1]))


## Everything the map draws under the names and the dots, in drawing order, in plan metres:
##   {"kind": "poly", "pts", "color"}, {"kind": "line", "pts", "w", "color", "steps"}, {"kind": "circle", "at", "r", "color"},
##   {"kind": "house", "rect": [x, y, w, d], "floors"}
## A place with more to show (a tram, a bridge) extends this and adds to what super gives.
func map_shapes() -> Array:
	var out := []
	var all := map_rect().grow(60.0)
	var box := func(r: Rect2) -> Array:
		return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]
	var coast: Array = (plan.get("land", {}) as Dictionary).get("coast", [])
	out.append({"kind": "poly", "pts": box.call(all), "color": MAP_LAND if coast.is_empty() else MAP_WATER})
	if coast:
		var pts := [[all.position.x, Ground.along(coast, all.position.x)]]
		for c: Array in coast:
			if float(c[0]) > all.position.x and float(c[0]) < all.end.x:
				pts.append([c[0], c[1]])
		pts.append_array([[all.end.x, Ground.along(coast, all.end.x)], [all.end.x, all.end.y], [all.position.x, all.end.y]])
		out.append({"kind": "poly", "pts": pts, "color": MAP_LAND})
	for v: Dictionary in (plan.get("land", {}) as Dictionary).get("valleys", []):
		out.append({"kind": "line", "pts": v["pts"], "w": v["w"], "color": MAP_LAND.lightened(0.08), "steps": false})
	if _g.get("_areas") != null:
		for a: Dictionary in _g._areas:
			var r: Array = a["r"]
			var q := Rect2(r[0], r[1], float(r[2]) - float(r[0]), float(r[3]) - float(r[1])).intersection(all)
			if q.size.x <= 0.0 or q.size.y <= 0.0:
				continue
			var c: Color = MAP_LIKE.get(a["solid"], MAP_STONE)
			if a["kind"] == "square":
				c = c.lightened(0.08)
			elif a["kind"] == "":
				c = c.darkened(0.22)
			var h: PackedFloat64Array = a["h"]
			if a["steps"] and absf(h[0] - h[2]) > 0.3:
				var north := absf(h[0] - h[3]) > absf(h[0] - h[1])
				var m := q.get_center()
				out.append({"kind": "line", "pts": [[m.x, q.position.y], [m.x, q.end.y]] if north else [[q.position.x, m.y], [q.end.x, m.y]], "w": q.size.x if north else q.size.y, "color": c, "steps": true})
			else:
				out.append({"kind": "poly", "pts": box.call(q), "color": c})
	for p: Dictionary in _g.paths:
		out.append({"kind": "line", "pts": Array(p["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": p["w"], "color": MAP_STONE, "steps": p.get("steps", false)})
	for d: Array in plan.get("decks", []):
		out.append({"kind": "poly", "pts": box.call(Rect2(d[0], d[1], d[2], d[3])), "color": MAP_LIKE["wood"]})
	for h: House in _houses:
		out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	return out


## Names on the map: {"at": [x, y], "text", "size": "house" | "street" | "big", "turn": bool, "room": metres it may take}.
func map_names() -> Array:
	var out := []
	var all := map_rect()
	for a: Dictionary in plan.get("areas", []):
		if a.has("name") and str(a.get("kind", "")) in ["square", "quay", "terrace", "fort", "beach", "yard"]:
			var r: Array = a["rect"]
			var q := Rect2(r[0], r[1], r[2], r[3]).intersection(all)
			if q.size.x > 6.0 and q.size.y > 3.0:
				out.append({"at": [q.get_center().x, q.get_center().y], "text": a["name"], "size": "big", "turn": false, "room": q.size.x})
	for s: Dictionary in plan.get("streets", []):
		var pts: Array = s["pts"]
		var best := 0.0
		var m := {}
		for up in 2:                                        # its longest straight run inside the map
			var line := []
			for k in pts.size():
				var p := Vector2(pts[k][0], pts[k][1])
				if line and absf(p[1 - up] - (line[-1] as Vector2)[1 - up]) > 0.01:
					line = [p]
					continue
				line.append(p)
				var a: float = clampf((line[0] as Vector2)[up], all.position[up], all.end[up])
				var b: float = clampf(p[up], all.position[up], all.end[up])
				if absf(b - a) > best and p[1 - up] > all.position[1 - up] and p[1 - up] < all.end[1 - up]:
					best = absf(b - a)
					var c := Vector2.ZERO
					c[up] = (a + b) * 0.5
					c[1 - up] = p[1 - up]
					m = {"at": [c.x, c.y], "text": s["name"], "size": "street", "turn": up == 1, "room": best}
		if m:
			out.append(m)
	for h: House in _houses:
		out.append({"at": [h.x + h.w * 0.5, h.y + h.d * 0.5], "text": h.nm, "size": "house", "turn": false, "room": h.w - 0.6})
	return out
