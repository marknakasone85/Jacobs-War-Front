extends "res://scripts/line/place_base.gd"
## Level 11, "The Iron Train", built from design/train.json. Two places in one:
##   the village   a snowed-in valley with a station and a railway (place_train_ground, _house, _props), x 0 to 180
##   the train     nine wagons and an engine (place_train_wagon.gd) that stand still in their own corner, 150 m above the map, while
##                 the world goes by (place_train_ride.gd). Nobody walks there: the mission puts people in the last wagon.
## Only the one the camera is in is drawn. The plan's "train": {"x", "back" (y of its back end), "rail" (height), "at": [x, y, height]
## of the back end of the same train at the station}.
##   train_in()            the train rushes out of the tunnel and stops at the platform (8 s; looks, then solid)
##   roll(v)               the world goes by at v metres a second; roll(0): it brakes and stands on the high bridge
##   on_train(p) -> bool   is somebody there still on it (or above it)?
##   open_gate("lock0"/"lock1")   a locked door slides open; the walking map takes it in
##   fell("train")         the bridge breaks, the wagons go down one after the other, the last one first (all gone in under 7 s)
##   last_shot(cam, t)     where the camera is for that, t seconds later
## After changing the shape in code raise nav_version() and run place_check with --bake. More flags for tests:
##   --train-walls   wall_check.gd starts on the train instead of in the village (and puts people who fall off back on)
##   --ride=forest:120   pictures: the train is moving; how far it has gone. --ride=gorge: on the bridge. --train-in: it's at the platform
##   --gates-open    both locked doors are open

const OwnGround := preload("res://scripts/line/place_train_ground.gd")
const OwnProps := preload("res://scripts/line/place_train_props.gd")
const Hut := preload("res://scripts/line/place_train_house.gd")
const Wagon := preload("res://scripts/line/place_train_wagon.gd")
const Ride := preload("res://scripts/line/place_train_ride.gd")
const Sounds := preload("res://scripts/line/place_train_sound.gd")
const Mats := preload("res://scripts/line/place_train_look.gd")
const Snow := preload("res://scripts/line/place_avalanche_look.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")

const LONG := 153.0                    # the whole train
const ENGINE := 135.0                  # from its back end to where the engine's tender begins
const FULL := 19.0

var _wagons: Array = []                # Wagon: 0 the last one ... 8, 9 the engine
var _t := {}                           # the plan's "train"
var _x := 90.0                         # where it stands, in the world: X, the height of its rails, the Z of its back end
var _rail := 150.0
var _back := 78.0
var _train_body: Node3D                # what's solid
var _look: Node3D                      # what's drawn: _cars are its children
var _cars: Array = []
var _lamps: Array = []                 # [node, phase]
var _axles: Array = []                 # [wheels ..., the rod] of the engine
var _axles2: Array = []                # and of the one at the station
var _turn := 0.0
var _ride: Ride
var _smoke: Array = []                 # [GPUParticles3D, how fast it goes back, up]
var _side_there := false               # the camera is on the train
var _been := false
var _village: Array = []               # what's hidden while you're on the train
var _arriving: Node3D                  # the train at the station
var _arrive_t := -1.0
var _arrived := false
var _beside: StaticBody3D              # the snow beside the train: whoever is thrown off lands there
var _sink_t := -1.0
var _sinks: Array = []                 # {"node", "t", "v", "spin", "splash"}
var _monkeys: Array = []
var _dim := 0.0
var _amb := -1.0
var _clock := 0.0
var _sound: Dictionary = {}            # name -> AudioStreamWAV
var _sound_job := -1
var _rumble: AudioStreamPlayer
var _breath: AudioStreamPlayer3D
var _for_nav := false
var _show := ""                        # --ride=


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


static func _drawn() -> bool:
	return DisplayServer.get_name() != "headless"


func _home_spots() -> Array:
	return [place_of(plan["route"][0]), place_of(plan["spots"]["last"])]


func build(p: Dictionary, q: int) -> void:
	for k in 2:                                                    # (site_props.gd keeps the trees it knows in here)
		var tree := (Trees.tree_mesh("snow", k) as ArrayMesh).duplicate() as ArrayMesh
		for s in tree.get_surface_count():
			var m := tree.surface_get_material(s).duplicate() as ShaderMaterial
			m.set_shader_parameter("lod_keep", 0.90)
			m.set_shader_parameter("lod_grow", 1.05)
			tree.surface_set_material(s, m)
		Props._tree_mesh[["spruce_snow", "fir_snow"][k]] = tree
	Props._tree_mesh["fir_far"] = OwnProps.far_tree()
	Snow.outdoor()
	_t = p["train"]
	var half := Vector2(float(p["size"][0]), float(p["size"][1])) * 0.5
	_x = float(_t["x"]) - half.x
	_rail = float(_t["rail"])
	_back = half.y - float(_t["back"])
	_show = _arg("ride")
	_wagons.clear()
	for k in 10:
		var w := Wagon.new()
		w.setup(k, Vector3(_x, _rail, _back - (Wagon.HL + Wagon.PITCH * k if k < 9 else ENGINE)))
		_wagons.append(w)
	var ride_job := -1
	if _drawn():
		_ride = Ride.new()
		_ride.name = "Ride"
		ride_job = _ride.begin()
		_sound_job = WorkerThreadPool.add_task(_make_sounds, false, "the train's sounds")
	(_wagons[0] as Wagon).make()                                   # (one of each kind alone first: crew.gd says why)
	(_wagons[2] as Wagon).make()
	var rest := [3, 5, 6, 8, 9, 1, 4, 7]
	var job := Crew.start(func(i: int) -> void: (_wagons[rest[i]] as Wagon).make(), rest.size(), "the wagons", true, PackedInt32Array([0, 0, 0, 0, 0, 1, 1, 1]))
	WorkerThreadPool.wait_for_group_task_completion(job)
	if ride_job >= 0:
		WorkerThreadPool.wait_for_group_task_completion(ride_job)
	super.build(p, q)


static func _arg(n: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
		if a == "--" + n:
			return "1"
	return fallback


func _make_sounds() -> void:
	_sound = {"clack": Sounds.clack(), "chuff": Sounds.chuff(), "whistle": Sounds.whistle(), "squeal": Sounds.squeal()}


# ================================================================ houses, solid things
func _own_plan() -> void:
	var rows: Array = plan["buildings"]
	for k in rows.size():
		var h := Hut.new()
		h.setup(_g, rows[k], k, false)
		_houses[k] = h


func _commit() -> void:
	for w: Wagon in _wagons:
		for b: Array in w.bars:
			_out.walls.append([b[0], b[1], 0.0])
		_out.posts.append_array(w.posts)
		_out.cover_boxes.append_array(w.covers)
	super._commit()


func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, mat, far, shadow)
	if mi == null:
		return null
	var kind := nm.split("_")[0]
	if kind == "Glass":
		for h: House in _houses:
			if _nodes.get(h.id) == parent:
				mi.material_override = Mats.paper(float(h.cfg.get("lit", 0.5)) > 0.4)
				mi.set_instance_shader_parameter("floors", Vector2(h.z0, h.fh))
	elif not kind in ["Inside", "Things"]:
		mi.material_override = Snow.outdoor()
		if kind == "Hills":                                        # (the land outside the map: its shadows never reach us)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _all_solids() -> Array:
	var out := super._all_solids()
	if _for_nav:                                                   # nobody walks outside the edges: leave that ground out
		out[1] = _walked_ground()
		out[2] = _wider(_out.sol)
		out = out.filter(func(s: Kit.Sol) -> bool: return s.count() > 0)
	for w: Wagon in _wagons:
		out.append(w.sol)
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


## The snow inside the plan's "walked" fields.
func _walked_ground() -> Kit.Sol:
	var fields := []
	for l: Array in plan["walked"]:
		fields.append(PackedVector2Array(l.map(func(e: Array) -> Vector2: return Vector2(e[0], e[1]))))
	var out := Kit.Sol.new()
	for nm: String in _sol_nature.faces:
		var f: PackedVector3Array = _sol_nature.faces[nm]
		var kept := PackedVector3Array()
		for k in range(0, f.size(), 3):
			var c := (f[k] + f[k + 1] + f[k + 2]) / 3.0
			for q: PackedVector2Array in fields:
				if Geometry2D.is_point_in_polygon(Vector2(_g.px(c.x), _g.py(c.z)), q):
					kept.append_array(PackedVector3Array([f[k], f[k + 1], f[k + 2]]))
					break
		out.add_faces(nm, kept)
	return out


func _bake() -> NavigationMesh:
	_for_nav = true
	var nm := super._bake()
	_for_nav = false
	_level_the_plates(nm)
	return nm


## Where one way runs over another (the plates between the wagons lie under the landings of the stairs) the baker mixes up the two
## heights and makes a slope out of thin air. The plates are level.
func _level_the_plates(nm: NavigationMesh) -> void:
	var vs := nm.get_vertices()
	var polys: Array[PackedInt32Array] = []
	var low := _rail + Wagon.F + 0.1
	var high := _rail + Wagon.RF + 0.1
	var fixed := 0
	for k in nm.get_polygon_count():
		var p := nm.get_polygon(k)
		var a := 1.0e9
		var b := -1.0e9
		var mid := Vector3.ZERO
		var up := 0
		for i in p:
			a = minf(a, vs[i].y)
			b = maxf(b, vs[i].y)
			mid += vs[i] / p.size()
			up += 1 if absf(vs[i].y - high) < absf(vs[i].y - low) else 0
		if a > _rail - 1.0 and b - a > 0.6 and _on_a_plate(mid):
			fixed += 1
			for q in p.size():
				var v := vs[p[q]]
				var y := high if up * 2 > p.size() else low
				if absf(v.y - y) > 0.2:
					vs.append(Vector3(v.x, y, v.z))
					p[q] = vs.size() - 1
		polys.append(p)
	if fixed == 0:
		return
	nm.set_vertices(vs)
	nm.clear_polygons()
	for p in polys:
		nm.add_polygon(p)
	print("      %d pieces of the train's walking map put straight" % fixed)


## In the middle of the way from one wagon to the next?
func _on_a_plate(p: Vector3) -> bool:
	if absf(p.x - _x) > 0.7:
		return false
	for w: Wagon in _wagons:
		if w.k < 9 and absf(p.z - w.o.z + Wagon.PITCH * 0.5) < 1.7:
			return true
	return false


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var s := Kit.Sol.new()
	for id: String in plan["spots"]["locks"]:                      # shut: the way is over the roofs
		s.cbox(place_of(plan["spots"]["locks"][id]) + Vector3(0, 1.1, -0.07), Vector3(1.32, 2.2, 0.16), 0.0, "metal")
	for h: House in _houses:                                       # paths keep a hand's breadth more away from the outside of the houses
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


func _own_links() -> void:
	if keep_shapes and _arg("ride") == "":                         # (only for the check: in the game nobody walks from the platform to the train)
		_add_link(place_of(plan["spots"]["board"]), place_of(plan["spots"]["last"]))


## (never exactly on an edge of the snow's triangles: a ray slips through)
func _true_height(p: Vector3) -> Vector3:
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))


# ================================================================ nodes
func _own_nodes() -> void:
	var land: Node3D = get_node("Land")
	var tiles: Dictionary = (_g as OwnGround).tiles
	for key: Vector2i in tiles:
		_add_mesh(land, "Snow_%d_%d" % [key.x, key.y], tiles[key], Kit.material())
		if not keep_shapes:
			(tiles[key] as Kit.Geo).wipe()
	var props_ := _out as OwnProps
	var far := _add_mesh(land, "Peaks", props_.peaks, Mats.peaks(), 0.0, false)
	far.material_override = Mats.peaks()
	var water := _add_mesh(land, "Pool", props_.pool, Mats.spring(), 160.0, false)
	water.material_override = Mats.spring()
	_cheap_shadows()
	_solid_train()
	if _drawn():
		_life(props_)
	for n in get_children():                                       # all of this is hidden while you're on the train
		if n is Node3D and not str(n.name) in ["Sky", "Sun", "TrainBody"]:
			_village.append(n)
	_drawn_train()
	if _arg("gates-open") != "":
		open_gate("lock0")
		open_gate("lock1")
	if _show != "":
		_for_pictures()
	if _arg("train-in") != "":
		train_in()
		_arrive_t = 99.0


## The big trees have thousands of leaves each: simple ones with the same outline throw their shadows for them.
func _cheap_shadows() -> void:
	var yard := get_node("Outside")
	for t in yard.get_children():
		if t is MultiMeshInstance3D and str(t.name).contains("fir_far"):
			(t as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not t is MultiMeshInstance3D or not str(t.name).contains("_snow_"):
			continue
		var from: MultiMesh = (t as MultiMeshInstance3D).multimesh
		(t as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		yard.add_child(shadow_trees(from, 1.24 if str(t.name).contains("spruce") else 1.0))


static func shadow_trees(from: MultiMesh, tall: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props._tree_mesh["fir_far"]
	mm.instance_count = from.instance_count
	for k in from.instance_count:
		mm.set_instance_transform(k, from.get_instance_transform(k) * Transform3D(Basis().scaled(Vector3(0.92, tall, 0.92)), Vector3.ZERO))
	var s := MultiMeshInstance3D.new()
	s.name = "Shade"
	s.multimesh = mm
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return s


## Real lights beside some of the painted ones, steam over the spring, smoke from the chimneys, monkeys in the warm water.
func _life(props_: OwnProps) -> void:
	var n := Node3D.new()
	n.name = "Life"
	add_child(n)
	if quality > 0:
		for p: Vector3 in props_.lamp_spots:
			_lamp(n, p, 1.6, 8.5, Color(1.0, 0.58, 0.28))
	var r: Array = OwnProps.POOL
	var c := _g.W((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5, 0.0)
	c.y = _g.nature(float(r[0]) - 0.5, float(r[1]) - 0.5) + 0.05
	var s := Mats.steam([26, 40, 56][quality], 5.0, Vector3(4.2, 0.1, 3.2), Vector3(0.35, 0.75, -0.1), 3.0, Color(0.96, 0.93, 0.95, 0.34))
	n.add_child(s)
	s.position = c
	for h: House in _houses:
		if not h.nm in ["Old Farmhouse", "Inn", "Noodle Shop", "Blacksmith", "Fish Shop", "Station", "Bath House", "Ski House"]:
			continue
		var ew: bool = h.cfg.get("ridge", "ns") == "ew"            # (where place_avalanche_house.gd puts the chimney)
		var span := h.d if ew else h.w
		var ln := h.w if ew else h.d
		var a := ln * float(h.cfg.get("chimney", 0.66))
		var top := h.floors * h.fh + span * 0.5 * float(h.cfg.get("pitch", 0.8)) + 1.25
		var smoke := Mats.steam([10, 16, 22][quality], 7.0, Vector3(0.12, 0.05, 0.12), Vector3(0.45, 0.95, -0.12), 2.6, Color(0.80, 0.77, 0.82, 0.30))
		n.add_child(smoke)
		smoke.position = h.P(a, span * 0.5 + 1.0, top) if ew else h.P(span * 0.5 + 1.0, a, top)
	# five monkeys who have no plans for today; one of them has somebody's hat on
	var seats := [[41.4, 131.0, -0.30, 0.6], [39.0, 129.6, -0.26, -0.8], [42.6, 133.4, -0.30, 2.6], [38.2, 133.0, -0.24, 4.0], [43.8, 129.3, -0.28, 1.7]]
	for k in seats.size():
		var e: Array = seats[k]
		var m: Node3D = Animals.build("snow_monkey", k)
		n.add_child(m)
		m.position = _g.W(e[0], e[1], c.y - 0.05 + float(e[2]))
		m.rotation.y = e[3]
		_monkeys.append([m, {"speed": 0.0, "sit": true, "alert": false}, k * 1.7])
		if k == 0:
			var hat := Kit.Geo.new()
			hat.tube(Vector3(0, 0, 0), Vector3(0, 0.012, 0), 0.135, 0.13, 14, Kit.C(Kit.PLAIN, 0.36, 0.22, 0.12), true, true)
			hat.tube(Vector3(0, 0.012, 0), Vector3(0, 0.10, 0), 0.085, 0.075, 12, Kit.C(Kit.PLAIN, 0.40, 0.25, 0.14), false, true)
			hat.tube(Vector3(0, 0.012, 0), Vector3(0, 0.035, 0), 0.088, 0.087, 12, Kit.C(Kit.PLAIN, 0.60, 0.10, 0.07), false, false)
			var mi := MeshInstance3D.new()
			mi.mesh = hat.mesh(Kit.material())
			var bones := m.find_children("*", "Skeleton3D", true, false)
			if bones.is_empty():
				mi.free()
			else:                                                      # it sits on his head, wherever that goes
				var on := BoneAttachment3D.new()
				(bones[0] as Skeleton3D).add_child(on)
				on.bone_name = "Head"
				on.add_child(mi)
				mi.position = Vector3(0, 0.082, 0.0)
				mi.rotation = Vector3(0.10, 0, 0.14)


# ================================================================ the train
func _solid_train() -> void:
	_train_body = Node3D.new()
	_train_body.name = "TrainBody"
	add_child(_train_body)
	for w: Wagon in _wagons:
		var n := Node3D.new()
		n.name = "Solid%d" % w.k
		_train_body.add_child(n)
		Kit.bodies(w.sol, n, 1, {})
		stats["shapes"] = int(stats.get("shapes", 0)) + w.sol.count()
		if not w.panes.is_empty():
			var gb := StaticBody3D.new()
			gb.name = "Glass"
			gb.collision_layer = 64
			gb.collision_mask = 0
			gb.set_meta("surface", "glass")
			gb.set_meta("wagon", w.k)
			for pn: Dictionary in w.panes:
				var ow := gb.create_shape_owner(gb)
				gb.shape_owner_set_transform(ow, Transform3D(Basis(), pn["c"]))
				gb.shape_owner_add_shape(ow, Kit.box_shape(pn["size"]))
				pn["owner"] = ow
			n.add_child(gb)
	for id: String in plan["spots"]["locks"]:
		var d := Node3D.new()
		d.name = id
		_train_body.add_child(d)
		d.position = place_of(plan["spots"]["locks"][id]) + Vector3(0, 0, -0.05)
		var b := StaticBody3D.new()
		b.name = "Shut"
		b.collision_layer = 1
		b.collision_mask = 0
		b.set_meta("surface", "metal")
		var cs := CollisionShape3D.new()
		cs.shape = Kit.box_shape(Vector3(1.32, 2.2, 0.12))
		cs.position = Vector3(0, 1.1, 0)
		b.add_child(cs)
		d.add_child(b)
		var mi := MeshInstance3D.new()
		mi.name = "Door"
		mi.mesh = Wagon.door_mesh().mesh(Kit.material())
		mi.position.z = 0.09
		d.add_child(mi)
		_gates[id] = d
		props[id] = d
	_beside = StaticBody3D.new()
	_beside.name = "SnowBeside"
	_beside.collision_layer = 1
	_beside.collision_mask = 0
	_beside.set_meta("surface", "snow")
	var cb := CollisionShape3D.new()
	cb.shape = Kit.box_shape(Vector3(60.0, 1.0, LONG + 90.0))
	_beside.add_child(cb)
	_train_body.add_child(_beside)
	_beside.position = Vector3(_x, _rail - 0.82, _back - LONG * 0.5)


## One vehicle as it's drawn; its meshes are shared by the one at the station and the one on the ride.
func _car(k: int, meshes: Array, inside: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Car%d" % k
	var far: Array = [0.0, [70.0, 110.0, 170.0][quality], [38.0, 52.0, 70.0][quality], [70.0, 110.0, 160.0][quality]]
	for q in 4:
		if meshes[q] == null or q == 2 and not inside:
			continue
		var mi := MeshInstance3D.new()
		mi.name = ["Out", "Detail", "Inside", "Glass"][q]
		mi.mesh = meshes[q]
		if float(far[q]) > 0.0:
			mi.visibility_range_end = float(far[q]) + 7.0
			mi.visibility_range_end_margin = 4.0
		if q in [1, 3] or q == 2 and quality < 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	return n


func _engine_wheels(car: Node3D) -> Array:
	var out := []
	var wheel := MeshInstance3D.new()
	wheel.mesh = _wheel_mesh
	for z: float in [-11.1, -12.8, -14.5]:
		var w: MeshInstance3D = wheel.duplicate()
		car.add_child(w)
		w.position = Vector3(0, 0.74, z)
		out.append(w)
	wheel.free()
	var rod := MeshInstance3D.new()
	rod.mesh = _rod_mesh
	car.add_child(rod)
	rod.position = Vector3(0, 0.74, -12.8)
	out.append(rod)
	return out

var _wheel_mesh: ArrayMesh
var _rod_mesh: ArrayMesh


func _drawn_train() -> void:
	_look = Node3D.new()
	_look.name = "Train"
	add_child(_look)
	_wheel_mesh = Wagon.wheels_mesh().mesh(Snow.outdoor())
	_rod_mesh = Wagon.rod_mesh(3.4).mesh(Snow.outdoor())
	var lamp := Wagon.lamp_mesh().mesh(Kit.material())
	_arriving = Node3D.new()
	_arriving.name = "Arriving"
	add_child(_arriving)
	_arriving.visible = false
	var at: Array = _t["at"]
	_arriving.position = _g.W(at[0], at[1], at[2])
	for w: Wagon in _wagons:
		var meshes := []
		for e: Array in [[w.out, Snow.outdoor()], [w.det, Snow.outdoor()], [w.inn, Kit.material()], [w.glass, Kit.glass_material()]]:
			var geo: Kit.Geo = e[0]
			meshes.append(null if geo.i.is_empty() else geo.mesh(e[1]))
			var by: Dictionary = stats["tris_by"]
			by["Train"] = int(by.get("Train", 0)) + geo.tris()
			stats["tris"] = int(stats["tris"]) + geo.tris()
			if not keep_shapes:
				geo.wipe()
		var car := _car(w.k, meshes, true)
		_look.add_child(car)
		car.position = w.o
		_cars.append(car)
		w.set_meta("glass", meshes[3])
		var copy := _car(w.k, meshes, w.k < 2)
		_arriving.add_child(copy)
		copy.position = Vector3(0, 0, -(Wagon.HL + Wagon.PITCH * w.k if w.k < 9 else ENGINE))
		if w.k == 9:
			_axles = _engine_wheels(car)
			_axles2 = _engine_wheels(copy)
		if quality > 0:
			for l: Array in w.lights:
				var o := OmniLight3D.new()
				o.position = l[0]
				o.light_energy = l[1]
				o.omni_range = l[2]
				o.light_color = l[3]
				o.light_specular = 0.2
				o.shadow_enabled = false
				o.distance_fade_enabled = true
				o.distance_fade_begin = 24.0
				o.distance_fade_length = 8.0
				car.add_child(o)
		for p: Vector3 in w.swings:
			var mi := MeshInstance3D.new()
			mi.mesh = lamp
			mi.visibility_range_end = 40.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			car.add_child(mi)
			mi.position = p
			_lamps.append([mi, w.k * 1.3 + p.z * 0.4])
	_look.visible = false
	if not _drawn():
		return
	add_child(_ride)
	_ride.position = Vector3(_x, _rail, _back - LONG * 0.5)
	stats["tris"] = int(stats["tris"]) + _ride.start([Props._tree_mesh["spruce_snow"], Props._tree_mesh["fir_snow"]], Props._tree_mesh["fir_far"], quality)
	_ride.open_wagons((_wagons[1] as Wagon).o.z - _ride.position.z, (_wagons[4] as Wagon).o.z - _ride.position.z)
	_ride.visible = false
	var ring := Kit.Geo.new()                                      # mountains that are too far away to move
	OwnProps.make_ring(ring, 77, 190)
	var far := MeshInstance3D.new()
	far.name = "FarPeaks"
	far.mesh = ring.mesh(Mats.peaks())
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.scale = Vector3(1.0, 1.05, 1.0)
	_ride.add_child(far)
	_steam()


func _steam() -> void:
	var engine: Node3D = _cars[9]
	for e: Array in [[Vector3(0, 4.5, -16.1), [40, 64, 90][quality], 3.0, Vector3(0.18, 0.1, 0.2), 3.4, Color(0.52, 0.50, 0.55, 0.42), 0.80, 6.5], [Vector3(0, 4.5, -16.1), [20, 36, 50][quality], 2.0, Vector3(0.15, 0.1, 0.2), 2.4, Color(0.97, 0.95, 0.97, 0.50), 0.85, 7.0],
			[Vector3(1.4, 0.8, -15.9), [8, 14, 20][quality], 1.1, Vector3(0.1, 0.1, 0.2), 1.5, Color(0.97, 0.96, 0.98, 0.40), 0.7, 0.8]]:
		var p := Mats.steam(int(e[1]), e[2], e[3], Vector3(0, float(e[7]), 1.0), e[4], e[5])
		engine.add_child(p)
		p.position = e[0]
		p.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 40, 90))
		_smoke.append([p, e[6], e[7]])
	var powder := Mats.steam([60, 110, 160][quality], 1.4, Vector3(2.0, 0.12, LONG * 0.5), Vector3(0, 0.7, 1.0), 1.5, Color(0.92, 0.94, 0.98, 0.30))          # snow whirled up along the wheels
	_look.add_child(powder)
	powder.position = Vector3(_x, _rail + 0.05, _back - LONG * 0.5)
	powder.visibility_aabb = AABB(Vector3(-20, -4, -100), Vector3(40, 24, 220))
	_smoke.append([powder, 0.85, 0.7])


## Steam streams back as fast as the world goes by.
func _blow(v: float) -> void:
	for e: Array in _smoke:
		var p: GPUParticles3D = e[0]
		var m: ParticleProcessMaterial = p.process_material
		var d := Vector3(0.3, e[2], v * float(e[1]))
		if absf(m.initial_velocity_max - d.length() * 1.2) > 0.3:
			m.direction = d.normalized()
			m.initial_velocity_min = d.length() * 0.8
			m.initial_velocity_max = d.length() * 1.2
	if _smoke.size() > 3:
		(_smoke[3][0] as GPUParticles3D).emitting = v > 3.0


# ================================================================ names
## Which vehicle is this? 0 to 9, -1 = none.
func wagon_at(p: Vector3) -> int:
	if p.y < _rail - 2.0 or absf(p.x - _x) > 2.4:
		return -1
	var s := _back - p.z
	if s < -0.6 or s > LONG:
		return -1
	return 9 if s > ENGINE - 0.6 else clampi(int((s + 0.6) / Wagon.PITCH), 0, 8)


func place_name(p: Vector3) -> String:
	var k := wagon_at(p)
	return Wagon.NAMES[k] if k >= 0 else super.place_name(p)


func floor_of(p: Vector3) -> int:
	var k := wagon_at(p)
	if k < 0:
		return super.floor_of(p)
	var h := p.y - _rail - Wagon.F
	if k == 9:
		return 0 if h > -0.7 and h < 2.6 and _back - p.z > ENGINE + 6.0 else -1
	if not Wagon.covered(k):
		return -1
	return -1 if h < -0.7 or h > 4.7 else (0 if h < 2.5 else 1)


func _fill_grounds() -> void:
	for a: Dictionary in plan.get("yards", []):
		if a.has("name") and a.has("kind"):
			var r: Array = a["rect"]
			_place(a["name"], a["kind"], r[0], r[1], float(r[0]) + float(r[2]), float(r[1]) + float(r[3]), float(a["h"]) - 0.5, float(a["h"]) + 5.0)
	var q: Array = OwnProps.PLAT
	_place("the platform", "quay", q[0], q[1], q[2], q[3], OwnProps.TOP, OwnProps.TOP + 4.0)
	_place("the railway tunnel", "street", 163.1, 2.0, 168.9, 16.0, OwnProps.BED, OwnProps.BED + 6.0)
	for w: Wagon in _wagons:
		var engine: bool = w.k == 9
		var z0 := w.o.z - (18.0 if engine else Wagon.HL)
		places.append({"name": w.nm, "kind": "building", "box": AABB(Vector3(_x - 1.65, _rail + Wagon.F, z0), Vector3(3.3, 4.6, 18.0 if engine else Wagon.HL * 2.0)), "floors": 1, "roof": not engine, "z0": _rail + Wagon.F, "floor_h": Wagon.RF - Wagon.F})


## A table of places by name ("locks") too.
func _spot(v: Variant) -> Variant:
	if v is Dictionary and not (v as Dictionary).has("in"):
		var out := {}
		for k: Variant in v:
			out[k] = _spot(v[k])
		return out
	return super._spot(v)


func _own_spots() -> void:
	# the sledge keeps to the road all the way: many points, each on the snow
	var r: Dictionary = (_g as OwnGround)._ridge
	var way := []
	var n := int(float(r["len"]) / 2.5)
	for k in n + 1:
		var c := _g.path_at(r, float(r["len"]) * k / n)
		way.append(at(c.x, c.y))
	spots["sledge"] = PackedVector3Array(way) if keep_shapes else way          # (the check: nobody walks along it)
	if _arg("train-walls") != "":
		spots["village"] = spots["last"]
		posts = posts.filter(func(e: Dictionary) -> bool: return on_train(e["pos"]))
		covers = covers.filter(func(e: Dictionary) -> bool: return on_train(e["pos"]))
		for k in 3:                                                    # (the check starts from these: many times from each)
			posts = posts + posts
			covers = covers + covers
		set_physics_process(true)


# ================================================================ what the mission asks for
func train_in() -> void:
	if _arrive_t >= 0.0 or _arriving == null:
		return
	_arrive_t = 0.0
	_arriving.visible = true
	_clear_the_rails()
	if not _drawn():
		_arrive_t = 99.0
		return
	_play("whistle", _arriving.to_global(Vector3(0, 4, -120.0)), 6.0)
	_arrive(0.0)


const ARRIVE := 8.0

func _arrive(dt: float) -> void:
	var before := _arrive_s(_arrive_t)
	_arrive_t += dt
	var now := _arrive_s(_arrive_t)
	var at: Array = _t["at"]
	var from := LONG + float(at[1]) - 11.0                          # its nose is just inside the mountain
	_arriving.position.z = _g.wz(at[1]) + from * (1.0 - now)
	_wheels(_axles2, (now - before) * from)
	if before < 0.42 and now >= 0.42 and dt > 0.0:
		_play("squeal", _g.W(at[0], 60.0, 3.0), 2.0)
	if now >= 1.0 and not _arrived:
		_arrived = true
		_station_solid()
		for z: float in [-2.0, -30.0, -148.0]:                     # and it lets off steam
			var p := Mats.steam(26, 2.2, Vector3(1.9, 0.2, 2.6), Vector3(-0.8, 0.8, 0.0), 2.6, Color(0.97, 0.96, 0.98, 0.55))
			_arriving.add_child(p)
			p.position = Vector3(0, 0.6, z)
			p.one_shot = false
			p.create_tween().tween_property(p, "emitting", false, 0.0).set_delay(6.0)          # (its own tween: gone when the train is)


static func _arrive_s(t: float) -> float:
	var u := clampf(t / ARRIVE, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## Nobody is standing on the rails when it comes: they jump up onto the platform.
func _clear_the_rails() -> void:
	var gm := get_parent()
	if gm == null or gm.get("fighters") == null:
		return
	for u in gm.get("fighters"):                                     # (untyped: one of them may just have been freed)
		if is_instance_valid(u) and u is CharacterBody3D:
			var q := to_plan((u as Node3D).global_position)
			if q.x > 164.1 and q.x < 171.0 and q.y < 123.0 and (u as Node3D).global_position.y < 20.0 or q.y < 17.0 and q.x > 160.0 and q.x < 171.0:
				(u as Node3D).global_position = near(_g.W(161.6, clampf(q.y, 34.0, 67.0), OwnProps.TOP)) + Vector3(0, 0.1, 0)
				(u as CharacterBody3D).velocity = Vector3.ZERO


func _station_solid() -> void:
	var at: Array = _t["at"]
	var b := StaticBody3D.new()
	b.name = "TrainAtStation"
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta("surface", "metal")
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(3.36, 4.0, LONG))
	b.add_child(cs)
	add_child(b)
	_village.append(b)
	b.position = _g.W(at[0], float(at[1]) + LONG * 0.5, float(at[2]) + 2.0)
	var gm := get_parent()
	if gm and gm.get("blocks") is Array:                             # (the walking map doesn't know it's there)
		(gm.get("blocks") as Array).append([b, 1.8, LONG * 0.5])


func roll(v: float) -> void:
	if _ride:
		if _ride.speed < 0.1 and v > 0.1:
			_ride.at_once(v * 0.55)
			_play("whistle", Vector3(_x, _rail + 4.0, _back - 120.0), 2.0)
		elif v < 0.1 and _ride.speed > 0.1:
			_play("squeal", Vector3(_x, _rail + 1.0, _back - 140.0), 4.0)
		_ride.roll(v)
	if v < 0.1 and is_instance_valid(_beside):                                      # there's nothing beside the train any more: only air
		_beside.get_child(0).set_deferred("disabled", true)


func on_train(p: Vector3) -> bool:
	var s := _back - p.z
	return p.y > _rail + Wagon.F - 0.8 and absf(p.x - _x) < 1.95 and s > -0.35 and s < ENGINE + 10.4


func open_gate(which: String) -> void:
	if not _gates.has(which):
		super.open_gate(which)
		return
	var d: Node3D = _gates[which]
	_gates.erase(which)
	var c := d.position
	d.get_node("Shut").free()
	var door: Node3D = d.get_node("Door")
	if is_inside_tree() and _drawn():
		create_tween().tween_property(door, "position:x", -1.36, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		door.position.x = -1.36
	_add_link(c + Vector3(0, 0, 0.95), c + Vector3(0, 0, -1.0))


## The bridge breaks at the back first. The wagons follow it down, one after the other, while the bangs run forwards.
func fell(id: String) -> void:
	if id != "train" or _sink_t >= 0.0:
		return
	_sink_t = 0.0
	_nobody_on_it()
	_train_body.queue_free()
	_gates.clear()
	if not _drawn():
		return
	var when := func(z: float) -> float: return 0.15 + maxf(0.0, (LONG * 0.5 - z) / Wagon.PITCH - 0.6) * 0.30
	_ride.fall(when)
	for k in 10:
		var car: Node3D = _cars[k]
		_sinks.append({"node": car, "t": 0.30 + k * 0.30, "v": 0.0, "spin": Vector3(randf_range(0.30, 0.52) * (1.0 if k < 9 else -0.9), randf_range(-0.10, 0.10), randf_range(-0.34, 0.34)), "splash": false})


## The last picture, t seconds after fell("train"): out over the gorge, along the bridge from the back to the front, just ahead of the fall.
func last_shot(cam: Camera3D, t: float) -> void:
	var k := smoothstep(0.0, 6.6, t)
	var mid := _back - LONG * 0.5
	cam.global_position = Vector3(_x + lerpf(52.0, 66.0, k), _rail + lerpf(9.0, -4.0, k), mid + lerpf(84.0, -26.0, k))
	cam.look_at(Vector3(_x, _rail - lerpf(6.0, 30.0, k), mid + lerpf(48.0, -44.0, k)), Vector3.UP)
	cam.rotation.z += sin(t * 1.3) * 0.008
	cam.fov = 66.0


## Everybody who mattered has left. Who's still there (a guard who gave up, a stowaway) isn't shown falling: nobody comes to harm here.
func _nobody_on_it() -> void:
	var gm := get_parent()
	if gm == null or gm.get("fighters") == null:
		return
	for u in (gm.get("fighters") as Array).duplicate():
		if is_instance_valid(u) and u is Node3D and u.get("team") == 0 and (u as Node3D).global_position.y > _rail - 30.0:
			(gm.get("fighters") as Array).erase(u)
			if u.get("brain"):
				u.get("brain")._leave_cover()
			u.queue_free()
	var m: Node = gm.get("mission")
	if m:
		for nm: String in ["animal", "_admiral"]:
			var o: Variant = m.get(nm)
			if is_instance_valid(o) and o is Node3D and on_train((o as Node3D).global_position):
				(o as Node3D).visible = false


func _sink(dt: float) -> void:
	_sink_t += dt
	for f: Dictionary in _sinks:
		if _sink_t < float(f["t"]) or f["splash"]:
			continue
		var n: Node3D = f["node"]
		f["v"] = float(f["v"]) + 9.8 * dt
		n.position.y -= float(f["v"]) * dt
		n.rotation += (f["spin"] as Vector3) * dt * minf(0.4 + (_sink_t - float(f["t"])) * 0.9, 2.2)
		if n.position.y < _rail + Ride.DEEP + 2.0:
			f["splash"] = true
			n.visible = false
			var p := Mats.steam(34, 2.6, Vector3(6, 1, 7), Vector3(0, 9.0, 0), 13.0, Color(0.90, 0.92, 0.97, 0.62))
			p.preprocess = 0.0
			p.one_shot = true
			p.explosiveness = 0.85
			_look.add_child(p)
			p.global_position = Vector3(n.global_position.x, _rail + Ride.DEEP + 1.0, n.global_position.z)
			p.emitting = true
			var gm := get_parent()
			if gm and gm.get("bank"):
				gm.get("bank").play("boom/distant", p.global_position + Vector3(0, 30, 0), 4.0, 0.7)


func break_glass(body: Object, p: Vector3) -> void:
	if body == null or not is_instance_valid(body) or not body.has_meta("wagon"):
		super.break_glass(body, p)
		return
	var w: Wagon = _wagons[int(body.get_meta("wagon"))]
	for pn: Dictionary in w.panes:
		if pn["broken"] or ((p - (pn["c"] as Vector3)).abs() - (pn["size"] as Vector3) * 0.5).max(Vector3.ZERO).length() > 0.3:
			continue
		_break_wagon_pane(w, pn, body)
		return


func _break_wagon_pane(w: Wagon, pn: Dictionary, body: Object) -> void:
	pn["broken"] = true
	_blank(w.get_meta("glass"), pn["range"][0], pn["range"][1])
	(body as StaticBody3D).shape_owner_set_disabled(pn["owner"], true)
	var s: Vector3 = pn["size"]
	_splinters(pn["c"], pn["n"], Vector3(s.z * 0.5, s.y * 0.5, 0.05), true)
	glass_broke.emit(pn["c"])


## An explosion on the train breaks the windows near it (its walls are armour).
func blast(p: Vector3, radius: float, power: float) -> int:
	if p.y < _rail - 5.0:
		return super.blast(p, radius, power)
	var n := 0
	if is_instance_valid(_train_body):
		for w: Wagon in _wagons:
			for pn: Dictionary in w.panes:
				if not pn["broken"] and (pn["c"] as Vector3).distance_to(p) < radius * 1.15:
					var body := _train_body.get_node_or_null("Solid%d/Glass" % w.k)
					if body:
						_break_wagon_pane(w, pn, body)
						n += 1
	return n


# ================================================================ sounds
func _play(nm: String, p: Vector3, db: float) -> void:
	if _sound.is_empty() or not is_inside_tree():
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = _sound[nm]
	a.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	a.unit_size = 26.0
	a.volume_db = db - 8.0
	a.max_db = 0.0
	add_child(a)
	a.global_position = p
	a.play()
	a.finished.connect(a.queue_free)


func _hear(there: bool, eye: Vector3) -> void:
	if _sound_job >= 0:
		if not WorkerThreadPool.is_task_completed(_sound_job):
			return
		WorkerThreadPool.wait_for_task_completion(_sound_job)
		_sound_job = -1
		var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		_rumble = AudioStreamPlayer.new()
		_rumble.stream = _sound["clack"]
		_rumble.bus = bus
		_rumble.volume_db = -80.0
		add_child(_rumble)
		_breath = AudioStreamPlayer3D.new()
		_breath.stream = _sound["chuff"]
		_breath.bus = bus
		_breath.unit_size = 11.0
		_breath.max_db = -2.0
		_breath.volume_db = -80.0
		add_child(_breath)
	if _rumble == null:
		return
	var v := 0.0
	var at := Vector3.ZERO
	if there and _sink_t < 0.0:
		v = _ride.speed / FULL
		at = Vector3(_x, _rail + 4.5, _back - ENGINE - 16.0)
		var inside := floor_of(eye - Vector3(0, 1.4, 0)) == 0
		_rumble.volume_db = lerpf(_rumble.volume_db, (-17.0 if inside else -14.0) + (3.5 if _dim > 0.5 else 0.0) if v > 0.03 else -70.0, 0.06)
	elif _arrive_t >= 0.0 and not _arrived and _arriving:
		v = clampf(2.0 * (1.0 - _arrive_t / ARRIVE), 0.0, 1.8)
		at = _arriving.to_global(Vector3(0, 4.5, -ENGINE - 16.0))
		_rumble.volume_db = lerpf(_rumble.volume_db, -19.0 if v > 0.03 else -70.0, 0.06)
	else:
		_rumble.volume_db = lerpf(_rumble.volume_db, -80.0, 0.05)
	var on := v > 0.03
	if on != _rumble.playing and (on or _rumble.volume_db < -55.0):
		_rumble.playing = on
	if on != _breath.playing:
		_breath.playing = on
	if on:
		_rumble.pitch_scale = clampf(v, 0.25, 1.5)
		_breath.pitch_scale = clampf(0.45 + v * 0.75, 0.4, 1.5)
		_breath.global_position = at
		_breath.volume_db = -7.0


# ================================================================ every frame
func _wheels(list: Array, metres: float) -> void:
	if list.is_empty():
		return
	_turn = fposmod(_turn + metres / 0.74, TAU)
	for k in 3:
		(list[k] as Node3D).rotation.x = -_turn
	(list[3] as Node3D).position = Vector3(0, 0.74 + cos(_turn) * 0.32, -12.8 - sin(_turn) * 0.32)


func _process(dt: float) -> void:
	super._process(dt)
	if not _drawn() or _look == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_clock += dt
	var eye := cam.global_position
	var there := eye.y > 66.0
	if there != _side_there:
		_change_sides(there)
	if _arrive_t >= 0.0 and not _arrived and _arriving:
		_arrive(dt)
	if there:
		_ride_on(dt, eye)
	else:
		for e: Array in _monkeys:
			var m: Node3D = e[0]
			if m.global_position.distance_to(eye) < 45.0:
				(e[1] as Dictionary)["alert"] = sin(_clock * 0.23 + float(e[2])) > 0.93 and not e == _monkeys[0]
				Animals.animate(m, e[1], dt)
	_weather(there)
	_hear(there, eye)


func _change_sides(there: bool) -> void:
	_side_there = there
	_been = _been or there
	for n: Node3D in _village:
		if is_instance_valid(n):
			n.visible = not there
	if there and _arriving:                                          # you're on it: it has left the station for good
		_arriving.queue_free()
		_arriving = null
		_axles2.clear()
		for n in get_children():
			if n.name == "TrainAtStation":
				n.queue_free()
	_look.visible = there
	_ride.visible = there
	if is_instance_valid(_train_body):
		_train_body.visible = there
	var gm := get_parent()
	if gm and gm.get("hud"):                                       # the big map shows the half you're in
		var mp: Variant = gm.get("hud").get("map")
		if mp:
			var r := map_rect()
			mp.BIG_C = r.get_center()
			mp.BIG_M = r.size
	if not there:
		_set_dark(0.0)


func _ride_on(dt: float, eye: Vector3) -> void:
	var before := _ride.gone
	var local := eye.z - _ride.position.z
	if not _ride.gorge and _sink_t < 0.0 and _ride.speed > 1.0 and _back - eye.z > ENGINE - 3.0:          # you're nearly at the engine: "the bridge is one minute ahead"
		_ride.to_gorge()
	_ride.step(dt, eye)
	_wheels(_axles, _ride.gone - before)
	var s := clampf(_ride.speed / FULL, 0.0, 1.2)
	_blow(_ride.speed)
	if _sink_t >= 0.0:
		_sink(dt)
	else:                                                          # it sways: only what you see, never what you stand on
		for k in _cars.size():
			var car: Node3D = _cars[k]
			var ph := k * 0.83
			car.rotation = Vector3(0.0011 * sin(_clock * 2.7 + ph), 0.0, 0.0042 * sin(_clock * 1.9 + ph) + 0.0016 * sin(_clock * 5.3 + ph * 2.0)) * s
			car.position.y = _rail + (0.007 * sin(_clock * 7.1 + ph * 1.7) + 0.004 * sin(_clock * 12.7 + ph)) * s
		for e: Array in _lamps:
			var p := float(e[1])
			(e[0] as Node3D).rotation = Vector3(0.07 * sin(_clock * 2.3 + p), 0.0, 0.15 * sin(_clock * 1.85 + p) + 0.04 * sin(_clock * 4.9 + p)) * s
	_set_dark(move_toward(_dim, 1.0 if _ride.in_tunnel(local, 1.5) else 0.0, dt * 3.0))
	# whoever was thrown off stays behind, as fast as the snow does
	var gm := get_parent()
	if gm and gm.get("fighters") != null and _ride.speed > 0.1:
		for u in gm.get("fighters"):
			if is_instance_valid(u) and u is Node3D and not u.get("alive") and u.get("riding") == null:
				var q := (u as Node3D).global_position
				if q.y > _rail - 6.0 and not on_train(q):
					(u as Node3D).global_position.z += _ride.speed * dt
					if q.z > _back + 160.0:
						(u as Node3D).visible = false


## In a tunnel the sky gives no light.
func _set_dark(d: float) -> void:
	if d == _dim and _amb > 0.0:
		return
	_dim = d
	var sky := get_node_or_null("Sky") as WorldEnvironment
	if sky == null:
		return
	if _amb < 0.0:
		_amb = sky.environment.ambient_light_energy
	sky.environment.ambient_light_energy = _amb * lerpf(1.0, 0.20, d)
	for e: Array in _smoke.slice(0, 2):
		(e[0] as GPUParticles3D).visible = d < 0.5


## weather.gd's fog is made for walking: at its strength on the train nobody would see the mountains go by. So this place thins it out
## there, and lets the snow come from the front. (`_fog0`, `_p` and `wind` are weather.gd's own.)
func _weather(there: bool) -> void:
	var gm := get_parent()
	if gm == null:
		return
	var w: Variant = gm.get("weather")
	if w == null or str(w.get("kind")) != "snow":
		return
	var k := float(w.get("strength"))
	Mats.peaks().set_shader_parameter("haze", clampf(0.14 + 0.32 * k, 0.0, 0.7))
	if not _been:
		return
	w.set("_fog0", ((0.0042 if _sink_t < 0.0 else 0.0026) if there else 0.0046) - 0.030 * k * k)
	if there:
		w.set("wind", Vector3(0.8, 0.0, clampf(_ride.speed * 0.36, 1.0, 7.0)))
	else:
		w.set("wind", Vector3(1.6, 0.0, 0.6))
	var p: Variant = w.get("_p")
	if p is GPUParticles3D:
		(p as GPUParticles3D).visible = _dim < 0.4


## Tests only: whoever falls off the train is put back, as the mission does it.
func _physics_process(_dt: float) -> void:
	if _arg("train-walls") == "" or get_parent() == null:
		set_physics_process(false)
		return
	for c in get_parent().get_children():
		if c is CharacterBody3D and not on_train((c as Node3D).global_position):
			var z := clampf((c as Node3D).global_position.z, _back - ENGINE - 8.0, _back - 1.0)
			(c as Node3D).global_position = near(Vector3(_x, _rail + Wagon.F, z)) + Vector3(0, 0.1, 0)
			(c as CharacterBody3D).velocity = Vector3.ZERO


func _exit_tree() -> void:
	if _sound_job >= 0:
		WorkerThreadPool.wait_for_task_completion(_sound_job)
		_sound_job = -1
	if _ride and _ride.get_parent() == null:
		_ride.free()
	super._exit_tree()


func _for_pictures() -> void:
	if _ride == null:
		return
	var e := _show.split(":")
	_ride.at_once(FULL)
	var far := float(e[1]) if e.size() > 1 else 100.0
	var s := 0.0
	if e[0] == "gorge" or e[0] == "fall":
		_ride.to_gorge()
		while s < 330.0:
			_ride.step(0.1, Vector3(_x, _rail, 0))
			s += 1.9
		_ride.roll(0.0)
		for k in 200:
			_ride.step(0.1, Vector3(_x, _rail, 0))
	else:
		while s < far:
			_ride.step(0.1, Vector3(_x, _rail, 0))
			s += 1.9
	if e[0] == "fall":
		fell("train")
		_ride.visible = true
		var t := 0.0
		while t < far * 0.01:
			_sink(0.02)
			_ride.step(0.02, Vector3(_x, _rail, 0))
			t += 0.02
		_show = "still"


# ================================================================ the map (M)
const MAP_SNOW := Color(0.40, 0.435, 0.475)
const MAP_WOOD := Color(0.235, 0.29, 0.30)
const MAP_LANE := Color(0.56, 0.60, 0.64)
const MAP_ICE := Color(0.45, 0.62, 0.74)
const MAP_IRON := Color(0.16, 0.17, 0.19)

func map_rect() -> Rect2:
	return Rect2(float(_t["x"]) - 84.0, 2.0, 168.0, 174.0) if _side_there else super.map_rect()


func map_shapes() -> Array:
	var box := func(r: Rect2) -> Array: return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]
	var out := [{"kind": "poly", "pts": box.call(Rect2(-60, -50, 440, 290)), "color": MAP_WOOD}]
	for l: Array in plan["walked"]:
		out.append({"kind": "poly", "pts": l, "color": MAP_SNOW})
	for p: Dictionary in _g.paths:
		out.append({"kind": "line", "pts": Array(p["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": p["w"], "color": MAP_LANE, "steps": false})
	for a: Dictionary in plan["yards"]:
		if a.has("name") and a["name"] in ["the station square", "the top of the street", "the forest edge"]:
			out.append({"kind": "poly", "pts": box.call(Rect2(a["rect"][0], a["rect"][1], a["rect"][2], a["rect"][3])), "color": MAP_LANE})
	var q: Array = OwnProps.PLAT
	out.append({"kind": "poly", "pts": box.call(Rect2(q[0], q[1], float(q[2]) - float(q[0]), float(q[3]) - float(q[1]))), "color": MAP_LIKE["concrete"]})
	for s: float in [-0.75, 0.75]:
		out.append({"kind": "line", "pts": [[166.0 + s, 2.0], [166.0 + s, 176.0]], "w": 0.4, "color": MAP_IRON, "steps": false})
	out.append({"kind": "line", "pts": [[166.0, 2.0], [166.0, 176.0]], "w": 2.4, "color": MAP_IRON, "steps": true})
	var r: Array = OwnProps.POOL
	out.append({"kind": "poly", "pts": box.call(Rect2(r[0], r[1], float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))), "color": Color(0.22, 0.48, 0.52)})
	for e: Array in plan["ice"]:
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": float(e[2]) * 0.9, "color": MAP_ICE})
	for h: House in _houses:
		out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	# and the train
	var x := float(_t["x"])
	var y := float(_t["back"])
	out.append({"kind": "line", "pts": [[x, -40.0], [x, 230.0]], "w": 2.4, "color": MAP_IRON, "steps": true})
	for w: Wagon in _wagons:
		if w.k < 9:
			out.append({"kind": "poly", "pts": box.call(Rect2(x - 1.64, y + Wagon.PITCH * w.k, 3.28, Wagon.HL * 2.0)), "color": Color(0.36, 0.33, 0.29) if Wagon.covered(w.k) else Color(0.46, 0.42, 0.36)})
			out.append({"kind": "line", "pts": [[x, y + Wagon.PITCH * w.k + Wagon.HL * 2.0], [x, y + Wagon.PITCH * (w.k + 1)]], "w": 1.4, "color": MAP_LANE, "steps": false})
	out.append({"kind": "poly", "pts": box.call(Rect2(x - 1.64, y + ENGINE, 3.28, 10.0)), "color": Color(0.36, 0.33, 0.29)})
	out.append({"kind": "poly", "pts": box.call(Rect2(x - 1.3, y + ENGINE + 10.0, 2.6, 7.6)), "color": Color(0.10, 0.10, 0.11)})
	return out


func map_names() -> Array:
	var out := super.map_names()
	for a: Dictionary in plan["yards"]:
		if a.has("name") and a.has("kind") and a["name"] != "the railway line":
			var r: Array = a["rect"]
			out.append({"at": [float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5], "text": a["name"], "size": "big", "turn": false, "room": float(r[2])})
	out.append({"at": [157.9, 38.0], "text": "the platform", "size": "big", "turn": false, "room": 12.0})
	for p: Dictionary in _g.paths:
		var c: Vector2 = _g.path_at(p, float(p["len"]) * 0.5)
		out.append({"at": [c.x, c.y], "text": p["name"], "size": "street", "turn": false, "room": 24.0})
	for w: Wagon in _wagons:
		out.append({"at": [float(_t["x"]) + 13.0, float(_t["back"]) + (Wagon.PITCH * w.k + Wagon.HL if w.k < 9 else ENGINE + 9.0)], "text": w.nm, "size": "street", "turn": false, "room": 24.0})
	return out
