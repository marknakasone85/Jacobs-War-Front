extends "res://scripts/line/place_base.gd"
## Level 3, "Avalanche Station": a mountain in snow, built from design/avalanche.json. What's general is in place_base.gd; its
## own: one smooth skin of snow for ground (place_avalanche_ground.gd), houses with steep snowy roofs (place_avalanche_house.gd),
## rooms and tunnels inside the mountain (place_avalanche_room.gd: to the rest of the game they're houses with one floor),
## props (place_avalanche_props.gd), materials (place_avalanche_look.gd) and light (light_avalanche.gd).
##   open_gate("tunnel_door")       the steel door in the rock flies open; path() goes through it from then on
##   wreck("dish")                  the radar dish falls over towards the south (2.6 s) and stays lying there: looks only, people
##                                  can walk through it (the walking map doesn't know it fell)
##   props: tunnel_door, dish (Node3D with "Tip/Head", which turns)
##   Cabins: the points of cabin_way and cabin_out are where the middle of a cabin's FLOOR goes; the cable is 5 m above.
## After changing its shape in code raise nav_version() and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=avalanche --bake
## (the check gets the tunnel door open from the start: it wants to walk everywhere. --shut keeps it shut.)

const OwnGround := preload("res://scripts/line/place_avalanche_ground.gd")
const OwnProps := preload("res://scripts/line/place_avalanche_props.gd")
const Chalet := preload("res://scripts/line/place_avalanche_house.gd")
const Room := preload("res://scripts/line/place_avalanche_room.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")


var _rooms: Array = []                  # Room objects (they're in _houses too, after the real houses)
var _room_of := {}                      # node name -> Room
var _head: Node3D
var _door: Node3D
var _for_nav := false


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func _home_spots() -> Array:
	var out := [place_of(plan["route"][0])]
	for r: Room in _rooms:
		if r.nm in ["Main Tunnel", "Upper Tunnel"]:
			out.append(r.P(r.w * 0.5, r.d * 0.5, 0.0))
	return out


func build(p: Dictionary, q: int) -> void:
	for k in 2:                                                    # (site_props.gd keeps the trees it knows in here)
		var tree := (Trees.tree_mesh("snow", k) as ArrayMesh).duplicate() as ArrayMesh
		for s in tree.get_surface_count():                         # they stay thick for longer
			var m := tree.surface_get_material(s).duplicate() as ShaderMaterial
			m.set_shader_parameter("lod_keep", 0.90)
			m.set_shader_parameter("lod_grow", 1.05)
			tree.surface_set_material(s, m)
		Props._tree_mesh[["spruce_snow", "fir_snow"][k]] = tree
	Props._tree_mesh["fir_far"] = OwnProps.far_tree()
	Snow.outdoor()
	super.build(p, q)
	if keep_shapes and not "--shut" in OS.get_cmdline_user_args():
		open_gate("tunnel_door")
		NavigationServer3D.map_set_use_async_iterations(_map, false)
		NavigationServer3D.map_force_update(_map)
		NavigationServer3D.map_set_use_async_iterations(_map, true)


# ================================================================ houses and rooms
func _own_plan() -> void:
	var rows: Array = plan["buildings"]
	for k in rows.size():
		var h := Chalet.new()
		h.setup(_g, rows[k], k, false)
		_houses[k] = h
	var by := {}
	for e: Dictionary in plan["inside"]["rooms"]:
		var r := Room.new()
		r.setup_room(_g, e, _houses.size())
		_houses.append(r)
		_rooms.append(r)
		by[e["name"]] = r
		_room_of[r.nm.replace("'", "").replace(" ", "")] = r
	for e: Array in plan["inside"]["doors"]:
		var b: Room = by[e[1]]
		var style := str(e[5]) if e.size() > 5 else ""
		if str(e[0]) == "":                                        # out into the open, southwards
			b.ways.append({"side": "S", "at": float(e[2]) - b.x, "w": float(e[3]), "b0": 0.0, "b1": float(e[4]), "gap": float(e[6]), "z1": b.z0, "style": style, "mine": true, "out": true})
			continue
		var a: Room = by[e[0]]
		var at_ := float(e[2])
		var in_x := at_ > maxf(a.x, b.x) and at_ < minf(a.x + a.w, b.x + b.w) and (b.y >= a.y + a.d or a.y >= b.y + b.d)
		var sides := []
		var gap := 0.0
		if in_x:
			sides = ["N", "S"] if b.y > a.y else ["S", "N"]
			gap = b.y - a.y - a.d if b.y > a.y else a.y - b.y - b.d
		else:
			sides = ["E", "W"] if b.x > a.x else ["W", "E"]
			gap = b.x - a.x - a.w if b.x > a.x else a.x - b.x - b.w
		for k in 2:
			var me: Room = [a, b][k]
			var other: Room = [b, a][k]
			me.ways.append({"side": sides[k], "at": at_ - (me.x if in_x else me.y), "w": float(e[3]), "b0": 0.0, "b1": float(e[4]), "gap": gap, "z1": other.z0, "style": style, "mine": k == 0})
	for e: Array in plan["inside"]["windows"]:
		var r: Room = by[e[0]]
		r.ways.append({"side": e[1], "at": float(e[2]) - (r.x if e[1] in ["S", "N"] else r.y), "w": float(e[3]), "b0": float(e[4]), "b1": float(e[5]), "gap": float(e[6]), "z1": r.z0, "style": "steel", "mine": true, "window": true})


func _room_at(p: Vector3) -> Room:
	for r: Room in _rooms:
		if p.x > r.o.x - 0.25 and p.x < r.o.x + r.w + 0.25 and p.z < r.o.z + 0.25 and p.z > r.o.z - r.d - 0.25 and p.y > r.z0 - 0.6 and p.y < r.z0 + r.top:
			return r
	for r: Room in _rooms:
		if r.in_way(p):
			return r
	return null


func _house_at(p: Vector3, grow: float = 0.0) -> House:
	var r := _room_at(p)
	if r:
		return r
	var h := super._house_at(p, grow)
	return null if h is Room else h


## The walking map's heights are a little rough; in a tunnel the floor is where the plan says.
func _true_height(p: Vector3) -> Vector3:
	var r := _room_at(p + Vector3(0, 0.3, 0))
	if r and not r.row.get("shaft", false):
		return Vector3(p.x, r.z0, p.z) if absf(p.y - r.z0) < 0.3 else p
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))       # (never exactly on an edge of the snow's triangles: a ray slips through)


# ================================================================ meshes and materials
func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, mat, far, shadow)
	if mi == null:
		return null
	var kind := nm.split("_")[0]
	var r: Room = _room_of.get(str(parent.name))
	if r:
		if kind in ["Inside", "Things"]:
			mi.material_override = Snow.rock(Room.lamp_colour(str(r.row.get("light", "white"))))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind == "Glass":
			mi.material_override = Snow.panes(false)
		else:
			mi.material_override = Snow.outdoor()
	elif kind == "Glass":
		var lit := false
		for h: House in _houses:
			if _nodes.get(h.id) == parent:
				lit = float(h.cfg.get("lit", 0.5)) > 0.4
		mi.material_override = Snow.panes(lit)
	elif not kind in ["Inside", "Things"]:
		mi.material_override = Snow.outdoor()
		if kind == "Hills":                                        # (the land outside the map: its shadows never reach us)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _own_nodes() -> void:
	var land: Node3D = get_node("Land")
	var tiles: Dictionary = (_g as OwnGround).tiles
	for key: Vector2i in tiles:
		_add_mesh(land, "Snow_%d_%d" % [key.x, key.y], tiles[key], Kit.material())
		if not keep_shapes:
			(tiles[key] as Kit.Geo).wipe()
	var far := _add_mesh(land, "Peaks", (_out as OwnProps).peaks, Snow.peaks(), 0.0, false)
	far.material_override = Snow.peaks()
	# the dish
	var ds := OwnProps.dish_node()
	ds.name = "Dish"
	add_child(ds)
	ds.position = place_of(plan["dish"])
	ds.rotation.y = 0.0
	props["dish"] = ds
	_head = ds.get_node("Tip/Head")
	var body := Kit.Sol.new()
	_dish_solids(body, Vector3.ZERO, true, false)
	Kit.bodies(body, ds, 1, {})
	var legs := Node3D.new()                                       # (gone once it has fallen)
	legs.name = "Standing"
	ds.add_child(legs)
	body = Kit.Sol.new()
	_dish_solids(body, Vector3.ZERO, false, true)
	Kit.bodies(body, legs, 1, {})
	for mi: MeshInstance3D in ds.find_children("*", "MeshInstance3D", true, false):
		stats["tris"] = int(stats["tris"]) + (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	# the door in the rock
	var way: Array = plan["inside"]["doors"][0]
	_door = OwnProps.door_node(float(way[3]), float(way[4]))
	_door.name = "TunnelDoor"
	add_child(_door)
	_door.position = _g.W(float(way[2]), 173.6, 42.0)
	var wall := StaticBody3D.new()
	wall.name = "Shut"
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(float(way[3]), float(way[4]), 0.3))
	cs.position = Vector3(0, float(way[4]) * 0.5, 0)
	wall.add_child(cs)
	_door.add_child(wall)
	_gates["tunnel_door"] = _door
	props["tunnel_door"] = _door
	# inside the mountain the sky gives no light: people and guns there get it from these instead
	if quality > 0:
		for e: Array in [[124.0, 175.0, 151.5, 191.5, 41.5, 46.0], [100.0, 186.8, 151.5, 212.0, 41.5, 49.3], [84.0, 175.8, 110.0, 217.0, 46.6, 51.0]]:
			var pr := ReflectionProbe.new()
			pr.size = Vector3(float(e[2]) - float(e[0]), float(e[5]) - float(e[4]), float(e[3]) - float(e[1]))
			add_child(pr)
			pr.position = _g.W((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5, (float(e[4]) + float(e[5])) * 0.5)
			pr.interior = true
			pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
			pr.ambient_color = Color(0.62, 0.68, 0.76)
			pr.ambient_color_energy = 0.42
			pr.intensity = 0.25
			pr.max_distance = 30.0
			pr.update_mode = ReflectionProbe.UPDATE_ONCE


func _dish_solids(s: Kit.Sol, at_: Vector3, feet: bool, legs: bool) -> void:
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c := at_ + Vector3(e.x * 3.6, 0, e.y * 3.6)
		if feet:
			s.cbox(c + Vector3(0, 0.1, 0), Vector3(1.5, 0.9, 1.5), 0.0, "concrete")
		if legs:
			s.cbox(c + Vector3(-e.x * 0.12, 1.6, -e.y * 0.12), Vector3(0.75, 2.4, 0.75), 0.0, "metal")
	if legs:
		s.cbox(at_ + Vector3(0, 1.2, -0.9), Vector3(2.2, 2.4, 1.4), 0.0, "metal")


# ================================================================ the walking map
func _all_solids() -> Array:
	var out := super._all_solids()
	if _for_nav:                                                   # nobody walks outside the edges: leave that ground out
		out[1] = _walked_ground()
		out[2] = _wider(_out.sol)
		out = out.filter(func(s: Kit.Sol) -> bool: return s.count() > 0)
	return out


## Things out of doors, 10 cm wider all round: on a slope nobody slides past the corner of a box with a finger's breadth to spare.
func _wider(s: Kit.Sol) -> Kit.Sol:
	var out := Kit.Sol.new()
	out.hulls = s.hulls
	out.faces = s.faces
	for nm: String in s.boxes:
		out.boxes[nm] = (s.boxes[nm] as Array).map(func(b: Array) -> Array:
			var z: Vector3 = b[1]
			return [b[0], z + Vector3(0.2, 0.0, 0.2) if z.y > 0.3 and maxf(z.x, z.z) < 9.0 else z, b[2], b[3]])
	return out


## The snow inside the plan's edges and a little round them.
func _walked_ground() -> Kit.Sol:
	var fields := []                                               # the parts of the plan people can get to
	for l: Array in plan["walked"]:
		fields.append(PackedVector2Array(l.map(func(e: Array) -> Vector2: return Vector2(e[0], e[1]))))
	var ridge: Dictionary = (_g as OwnGround)._ridge
	var out := Kit.Sol.new()
	for nm: String in _sol_nature.faces:
		var f: PackedVector3Array = _sol_nature.faces[nm]
		var kept := PackedVector3Array()
		for k in range(0, f.size(), 3):
			var c := (f[k] + f[k + 1] + f[k + 2]) / 3.0
			var p := Vector2(_g.px(c.x), _g.py(c.z))
			var ok := false
			for q: PackedVector2Array in fields:
				if Geometry2D.is_point_in_polygon(p, q):
					ok = true
					break
			if ok or p.x > 128.0 and p.y > 100.0 and p.y < 218.0 and _g.on_path(ridge, p).x < 3.9:
				kept.append_array(PackedVector3Array([f[k], f[k + 1], f[k + 2]]))
		out.add_faces(nm, kept)
	return out


func _bake() -> NavigationMesh:
	_for_nav = true
	var nm := super._bake()
	_for_nav = false
	return nm


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var s := Kit.Sol.new()
	_dish_solids(s, place_of(plan["dish"]), true, true)
	var way: Array = plan["inside"]["doors"][0]
	s.cbox(_g.W(float(way[2]), 173.6, 43.3), Vector3(float(way[3]) + 0.4, 2.8, 0.3), 0.0, "metal")
	for h: House in _houses:                                       # paths keep a hand's breadth more away from the outside of the houses
		if h is Room:
			continue
		for side: String in ["S", "N", "W", "E"]:
			var f := h._frame(side)
			var n: int = h.nu if side in ["S", "N"] else h.nv
			var bl: float = h.bw if side in ["S", "N"] else h.bh
			for i in n:
				var door := false
				for k in h.floors:
					door = door or str(h._opening(k, side, i).get("kind", "")) in ["door", "wide", "gate", "balcony"]
				if not door:
					var a := House.fp(f, i * bl - (0.09 if i == 0 else 0.0), -4.0, -0.09)
					var b := House.fp(f, (i + 1) * bl + (0.09 if i == n - 1 else 0.0), h.floors * h.fh - 1.2, 0.05)
					s.cbox((a + b) * 0.5, (b - a).abs(), 0.0, "stone")
	src.add_faces(s.nav_faces(), Transform3D.IDENTITY)
	var fill := PackedVector3Array()                               # a steep zigzag over every room and way: nobody stands up there
	for r: Room in _rooms:
		if not r.row.get("shaft", false):
			_zigzag(fill, Vector3(r.o.x, r.z0 + r.top + 0.5, r.o.z - r.d), Vector3(r.o.x + r.w, 0, r.o.z))
		for w: Dictionary in r.ways:
			if w["mine"] and not w.get("window", false):
				var c := r._way_ends(w)
				var lo := (c[0] as Vector3).min(c[2])
				var hi := (c[0] as Vector3).max(c[2])
				_zigzag(fill, Vector3(lo.x, hi.y + float(w["b1"]) + 0.5, lo.z), hi)
	src.add_faces(fill, Transform3D.IDENTITY)


func _zigzag(f: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var x0 := a.x - 0.9
	var x1 := b.x + 0.9
	var z0 := a.z - 0.9
	var z1 := b.z + 0.9
	var n := maxi(1, roundi((x1 - x0) / 1.6))
	for k in n * 2:
		var p := lerpf(x0, x1, k / (n * 2.0))
		var q := lerpf(x0, x1, (k + 1) / (n * 2.0))
		var hp := a.y + (0.0 if k % 2 == 0 else 1.5)
		var hq := a.y + (1.5 if k % 2 == 0 else 0.0)
		f.append_array(PackedVector3Array([Vector3(p, hp, z0), Vector3(q, hq, z0), Vector3(q, hq, z1), Vector3(p, hp, z0), Vector3(q, hq, z1), Vector3(p, hp, z1)]))


## Rooms have posts and cover like houses have, but no corners to stand round.
func _find_posts(nm: NavigationMesh) -> void:
	var all := _houses
	var solids := _all_solids()
	_houses = all.filter(func(h: House) -> bool: return not h is Room)
	for r: Room in _rooms:
		_out.posts.append_array(r.posts)
		_out.cover_boxes.append_array(r.cover_boxes)
	_grid_from = solids
	super._find_posts(nm)
	_grid_from = []
	_houses = all

var _grid_from: Array = []

func _grid_boxes() -> void:
	super._grid_boxes()
	if _grid_from.is_empty():
		return
	for r: Room in _rooms:                                         # (while the rooms are out of _houses)
		for surf in r.sol.boxes:
			for b: Array in r.sol.boxes[surf]:
				var c: Vector3 = b[0]
				var e := Vector2((b[1] as Vector3).x, (b[1] as Vector3).z).length() * 0.5 + 0.4
				if e > 30.0 and (b[1] as Vector3).y < 1.5:
					continue
				for gx in range(floori((c.x - e) / 4.0), floori((c.x + e) / 4.0) + 1):
					for gz in range(floori((c.z - e) / 4.0), floori((c.z + e) / 4.0) + 1):
						var key := Vector2i(gx, gz)
						if not _box_grid.has(key):
							_box_grid[key] = []
						_box_grid[key].append(b)


# ================================================================ names and spots
func _fill_grounds() -> void:
	for a: Dictionary in plan.get("yards", []):
		if a.has("name") and a.has("kind"):
			var r: Array = a["rect"]
			_place(a["name"], a["kind"], r[0], r[1], float(r[0]) + float(r[2]), float(r[1]) + float(r[3]), float(a["h"]), float(a["h"]) + 5.0)


func _own_spots() -> void:
	spots["machine_guns"] = (plan["machine_guns"] as Array).map(func(e: Dictionary) -> Dictionary:
		var l: Array = e.get("look", [0, -1])
		return {"pos": _spot(e["at"]), "look": Vector3(float(l[0]), 0.0, -float(l[1])).normalized(), "place": e.get("in", ""), "floor": int(e.get("floor", 0))})
	if keep_shapes:                                                # (only for the check: nobody walks along a cable)
		for k: String in ["cabin_way", "cabin_out"]:
			spots[k] = PackedVector3Array(spots[k])
	spots["mounts"] = (plan["mounts"] as Array).map(func(e: Array) -> Vector3: return at(e[0], e[1]))


# ================================================================ things that change
func _process(dt: float) -> void:
	super._process(dt)
	if _head and is_instance_valid(_head):
		_head.rotate_y(dt * 0.32)


func open_gate(which: String) -> void:
	if which != "tunnel_door" or not _gates.has(which):
		return
	_gates.erase(which)
	var c := _door.position
	_door.get_node("Shut").free()
	for s: float in [-1.0, 1.0]:                                   # both wings swing in and hang there, bent
		var wing: Node3D = _door.get_node("Left" if s < 0.0 else "Right")
		var to := Vector3(0.05, s * deg_to_rad(-96.0), s * 0.06)
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			var tw := create_tween()
			tw.tween_property(wing, "rotation", to, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		else:
			wing.rotation = to
	var a := near(c + Vector3(0, 0, 1.0))
	var b := near(c + Vector3(0, 0, -1.2))
	_add_link(a, b)


## "dish": two of its legs are gone: it tips over to the south, slowly at first, and stays lying across the plateau.
func wreck(what: String, _i: int = 0) -> void:
	if what != "dish" or _head == null:
		return
	var head := _head
	_head = null
	var ds: Node3D = props["dish"]
	ds.get_node("Standing").free()
	var tip: Node3D = ds.get_node("Tip")
	var to := Vector3(deg_to_rad(97.0), 0.0, 0.05)
	var face := roundf(head.rotation.y / TAU) * TAU                # it swings round while it falls and ends up on its back
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_property(tip, "rotation", Vector3(0.10, 0.0, 0.01), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(tip, "rotation", to, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(tip, "rotation", to - Vector3(0.05, 0, 0), 0.16)
		tw.tween_property(tip, "rotation", to, 0.22)
		create_tween().tween_property(head, "rotation:y", face, 2.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tip.rotation = to
		head.rotation.y = face


# ================================================================ the map (M)
const MAP_SNOW := Color(0.40, 0.435, 0.475)
const MAP_WOOD := Color(0.235, 0.29, 0.30)
const MAP_LANE := Color(0.56, 0.60, 0.64)
const MAP_ROCK := Color(0.215, 0.225, 0.245)
const MAP_ROOM := Color(0.36, 0.33, 0.29)

func map_shapes() -> Array:
	var all := map_rect().grow(60.0)
	var box := func(r: Rect2) -> Array: return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]
	var out := [{"kind": "poly", "pts": box.call(all), "color": MAP_WOOD}]
	for l: Array in plan["walked"]:
		out.append({"kind": "poly", "pts": l, "color": MAP_SNOW})
	out.append({"kind": "poly", "pts": [[86, 174], [152, 174], [152, 196], [140, 208.5], [84, 208.5], [84, 186]], "color": MAP_ROCK})
	for p: Dictionary in _g.paths:
		out.append({"kind": "line", "pts": Array(p["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": p["w"], "color": MAP_LANE, "steps": p.get("steps", false)})
	for a: Dictionary in plan["yards"]:
		if a.has("name"):
			out.append({"kind": "poly", "pts": box.call(Rect2(a["rect"][0], a["rect"][1], a["rect"][2], a["rect"][3])), "color": MAP_LANE if a["name"] != "the plateau" else MAP_SNOW.lightened(0.10)})
	for d: Array in plan["decks"]:
		out.append({"kind": "poly", "pts": box.call(Rect2(d[0], d[1], d[2], d[3])), "color": MAP_LIKE["concrete"]})
	for e: Array in plan["ice"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": float(e[2]) * 0.9, "color": Color(0.45, 0.62, 0.74)})
	for r: Room in _rooms:
		for w: Dictionary in r.ways:
			if w["mine"] and not w.get("window", false):
				var c := r._way_ends(w)
				var a := ((c[0] as Vector3) + (c[1] as Vector3)) * 0.5
				var b := ((c[2] as Vector3) + (c[3] as Vector3)) * 0.5
				out.append({"kind": "line", "pts": [[_g.px(a.x), _g.py(a.z)], [_g.px(b.x), _g.py(b.z)]], "w": float(w["w"]), "color": MAP_ROOM, "steps": absf(float(w["z1"]) - r.z0) > 1.0})
		out.append({"kind": "poly", "pts": box.call(Rect2(r.x, r.y, r.w, r.d)), "color": MAP_ROOM if r.z0 < 45.0 else MAP_ROOM.lightened(0.10)})
	for h: House in _houses:
		if not h is Room:
			out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	var ds: Array = plan["dish"]
	out.append({"kind": "circle", "at": [ds[0], ds[1]], "r": 5.0, "color": Color(0.70, 0.72, 0.74)})
	for key: String in ["cabin_way", "cabin_out"]:
		var w: Array = plan["spots"][key]
		out.append({"kind": "line", "pts": w.map(func(e: Array) -> Array: return [e[0], e[1]]), "w": 0.5, "color": Color(0.12, 0.13, 0.14), "steps": false})
	return out


func map_names() -> Array:
	var out := super.map_names().filter(func(e: Dictionary) -> bool: return not str(e["text"]) in ["Cross Tunnel", "North Tunnel", "Upper Tunnel", "Main Tunnel", "the stairs up"])
	for a: Dictionary in plan["yards"]:
		if a.has("name") and a.has("kind"):
			var r: Array = a["rect"]
			out.append({"at": [float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5], "text": a["name"], "size": "big", "turn": false, "room": float(r[2])})
	for p: Dictionary in _g.paths:
		if not p.get("steps", false):
			var c: Vector2 = _g.path_at(p, float(p["len"]) * 0.5)
			out.append({"at": [c.x, c.y], "text": p["name"], "size": "street", "turn": false, "room": 24.0})
	return out
