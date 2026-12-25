extends "res://scripts/line/place_base.gd"
## Level 6, "Canyon Road": a gorge in the red desert, a village cut into the rock, and a drone base in old halls behind a carved
## front, built from design/canyon.json. What's general is in place_base.gd; its own:
##   place_canyon_ground.gd   the rock: walls that wind and overhang, the sand, the desert     place_canyon_look.gd   how it looks
##   place_canyon_house.gd    the village's houses                 place_canyon_room.gd    rooms in the rock (to the rest of the
##   place_canyon_front.gd    the cliff's carved front             game they're houses with one floor; floor_of() knows better)
##   place_canyon_props.gd    everything that stands about         place_canyon_gear.gd    rugs, jars, drones, aerials, racks, the door
##   light_canyon.gd          sun, sky, dust
##
##   open_gate("hangar")      the steel door is blown in: its plates fall inwards; path() goes through it a moment later
##   fell("mast0" / "mast1")  an aerial topples and lies there;   fell("rack0" .. "rack3")   a rack of drones, burnt out
##   props: hangar (the door), aerials, racks
## After changing its shape in code raise nav_version() and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=canyon --bake
## (The check gets the hangar open from the start: it wants to walk everywhere. --shut keeps it shut.)

const OwnGround := preload("res://scripts/line/place_canyon_ground.gd")
const OwnProps := preload("res://scripts/line/place_canyon_props.gd")
const Village := preload("res://scripts/line/place_canyon_house.gd")
const Room := preload("res://scripts/line/place_canyon_room.gd")
const Stone := preload("res://scripts/line/place_canyon_look.gd")
const Gear := preload("res://scripts/line/place_canyon_gear.gd")
const Trees := preload("res://scripts/battle/props_trees.gd")
const Animals := preload("res://scripts/battle/models_animal.gd")

const LAMPS := {"white": Color(0.93, 0.95, 1.0), "warm": Color(1.0, 0.88, 0.74), "red": Color(1.0, 0.16, 0.08)}

var _rooms: Array = []                  # Room objects (they're in _houses too, after the real houses)
var _room_of := {}                      # node name -> Room
var _openings: Array = []               # holes in the cliff's front
var _for_nav := false
var _rock_solids: Array = []            # Kit.Sol of every piece of wall
var _rock_low: Array = []               # the lowest few metres of them, for the walking map
var _goats: Array = []
var _wind_t := 0.0
var _grid_from: Array = []


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	var p := OwnProps.new()
	p.openings = _openings
	return p


func _home_spots() -> Array:
	var out := [place_of(plan["route"][0])]
	for r: Room in _rooms:
		if r.nm == "Hangar":                                       # shut off until its door is open
			out.append(r.P(r.w * 0.5, r.d * 0.5 + 4.6, 0.0))
	return out


func build(p: Dictionary, q: int) -> void:
	if not Props._tree_mesh.has("date_palm"):
		var r := RandomNumberGenerator.new()
		r.seed = 77
		Props._tree_mesh["date_palm"] = Trees._palm(r, {"h": 7.6, "lean": 0.07, "fronds": 20, "flen": 3.3, "fw": 0.62, "r": 0.24, "leaf": "palm", "tint": Color(0.86, 0.86, 0.66), "dead": 5, "nuts": true, "stiff": true})
	Stone.outdoor()
	super.build(p, q)
	if keep_shapes and not "--shut" in OS.get_cmdline_user_args():
		open_gate("hangar")
		NavigationServer3D.map_set_use_async_iterations(_map, false)
		NavigationServer3D.map_force_update(_map)
		NavigationServer3D.map_set_use_async_iterations(_map, true)


# ================================================================ houses and rooms
func _own_plan() -> void:
	var rows: Array = plan["buildings"]
	for k in rows.size():
		var h := Village.new()
		h.setup(_g, rows[k], k, false)
		_houses[k] = h
	if not plan.has("inside"):
		return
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
		var at_ := float(e[2])
		if str(e[0]) == "":                                        # out into the open: [.., .., .., .., .., style, side, how far, [balcony]]
			var side: String = e[6]
			var way := {"side": side, "at": at_ - (b.x if side in ["S", "N"] else b.y), "w": float(e[3]), "b0": 0.0, "b1": float(e[4]), "gap": float(e[7]), "z1": b.z0, "style": style, "mine": true, "out": true}
			if e.size() > 8:
				way["balcony"] = e[8]
			b.ways.append(way)
			if side == "S":
				_openings.append([at_ - float(e[3]) * 0.5, at_ + float(e[3]) * 0.5, b.z0, b.z0 + float(e[4]), "great" if style == "great" else "door", e[8] if e.size() > 8 else [], b.nm])
			continue
		var a: Room = by[e[0]]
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
	for e: Array in plan["inside"]["windows"]:                     # [room, side, where, width, bottom, top, depth]
		var r: Room = by[e[0]]
		r.ways.append({"side": e[1], "at": float(e[2]) - (r.x if e[1] in ["S", "N"] else r.y), "w": float(e[3]), "b0": float(e[4]), "b1": float(e[5]), "gap": float(e[6]), "z1": r.z0, "style": "carved", "mine": true, "window": true})
		if e[1] == "S":
			_openings.append([float(e[2]) - float(e[3]) * 0.5, float(e[2]) + float(e[3]) * 0.5, r.z0 + float(e[4]), r.z0 + float(e[5]), "window", [], r.nm])
	for r: Room in _rooms:
		if r.nm == "Hangar":
			for e: Array in plan["racks"]:
				r.keep[0].append(Rect2(float(e[0]) - r.x - 3.6, float(e[1]) - r.y - 1.7, 7.2, 3.4))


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
	for h: House in _houses:
		if h is Room:
			break
		if p.x > h.o.x - grow and p.x < h.o.x + h.w + grow and p.z < h.o.z + grow and p.z > h.o.z - h.d - grow and p.y > h.z0 - 0.6 and p.y < h.z0 + h.floors * h.fh + 9.0:
			return h
	return null


## Rooms in the rock say which floor of the cliff they're on.
func floor_of(p: Vector3) -> int:
	var h := _house_at(p)
	if h is Room:
		return (h as Room).storey + (1 if h.nm == "Hangar" and p.y > h.z0 + Room.GALLERY - 0.6 else 0)
	return super.floor_of(p)


func _true_height(p: Vector3) -> Vector3:
	var r := _room_at(p + Vector3(0, 0.3, 0))
	if r:
		return Vector3(p.x, r.z0, p.z) if absf(p.y - r.z0) < 0.3 else p
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))


# ================================================================ meshes and materials
func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := super._add_mesh(parent, nm, geo, mat, far, shadow)
	if mi == null:
		return null
	var kind := nm.split("_")[0]
	var r: Room = _room_of.get(str(parent.name))
	if kind == "Glass":
		return mi
	if r and kind in ["Inside", "Things"]:
		mi.material_override = Stone.inside(LAMPS.get(str(r.row.get("light", "white")), LAMPS["white"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif not kind in ["Inside", "Things"]:
		mi.material_override = Stone.outdoor()
		if kind == "Hills":                                        # (the desert outside the map: its shadows never reach us)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _own_nodes() -> void:
	var g := _g as OwnGround
	WorkerThreadPool.wait_for_group_task_completion(g.job)
	var land: Node3D = get_node("Land")
	for key: Vector2i in g.tiles:
		_add_mesh(land, "Sand_%d_%d" % [key.x, key.y], g.tiles[key], Kit.material())
		if not keep_shapes:
			(g.tiles[key] as Kit.Geo).wipe()
	_add_mesh(land, "Crown", g.crown, Kit.material())
	var body := StaticBody3D.new()
	body.name = "Rock"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "stone")
	for k in g.walls.size():
		var mi := _add_mesh(land, "Rock_%d" % k, g.walls[k], Kit.material())
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if not keep_shapes:
			(g.walls[k] as Kit.Geo).wipe()
		var f: PackedVector3Array = g.walls_solid[k]
		if f.is_empty():
			continue
		var s := Kit.Sol.new()
		s.add_faces("stone", f)
		_rock_solids.append(s)
		var low := Kit.Sol.new()                                   # (nobody walks along the top of the rock)
		low.add_faces("stone", g.walls_low[k])
		_rock_low.append(low)
		var cs := ConcavePolygonShape3D.new()
		cs.backface_collision = true
		cs.set_faces(f)
		var ow := body.create_shape_owner(body)
		body.shape_owner_add_shape(ow, cs)
	land.add_child(body)
	_aerials()
	_racks()
	_hangar_door()
	if quality > 0:                                                # in the rock the sky gives no light: steel shines with this instead
		for e: Array in [[165.0, 148.6, 242.0, 181.0, 9.0, 23.4], [234.0, 112.0, 294.0, 155.0, 9.0, 20.4]]:
			var pr := ReflectionProbe.new()
			pr.size = Vector3(float(e[2]) - float(e[0]), float(e[5]) - float(e[4]), float(e[3]) - float(e[1]))
			add_child(pr)
			pr.position = _g.W((float(e[0]) + float(e[2])) * 0.5, (float(e[1]) + float(e[3])) * 0.5, (float(e[4]) + float(e[5])) * 0.5)
			pr.interior = true
			pr.ambient_mode = ReflectionProbe.AMBIENT_COLOR
			pr.ambient_color = Color(0.80, 0.68, 0.58)
			pr.ambient_color_energy = 0.44
			pr.intensity = 0.22
			pr.max_distance = 30.0
			pr.update_mode = ReflectionProbe.UPDATE_ONCE
	if DisplayServer.get_name() != "headless":
		for e: Array in plan.get("dust", []):                       # [x, y, wide, deep, high, turned, how thick]: it shows the sun's beams
			if quality == 0:
				break
			var fv := FogVolume.new()
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			fv.size = Vector3(e[2], e[4], e[3])
			var fm := FogMaterial.new()
			fm.density = float(e[6])
			fm.albedo = Color(1.0, 0.80, 0.58)
			fm.edge_fade = 0.5
			fv.material = fm
			add_child(fv)
			fv.position = _g.W(e[0], e[1], _g.nature(e[0], e[1]) + float(e[4]) * 0.38)
			fv.rotation.y = deg_to_rad(float(e[5]))
		for e: Array in (_out as OwnProps).goats:
			var n: Node3D = Animals.build("goat", _goats.size())
			add_child(n)
			n.position = e[0]
			n.rotation.y = float(e[1])
			_goats.append(n)


func _process(dt: float) -> void:
	super._process(dt)
	_wind_t -= dt
	if _wind_t < 0.0:
		_wind_t = 0.7
		Stone.same_wind()
	for k in _goats.size():
		Animals.animate(_goats[k], {"speed": 0.0, "graze": k % 3 != 1}, dt)


# ================================================================ things the mission blows up
func _aerials() -> void:
	props["aerials"] = []
	for k in (plan.get("aerials", []) as Array).size():
		var e: Dictionary = plan["aerials"][k]                       # {"at": spot, "fall": compass degrees it falls towards, "down": how far, "guys": [[x, y, h], ...], "cable"}
		var n := Gear.aerial_node(k)
		n.name = "Aerial%d" % k
		add_child(n)
		n.position = _spot(e["at"])
		var feet := (e.get("guys", []) as Array).map(func(q: Array) -> Vector3: return _g.W(q[0], q[1], q[2]) - n.position)
		var c: Array = e.get("cable", [])                              # [x, y, height, how far it sags]
		n.add_child(Gear.guys(feet, _g.W(c[0], c[1], c[2]) - n.position, c[3]) if c else Gear.guys(feet))
		for b: Array in [[Vector3(0, 1.2, 0), Vector3(0.62, 2.4, 0.62), "Standing"], [Vector3(1.15, 0.5, 0.2), Vector3(0.6, 1.0, 0.45), "Box"], [Vector3(0, 0.08, 0), Vector3(1.5, 0.16, 1.5), "Foot"]]:
			var s := Kit.Sol.new()
			s.cbox(b[0], b[1], 0.0, "metal")
			var holder := Node3D.new()
			holder.name = b[2]
			n.add_child(holder)
			Kit.bodies(s, holder, 1, {})
		props["aerials"].append(n)


func _racks() -> void:
	props["racks"] = []
	for k in (plan.get("racks", []) as Array).size():
		var e: Array = plan["racks"][k]                              # [x, y, height of the floor, which side you stand on: 1 north, -1 south]
		var n := Gear.rack_node(k)
		n.name = "Rack%d" % k
		add_child(n)
		n.position = _g.W(e[0], e[1], e[2])
		var s := Kit.Sol.new()
		s.cbox(Vector3(0, 1.35, 0), Vector3(5.3, 2.7, 1.3), 0.0, "metal")
		Kit.bodies(s, n, 1, {})
		for nm: String in ["Mesh", "Wreck"]:
			var mi: MeshInstance3D = n.get_node(nm)
			mi.material_override = Stone.inside(LAMPS["white"])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 90.0
		props["racks"].append(n)


## Blown up: "mast0", "mast1": the aerial falls over; "rack0" .. "rack3": a rack of drones is a black heap.
func fell(id: String) -> void:
	if id.begins_with("rack"):
		var r := int(id.trim_prefix("rack"))
		if r < (props.get("racks", []) as Array).size():
			var node: Node3D = props["racks"][r]
			(node.get_node("Mesh") as Node3D).visible = false
			(node.get_node("Wreck") as Node3D).visible = true
		return
	var k := int(id.trim_prefix("mast"))
	if not id.begins_with("mast") or k >= (props.get("aerials", []) as Array).size():
		return
	var n: Node3D = props["aerials"][k]
	if n.get_node_or_null("Standing") == null:
		return
	n.get_node("Standing").free()
	n.get_node("Guys").free()
	var tip: Node3D = n.get_node("Tip")
	var e: Dictionary = plan["aerials"][k]
	var a := deg_to_rad(float(e["fall"]))
	var axis := Vector3(cos(a), 0, sin(a))                           # (compass: 0 = it falls to the north, 90 = to the east)
	var down := deg_to_rad(float(e.get("down", 90.0)))
	var turn := func(q: float) -> void: tip.basis = Basis(axis, -q)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_method(turn, 0.0, 0.16, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_method(turn, 0.16, down, 1.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(turn, down, down - 0.05, 0.14)
		tw.tween_method(turn, down - 0.05, down, 0.18)
	else:
		turn.call(down)


# ================================================================ the hangar's door
func _hangar_door() -> void:
	if not plan.has("hangar_gate"):
		return
	var e: Array = plan["hangar_gate"]                                # [x, y, height of the ground, width, height]: it looks west
	var w := float(e[3])
	var h := float(e[4])
	var n := Node3D.new()
	n.name = "HangarDoor"
	add_child(n)
	n.transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), _g.W(e[0], e[1], e[2]))      # its x = south, -z = into the rock
	var m := Kit.Geo.new()                                            # the frame: it stays
	var c := Kit.C(Kit.CONCRETE, 0.60, 0.50, 0.42)
	for s: float in [-1.0, 1.0]:
		m.obox(Transform3D(Basis(), Vector3(s * (w * 0.5 + 0.65), (h + 1.2) * 0.5, 0.1)), Vector3(1.3, h + 1.3, 1.9), c, 0)
		for q in 7:
			m.obox(Transform3D(Basis(Vector3(0, 0, 1), s * 0.7), Vector3(s * (w * 0.5 + 0.65), 0.55 + q * 1.0, 1.06)), Vector3(1.05, 0.26, 0.03), Gear.YELLOW if q % 2 == 0 else Gear.DARK, 0)
	m.obox(Transform3D(Basis(), Vector3(0, h + 0.65, 0.1)), Vector3(w, 1.3, 1.9), c, 0)
	m.obox(Transform3D(Basis(), Vector3(0, h + 0.62, 1.07)), Vector3(3.4, 0.55, 0.06), Gear.DARK, 0)
	for s: float in [-1.0, 1.0]:
		m.dome(Vector3(s * (w * 0.5 + 0.65), h + 1.32, 0.7), Vector3(0.16, 0.22, 0.16), 10, 5, Kit.C(Kit.GLOW, 0.85, 0.30, 0.03), 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "Frame"
	mi.mesh = m.mesh(Stone.outdoor())
	n.add_child(mi)
	var s := Kit.Sol.new()
	for q: float in [-1.0, 1.0]:
		s.cbox(Vector3(q * (w * 0.5 + 0.65), (h + 1.2) * 0.5, 0.1), Vector3(1.3, h + 1.3, 1.9), 0.0, "concrete")
	s.cbox(Vector3(0, h + 0.65, 0.1), Vector3(w, 1.3, 1.9), 0.0, "concrete")
	Kit.bodies(s, n, 1, {})
	var plates := Node3D.new()
	plates.name = "Plates"
	n.add_child(plates)
	for i in 3:
		for j in 2:
			var g := Kit.Geo.new()
			Gear.plate(g, Transform3D(), w / 3.0, h / 2.0, j == 0)
			var p := MeshInstance3D.new()
			p.name = "Plate_%d_%d" % [i, j]
			p.mesh = g.mesh(Stone.outdoor())
			p.position = Vector3((i - 1) * w / 3.0, (j + 0.5) * h / 2.0, -0.35)
			plates.add_child(p)
	var shut := Node3D.new()
	shut.name = "Shut"
	n.add_child(shut)
	var b := Kit.Sol.new()
	b.cbox(Vector3(0, h * 0.5, -0.35), Vector3(w, h, 0.6), 0.0, "metal")
	Kit.bodies(b, shut, 1, {})
	_gates["hangar"] = n
	props["hangar"] = n


## Blown open: the plates fly inwards, tumble and lie flat, low enough to walk over (they're looks only).
func open_gate(which: String) -> void:
	if which != "hangar" or not _gates.has(which):
		return
	var n: Node3D = _gates[which]
	_gates.erase(which)
	n.get_node("Shut").free()
	var live := is_inside_tree() and DisplayServer.get_name() != "headless"
	var w := float(plan["hangar_gate"][3])
	for i in 3:
		for j in 2:
			var p: Node3D = n.get_node("Plates/Plate_%d_%d" % [i, j])
			var side := float(i - 1)
			var to := Vector3(side * (w * 0.5 - 1.7), -0.10, -3.6 - j * 3.9)      # where it comes to rest
			if i == 1:
				to = Vector3(-1.2 if j == 0 else 1.5, -0.12, -8.8 - j * 3.2)
			var turn := Basis(Vector3.UP, 0.25 * side + (0.5 if j == 0 else -0.4)) * Basis(Vector3.RIGHT, PI * 0.5)
			if live:
				var from := p.transform
				var up := 1.4 + j * 0.8
				var qa := from.basis.get_rotation_quaternion()
				var qb := turn.get_rotation_quaternion()
				create_tween().tween_method(func(t: float) -> void:
					p.transform = Transform3D(Basis(qa.slerp(qb, smoothstep(0.0, 1.0, t))), from.origin.lerp(to, t) + Vector3(0, up * 4.0 * t * (1.0 - t) * (1.0 - t), 0)), 0.0, 1.0, 0.75 + 0.12 * j + 0.05 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				p.transform = Transform3D(turn, to)
	for off: float in [-3.2, -1.6, 0.0, 1.6, 3.2]:
		_add_link(near(n.transform * Vector3(off, 0.1, 1.5)), near(n.transform * Vector3(off, 0.1, -1.7)))


# ================================================================ the walking map
func _all_solids() -> Array:
	var out := super._all_solids() + (_rock_solids if not _for_nav else _rock_low)
	if _for_nav:
		out[1] = _walked_ground()
		out = out.filter(func(s: Kit.Sol) -> bool: return s.count() > 0)
	return out


## The sand people can get to: not what lies under the rock, nor outside the edges.
func _walked_ground() -> Kit.Sol:
	var g := _g as OwnGround
	var out := Kit.Sol.new()
	for nm: String in _sol_nature.faces:
		var f: PackedVector3Array = _sol_nature.faces[nm]
		var kept := PackedVector3Array()
		for k in range(0, f.size(), 3):
			var open := false                                       # (a corner of it lies in front of the wall)
			for q in 3:
				var v := f[k + q]
				open = open or g._look_up(g.line, g.px(v.x), g.py(v.z)) < 0.0
			if open and f[k].y < 19.5 and g.px(f[k].x) > 1.0 and g.py(f[k].z) > 0.0:
				kept.append_array(PackedVector3Array([f[k], f[k + 1], f[k + 2]]))
		out.add_faces(nm, kept)
	return out


func _bake() -> NavigationMesh:
	_for_nav = true
	var nm := super._bake()
	_for_nav = false
	return nm


func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var g := _g as OwnGround
	var s := Kit.Sol.new()
	for n: Node3D in props["aerials"]:
		s.cbox(n.position + Vector3(0.3, 1.2, 0.1), Vector3(2.2, 2.4, 1.5), 0.0, "metal")
	for e: Array in plan.get("racks", []):
		s.cbox(_g.W(e[0], e[1], float(e[2]) + 1.35), Vector3(5.3, 2.7, 1.3), 0.0, "metal")
	if plan.has("hangar_gate"):
		var e: Array = plan["hangar_gate"]
		var h := float(e[4])
		s.cbox(_g.W(float(e[0]) + 0.35, e[1], float(e[2]) + h * 0.5), Vector3(0.7, h, float(e[3]) + 0.4), 0.0, "metal")
		for q: float in [-1.0, 1.0]:
			s.cbox(_g.W(float(e[0]) - 0.1, float(e[1]) + q * (float(e[3]) * 0.5 + 0.65), float(e[2]) + h * 0.5), Vector3(1.9, h, 1.3), 0.0, "metal")
	src.add_faces(s.nav_faces(), Transform3D.IDENTITY)
	# terraces and ledges run on under the rock: a sharp saw over them, so nobody is thought to stand in there
	var saw := PackedVector3Array()
	for j in range(-int(g.Y0), g.NY - 1):
		var y := g.Y0 + j
		for i in range(-int(g.X0), g.NX - 1):
			var into := g.line[j * g.NX + i]
			if into < 0.8 or into > 20.0:
				continue
			var x := g.X0 + i
			var k := g._under(x, y)
			if k < 0:
				continue
			var h := g.height_in(k + 1, x, y)
			var a := h + (0.1 if i % 2 == 0 else 2.6)
			var b := h + (2.6 if i % 2 == 0 else 0.1)
			var p := [g.W(x - 0.5, y - 0.5, a), g.W(x + 0.5, y - 0.5, b), g.W(x + 0.5, y + 0.5, b), g.W(x - 0.5, y + 0.5, a)]
			saw.append_array(PackedVector3Array([p[3], p[2], p[1], p[3], p[1], p[0]]))
	for r: Room in _rooms:                                         # and over every room and way
		_zigzag(saw, Vector3(r.o.x, r.z0 + r.top + 0.5, r.o.z - r.d), Vector3(r.o.x + r.w, 0, r.o.z))
		for w: Dictionary in r.ways:
			if w["mine"] and not w.get("window", false) and not w.get("out", false):
				var c := r._way_ends(w)
				var lo := (c[0] as Vector3).min(c[2])
				var hi := (c[0] as Vector3).max(c[2])
				_zigzag(saw, Vector3(lo.x, hi.y + float(w["b1"]) + 0.5, lo.z), hi)
	src.add_faces(saw, Transform3D.IDENTITY)


## A saw of steep little roofs over a ceiling, left out where another room lies above it.
func _zigzag(f: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var x0 := a.x - 0.6
	var x1 := b.x + 0.6
	var z0 := a.z - 0.6
	var z1 := b.z + 0.6
	var n := maxi(1, roundi((x1 - x0) / 1.6)) * 2
	var m := maxi(1, roundi((z1 - z0) / 1.6))
	for j in m:
		var za := lerpf(z0, z1, float(j) / m)
		var zb := lerpf(z0, z1, float(j + 1) / m)
		for k in n:
			var p := lerpf(x0, x1, float(k) / n)
			var q := lerpf(x0, x1, float(k + 1) / n)
			if _somebody_above(Vector3((p + q) * 0.5, a.y, (za + zb) * 0.5)):
				continue
			var hp := a.y + (0.0 if k % 2 == 0 else 1.5)
			var hq := a.y + (1.5 if k % 2 == 0 else 0.0)
			f.append_array(PackedVector3Array([Vector3(p, hp, za), Vector3(q, hq, za), Vector3(q, hq, zb), Vector3(p, hp, za), Vector3(q, hq, zb), Vector3(p, hp, zb)]))


func _somebody_above(p: Vector3) -> bool:
	for r: Room in _rooms:
		if p.x > r.o.x - 1.6 and p.x < r.o.x + r.w + 1.6 and p.z < r.o.z + 1.6 and p.z > r.o.z - r.d - 1.6 and p.y + 1.6 > r.z0 - 0.5 and p.y < r.z0 + r.top:
			return true
		for w: Dictionary in r.ways:
			if w["mine"] and not w.get("window", false):
				var c := r._way_ends(w)
				var lo := (c[0] as Vector3).min(c[2])
				var hi := (c[0] as Vector3).max(c[2])
				if p.x > lo.x - 1.6 and p.x < hi.x + 1.6 and p.z > lo.z - 1.6 and p.z < hi.z + 1.6 and p.y + 1.6 > lo.y - 0.5 and p.y < hi.y + float(w["b1"]):
					return true
	return false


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
func _own_spots() -> void:
	spots["aa"] = plan["aa"]
	spots["racks"] = (plan.get("racks", []) as Array).map(func(e: Array) -> Vector3: return _g.W(e[0], float(e[1]) + float(e[3]) * 0.33, e[2]))


func _fill_grounds() -> void:
	super._fill_grounds()
	for z: Array in plan["zones"]:
		if not places.any(func(p: Dictionary) -> bool: return p["name"] == z[0]):
			_place(z[0], "square" if z[0] == "the terrace" else "yard", z[1], maxf(float(z[2]), 0.0), float(z[1]) + float(z[3]), float(z[2]) + float(z[4]), 2.0, 24.0)


const MAP_ROCK := Color(0.235, 0.150, 0.110)
const MAP_SAND := Color(0.520, 0.375, 0.245)
const MAP_ROOM := Color(0.36, 0.31, 0.29)

func map_shapes() -> Array:
	var g := _g as OwnGround
	var all := map_rect().grow(60.0)
	var box := func(r: Rect2) -> Array: return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]
	var out := [{"kind": "poly", "pts": box.call(all), "color": MAP_ROCK}]
	var line := func(pts: PackedVector2Array) -> Array:
		var l := []
		for q in pts.size():
			if q % 3 == 0:
				l.append([pts[q].x, pts[q].y])
		return l
	var isles := []
	for l: Dictionary in g.loops:                                  # open ground, and the rocks that stand in it
		var a := 0.0
		var p: PackedVector2Array = l["p"]
		for q in p.size():
			a += p[q].cross(p[(q + 1) % p.size()])
		if a > 0.0:
			out.append({"kind": "poly", "pts": line.call(p), "color": MAP_SAND})
		else:
			isles.append({"kind": "poly", "pts": line.call(p), "color": MAP_ROCK})
	out.append_array(isles)
	for w: Dictionary in plan["canyon"]["ways"]:
		if w.get("road", false):
			out.append({"kind": "line", "pts": (w["pts"] as Array).map(func(e: Array) -> Array: return [e[0], e[1]]), "w": 3.4, "color": MAP_SAND.lightened(0.12), "steps": false})
	for a: Dictionary in g._areas:
		var r: Array = a["r"]
		var h: PackedFloat64Array = a["h"]
		if a["steps"] and absf(h[0] - h[2]) > 0.3:
			var north := absf(h[0] - h[3]) > absf(h[0] - h[1])
			var m := Vector2((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5)
			out.append({"kind": "line", "pts": [[m.x, r[1]], [m.x, r[3]]] if north else [[r[0], m.y], [r[2], m.y]], "w": float(r[2]) - float(r[0]) if north else float(r[3]) - float(r[1]), "color": MAP_STONE.lightened(0.1), "steps": true})
	for y: float in [84.0, 110.0]:                                 # the terraces' walls
		out.append({"kind": "line", "pts": [[116.5, y], [185.5, y]], "w": 0.7, "color": MAP_ROCK.lightened(0.12), "steps": false})
	for r: Room in _rooms:
		if r.storey > 0:
			continue
		for w: Dictionary in r.ways:
			if w["mine"] and not w.get("window", false):
				var c := r._way_ends(w)
				var a := ((c[0] as Vector3) + (c[1] as Vector3)) * 0.5
				var b := ((c[2] as Vector3) + (c[3] as Vector3)) * 0.5
				out.append({"kind": "line", "pts": [[_g.px(a.x), _g.py(a.z)], [_g.px(b.x), _g.py(b.z)]], "w": float(w["w"]), "color": MAP_ROOM, "steps": absf(float(w["z1"]) - r.z0) > 1.0})
		out.append({"kind": "poly", "pts": box.call(Rect2(r.x, r.y, r.w, r.d)), "color": MAP_ROOM})
	for h: House in _houses:
		if not h is Room:
			out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	return out


func map_names() -> Array:
	var up := []
	for r: Room in _rooms:
		if r.storey > 0:
			up.append(r.nm)
	var out := super.map_names().filter(func(e: Dictionary) -> bool: return not str(e["text"]) in up)
	for e: Array in plan.get("map_words", []):                      # [text, x, y, metres it may take]
		out.append({"at": [e[1], e[2]], "text": e[0], "size": "big", "turn": false, "room": e[3]})
	return out
