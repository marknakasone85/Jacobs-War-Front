extends "res://scripts/line/place_base.gd"
## Level 12, "Lights Out": a base on a frozen fjord in the middle of the polar night, built from design/lightsout.json. Snow, warm windows,
## searchlights, northern lights over all of it; three generators, and when one stops, a third of the lamps goes and the sky gets
## brighter. What's general is in place_base.gd; its own:
##   place_lightsout_ground.gd  the ice and the shore          place_lightsout_look.gd   snow, lamps that go out, water, beams
##   place_lightsout_house.gd   houses on stilts, greenhouse   place_lightsout_lab.gd    the lab with the great tank, fish, seals
##   place_lightsout_props.gd   everything out of doors        place_lightsout_walls.gd  walls that break, the tank
##   place_lightsout_life.gd    lamps, searchlights, steam, fish, seals (nothing of it without a screen)
##   light_lightsout.gd         moon, stars, northern lights
##
## THINGS THE MISSION CHANGES
##   lights_off(0..2)           every lamp, window and searchlight of that third flickers and goes out
##   fell("tank")               the great tank bursts, water all over the hall; who was in it is gone (creature.gd has its own)
##   fell("wall0" / "wall1")    the hall's west wall, the wall by the shore: a hole of 6.8 x 5.4 / 7 x 4.6 m; the walking map follows
##   A searchlight goes out when somebody shoots its glass (break_glass() gets it like any window)
##   in_the_light(p)            is it bright there: a searchlight on it, a street lamp near by, a room with its lamps on? (brain.gd asks: in
##                              the dark they see you only from close by)
## SPOTS of its own: creature_way (the plan's points, one every 2.5 m, on the ground), creature_walls (metres along it)
## After changing its shape in code raise nav_version and run
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=lightsout --bake
## (weak = the two walls: the check cracks them, breaks them and walks through.)

const OwnGround := preload("res://scripts/line/place_lightsout_ground.gd")
const OwnProps := preload("res://scripts/line/place_lightsout_props.gd")
const Hut := preload("res://scripts/line/place_lightsout_house.gd")
const Lab := preload("res://scripts/line/place_lightsout_lab.gd")
const Walls := preload("res://scripts/line/place_lightsout_walls.gd")
const Life := preload("res://scripts/line/place_lightsout_life.gd")
const Night := preload("res://scripts/line/place_lightsout_look.gd")
const Netting := preload("res://scripts/line/place_airfield.gd")

var life: Life
var breaks: Walls
var weak: Array:                           # the walls that break, as place_check.gd knows them
	get:
		return breaks.weak if breaks else []
var _lab: Lab
var _set_of := {}                          # node -> which lamps feed that house (3 = the lab)
var _baking := false
var _off := [false, false, false]          # which generators have stopped


func nav_version() -> int:
	return 1


func _make_ground() -> Ground:
	return OwnGround.new()


func _make_props() -> Props:
	return OwnProps.new()


func _own_plan() -> void:
	var lines := _house_lines()
	for k in _houses.size():
		var lab: bool = str((_houses[k] as House).cfg.get("make", "")) == "lab"
		var h: House = Lab.new() if lab else Hut.new()
		h.setup(_g, lines[k][0], k, false)
		_houses[k] = h
		if lab:
			_lab = h as Lab


# ================================================================ meshes and what they're made of
func _add_mesh(parent: Node3D, nm: String, geo: Kit.Geo, mat: Material, far: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var kind := nm.split("_")[0]
	var mi := super._add_mesh(parent, nm, geo, mat, 0.0 if kind == "Glass" else far, shadow)      # (lit windows are what you see from far away)
	if mi == null:
		return null
	var s := _lamps_of(parent)
	if s >= 0:
		match kind:
			"Inside", "Things": mi.material_override = Night.room(s)
			"Glass": mi.material_override = Night.panes(s)
			"Battery": mi.material_override = Night.battery()
			"Wet": mi.material_override = Night.wet()
			"Tanks": mi.material_override = Night.small_tank()
			_: mi.material_override = Night.shell(s)
	else:
		match kind:
			"Peaks": mi.material_override = Night.peaks()
			"Hall": mi.material_override = Night.room(int(nm.split("_")[1]))
			"Lit": mi.material_override = Night.lamps(int(nm.split("_")[1]))
			"Shining": mi.material_override = Night.battery()
			_: mi.material_override = Night.outdoor()
		if kind == "Hills":                                        # (the land outside the map: its shadows never reach us)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Which lamps a house's node belongs to; -1 = not a house.
func _lamps_of(n: Node3D) -> int:
	if _set_of.has(n):
		return _set_of[n]
	var out := -1
	for h: House in _houses:
		if _nodes.get(h.id) == n:
			out = 3 if h is Lab else int(h.get("third"))
			break
	_set_of[n] = out
	return out


func _sign(n: Node3D, l: Array) -> void:
	super._sign(n, l)
	var t := n.get_child(-1) as Label3D
	t.modulate = (l[4] as Color if l.size() > 4 else Color(0.80, 0.78, 0.70)) * Color(0.62, 0.68, 0.70)


func _own_nodes() -> void:
	var land := get_node("Land") as Node3D
	var tiles: Dictionary = (_g as OwnGround).tiles
	for key: Vector2i in tiles:
		_add_mesh(land, "Snow_%d_%d" % [key.x, key.y], tiles[key], Kit.material())
		if not keep_shapes:
			(tiles[key] as Kit.Geo).wipe()
	var out := _out as OwnProps
	_add_mesh(land, "Peaks", out.peaks, Kit.material(), 0.0, false)
	var yard := get_node("Outside") as Node3D
	for i in 3:
		_add_mesh(yard, "Hall_%d" % i, out.halls_in[i], Kit.material(), 85.0, false)
		_add_mesh(yard, "Lit_%d" % i, out.lamps3[i], Kit.material(), 0.0, false)
	_add_mesh(yard, "Shining", out.glow, Kit.material(), 0.0, false)
	var net := MeshInstance3D.new()
	net.name = "Netting"
	net.mesh = out.wire.mesh(Netting._net_material())
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yard.add_child(net)
	for l: Array in out.labels:
		_sign(yard, l)
	for h: House in _houses:
		var n := _nodes[h.id] as Node3D
		_add_mesh(n, "Battery", h.get("battery"), Kit.material(), 70.0, false)
		var things := n.get_node_or_null("Things") as MeshInstance3D
		if things:                                                 # (furniture throws no shadows: it would be drawn again for each shadow map)
			things.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ln := _nodes[_lab.id] as Node3D
	_add_mesh(ln, "Wet", _lab.wet, Kit.material(), 60.0, false)
	_add_mesh(ln, "Tanks", _lab.tank_glass, Kit.material(), 60.0, false)
	Kit.bodies(_lab.rails, ln, BARRIER, {})
	breaks = Walls.new()
	breaks.name = "Breaks"
	add_child(breaks)
	breaks.setup(self)
	var gp: Array = _lab.gap()                                     # both fall to the west: that's where the sea is
	var west := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))
	breaks.add("wall0", "the hall's west wall", Transform3D(west, (gp[0] as Vector3) + Vector3(House.T * 0.5, 0, 0)), gp[1], gp[2], House.T, "panel")
	var sw: Dictionary = plan["shore_wall"]
	breaks.add("wall1", "the wall by the shore", Transform3D(west, at(sw["x"], sw["gap"][0])), sw["gap"][1], sw["high"], 0.5, "concrete")
	breaks.add_tank(_lab.tank_at())
	var w: Array = plan.get("wind", [0.8, 0.3, 0.4])
	Night.breeze(Vector2(w[0], w[1]), w[2])
	if DisplayServer.get_name() != "headless":
		life = Life.new()
		life.name = "Life"
		add_child(life)
		life.setup(self, quality)


## A searchlight goes out when its tower comes down.
func _own_breaks() -> void:
	breakables.fell.connect(func(b: Dictionary) -> void:
		if b.has("beam"):
			(_out as OwnProps).beams[int(b["beam"])]["broken"] = true
			if life:
				life.fallen(int(b["beam"])))


# ================================================================ the walking map
func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	var s := Kit.Sol.new()
	breaks.solids(s)
	src.add_faces(s.nav_faces(), Transform3D.IDENTITY)
	src.add_faces(_lab.rails.nav_faces(), Transform3D.IDENTITY)


## Nobody walks outside the edges: that ground is left out.
func _all_solids() -> Array:
	var out := super._all_solids()
	if _baking:
		var land := Kit.Sol.new()
		for nm: String in _sol_nature.faces:
			var f: PackedVector3Array = _sol_nature.faces[nm]
			var kept := PackedVector3Array()
			for k in range(0, f.size(), 3):
				var c := (f[k] + f[k + 1] + f[k + 2]) / 3.0
				var x := _g.px(c.x)
				var y := _g.py(c.z)
				if c.y > -0.3 and x > 10.0 and x < 227.0 and y > 16.0 and y < 230.0 and (x < 223.0 or y > 155.0):
					kept.append_array(PackedVector3Array([f[k], f[k + 1], f[k + 2]]))
			land.add_faces(nm, kept)
		out[1] = land
		out = out.filter(func(q: Kit.Sol) -> bool: return q.count() > 0)
	return out


func _bake() -> NavigationMesh:
	_baking = true
	var nm := super._bake()
	_baking = false
	return nm


## Never exactly on an edge of the snow's triangles: a look straight down slips through there.
func _true_height(p: Vector3) -> Vector3:
	return super._true_height(p + Vector3(0.011, 0.0, 0.007))


# ================================================================ spots
func _own_spots() -> void:
	spots["mounts"] = (plan["mounts"] as Array).map(func(e: Array) -> Vector3: return at(e[0], e[1]))
	# the big one's way, on the ground all along
	var way := []
	var pts: Array = spots["creature_way"]
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		var n := maxi(1, roundi(Vector2(a.x - b.x, a.z - b.z).length() / 2.5))
		for q in n:
			var p := a.lerp(b, float(q) / n)
			p.y = maxf(ground_at(p.x, p.z), -0.3)
			way.append(p)
	way.append(pts[-1])
	spots["creature_way"] = way
	var walls := []
	for e: Dictionary in weak:
		var c: Vector3 = (breaks._w[e["id"]]["xf"] as Transform3D).origin
		var best := 1.0e9
		var along_ := 0.0
		var sum := 0.0
		for k in range(1, way.size()):
			var a: Vector3 = way[k - 1]
			var b: Vector3 = way[k]
			var q := Geometry3D.get_closest_point_to_segment(c, a, b)
			if q.distance_to(c) < best:
				best = q.distance_to(c)
				along_ = sum + a.distance_to(q)
			sum += a.distance_to(b)
		walls.append(along_)
	spots["creature_walls"] = walls
	if keep_shapes:                                                # (only for the check: nobody walks into a tank or a hole in the ice. "tank" is the floor in front of it)
		for k: String in ["creature_way", "ice"]:
			spots[k] = PackedVector3Array(spots[k] if spots[k] is Array else [spots[k]])


func _fill_grounds() -> void:
	for a: Dictionary in plan.get("yards", []):
		if a.has("name") and a.has("kind"):
			var r: Array = a["rect"]
			var h := float(a.get("h", OwnGround.LAND))
			_place(a["name"], a["kind"], r[0], r[1], float(r[0]) + float(r[2]), float(r[1]) + float(r[3]), h - 0.3, h + 5.0)


# ================================================================ things that change
func lights_off(i: int) -> void:
	if i >= 0 and i < 3:
		_off[i] = true
	if life:
		life.dark(i)
	if i == 2:
		breaks.dusk()


func fell(id: String) -> void:
	match id:
		"tank": breaks.burst()
		"wall0", "wall1": break_wall(id)
		"dark0", "dark1", "dark2":                                   # (for pictures: that third is dark already)
			_off[int(id.right(1))] = true
			if life:
				life.dark(int(id.right(1)), true)
				breaks.dusk()


func crack(id: String, stage: int) -> void:
	breaks.crack(id, stage)


func break_wall(id: String) -> void:
	if not breaks.knock_down(id):
		return
	var rec: Dictionary = breaks._w[id]
	var xf: Transform3D = rec["xf"]
	for off: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
		var a := xf * Vector3(off, 0, float(rec["thick"]) * 0.5 + 0.9)
		var b := xf * Vector3(off, 0, -float(rec["thick"]) * 0.5 - 0.9)
		a.y = ground_at(a.x, a.z)
		b.y = ground_at(b.x, b.z)
		_add_link(near(a), near(b))
	wall_broke.emit(xf * Vector3(0, 1.8, 0), -xf.basis.z)


func break_glass(body: Object, p: Vector3) -> void:
	if life and life.shot(body):
		glass_broke.emit(p)
		return
	super.break_glass(body, p)


func in_the_light(p: Vector3) -> bool:
	var h := _house_at(p + Vector3(0, 0.3, 0))
	if h:
		return not _off[mini(int(h.get("third")), 2)]
	var out := _out as OwnProps
	for e: Dictionary in out.beams:
		if _off[int(e["third"])] or e["broken"]:
			continue
		var d := p + Vector3(0, 1.0, 0) - (e["at"] as Vector3)
		var w := Life.way_of(e)
		var to := Basis(Vector3.UP, w.x) * Basis(Vector3.RIGHT, w.y) * Vector3(0, 0, -1)
		if d.length() < float(e["far"]) * 1.2 and rad_to_deg(d.angle_to(to)) < Life.CONE:
			return true
	for e: Array in out.halos:                                     # (every street lamp has one)
		var d := p - (e[0] as Vector3)
		if not _off[int(e[1])] and Vector2(d.x, d.z).length() < 7.5:
			return true
	return false


func _process(dt: float) -> void:
	super._process(dt)
	for e: Dictionary in (_out as OwnProps).beams:
		e["t"] = float(e["t"]) + dt * float(e["speed"])


# ================================================================ the map (M)
const MAP_ICE := Color(0.300, 0.395, 0.450)
const MAP_SHORE := Color(0.420, 0.470, 0.500)
const MAP_LANE := Color(0.560, 0.610, 0.635)
const MAP_SEA := Color(0.055, 0.110, 0.155)

func map_shapes() -> Array:
	var all := map_rect().grow(60.0)
	var box := func(r: Rect2) -> Array: return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]
	var out := [{"kind": "poly", "pts": box.call(all), "color": MAP_ICE}]
	var land := []                                                 # the shore, as the ground has it
	var y := all.position.y
	while y < 176.0:
		land.append([Ground.along(plan["land"]["west"], y) + 3.0, y])
		y += 6.0
	var x := float(land[-1][0]) + 5.0
	while x < all.end.x:
		land.append([x, Ground.along(plan["land"]["north"], x) - 3.0])
		x += 6.0
	land.append_array([[all.end.x, Ground.along(plan["land"]["north"], all.end.x) - 3.0], [all.end.x, all.position.y]])
	out.append({"kind": "poly", "pts": land, "color": MAP_SHORE})
	for p: Dictionary in _g.paths:
		out.append({"kind": "line", "pts": Array(p["pts"]).map(func(v: Vector2) -> Array: return [v.x, v.y]), "w": p["w"], "color": MAP_LANE, "steps": false})
	for a: Dictionary in plan["yards"]:
		if a.has("kind") and str(a["kind"]) in ["yard", "square"]:
			out.append({"kind": "poly", "pts": box.call(Rect2(a["rect"][0], a["rect"][1], a["rect"][2], a["rect"][3])), "color": MAP_LANE})
	var e: Array = plan["ice_hole"]
	out.append({"kind": "circle", "at": [e[0], e[1]], "r": e[2], "color": MAP_SEA})
	var s: Array = plan["sub"]
	out.append({"kind": "circle", "at": [s[0], s[1]], "r": 3.6, "color": Color(0.05, 0.06, 0.07)})
	for w: Array in plan["halls"]:
		out.append({"kind": "poly", "pts": box.call(Rect2(w[0], w[1], float(w[2]) - float(w[0]), float(w[3]) - float(w[1]))), "color": MAP_LIKE["wood"]})
	var gp: Array = plan["fence"]["gap"]
	for l: Array in plan["fence"]["lines"]:
		for k in range(1, l.size()):
			var a := Vector2(l[k - 1][0], l[k - 1][1])
			var b := Vector2(l[k][0], l[k][1])
			var g := Vector2(gp[0], gp[1])
			var d := (b - a).normalized() * (float(gp[2]) * 0.5 + 0.6)
			var runs := [[a, b]]
			if Geometry2D.get_closest_point_to_segment(g, a, b).distance_to(g) < 0.1:
				runs = [[a, g - d], [g + d, b]]
			for r: Array in runs:
				out.append({"kind": "line", "pts": [[r[0].x, r[0].y], [r[1].x, r[1].y]], "w": 0.6, "color": Color(0.16, 0.19, 0.21), "steps": false})
	var sw: Dictionary = plan["shore_wall"]
	out.append({"kind": "line", "pts": [[sw["x"], sw["from"]], [sw["x"], sw["to"]]], "w": 1.2, "color": MAP_LIKE["concrete"].darkened(0.25), "steps": false})
	for h: House in _houses:
		out.append({"kind": "house", "rect": [h.x, h.y, h.w, h.d], "floors": h.floors})
	return out


func map_names() -> Array:
	var out := super.map_names()
	for a: Dictionary in plan["yards"]:
		if a.has("name") and a.has("kind"):
			var r: Array = a["rect"]
			out.append({"at": [float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5], "text": a["name"], "size": "big", "turn": false, "room": float(r[2])})
	for p: Dictionary in _g.paths:
		if str(p["name"]) != "":
			var c: Vector2 = _g.path_at(p, float(p["len"]) * 0.5)
			out.append({"at": [c.x, c.y], "text": p["name"], "size": "street", "turn": false, "room": 24.0})
	return out
