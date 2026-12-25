extends "res://scripts/line/place_base.gd"
## Level 10, "Monsoon Bridge": a river town in Thailand at four in the afternoon, in the rain. Rice terraces, wooden houses with lamps
## in the windows, a market under tin roofs, a brown river in flood, and the long wooden bridge the whole valley depends on; built
## from design/bridge.json. What's general is in place_base.gd; its own:
##   place_bridge_ground.gd   fields, river, ford, the ledges under the bridge     place_bridge_look.gd    how it all looks
##   place_bridge_house.gd    the houses                                           place_bridge_props.gd   everything that stands about
##   place_bridge_span.gd     the bridge, in pieces                                place_bridge_fall.gd    and how it falls
##   place_bridge_plants.gd   what grows, rice too                                 place_bridge_life.gd    ducks and frogs
##   light_bridge.gd          the light                                            place_bridge_air.gd     how far you see in the rain
##
## WHAT THE MISSION CHANGES
##   build_piece(kind, pos, yaw)   "bags": a wall of sandbags 4 m long; "wire": a coil of barbed wire (stops people, not bullets);
##                                 "gun": a low ring of bags round a machine gun. With cover for whoever stands behind it.
##   fell("bridge")                the bridge falls into the river, about four seconds from end to end. Nobody of ours goes with it.
##   on_bridge(p) -> bool          is somebody at `p` on it, or on the walk under it?
## SPOTS of its own: piers (the bays beside the three pillars), bridge_ends (west, east), all others from the plan
## THE WALKING MAP never leads over the places where something can be built (plan "builds"), so nobody walks into it later.
## After changing its shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=bridge --bake

const OwnGround := preload("res://scripts/line/place_bridge_ground.gd")
const OwnProps := preload("res://scripts/line/place_bridge_props.gd")
const OwnHouse := preload("res://scripts/line/place_bridge_house.gd")
const View := preload("res://scripts/line/place_bridge_look.gd")
const Green := preload("res://scripts/line/place_bridge_plants.gd")
const Fall := preload("res://scripts/line/place_bridge_fall.gd")
const Life := preload("res://scripts/line/place_bridge_life.gd")
const Air := preload("res://scripts/line/place_bridge_air.gd")

var garden: Green
var bridge: Fall
var _baking := false
var _boats: Array = []                     # [node, height, phase]
var _clock := 0.0
var built: Array = []                      # what has been built: {kind, node}


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var own := OwnHouse.new()
		own.setup(_g, lines[k][0], k, lines[k][1])
		_houses[k] = own


## The walking map's heights are a little rough, and a ray that falls exactly on an edge of the ground's triangles slips through.
func _true_height(p: Vector3) -> Vector3:
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))


# ================================================================ meshes and nodes
func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, mat, far, shadow)
	if mi and nm in ["Inside", "Things", "Detail"]:                 # walls and roofs throw the shadows: that's enough
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _own_nodes() -> void:
	var land: Node3D = get_node("Land")
	var seen := DisplayServer.get_name() != "headless"
	var g := _g as OwnGround
	var out := _out as OwnProps
	var mat: Material = View.floor_material(g) if seen else Kit.material()
	for key: Vector2i in g.tiles:
		_add_mesh(land, "Floor_%d_%d" % [key.x, key.y], g.tiles[key], mat, 0.0, false)
		if not keep_shapes:
			(g.tiles[key] as Kit.Geo).wipe()
	var far := land.get_node_or_null("Hills") as MeshInstance3D
	if far:
		far.material_override = View.far_material() if seen else null
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sea := land.get_node("Sea") as MeshInstance3D
	sea.mesh = View.river_mesh(g)
	sea.scale = Vector3.ONE
	var water := sea.material_override as ShaderMaterial
	water.set_shader_parameter("surge", Vector2(-999.0, 0.0))
	water.set_shader_parameter("broken", 0.0)
	var stone := PackedVector4Array()
	for c: float in out.span.pillars:
		stone.append(Vector4(_g.wx(c), _g.wz(101.0), 1.3, 6.4))
	water.set_shader_parameter("pillars", stone)
	water.set_shader_parameter("line_", Vector4(_g.wx(119.0), _g.wx(119.0), _g.wx(181.0), _g.wz(101.0)))
	bridge = Fall.new()
	bridge.name = "Bridge"
	add_child(bridge)
	bridge.setup(self, out.span.pieces, water, quality)
	for l: Array in out.labels:
		_sign(self, l)
		(get_child(-1) as Label3D).modulate = l[4]
	if quality > 0:
		for l: Array in out.lamps_out:
			_lamp(self, l[0], l[1], l[2], Color(1.0, 0.61, 0.29))
	for e: Dictionary in out.floaters:
		var n := MeshInstance3D.new()
		n.name = "Boat"
		n.mesh = (e["geo"] as Kit.Geo).mesh(Kit.material())
		n.position = e["at"]
		n.rotation.y = e["yaw"]
		n.visibility_range_end = 190.0
		add_child(n)
		stats["tris"] = int(stats["tris"]) + (e["geo"] as Kit.Geo).tris()
		_boats.append([n, (e["at"] as Vector3).y, float(e["yaw"]) * 3.0 + n.position.x])
	if not seen:
		return
	garden = Green.new()
	garden.name = "Garden"
	add_child(garden)
	garden.ground = _g
	var n: Array = garden.plant(out.plants, quality)
	stats["trees"] = n[0]
	stats["tree_groups"] = n[1]
	var keep := out.keep_soft.duplicate()
	for h: House in _houses:                                        # nothing grows through a floor
		var u := 1.0
		while u < h.w:
			var v := 1.0
			while v < h.d:
				keep.append([h.x + u, h.y + v, 1.75])
				v += 2.0
			u += 2.0
	for r: Array in plan.get("paved", []):
		var u := 1.0
		while u < float(r[2]):
			var v := 1.0
			while v < float(r[3]):
				keep.append([float(r[0]) + u, float(r[1]) + v, 1.6])
				v += 2.0
			u += 2.0
	garden.setup(_g, keep, quality, Array(OS.get_cmdline_user_args()).any(func(s: String) -> bool: return s.begins_with("--shots")))
	_run_off(out)
	_towers()
	_mist()
	var life := Life.new()
	life.name = "Life"
	add_child(life)
	life.setup(self)
	var air := Air.new()
	air.name = "Air"
	add_child(air)


## Rain runs off every roof.
func _run_off(out: OwnProps) -> void:
	var by := {}
	var all := out.drips.duplicate()
	for h: House in _houses:
		all.append_array((h as OwnHouse).eaves)
	for p: float in out.span.pillars:                               # the bays' roofs on the bridge
		for s: float in [97.5 - 2.95, 104.5 + 2.95]:
			all.append([_g.W(p - 2.8, s, 10.28), _g.W(p + 2.8, s, 10.28), 9.6])
	for e: Array in all:
		var m := ((e[0] as Vector3) + (e[1] as Vector3)) * 0.5
		var key := Vector2i(floori(m.x / 52.0), floori(m.z / 52.0))
		if not by.has(key):
			by[key] = []
		by[key].append(e)
	var mat := View.drip_material()
	for key: Vector2i in by:
		var mi := MeshInstance3D.new()
		mi.name = "RunOff"
		mi.mesh = View.drip_mesh(by[key])
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = [48.0, 62.0, 80.0][quality]
		add_child(mi)


## Limestone towers behind the valley, green on top, half lost in the mist.
func _towers() -> void:
	var m := Kit.Geo.new()
	for e: Array in plan.get("towers", []):                         # [x, y, radius, height]
		var r := float(e[2])
		var hh := float(e[3])
		var o := _g.W(e[0], e[1], (_g as OwnGround).far_h(e[0], e[1]) - 8.0)
		var sides := 26
		var rings := 15
		var base := m.v.size()
		var sd := float(e[0]) * 0.13 + float(e[1]) * 0.07
		for k in rings + 1:
			var t := float(k) / rings
			var w := lerpf(1.18, 0.80, smoothstep(0.0, 0.25, t)) * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, t - 0.55) / 0.45, 2.6)))
			for q in sides + 1:
				var a := float(q % sides) / sides * TAU
				var lump := 1.0 + 0.20 * sin(a * 2.0 + sd) + 0.11 * sin(a * 5.0 + sd * 3.0 + t * 2.0) + 0.06 * sin(a * 9.0 - sd + t * 7.0)
				m.v.append(o + Vector3(cos(a) * r * w * lump, hh * (t + 0.035 * sin(a * 3.0 + sd)), sin(a) * r * w * lump))
				m.c.append(Color.WHITE)
				m.t.append(Vector2(1, 0))
		for k in rings + 1:
			for q in sides + 1:
				var i := base + k * (sides + 1) + q
				var l := base + k * (sides + 1) + posmod(q - 1, sides)
				var rr := base + k * (sides + 1) + (q + 1) % sides
				var dn := i - (sides + 1) if k > 0 else i
				var up := i + (sides + 1) if k < rings else i
				var nn := (m.v[l] - m.v[rr]).cross(m.v[up] - m.v[dn])
				nn = nn.normalized() if nn.length() > 0.001 else Vector3.UP
				if nn.dot(m.v[i] - o - Vector3(0, hh * 0.4, 0)) < 0.0:
					nn = -nn
				m.n.append(nn)
		for k in rings:
			for q in sides:
				var a := base + k * (sides + 1) + q
				var b := a + sides + 1
				m.i.append_array(PackedInt32Array([a, b + 1, b, a, a + 1, b + 1]))
	if m.i.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Towers"
	mi.mesh = m.mesh(View.far_material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	stats["tris"] = int(stats["tris"]) + m.tris()


func _mist() -> void:
	var k := 0
	for e: Array in plan.get("mist", []):                           # [x, y, its foot's height, how wide, how high, turned, how thick]
		var q := QuadMesh.new()
		q.size = Vector2(e[3], e[4])
		var mi := MeshInstance3D.new()
		mi.name = "Mist"
		mi.mesh = q
		mi.material_override = View.mist_material(float(e[6]), k * 0.37)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = _g.W(e[0], e[1], float(e[2]) + float(e[4]) * 0.5)
		mi.rotation.y = -deg_to_rad(float(e[5]))
		k += 1


func _process(dt: float) -> void:
	super._process(dt)
	_clock += dt
	for b: Array in _boats:                                         # the river pulls at them
		var n: Node3D = b[0]
		var ph: float = b[2]
		n.position.y = float(b[1]) + sin(_clock * 1.5 + ph) * 0.05
		n.rotation.z = sin(_clock * 1.2 + ph) * 0.035
		n.rotation.x = sin(_clock * 1.7 + ph * 0.7) * 0.016


# ================================================================ what the mission changes
func fell(id: String) -> void:
	if id != "bridge" or bridge.down:
		return
	bridge.fall()
	(_g as OwnGround).bridge_up = false


func wreck(what: String, _i: int = 0) -> void:
	fell(what)


func on_bridge(p: Vector3) -> bool:
	return not bridge.down and bridge.on_it(p)


## Nobody walks over a bridge that isn't there.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var p := super.path(from, to)
	if bridge and bridge.down:
		for q in p:
			if bridge.on_it(q):
				return PackedVector3Array()
	return p


func near(p: Vector3) -> Vector3:
	var q := super.near(p)
	if bridge and bridge.down and bridge.on_it(q):
		var ends: Array = spots["bridge_ends"]
		var west: bool = q.distance_to(ends[0]) < q.distance_to(ends[1])
		return super.near((ends[0] if west else ends[1]) + Vector3(-3.0 if west else 3.0, 0, 0))
	return q


## The player's own defences. pos: on the ground in the middle of it; yaw: which way it looks (-Z).
func build_piece(kind: String, pos: Vector3, yaw: float) -> Node3D:
	pos.y = ground_at(pos.x, pos.z)
	var n := Node3D.new()
	n.name = "Built_" + kind
	add_child(n)
	n.position = pos
	n.rotation.y = yaw
	var m := Kit.Geo.new()
	var s := Kit.Sol.new()
	var r := RandomNumberGenerator.new()
	r.seed = roundi(pos.x * 31.0 + pos.z * 17.0)
	var stop := 1
	var behind := []                                                # where somebody can kneel behind it
	match kind:
		"wire":
			stop = BARRIER                                           # people stop at it, bullets and eyes don't
			_coils(m, r)
			s.cbox(Vector3(0, 0.55, 0), Vector3(4.2, 1.1, 0.9), 0.0, "metal")
		"gun":
			for q in 7:
				var a := lerpf(-1.75, 1.75, q / 6.0)
				var c := Vector3(sin(a) * 1.22, 0, -cos(a) * 1.22)
				for row in 3:
					Rooms.bag(m, Transform3D(Basis(Vector3.UP, -a + r.randf_range(-0.1, 0.1)), c + Vector3(0, 0.12 + row * 0.215, 0)), Vector3(0.60, 0.25, 0.40), Kit.CK(Kit.BURLAP, Color(0.56, 0.51, 0.41) * r.randf_range(0.82, 1.1)))
				s.cbox(c + Vector3(0, 0.36, 0), Vector3(0.62, 0.72, 0.40), -a, "sand")
		_:
			Rooms.sandbags(m, Transform3D(), 4.0, r)
			s.cbox(Vector3(0, 0.53, 0), Vector3(4.0, 1.06, 0.62), 0.0, "sand")
			behind = [Vector3(-1.35, 0, 0.84), Vector3(0, 0, 0.84), Vector3(1.35, 0, 0.84)]
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m.mesh(Kit.material())
	n.add_child(mi)
	Kit.bodies(s, n, stop, {})
	built.append({"kind": kind, "node": n})
	var gm := get_parent()
	for v: Vector3 in behind:
		var at_ := n.transform * v
		at_.y = ground_at(at_.x, at_.z)
		var c := {"pos": at_, "normal": -n.global_basis.z, "high": false, "place": place_name(at_)}
		covers.append(c)
		if gm and "_covers" in gm:                                   # the brains look for cover square by square
			var key: Vector2i = gm._cell(at_)
			if not gm._covers.has(key):
				gm._covers[key] = []
			gm._covers[key].append(c)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		mi.scale = Vector3(1.0, 0.05, 1.0)
		var tw := create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return n


## Barbed wire: two coils side by side, one on top, on crossed stakes.
func _coils(m: Kit.Geo, r: RandomNumberGenerator) -> void:
	var steel := Kit.C(Kit.METAL, 0.30, 0.29, 0.27)
	for e: Array in [[0.36, -0.30, 0.36], [0.36, 0.30, 0.36], [0.80, 0.0, 0.34]]:
		var n := 88
		var last := Vector3.ZERO
		for k in n + 1:
			var a := k * TAU / 8.0
			var rr := float(e[2]) * (1.0 + 0.07 * sin(k * 1.9))
			var p := Vector3(-2.05 + 4.1 * k / n, float(e[0]) + sin(a) * rr, float(e[1]) + cos(a) * rr)
			if k > 0:
				m.tube(last, p, 0.007, 0.007, 3, steel, false, false)
				if k % 2 == 0:
					var o := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)).normalized() * 0.045
					m.tube(p - o, p + o, 0.004, 0.004, 3, steel, false, false)
			last = p
	for x: float in [-2.0, 0.0, 2.0]:
		for s: float in [-1.0, 1.0]:
			m.tube(Vector3(x, -0.1, s * 0.42), Vector3(x, 1.15, -s * 0.42), 0.035, 0.03, 6, Kit.C(Kit.WOOD, 0.40, 0.31, 0.21), true, true)


# ================================================================ the walking map
## The bridge's pieces are solid too; nobody walks on the river's bed, nor outside the edges.
func _all_solids() -> Array:
	var out := super._all_solids()
	for d: Dictionary in (_out as OwnProps).span.pieces:
		out.append(d["sol"])
	if _baking:
		var land := Kit.Sol.new()
		for nm: String in _sol_nature.faces:
			var f: PackedVector3Array = _sol_nature.faces[nm]
			var kept := PackedVector3Array()
			for k in range(0, f.size(), 3):
				var c := (f[k] + f[k + 1] + f[k + 2]) / 3.0
				if c.y > -0.68 and absf(c.x) < _g.half.x - 3.0 and absf(c.z) < _g.half.y - 3.0:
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


## A steep little roof over every place where something may be built: the walking map leaves it out, and nobody stands on top.
func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var f := PackedVector3Array()
	for e: Array in plan.get("builds", []):
		var o := at(e[0], e[1])
		var bs := Basis(Vector3.UP, -deg_to_rad(float(e[2])))
		var hw := 1.45 if e[3] == "gun" else 2.15
		var z0 := -1.45 if e[3] == "gun" else -0.50
		var z1 := 0.45 if e[3] == "gun" else 0.50
		var a := o + bs * Vector3(-hw, -0.4, z0)
		var b := o + bs * Vector3(hw, -0.4, z0)
		var c := o + bs * Vector3(hw, -0.4, z1)
		var d := o + bs * Vector3(-hw, -0.4, z1)
		var t0 := o + bs * Vector3(-hw, 1.9, (z0 + z1) * 0.5)
		var t1 := o + bs * Vector3(hw, 1.9, (z0 + z1) * 0.5)
		for t: Array in [[a, b, t1], [a, t1, t0], [c, d, t0], [c, t0, t1], [b, c, t1], [d, a, t0]]:
			f.append_array(PackedVector3Array([t[0], t[1], t[2], t[0], t[2], t[1]]))
	src.add_faces(f, Transform3D.IDENTITY)


# ================================================================ spots, names and the map (M)
func _own_spots() -> void:
	var s: Dictionary = plan["span"]
	var ym := (float(s["y0"]) + float(s["y1"])) * 0.5
	spots["piers"] = (_out as OwnProps).span.pillars.map(func(c: float) -> Vector3: return _g.W(c, float(s["y0"]) - 1.15, float(s["h"])))
	spots["bridge_ends"] = [_g.W(s["x0"], ym, float(s["h"])), _g.W(s["x1"], ym, float(s["h"]))]


func _fill_grounds() -> void:
	for z: Array in plan.get("near_zones", []) + plan.get("zones", []):
		_place(z[0], "square" if z[0] in ["the west end", "the east end"] else "yard", z[1], z[2], float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), 0.0, 22.0)
	var s: Dictionary = plan["span"]
	_place("the bridge", "yard", s["x0"], float(s["y0"]) - 2.7, s["x1"], float(s["y1"]) + 2.7, 4.0, 16.0)
	for t: Dictionary in (_g as OwnGround).roads:
		var b := Rect2((t["pts"] as PackedVector2Array)[0], Vector2.ZERO)
		for p: Vector2 in t["pts"]:
			b = b.expand(p)
		_place(t["name"], "street", maxf(b.position.x, 0.0), maxf(b.position.y, 0.0), minf(b.end.x, 260.0), minf(b.end.y, 200.0), 0.3, 16.0)


const MAP_GRASS := Color(0.20, 0.30, 0.15)
const MAP_FIELD := Color(0.27, 0.40, 0.24)
const MAP_WOOD := Color(0.11, 0.21, 0.11)
const MAP_ROAD := Color(0.44, 0.32, 0.21)
const MAP_RIVER := Color(0.36, 0.26, 0.17)
const MAP_PAVED := Color(0.42, 0.36, 0.30)

func map_shapes() -> Array:
	var g := _g as OwnGround
	var box := func(x: float, y: float, w: float, d: float) -> Array: return [[x, y], [x + w, y], [x + w, y + d], [x, y + d]]
	var r := map_rect().grow(60.0)
	var out := [{"kind": "poly", "pts": box.call(r.position.x, r.position.y, r.size.x, r.size.y), "color": MAP_GRASS}]
	for e: Array in plan["paddies"]:
		var q := Rect2(e[0], e[1], float(e[2]) - float(e[0]), float(e[3]) - float(e[1])).intersection(r)
		out.append({"kind": "poly", "pts": box.call(q.position.x, q.position.y, q.size.x, q.size.y), "color": MAP_FIELD})
		var y := q.position.y + 3.0                                    # the banks between them
		while y < q.end.y:
			out.append({"kind": "line", "pts": [[q.position.x, y], [q.end.x, y]], "w": 0.6, "color": MAP_FIELD.lightened(0.10), "steps": false})
			y += 6.0
	for e: Array in plan.get("woods", []):
		var q := Rect2(e[0], e[1], float(e[2]) - float(e[0]), float(e[3]) - float(e[1])).intersection(r)
		out.append({"kind": "poly", "pts": box.call(q.position.x, q.position.y, q.size.x, q.size.y), "color": MAP_WOOD})
	for e: Array in plan.get("flats", []):
		if e.size() > 6:
			out.append({"kind": "poly", "pts": box.call(e[0], e[1], e[2], e[3]), "color": MAP_GRASS.lightened(0.07)})
	out.append({"kind": "line", "pts": Array(g.river["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": 40.0, "color": MAP_RIVER, "steps": false})
	for e: Array in plan.get("ponds", []):
		out.append({"kind": "circle", "at": [e[0], e[1]], "r": e[2], "color": Color(0.26, 0.36, 0.34)})
	for t: Dictionary in g.roads:
		out.append({"kind": "line", "pts": Array(t["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": t["w"], "color": MAP_ROAD, "steps": false})
	for e: Array in plan.get("paved", []):
		out.append({"kind": "poly", "pts": box.call(e[0], e[1], e[2], e[3]), "color": MAP_PAVED})
	for d: Array in g.decks:
		out.append({"kind": "poly", "pts": box.call(d[0], d[1], d[2], d[3]), "color": MAP_LIKE["wood"].lightened(0.05)})
	for e: Array in plan.get("flights", []):
		out.append({"kind": "line", "pts": [[e[0], e[1]], [e[3], e[4]]], "w": e[6], "color": MAP_LIKE["wood"], "steps": true})
	var s: Dictionary = plan["span"]
	if bridge == null or not bridge.down:
		out.append({"kind": "poly", "pts": box.call(s["x0"], s["y0"], float(s["x1"]) - float(s["x0"]), float(s["y1"]) - float(s["y0"])), "color": Color(0.62, 0.47, 0.31)})
	for c: float in (_out as OwnProps).span.pillars:
		out.append({"kind": "poly", "pts": box.call(c - 2.5, float(s["y0"]) - 2.5, 5.0, 12.0), "color": Color(0.54, 0.50, 0.43)})
	var mk: Array = plan["market"]
	out.append({"kind": "house", "rect": [mk[0], mk[1], mk[2], mk[3]], "floors": 1})
	var st: Array = plan["stable"]
	out.append({"kind": "house", "rect": [st[0], st[1], st[2], st[3]], "floors": 1})
	for h: House in _houses:
		out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	return out


func map_names() -> Array:
	var out := []
	for h: House in _houses:
		out.append({"at": [h.x + h.w * 0.5, h.y + h.d * 0.5], "text": h.nm, "size": "house", "turn": false, "room": h.w - 0.6})
	for e: Array in plan.get("map_names", []):
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
