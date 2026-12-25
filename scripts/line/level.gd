extends "res://scripts/line/place_base.gd"
## The first town of Hold the Line: a Greek island harbour at sunrise, built from design/harbour_town.json.
## Everything a place needs is in place_base.gd; here is only what the harbour has of its own: its hand-shaped ground
## (town_ground.gd), its props (town_props.gd), the fort with its gates, guns and radar, and the mission's spots.
##   props: guns [Node3D x3, child "Muzzle"], radar (Node3D, child "Dish"), main_gate, back_gate (gone once blown open)
##   wreck("radar") / wreck("gun", 0..2)                 leaves it broken (looks only: the game makes the bang)
## After changing the town's shape in code, raise NAV_VERSION and run harbour_check with --bake.

const TownGround := preload("res://scripts/line/town_ground.gd")
const TownProps := preload("res://scripts/line/town_props.gd")
const Sunrise := preload("res://scripts/line/town_light.gd")

const NAV_FILE := "res://scenes/line/harbour_nav.res"
const NAV_VERSION := 2
const FORT := 22.0                      # the height of the fort's yard

var _dish: Node3D


func nav_file() -> String:
	return NAV_FILE


func nav_version() -> int:
	return NAV_VERSION


func _nav_key() -> String:
	return "%d|%d" % [JSON.stringify(plan, "", true).hash(), NAV_VERSION]


func _make_ground() -> Ground:
	return TownGround.new()


func _make_props() -> Props:
	return TownProps.new()


func _light() -> GDScript:
	return Sunrise


func _has_water() -> bool:
	return true


func _house_lines() -> Array:
	var out := super._house_lines()
	for b: Array in plan["fort"]["buildings"]:
		out.append([b, true])
	return out


func _home_spots() -> Array:
	return [at(20.0, 48.0), _g.W(131.0, 192.0, FORT)]


func _bake_box() -> AABB:
	return AABB(Vector3(-128, -1.6, -115), Vector3(248, 42, 222))


func _on_slopes(p: Vector3) -> bool:
	return p.y < 25.0


func _rim() -> Array:
	return [[Vector3(-143, 20, 0), Vector3(0.5, 70, 260)], [Vector3(141, 20, 0), Vector3(0.5, 70, 260)], [Vector3(0, 20, 115.5), Vector3(300, 70, 0.5)], [Vector3(0, 20, -122.5), Vector3(300, 70, 0.5)]]


## The map (M) has its own drawing of the harbour.
func map_shapes() -> Array:
	return []


func map_names() -> Array:
	return []


# ================================================================ what the mission moves or blows up
func _own_nodes() -> void:
	props["guns"] = []
	for p: Array in plan["fort"]["guns"]:
		var gn := TownProps.gun_node(quality)
		gn.name = "Gun%d" % ((props["guns"] as Array).size() + 1)
		add_child(gn)
		gn.position = _g.W(p[0], p[1], FORT)
		gn.rotation.y = PI - 0.24
		props["guns"].append(gn)
	var rd := TownProps.radar_node()
	rd.name = "Radar"
	add_child(rd)
	rd.position = _g.W(plan["radar"]["at"][0], plan["radar"]["at"][1], float(plan["radar"]["h"]))
	props["radar"] = rd
	_dish = rd.get_node("Dish")
	for e: Array in [["main_gate", 131.0, 184.4, 4.4, 3.2, 0.0], ["back_gate", 80.5, 206.0, 2.6, 2.75, PI * 0.5]]:
		var gt := TownProps.gate_node(e[3], e[4])
		gt.name = e[0]
		add_child(gt)
		gt.position = _g.W(e[1], e[2], FORT)
		gt.rotation.y = e[5]
		_gates[e[0]] = gt
		props[e[0]] = gt


## Their shapes, for the walking map. The gates are shut until somebody blows them open.
func _own_solids(src: NavigationMeshSourceGeometryData3D) -> void:
	for e: Array in [["main_gate", 4.4], ["back_gate", 2.6]]:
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


func _process(dt: float) -> void:
	super._process(dt)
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


# ================================================================ names and spots
func _fill_grounds() -> void:
	_place("the square", "square", 106, 112.5, 155, 143.5, 7, 14)
	_place("the fort", "fort", 76.4, 180.4, 203.6, 230.6, 15, 36)
	_place("the beach", "beach", 0, 36, 56, 63, 0, 5)
	_place("the quay", "quay", 56, 50, 232, 66, 2, 6)
	for p: Array in plan["piers"]:
		_place("the pier", "pier", p[0], p[1], float(p[0]) + float(p[2]), 50, 2, 5)


func _fill_spots() -> void:
	var on := func(a: Array) -> Vector3:
		return at(a[0], a[1])
	var list := func(a: Array) -> Array:
		return a.map(func(e: Array) -> Vector3: return at(e[0], e[1]))
	var fort: Dictionary = plan["fort"]
	spots["landing"] = on.call(plan["route"][0])
	spots["boats"] = (plan["boats"] as Array).map(func(e: Array) -> Vector3: return _g.W(e[0], e[1], 0.0))
	var ft: Array = plan["square"]["fountain"]
	spots["fountain"] = on.call([ft[0], float(ft[1]) - 3.2])            # beside it, where somebody can stand (the plan has its middle)
	spots["square"] = on.call([131.0, 124.0])
	spots["stables"] = on.call([38.0, 149.5])
	spots["back_gate"] = _g.W(fort["back_gate"][0], fort["back_gate"][1], FORT)
	spots["main_gate"] = _g.W(fort["main_gate"][0], fort["main_gate"][1], FORT)
	spots["fort"] = _g.W(131.0, 194.0, FORT)
	spots["radar"] = _g.W(plan["radar"]["at"][0], plan["radar"]["at"][1], float(plan["radar"]["h"]))
	spots["safe"] = _g.W(fort["safe"][0], fort["safe"][1], FORT)         # where you stand to crack it (safe_look = towards it)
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
	var hotel := _g.W(139.0, 68.0, 2.0 + 9.0)
	var best := 1.0e9
	var pick := {}
	for p: Dictionary in posts:
		if p["place"] == "Hotel Aegean" and int(p["floor"]) == 3 and p["kind"] == "window":
			var d := (p["pos"] as Vector3).distance_to(hotel)
			if d < best:
				best = d
				pick = p
	mgs.append({"pos": pick.get("pos", hotel), "look": pick.get("look", Vector3(0, 0, 1)), "place": "Hotel Aegean", "floor": 3})
	mgs.append({"pos": _g.W(131.0, 188.1, FORT), "look": Vector3(0, 0, 1), "place": "the main gate", "floor": 0})
	spots["machine_guns"] = mgs
