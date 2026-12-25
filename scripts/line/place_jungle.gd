extends "res://scripts/line/place_base.gd"
## Level 7, "Sloth Border": a border river in the Amazon at half past six in the morning, a painted village on stilts, tunnels
## under the river, and the Colonel's camp where the forest is being flattened; built from design/jungle.json. What's general is
## in place_base.gd; its own:
##   place_jungle_ground.gd   forest floor, river, creek, the plain under the village     place_jungle_look.gd    how it all looks
##   place_jungle_house.gd    houses on stilts, the camp's huts, the cellars; _round (the big hut), _boat (the houseboat)
##   place_jungle_tunnel.gd   rooms and passages under the ground                          place_jungle_plants.gd  what grows
##   place_jungle_props.gd    boardwalks, bridges, canoes, trees, signs, the camp's things light_jungle.gd         sun and sky
##   place_jungle_birds.gd    macaws over the river and on the rails (looks only)
##
## THINGS THE MISSION CHANGES
##   fell("dozer0".."dozer2" / "fuel0" / "fuel1")   it's a burnt-out wreck from then on. wreck("dozer", i), wreck("fuel", i): the same
## SPOTS of its own: leaves (where each leafy twig hangs, 2.3 m up; you stand under it), dozers and fuel (where you stand to plant a
##         bomb), all others from the plan
## WATER   the tunnels lie deeper than the river, so this place pulls people out of the water itself (_physics_process): the game's
##         own rule ("deeper than 1.7 m under the water = back on dry land") would throw everybody out of the tunnels.
## After changing its shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=jungle --bake

const OwnGround := preload("res://scripts/line/place_jungle_ground.gd")
const OwnProps := preload("res://scripts/line/place_jungle_props.gd")
const Forest := preload("res://scripts/line/place_jungle_look.gd")
const Plants := preload("res://scripts/line/place_jungle_plants.gd")
const Room := preload("res://scripts/line/place_jungle_tunnel.gd")
const Birds := preload("res://scripts/line/place_jungle_birds.gd")
const MAKES := {
	"stilt": preload("res://scripts/line/place_jungle_house.gd"), "camp": preload("res://scripts/line/place_jungle_house.gd"), "cellar": preload("res://scripts/line/place_jungle_house.gd"),
	"round": preload("res://scripts/line/place_jungle_round.gd"), "houseboat": preload("res://scripts/line/place_jungle_boat.gd"),
	"tent": preload("res://scripts/line/place_gorilla_tent.gd"), "lookout": preload("res://scripts/line/place_airfield_lookout.gd"),
}
const DEEP := -1.7                         # whoever is lower than this in the river climbs out where they fell in
const BOTTOM := -9.0                       # and lower than this is under the tunnels

var garden: Plants
var _rooms: Array = []                     # the tunnels' rooms (they're in _houses too, after the real houses)
var _room_of := {}                         # node name -> Room
var _baking := false


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


# ================================================================ houses and tunnels
func _own_plan() -> void:
	var lines := _house_lines()
	var by := {}
	for k in _houses.size():
		var h: House = _houses[k]
		var make_ := str(h.cfg.get("make", ""))
		if MAKES.has(make_):
			var own: House = (MAKES[make_] as GDScript).new()
			own.setup(_g, lines[k][0], k, lines[k][1])
			_houses[k] = own
		by[_houses[k].nm] = _houses[k]
	for e: Dictionary in plan["tunnels"]["rooms"]:
		var r := Room.new()
		r.setup_room(_g, e, _houses.size())
		_houses.append(r)
		_rooms.append(r)
		by[r.nm] = r
		_room_of[r.nm.replace(" ", "")] = r
	for e: Array in plan["tunnels"]["doors"]:
		var up := str(e[0]).begins_with("cellar:")
		var a: House = by[str(e[0]).trim_prefix("cellar:")]
		var b: House = by[e[1]]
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
			var me: House = [a, b][k]
			var other: House = [b, a][k]
			if me is Room:
				(me as Room).ways.append({"side": sides[k], "at": at_ - (me.x if in_x else me.y), "w": float(e[3]), "b0": 0.0, "b1": float(e[4]), "gap": gap, "z1": other.z0, "style": "", "mine": k == 0 or up})


func _room_at(p: Vector3) -> Room:
	if p.y > 1.8:
		return null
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
	for h: House in _houses:
		if h is Room:
			break
		if p.x > h.o.x - grow and p.x < h.o.x + h.w + grow and p.z < h.o.z + grow and p.z > h.o.z - h.d - grow and p.y > h.z0 - 0.6 and p.y < h.z0 + h.floors * h.fh + 9.0:
			return h
	return null


## The way up to a cellar isn't "the roof" of the room it starts in.
func floor_of(p: Vector3) -> int:
	return 0 if _room_at(p) else super.floor_of(p)


## The walking map's heights are a little rough; in a tunnel the floor is where the plan says.
func _true_height(p: Vector3) -> Vector3:
	var r := _room_at(p + Vector3(0, 0.3, 0))
	if r:
		return Vector3(p.x, r.z0, p.z) if absf(p.y - r.z0) < 0.3 else p
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))       # (never exactly on an edge of the ground's triangles: a ray slips through)


# ================================================================ meshes and nodes
func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, mat, far, shadow)
	if mi and _room_of.has(str(parent.name)):
		mi.material_override = Forest.tunnel()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif mi and nm in ["Inside", "Things", "Detail"]:                # the walls and roofs throw the shadows: that's enough
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi and far > 0.0 and nm in ["Inside", "Detail", "Glass"]:       # in a forest nobody sees a door handle at a hundred metres
		mi.visibility_range_end = minf(far, 68.0)
	return mi


func _own_nodes() -> void:
	var land: Node3D = get_node("Land")
	var seen := DisplayServer.get_name() != "headless"
	var g := _g as OwnGround
	var mat: Material = Forest.floor_material(g) if seen else Kit.material()
	for key: Vector2i in g.tiles:
		_add_mesh(land, "Floor_%d_%d" % [key.x, key.y], g.tiles[key], mat, 0.0, true)      # (it throws a shadow: the tunnels are under it)
		if not keep_shapes:
			(g.tiles[key] as Kit.Geo).wipe()
	var far := land.get_node_or_null("Hills") as MeshInstance3D
	if far:
		far.material_override = Forest.far_material() if seen else null
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the river and the creek: strips along their beds (a plane to the horizon would cut through the cellars' stairs)
	var sea := land.get_node("Sea") as MeshInstance3D
	sea.mesh = Forest.water_strip(g, g.river, 6.5, 0.0)
	sea.scale = Vector3.ONE
	var creek := MeshInstance3D.new()
	creek.name = "Creek"
	creek.mesh = Forest.water_strip(g, g.creek, 0.9, OwnGround.WET * 0.5)
	creek.material_override = sea.material_override
	creek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(creek)
	var out := _out as OwnProps
	for l: Array in out.labels:
		_sign(self, l)
		(get_child(-1) as Label3D).modulate = l[4]
	props["dozers"] = []
	for k in (plan["dozers"] as Array).size():
		var e: Array = plan["dozers"][k]
		props["dozers"].append(_two_faced("Dozer%d" % k, OwnProps.dozer_geo(false), OwnProps.dozer_geo(true), OwnProps.dozer_solid(), Transform3D(Basis(Vector3.UP, -deg_to_rad(float(e[2]))), at(e[0], e[1]))))
	props["tanks"] = []
	for k in (plan["tanks"] as Array).size():
		var e: Array = plan["tanks"][k]
		props["tanks"].append(_two_faced("Fuel%d" % k, OwnProps.tank_geo(k, false), OwnProps.tank_geo(k, true), OwnProps.tank_solid(), Transform3D(Basis(), at(e[0], e[1]))))
	if not seen:
		return
	var wood := MeshInstance3D.new()                                 # logs, stumps and branches
	wood.name = "Bark"
	wood.mesh = OwnProps.Trees._finish(out.bark, null, OwnProps.Trees.bark_material(0, Color(0.46, 0.38, 0.28), Color(0.21, 0.165, 0.115), 0.75, 0.0), null)
	add_child(wood)
	stats["tris"] = int(stats["tris"]) + OwnProps.Trees.triangles(wood.mesh)
	garden = Plants.new()
	garden.name = "Garden"
	add_child(garden)
	garden.ground = _g
	var n: Array = garden.plant(out.plants, quality)
	stats["trees"] = n[0]
	stats["tree_groups"] = n[1]
	var keep := out.keep_soft.duplicate()
	for h: House in _houses:                                        # nothing grows through a floor
		if h is Room:
			continue
		var u := 1.0
		while u < h.w:
			var v := 1.0
			while v < h.d:
				keep.append([h.x + u, h.y + v, 1.75])
				v += 2.0
			u += 2.0
	garden.setup(_g, keep, quality, Array(OS.get_cmdline_user_args()).any(func(s: String) -> bool: return s.begins_with("--shots")))
	var birds := Birds.new()
	birds.name = "Macaws"
	add_child(birds)
	birds.setup(self)
	if quality > 0:
		_steam()
		_dim_tunnels()


## A thing with two looks, whole and burnt out, and one solid shape.
func _two_faced(nm: String, whole: Kit.Geo, burnt: Kit.Geo, solid: Kit.Sol, xf: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	add_child(n)
	n.transform = xf
	for e: Array in [["Mesh", whole, true], ["Wreck", burnt, false]]:
		var mi := MeshInstance3D.new()
		mi.name = e[0]
		mi.mesh = (e[1] as Kit.Geo).mesh(Kit.material())
		mi.visible = e[2]
		n.add_child(mi)
	stats["tris"] = int(stats.get("tris", 0)) + whole.tris()
	Kit.bodies(solid, n, 1, {})
	return n


## The sky gives no light down there: people and guns get theirs from these instead.
func _dim_tunnels() -> void:
	for e: Array in [[95.0, 97.0, 114.5, 140.0], [114.5, 97.0, 133.5, 140.0], [133.5, 97.0, 152.0, 140.5]]:
		var pr := ReflectionProbe.new()
		pr.size = Vector3(float(e[2]) - float(e[0]), 3.3, float(e[3]) - float(e[1]))
		add_child(pr)
		pr.position = _g.W((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5, -4.25)
		pr.interior = true
		pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		pr.ambient_color = Color(0.84, 0.76, 0.66)
		pr.ambient_color_energy = 0.70
		pr.intensity = 0.25
		pr.max_distance = 30.0
		pr.update_mode = ReflectionProbe.UPDATE_ONCE


## Steam on the river and in the hollows, and air under the trees that shows the sun's rays.
func _steam() -> void:
	for e: Array in plan.get("air", [[40.0, 120.0, 98.0, 250.0, 0.0016], [196.0, 204.0, 140.0, 76.0, 0.0010], [196.0, 30.0, 140.0, 80.0, 0.0010]]):
		var f := FogVolume.new()
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		f.size = Vector3(e[2], 38.0, e[3])
		var m := FogMaterial.new()
		m.density = float(e[4])
		m.albedo = Color(0.98, 1.0, 0.82)
		m.edge_fade = 0.25
		f.material = m
		add_child(f)
		f.position = _g.W(e[0], e[1], 19.3)
	for e: Array in plan.get("steam", []):                           # [x, y, how wide, how long, turned, how high, how thick]
		var f := FogVolume.new()
		f.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		f.size = Vector3(e[2], e[5], e[3])
		var m := FogMaterial.new()
		m.density = float(e[6])
		m.albedo = Color(0.95, 0.98, 0.92)
		m.edge_fade = 0.5
		m.height_falloff = 0.0
		f.material = m
		add_child(f)
		f.position = _g.W(e[0], e[1], maxf(_g.nature(e[0], e[1]), 0.0) + float(e[5]) * 0.16)
		f.rotation.y = -deg_to_rad(float(e[4]))


# ================================================================ what the mission changes
func fell(id: String) -> void:
	for e: Array in [["dozer", "dozers"], ["fuel", "tanks"]]:
		if id.begins_with(e[0]):
			var k := int(id.trim_prefix(e[0]))
			var list: Array = props.get(e[1], [])
			if k >= 0 and k < list.size():
				(list[k].get_node("Mesh") as Node3D).visible = false
				(list[k].get_node("Wreck") as Node3D).visible = true


func wreck(what: String, i: int = 0) -> void:
	fell("%s%d" % [what, i])


## Nobody down there sees a leaf: the forest needn't be drawn.
func _process(dt: float) -> void:
	super._process(dt)
	if garden:
		var cam := get_viewport().get_camera_3d()
		garden.visible = cam == null or cam.global_position.y > -0.75


## Out of the river: whoever is over their head in it (and not in a tunnel below it) climbs out where they fell in.
func _physics_process(_dt: float) -> void:
	var gm := get_parent()
	if gm == null or not "too_deep" in gm:
		set_physics_process(false)
		return
	if gm.too_deep > BOTTOM:
		gm.too_deep = BOTTOM
	for c in gm.get_children():
		if c is CharacterBody3D and (c as CharacterBody3D).global_position.y < DEEP and _house_at((c as CharacterBody3D).global_position) == null:
			gm.out_of_world(c)


# ================================================================ the walking map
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
		out = out.filter(func(s: Kit.Sol) -> bool: return s.count() > 0)
	return out


func _bake() -> NavigationMesh:
	_baking = true
	var nm := super._bake()
	_baking = false
	return nm


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	for n: Node3D in props["dozers"]:
		src.add_faces(_turned(OwnProps.dozer_solid(), n.transform).nav_faces(), Transform3D.IDENTITY)
	for n: Node3D in props["tanks"]:
		src.add_faces(_turned(OwnProps.tank_solid(), n.transform).nav_faces(), Transform3D.IDENTITY)
	var fill := PackedVector3Array()                               # a steep zigzag over every room and passage: nobody stands up there
	for r: Room in _rooms:
		_zigzag(fill, Vector3(r.o.x, r.z0 + r.top + 0.5, r.o.z - r.d), Vector3(r.o.x + r.w, 0, r.o.z))
		for w: Dictionary in r.ways:
			if w["mine"] and absf(float(w["z1"]) - r.z0) < 0.1:
				var c := r._way_ends(w)
				var lo := (c[0] as Vector3).min(c[2])
				var hi := (c[0] as Vector3).max(c[2])
				_zigzag(fill, Vector3(lo.x, hi.y + float(w["b1"]) + 0.5, lo.z), hi)
	src.add_faces(fill, Transform3D.IDENTITY)


static func _turned(s: Kit.Sol, xf: Transform3D) -> Kit.Sol:
	var out := Kit.Sol.new()
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	for nm: String in s.boxes:
		for b: Array in s.boxes[nm]:
			out.cbox(xf * (b[0] as Vector3), b[1], yaw + float(b[2]), nm)
	return out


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


## The tunnels' rooms have posts and cover like houses have, but no corners to stand round.
func _find_posts(nm: NavigationMesh) -> void:
	var all := _houses
	_houses = all.filter(func(h: House) -> bool: return not h is Room)
	for r: Room in _rooms:
		_out.posts.append_array(r.posts)
		_out.cover_boxes.append_array(r.cover_boxes)
	_with_rooms = true
	super._find_posts(nm)
	_with_rooms = false
	_houses = all

var _with_rooms := false

func _grid_boxes() -> void:
	super._grid_boxes()
	if not _with_rooms:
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


# ================================================================ spots
func _own_spots() -> void:
	spots["leaves"] = (_out as OwnProps).leaf_at.duplicate()
	spots["dozers"] = (props["dozers"] as Array).map(func(n: Node3D) -> Vector3:      # beside its right track
		var p := n.transform * Vector3(2.0, 0, 0.2)
		return Vector3(p.x, ground_at(p.x, p.z), p.z))
	spots["fuel"] = (props["tanks"] as Array).map(func(n: Node3D) -> Vector3:          # on its north side, by the wheel
		var p := n.transform * Vector3(-0.4, 0, -3.95)
		return Vector3(p.x, ground_at(p.x, p.z), p.z))


# ================================================================ names and the map (M)
func _fill_grounds() -> void:
	for e: Array in plan["clear"]:
		if e[0] != "":
			_place(e[0], "yard", float(e[1]) - float(e[3]), float(e[2]) - float(e[3]), float(e[1]) + float(e[3]), float(e[2]) + float(e[3]), 0.5, 9.0)
	for z: Array in plan["zones"]:
		if z[0] in ["the village", "the camp", "the stump field"]:
			_place(z[0], "square" if z[0] == "the camp" else "yard", z[1], z[2], float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), 0.3, 12.0)
	var g := _g as OwnGround
	for t: Dictionary in g.roads + g.trails:
		var b := Rect2((t["pts"] as PackedVector2Array)[0], Vector2.ZERO)
		for p: Vector2 in t["pts"]:
			b = b.expand(p)
		_place(t["name"], "street", b.position.x, maxf(b.position.y, 0.0), minf(b.end.x, 260.0), b.end.y, 0.3, 7.0)


const MAP_FOREST := Color(0.095, 0.205, 0.095)
const MAP_OPEN := Color(0.215, 0.320, 0.140)
const MAP_EARTH := Color(0.40, 0.27, 0.16)
const MAP_RIVER := Color(0.13, 0.25, 0.24)
const MAP_TUNNEL := Color(0.62, 0.42, 0.22)

func map_shapes() -> Array:
	var g := _g as OwnGround
	var box := func(x: float, y: float, w: float, d: float) -> Array: return [[x, y], [x + w, y], [x + w, y + d], [x, y + d]]
	var line := func(t: Dictionary, w: float, c: Color) -> Dictionary:
		return {"kind": "line", "pts": Array(t["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": w, "color": c, "steps": false}
	var r := map_rect().grow(60.0)
	var out := [{"kind": "poly", "pts": box.call(r.position.x, r.position.y, r.size.x, r.size.y), "color": MAP_FOREST}]
	for e: Array in plan["yards"]:
		out.append({"kind": "poly", "pts": box.call(e[0], e[1], e[2], e[3]), "color": MAP_OPEN if e.size() < 6 else MAP_EARTH.darkened(0.25)})
	out.append({"kind": "poly", "pts": box.call(74, 92, 44, 70), "color": MAP_OPEN.darkened(0.12)})
	for e: Array in plan["clear"]:
		out.append({"kind": "circle", "at": [e[1], e[2]], "r": e[3], "color": MAP_OPEN})
	for e: Array in plan.get("cut", []):
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": e[2], "color": MAP_OPEN})
	out.append(line.call(g.creek, 2.8, MAP_RIVER))
	out.append(line.call(g.river, 19.4, MAP_RIVER))
	for t: Dictionary in g.trails:
		out.append(line.call(t, 1.3, MAP_OPEN.lightened(0.18)))
	for t: Dictionary in g.roads:
		out.append(line.call(t, t["w"], MAP_EARTH))
	for e: Array in [plan["log_bridge"], plan["creek_log"]]:
		out.append({"kind": "line", "pts": [e[0], e[1]], "w": 1.9, "color": MAP_LIKE["wood"], "steps": false})
	for rm: Room in _rooms:                                          # the tunnels: narrow, so you see they're below
		for w: Dictionary in rm.ways:
			if w["mine"]:
				var c := rm._way_ends(w)
				var a := to_plan(((c[0] as Vector3) + (c[1] as Vector3)) * 0.5)
				var b := to_plan(((c[2] as Vector3) + (c[3] as Vector3)) * 0.5)
				out.append({"kind": "line", "pts": [[a.x, a.y], [b.x, b.y]], "w": 1.1, "color": MAP_TUNNEL.darkened(0.25), "steps": absf(float(w["z1"]) - rm.z0) > 1.0})
		out.append({"kind": "poly", "pts": box.call(rm.x + 1.2, rm.y + 1.2, rm.w - 2.4, rm.d - 2.4), "color": MAP_TUNNEL.darkened(0.25)})
	for d: Array in plan["decks"]:
		out.append({"kind": "poly", "pts": box.call(d[0], d[1], d[2], d[3]), "color": MAP_LIKE["wood"].lightened(0.08)})
	for e: Array in plan["bridges"]:
		out.append({"kind": "line", "pts": [[e[0], e[1]], [e[2], e[3]]], "w": e[4], "color": MAP_LIKE["wood"].lightened(0.2), "steps": true})
	for h: House in _houses:
		if not h is Room:
			out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	for e: Array in plan["tanks"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": 3.0, "color": Color(0.62, 0.62, 0.50)})
	for e: Array in plan["dozers"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": 1.9, "color": Color(0.86, 0.62, 0.12)})
	return out


func map_names() -> Array:
	var out := []
	for h: House in _houses:
		if not h is Room:
			out.append({"at": [h.x + h.w * 0.5, h.y + h.d * 0.5], "text": h.nm, "size": "house", "turn": false, "room": h.w - 0.6})
	for e: Array in [["the clearing", 34, 46, 18], ["the camp", 187, 122, 30], ["the stump field", 224, 184, 40], ["the meadow", 176, 54, 18], ["the river", 128, 172, 18], ["the river", 176, 32, 40], ["the forest", 52, 176, 60]]:
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
