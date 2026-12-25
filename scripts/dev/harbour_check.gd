extends Node3D
## Checks and pictures of the harbour town (scripts/line/level.gd).
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/harbour_check.tscn -- --exit-after=600 [--bake] [--no-walk]
##   pictures (needs a hidden window): ... -- --shots=<folder> [--views=quay,square,...] [--quality=2] [--opened]
## Prints one PASS or FAIL line per check and a summary.

const Level := preload("res://scripts/line/level.gd")

var level: Level
var plan: Dictionary
var fails := 0
var walkers: Array = []
var walking := false
var walk_t := 0.0


func _arg(n: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
		if a == "--" + n:
			return "1"
	return fallback


func say(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://design/harbour_town.json"))
	level = Level.new()
	level.name = "Level"
	level.force_bake = _arg("bake") != ""
	level.keep_shapes = _arg("shots") == ""
	add_child(level)
	level.build(plan, int(_arg("quality", "1")))
	print("built: ", level.stats)
	if _arg("digest") != "":                                  # a fingerprint of everything built: is it still exactly the same town?
		_digest()
		Settings.quit_game()
		return
	if _arg("time") != "":
		var parts := []
		for k in level._part_us.size():
			parts.append([int(level._part_us[k] / 1000), "ground" if k == 0 else ("nature" if k == 1 else ("props" if k == 2 else level._houses[k - 3].nm))])
		parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("parts (ms): ", parts)
		print("quality ", level.quality, ": the same walking map as the saved one: ", int(level.stats["nav_shapes"]) == level.shape_hash())
		Settings.quit_game()
		return
	if _arg("map") != "":
		_map_picture(_arg("map"))
		Settings.quit_game()
		return
	if _arg("shots") != "":
		_shots.call_deferred()
	else:
		_check.call_deferred()


func _digest() -> void:
	var geos := {"ground": level._geo_ground, "nature": level._geo_nature, "paths": level._geo_paths}
	for h in level._houses:
		for e: Array in [["shell", h.shell], ["inn", h.inn], ["things", h.things], ["det", h.det], ["glass", h.glass]]:
			geos["%s %s" % [h.nm, e[0]]] = e[1]
	for k in level._out.big:
		geos["big %s" % str(k)] = level._out.big[k]
	for k in level._out.small:
		geos["small %s" % str(k)] = level._out.small[k]
	var all := PackedInt64Array()
	for k: String in geos:
		var g = geos[k]
		var one := hash([hash(g.v), hash(g.n), hash(g.c), hash(g.t), hash(g.i)])
		all.append(one)
		if _arg("digest") == "each":
			print("  ", k, " ", one)
	print("DIGEST meshes %d %d" % [geos.size(), hash(all)])
	print("DIGEST solids ", level.shape_hash())
	var hs := []
	for h in level._houses:
		hs.append([h.sol.boxes, h.sol.hulls, h.labels, h.lamps_real, h.posts, h.cover_boxes])
	print("DIGEST house things ", hash(var_to_str(hs)))
	print("DIGEST outside ", hash(var_to_str([level._out.sol.boxes, level._out.sol.hulls, level._out.walls, level._out.trees, level._out.cover_boxes, level._out.posts])))
	print("DIGEST places %d %d" % [level.places.size(), hash(var_to_str(level.places))])
	print("DIGEST posts %d %d" % [level.posts.size(), hash(var_to_str(level.posts))])
	print("DIGEST covers %d %d" % [level.covers.size(), hash(var_to_str(level.covers))])
	print("DIGEST spots %d %d" % [level.spots.size(), hash(var_to_str(level.spots))])
	var nms := []
	for q in 4000:
		var p := Vector3(-125.0 + fposmod(q * 61.8034, 250.0), 0.0, -110.0 + fposmod(q * 38.1966 + q / 97.0, 220.0))
		p.y = level.ground_at(p.x, p.z)
		nms.append([p.y, level.place_name(p), level.floor_of(p)])
	print("DIGEST names and heights ", hash(var_to_str(nms)))
	var kids := []
	for n: Node in level.find_children("*", "", true, false):
		kids.append("%s %s %d" % [n.get_class(), str(level.get_path_to(n)) if not str(n.name).begins_with("@") else "", n.collision_layer if n is CollisionObject3D else 0])
	print("DIGEST nodes %d %d" % [kids.size(), hash(str(kids))])


## The walking map from above, each joined-up piece in its own colour (the beach's piece white), 5 pixels a metre.
## --zoom=x,y,across --heights=low,high look closer.
func _map_picture(file: String) -> void:
	var nm: NavigationMesh = load(Level.NAV_FILE)
	if level._tri_group.is_empty():
		level._group_map(nm)
	var vs := nm.get_vertices()
	var img := Image.create(1280, 1160, false, Image.FORMAT_RGB8)
	var home: int = level._stand(level.spots["landing"], 2.0)[1]
	var zoom := _arg("zoom", "0,0,256").split(",")             # plan x, y (top left), metres across
	var hh := _arg("heights", "-99,99").split(",")
	var sc := 1280.0 / float(zoom[2])
	var ox := float(zoom[0])
	var oz := 0.0 if _arg("zoom") == "" else 232.0 - float(zoom[1])
	var size := {}
	for k in nm.get_polygon_count():
		var p := nm.get_polygon(k)
		var gr: int = level._tri_group[k]
		size[gr] = int(size.get(gr, 0)) + 1
		var a := vs[p[0]]
		if a.y < float(hh[0]) or a.y > float(hh[1]):
			continue
		var c := Color.WHITE if gr == home else Color.from_hsv(fposmod(gr * 0.6180339, 1.0), 0.85, 0.95)
		c = c.darkened(0.25 * float(k % 3) / 2.0)
		for j in range(2, p.size()):
			var t := [vs[p[0]], vs[p[j - 1]], vs[p[j]]]
			var x0 := 1.0e9
			var x1 := -1.0e9
			var y0 := 1.0e9
			var y1 := -1.0e9
			var q := []
			for v: Vector3 in t:
				var s := Vector2((v.x + 130.0 - ox) * sc, (v.z + 116.0 - oz) * sc)
				q.append(s)
				x0 = minf(x0, s.x)
				x1 = maxf(x1, s.x)
				y0 = minf(y0, s.y)
				y1 = maxf(y1, s.y)
			for py in range(maxi(0, int(y0)), mini(1159, int(y1) + 1) + 1):
				for px in range(maxi(0, int(x0)), mini(1279, int(x1) + 1) + 1):
					if Geometry2D.point_is_inside_triangle(Vector2(px, py), q[0], q[1], q[2]):
						img.set_pixel(px, py, c)
	img.save_png(file)
	var list := []
	for g in size:
		if int(size[g]) > 12:
			list.append([size[g], g])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("pieces: ", size.size(), " biggest ", list.slice(0, 8), " home ", home)


# ================================================================ the checks
func _check() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _arg("probe-ground") != "":                            # solid heights against ground_at() round a plan spot
		var c := _arg("probe-ground").split(",")
		for j in 9:
			var row := ""
			for i in 9:
				var x := float(c[0]) + (i - 4) * 0.5
				var y := float(c[1]) - (j - 4) * 0.5
				var gh := level._g.ground(x, y)
				var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x - 130.0, gh + 0.9, 116.0 - y), Vector3(x - 130.0, gh - 3.0, 116.0 - y), 1))
				row += "%.2f/%s  " % [gh, "%.2f" % (h["position"] as Vector3).y if h else "none"]
			print("y %.1f  " % (float(c[1]) - (j - 4) * 0.5), row)
		Settings.quit_game()
		return
	if _arg("at") != "":                                      # what does somebody standing there touch?
		level.open_gate("back_gate")
		level.open_gate("main_gate")
		await get_tree().physics_frame
		await get_tree().physics_frame
		for e in _arg("at").split(";"):
			var v := e.split(",")
			var pp := Vector3(float(v[0]) - 130.0, float(v[2]), 116.0 - float(v[1]))
			var qq := PhysicsShapeQueryParameters3D.new()
			var cp := CapsuleShape3D.new()
			cp.radius = 0.42
			cp.height = 1.8
			qq.shape = cp
			qq.collision_mask = 1 | 64 | Level.BARRIER
			qq.transform = Transform3D(Basis(), pp + Vector3(0, 1.0, 0))
			for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(qq, 8):
				var bd: CollisionObject3D = r["collider"]
				var ow := bd.shape_find_owner(r["shape"])
				var sh := bd.shape_owner_get_shape(ow, 0)
				print(e, " touches ", bd.get_path(), " at ", bd.shape_owner_get_transform(ow).origin + Vector3(130, 0, -116), " ", sh.size if sh is BoxShape3D else sh)
		Settings.quit_game()
		return
	var ms: Dictionary = level.stats["ms"]
	say(level.stats["nav_fresh"] or int(ms["all"]) < 4000, "build time %d ms (%s)" % [ms["all"], str(ms)])
	say(int(level.stats["nav_shapes"]) == level.shape_hash(), "the walking map belongs to this town's shape (else: raise NAV_VERSION, run --bake)")
	_winding()
	var land: Vector3 = level.spots["landing"]
	say(level.path(land, level.spots["fort"]).is_empty(), "the fort can't be reached while its gates are shut")
	level.open_gate("back_gate")
	level.open_gate("main_gate")
	await _settle()
	say(not level.path(land, level.spots["fort"]).is_empty(), "the fort can be reached when the gates are blown")
	# every room of every floor, and every roof
	var rooms := 0
	var bad := []
	var roofs := 0
	for h in level._houses:
		for k in h.floors:
			for r: Dictionary in h.rooms[k]:
				rooms += 1
				if not _room_ok(h, k, r, land):
					bad.append("%s floor %d room %d (%s)" % [h.nm, k, r["i"], r.get("role", "hall")])
		if h.roof:
			roofs += 1
			var p: Vector3 = h.P(h.w * 0.5, h.d - 1.6, h.floors * h.fh)
			var q := level.near(p)
			if absf(q.y - p.y) > 0.4 or level.path(land, q).is_empty():
				bad.append("%s roof" % h.nm)
	say(bad.is_empty(), "%d buildings, %d rooms and %d roofs reachable from the beach %s" % [level._houses.size(), rooms, roofs, str(bad)])
	_check_spots(land)
	_check_outdoors(land)
	_check_edges(land)
	var rg := RandomNumberGenerator.new()
	rg.seed = 4
	var tq := Time.get_ticks_usec()
	var longest := 0
	for k in 60:
		var a: Dictionary = level.covers[rg.randi() % level.covers.size()]
		var b: Dictionary = level.posts[rg.randi() % level.posts.size()]
		var t1 := Time.get_ticks_usec()
		level.path(a["pos"], b["pos"])
		longest = maxi(longest, Time.get_ticks_usec() - t1)
	print("      a path across town: %.2f ms on average, %.1f ms at worst" % [(Time.get_ticks_usec() - tq) / 60000.0, longest / 1000.0])
	_check_doors()
	_check_standing()
	_check_names()
	_check_car()
	if _arg("no-walk") == "":
		_start_walk(land)
		while walking:
			await get_tree().physics_frame
		_walk_report()
	await _check_breaking(land)
	print("%s: %d failed" % ["ALL CHECKS PASSED" if fails == 0 else "SOME CHECKS FAILED", fails])
	Settings.quit_game(0 if fails == 0 else 1)


## Give the walking map time to take in new openings (it does so on another thread).
func _settle() -> void:
	var t0 := Time.get_ticks_msec()
	var it := NavigationServer3D.map_get_iteration_id(level._map)
	for k in 2000:
		await get_tree().physics_frame
		if k > 3 and NavigationServer3D.map_get_iteration_id(level._map) != it:
			break
	print("      (the walking map took %d ms to change)" % (Time.get_ticks_msec() - t0))


func _room_ok(h, k: int, r: Dictionary, land: Vector3) -> bool:
	# the middle, or failing that (a table stands there) any of a few spots round it
	var u0: float = r["u0"]
	var v0: float = r["v0"]
	var du: float = float(r["u1"]) - u0
	var dv: float = float(r["v1"]) - v0
	for e: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.25), Vector2(0.5, 0.75), Vector2(0.25, 0.5), Vector2(0.75, 0.5), Vector2(0.8, 0.8), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8)]:
		var p: Vector3 = h.P(u0 + du * e.x, v0 + dv * e.y, k * h.fh)
		var q := level.near(p)
		if Vector2(q.x - p.x, q.z - p.z).length() < 0.8 and absf(q.y - p.y) < 0.35 and not level.path(land, q).is_empty():
			return true
	return false


func _winding() -> void:
	var wrong := 0
	var all := 0
	var geos := [level._geo_ground, level._geo_nature, level._geo_paths]
	for h in level._houses:
		geos.append_array([h.shell, h.inn, h.things, h.det])
	geos.append_array(level._out.big.values())
	geos.append_array(level._out.small.values())
	var where := {}
	for g in geos:
		for i in range(0, g.i.size(), 3):
			var a: Vector3 = g.v[g.i[i]]
			var b: Vector3 = g.v[g.i[i + 1]]
			var c: Vector3 = g.v[g.i[i + 2]]
			var n := (c - a).cross(b - a)
			if n.length() < 1.0e-7:
				continue
			all += 1
			if n.normalized().dot((g.n[g.i[i]] + g.n[g.i[i + 1]] + g.n[g.i[i + 2]]).normalized()) < -0.05:
				wrong += 1
				var kd := roundi(g.c[g.i[i]].a * 255.0)
				where[kd] = int(where.get(kd, 0)) + 1
	say(wrong == 0, "%d triangles face the right way, %d inside out %s" % [all - wrong, wrong, str(where) if wrong else ""])


func _length(p: PackedVector3Array) -> float:
	var s := 0.0
	for k in range(1, p.size()):
		s += p[k].distance_to(p[k - 1])
	return s


func _check_spots(land: Vector3) -> void:
	var bad := []
	for k: String in ["fountain", "square", "stables", "back_gate", "main_gate", "fort", "radar", "safe", "lighthouse"]:
		var p: Vector3 = level.spots[k]
		var q := level.near(p)
		if p.distance_to(q) > 5.0 or level.path(land, q).is_empty():
			bad.append(k)
	for k: String in ["guns", "drums", "sandbags", "route", "car"]:
		var n := 0
		for p: Vector3 in level.spots[k]:
			var q := level.near(p)
			if p.distance_to(q) > 4.0 or level.path(land, q).is_empty():
				bad.append("%s[%d]" % [k, n])
			n += 1
	for e: Dictionary in level.spots["waves"]:
		if level.path(level.near(e["from"]), level.near(e["to"])).is_empty() or level.path(level.near(e["to"]), level.spots["square"]).is_empty():
			bad.append("wave " + str(e))
	for e: Dictionary in level.spots["steps"]:
		if (e["pos"] as Vector3).distance_to(level.near(e["pos"])) > 1.0 or level.path(land, e["pos"]).is_empty():
			bad.append("step %d" % e["n"])
	for e: Dictionary in level.spots["machine_guns"]:
		if level.path(land, e["pos"]).is_empty():
			bad.append("machine gun " + str(e["place"]))
	say(bad.is_empty(), "every spot of the mission can be walked to %s" % str(bad))
	# the route in the plan, leg by leg
	var legs := []
	var tot := 0.0
	var straight := 0.0
	var r: Array = level.spots["route"]
	for k in range(1, r.size()):
		var a := level.near(r[k - 1])
		var b := level.near(r[k])
		var p := level.path(a, b)
		var ln := _length(p)
		tot += ln
		straight += a.distance_to(b)
		if p.is_empty() or ln > a.distance_to(b) * 1.9 + 6.0:
			legs.append("leg %d: %.0f m for %.0f m" % [k, ln, a.distance_to(b)])
	say(legs.is_empty(), "the plan's route is open: %.0f m walked for %.0f m in a line %s" % [tot, straight, str(legs)])
	var bk = null
	for h in level._houses:
		if h.nm == "Bakery":
			bk = h
	if bk:
		var p := level.path(level.near(level.spots["route"][4]), level.near(level.spots["route"][6]))
		var through := false
		for q in p:
			if level.place_name(q) == "Bakery":
				through = true
		print("      through the bakery: ", through, ", %.0f m" % _length(p))


func _check_outdoors(land: Vector3) -> void:
	var n := 0
	var off := 0
	var cut := []
	var y := 30.0
	while y < 224.0:
		var x := 6.0
		while x < 250.0:
			var p := Vector3(x - 130.0, 0, 116.0 - y)
			p.y = level.ground_at(p.x, p.z)
			var rg: int = level._g.region(x, y)
			var ok := (rg != 0 or (y > 172.5 and x > 9.0 and x < 247.0 and y < 221.0 and not (x > 74.0 and x < 206.0 and y > 180.0)) or (y > 44.0 and x > 4.0 and x < 56.0 and y < 62.0))
			if ok and level._house_at(p + Vector3(0, 0.5, 0), 0.3) == null:
				var q := level.near(p)
				if Vector2(q.x - p.x, q.z - p.z).length() < 0.4 and absf(q.y - p.y) < 0.6:
					n += 1
					if level.path(land, q).is_empty():
						cut.append("(%.0f, %.0f)" % [x, y])
				else:
					off += 1
			x += 2.5
		y += 2.5
	say(cut.is_empty(), "%d spots out of doors: all connected (%d more are under things) %s" % [n, off, str(cut.slice(0, 24))])


## From everywhere you can stand out of doors, look all round at chest height: something must always be in the way before
## the far rim (which is only there to catch people if an edge were missing).
func _check_edges(land: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var n := 0
	var out := {}
	var y := 12.0
	while y < 224.0:
		var x := 4.0
		while x < 250.0:
			var p := Vector3(x - 130.0, 0, 116.0 - y)
			p.y = level.ground_at(p.x, p.z)
			var q := level.near(p)
			if p.y > -0.9 and Vector2(q.x - p.x, q.z - p.z).length() < 0.4 and absf(q.y - p.y) < 0.6 and ((y > 63.0 and y < 172.0 and x > 18.5 and x < 239.5) or not level.path(land, q).is_empty()):
				for d in 16:
					var dir := Vector3(cos(d * TAU / 16.0), 0, sin(d * TAU / 16.0))
					var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + dir * 400.0, 1 | Level.BARRIER)
					var hit := space.intersect_ray(r)
					n += 1
					if hit.is_empty() or (hit["collider"] as Node).name == "Rim":
						var at: Vector3 = hit["position"] if hit else p
						out["(%.0f, %.0f) looking %d" % [x, y, d]] = "(%.0f, %.0f)" % [at.x + 130.0, 116.0 - at.z]
			x += 3.0
		y += 3.0
	say(out.is_empty(), "no way off the map: %d looks outwards, %d get past the edges %s" % [n, out.size(), str(out).left(900)])


func _check_doors() -> void:
	var small := []
	var n := 0
	var wins := 0
	for h in level._houses:
		var outs := 0
		for k in h.floors:
			for e: Dictionary in h.openings[k]:
				if e["kind"] in ["door", "wide", "gate"]:
					n += 1
					outs += 1
					var top: float = h.OPEN[e["kind"]][2]
					if float(e["w"]) < 1.2 or top < 2.2:
						small.append("%s %s" % [h.nm, e["side"]])
				elif e["kind"] in ["window", "shop"]:
					wins += 1
		if outs < 2:
			small.append("%s has %d door(s)" % [h.nm, outs])
	say(small.is_empty(), "%d outside doors, all at least 1.2 x 2.2 m, two or more for each building; %d windows %s" % [n, wins, str(small)])


func _check_standing() -> void:
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1 | 64
	for what: String in ["posts", "covers"]:
		var list: Array = level.posts if what == "posts" else level.covers
		var bad := []
		var tight := 0
		for e: Dictionary in list:
			var p: Vector3 = e["pos"]
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -0.5, 0), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				bad.append("%s %s: nothing underfoot" % [e["place"], str(p)])
				continue
			q.transform = Transform3D(Basis(), Vector3(p.x, (hit["position"] as Vector3).y + 0.98, p.z))
			var r := space.intersect_shape(q, 2)
			if not r.is_empty():
				tight += 1
				if bad.size() < 12:
					bad.append("%s %s hits %s (stands on %s at %.2f, slope %.2f)" % [e["place"], str(p.snapped(Vector3.ONE * 0.01)), (r[0]["collider"] as Node).get_meta("surface", "?"), (hit["collider"] as Node).get_meta("surface", "?"), (hit["position"] as Vector3).y, (hit["normal"] as Vector3).y])
		var by := {}
		for e: Dictionary in list:
			var kk: String = str(e["kind"]) if what == "posts" else ("high" if e["high"] else "low")
			by[kk] = int(by.get(kk, 0)) + 1
		say(bad.is_empty(), "%d %s stand on something solid with room for a fighter %s %s (%d too tight)" % [list.size(), what, str(by), str(bad), tight])
	var houses_without := []
	for h in level._houses:
		var c := 0
		for e: Dictionary in level.posts:
			if e["place"] == h.nm:
				c += 1
		if c < 3:
			houses_without.append("%s %d" % [h.nm, c])
	print("      posts per building: fewest ", houses_without)


## Slide a box the size of an armoured car along its way in the plan.
func _check_car() -> void:
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.4, 1.3, 4.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bx
	q.collision_mask = 1 | 64
	var hits := []
	var way: Array = level.spots["car"]
	for k in range(1, way.size()):
		var a: Vector3 = way[k - 1]
		var b: Vector3 = way[k]
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var n := int(a.distance_to(b) / 0.5)
		for j in n:
			var p := a.lerp(b, float(j) / n)
			var h0 := level.ground_at(p.x - dir.x * 2.0, p.z - dir.z * 2.0)
			var h1 := level.ground_at(p.x + dir.x * 2.0, p.z + dir.z * 2.0)
			p.y = (h0 + h1) * 0.5
			q.transform = Transform3D(Basis.looking_at(Vector3(dir.x * 4.0, h1 - h0, dir.z * 4.0).normalized(), Vector3.UP), p + Vector3(0, 1.15, 0))
			for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 1):
				hits.append("(%.0f, %.0f) %s" % [p.x + 130.0, 116.0 - p.z, (r["collider"] as Node).get_meta("surface", "?")])
	say(hits.is_empty(), "the armoured car's way is clear %s" % str(hits.slice(0, 8)))


func _check_names() -> void:
	var bad := []
	for e: Array in [[Vector3(67, 0, 95), "Bakery", 0], [Vector3(60, 0, 110), "Baker Street", -1], [Vector3(131, 0, 124), "the square", -1], [Vector3(160, 0, 146), "High Street", -1], [Vector3(20, 0, 48), "the beach", -1], [Vector3(100, 0, 206), "the fort", -1], [Vector3(150, 0, 25), "the pier", -1]]:
		var x: float = (e[0] as Vector3).x - 130.0
		var z: float = 116.0 - (e[0] as Vector3).z
		var p := Vector3(x, level.ground_at(x, z), z)
		if int(e[2]) == 0:
			p.y = 4.1
		if level.place_name(p) != e[1] or level.floor_of(p) != int(e[2]):
			bad.append("%s: '%s' floor %d" % [e[1], level.place_name(p), level.floor_of(p)])
	say(bad.is_empty(), "place names and floors %s" % str(bad))


func _check_breaking(land: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	# a window
	var h = null
	for e in level._houses:
		if e.nm == "Fisher's House":
			h = e
	var pn: Dictionary = h.panes[0]
	var c: Vector3 = pn["c"]
	var n: Vector3 = pn["n"]
	var ray := PhysicsRayQueryParameters3D.create(c + n * 2.0, c - n * 1.0, 64)
	var hit := space.intersect_ray(ray)
	var before := not hit.is_empty()
	if before:
		level.break_glass(hit["collider"], hit["position"])
	await get_tree().physics_frame
	await get_tree().physics_frame
	say(before and space.intersect_ray(ray).is_empty(), "a bullet breaks a window and the next one goes through")
	# a wall: a house side with ground outside it
	var done := false
	var opened := 0
	var tried := 0
	for e in level._houses:
		for pd: Dictionary in e.panels:
			if pd["side"] == "" or pd["floor"] != 0 or not (pd["op"] as Dictionary).is_empty() or pd["broken"]:
				continue
			var f: Dictionary = pd["f"]
			var cc: float = (float(pd["a0"]) + float(pd["a1"])) * 0.5
			var out: Vector3 = e.fp(f, cc, 0.0, -1.2)
			if absf(level.ground_at(out.x, out.z) - e.z0) > 0.3 or float(pd["a1"]) - float(pd["a0"]) < 2.4:
				continue
			var ina: Vector3 = e.fp(f, cc, 0.0, 1.5)
			var a := level.near(out)
			var b := level.near(ina)
			if a.distance_to(out) > 0.7 or b.distance_to(ina) > 0.7:
				continue
			tried += 1
			var len0 := _length(level.path(a, b))
			var r2 := PhysicsRayQueryParameters3D.create(e.fp(f, cc, 1.2, -1.0), e.fp(f, cc, 1.2, 1.0), 1)
			var was := not space.intersect_ray(r2).is_empty()
			var k := level.blast(e.fp(f, cc, 1.0, -0.8), 5.6, 600.0)
			await _settle()
			var now := space.intersect_ray(r2).is_empty()
			var len1 := _length(level.path(a, b))
			if was and now and k > 0:
				opened += 1
			if len1 < 4.5 and len1 > 0.0:
				done = true
			if tried == 1 or done:
				print("      %s: broke %d, clear shot %s, the walk went from %.0f m to %.1f m" % [e.nm, k, now, len0, len1])
			if done:
				break
		if done or tried > 5:
			break
	say(opened > 0 and done, "a satchel charge opens a wall (%d of %d) and people can walk through the hole" % [opened, tried])
	var small := level.blast(level.spots["fountain"] + Vector3(0, 1, 0), 4.0, 190.0)
	say(small == 0, "a grenade in the middle of the square breaks no walls")
	var tp := Time.get_ticks_usec()
	for k in 10:
		level._break_pane(level._houses[5], k + 3)
	var tw := Time.get_ticks_usec()
	var nw := 0
	for pd: Dictionary in level._houses[5].panels:
		if not pd["broken"] and nw < 10:
			level._break_wall(level._houses[5], pd, pd["c"])
			nw += 1
	print("      a window: %.2f ms, a wall: %.2f ms" % [(tw - tp) / 10000.0, (Time.get_ticks_usec() - tw) / 10000.0])
	var t0 := Time.get_ticks_usec()
	var many := 0
	for k in 20:
		var hh = level._houses[k * 2]
		many += level.blast(hh.P(0.0, 1.5, 1.2), 5.6, 600.0)
	print("      20 big blasts broke %d pieces, %.1f ms each" % [many, (Time.get_ticks_usec() - t0) / 20000.0])


# ================================================================ people really walking
func _start_walk(land: Vector3) -> void:
	var goals := []
	for h in level._houses:                                   # up to the top of every building, from the beach
		var k: int = h.floors if h.roof else h.floors - 1
		var p: Vector3 = h.P(h.w * 0.5, h.d - 1.6, k * h.fh)
		goals.append(["%s, %s" % [h.nm, "roof" if h.roof else "floor %d" % k], land, level.near(p), h.floors])
	for e: Array in [["radar hill", land, level.near(level.spots["radar"] + Vector3(0, 0, 4))], ["Barnaby's steps", level.near(level.spots["stables"]), level.near(level.spots["back_gate"] + Vector3(3, 0, 0))],
			["lighthouse", land, level.near(level.spots["lighthouse"] + Vector3(-4.2, 0, 0))], ["the fort's wall", land, level.near(Vector3(-30, 26, -69))], ["main gate", level.near(level.spots["waves"][0]["from"]), level.near(level.spots["fort"])],
			["middle pier", land, level.near(Vector3(20.5, 2, 102))], ["hotel machine gun", land, level.spots["machine_guns"][0]["pos"]], ["the safe", land, level.near(level.spots["safe"])]]:
		goals.append([e[0], e[1], e[2], 0])
	for g: Array in goals:
		var p := level.path(g[1], g[2])
		if p.is_empty():
			walkers.append({"name": g[0], "body": null, "path": p, "i": 0, "done": false, "stuck": "no path", "floors": g[3]})
			continue
		var b := CharacterBody3D.new()
		b.collision_layer = 4
		b.collision_mask = 1 | 64 | Level.BARRIER
		b.floor_max_angle = deg_to_rad(45.0)
		b.floor_snap_length = 0.35
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		b.add_child(cs)
		add_child(b)
		b.global_position = p[0] + Vector3(0, 0.1, 0)
		walkers.append({"name": g[0], "body": b, "path": p, "i": 1, "done": false, "stuck": "", "floors": g[3], "last": p[0], "still": 0.0, "low": 999.0, "len": _length(p)})
	walking = true


func _physics_process(dt: float) -> void:
	if not walking:
		return
	walk_t += dt
	var left := 0
	for w: Dictionary in walkers:
		if w["done"] or w["stuck"] != "":
			continue
		left += 1
		var b: CharacterBody3D = w["body"]
		var p: PackedVector3Array = w["path"]
		var i: int = w["i"]
		while i < p.size() and Vector2(p[i].x - b.global_position.x, p[i].z - b.global_position.z).length() < 0.22 and absf(p[i].y - b.global_position.y) < 1.3:
			i += 1
		w["i"] = i
		if i >= p.size():
			w["done"] = true
			w["time"] = walk_t
			continue
		var d := p[i] - b.global_position
		d.y = 0.0
		var v := d.normalized() * minf(6.0, maxf(d.length() / dt * 0.9, 1.5))
		b.velocity = Vector3(v.x, b.velocity.y - 14.0 * dt if not b.is_on_floor() else 0.0, v.z)
		b.move_and_slide()
		if b.global_position.y < -3.0:
			w["stuck"] = "fell to %s" % str(b.global_position)
		if b.global_position.distance_to(w["last"]) > 0.5:
			w["last"] = b.global_position
			w["still"] = 0.0
		else:
			w["still"] = float(w["still"]) + dt
			if float(w["still"]) > 2.5:
				w["stuck"] = "at plan (%.1f, %.1f) h %.2f, wanted (%.1f, %.1f) h %.2f" % [b.global_position.x + 130.0, 116.0 - b.global_position.z, b.global_position.y, p[i].x + 130.0, 116.0 - p[i].z, p[i].y]
	if left == 0 or walk_t > 200.0:
		walking = false


func _walk_report() -> void:
	var bad := []
	var stairs := 0
	var far := 0.0
	for w: Dictionary in walkers:
		if not w["done"]:
			bad.append("%s: %s" % [w["name"], w["stuck"] if w["stuck"] != "" else "too slow"])
		else:
			far += float(w["len"])
			if int(w["floors"]) >= 2:
				stairs += 1
		if w["body"]:
			(w["body"] as Node).queue_free()
	say(bad.is_empty(), "%d people walked %.0f m without getting stuck, up the stairs of %d buildings %s" % [walkers.size(), far, stairs, str(bad)])


# ================================================================ pictures
## name -> [plan x, y, eye height above the ground (or absolute with a 4th "abs"), look at plan x, y, h, fov]
const VIEWS := {
	"landing": [20, 44, 1.62, 90, 100, 10, 70], "beach": [44, 50, 1.62, 72, 70, 4, 72], "quay": [66, 55.5, 1.62, 100, 66, 4, 74], "quay2": [196, 57, 1.62, 140, 64, 5, 72],
	"main_low": [131, 60, 1.62, 131, 100, 7, 72], "main": [129, 70, 1.62, 132, 110, 7, 75], "fish_lane": [66, 84.4, 1.62, 100, 84, 5, 75], "alley": [78.5, 68, 1.62, 78, 90, 5, 78],
	"west_lane": [56, 70, 1.62, 55, 100, 7, 75], "baker": [100, 110.6, 1.62, 50, 109, 8, 75], "bakery_lane": [87, 120, 1.62, 87.4, 160, 14, 75], "square": [113, 115, 1.62, 142, 136, 9, 78], "square2": [148, 137, 1.62, 112, 116, 9, 78],
	"stair_street": [174, 100, 1.62, 175.5, 140, 10, 72], "high": [180, 146.6, 1.62, 120, 146, 12, 72], "fort_road": [100, 169, 1.62, 131, 184, 21, 74], "gate": [131, 160, 1.62, 131, 184, 22, 70], "steps": [38, 168, 1.62, 28, 195, 20, 72],
	"fort": [96, 208, 1.62, 140, 196, 23, 76], "fort2": [150, 199, 1.62, 92, 200, 23, 74], "wall": [108, 184.9, 27.62, 130, 60, 0, 74, "abs"], "radar": [212, 196, 1.62, 222, 204, 29, 74], "lighthouse": [150, 20, 3.6, 238, 12, 7, 60, "abs"],
	"roof": [121, 72, 9.62, 170, 40, 2, 76, "abs"], "roof2": [76, 160, 21.62, 128, 90, 8, 74, "abs"], "high_view": [128, -30, 46, 130, 120, 8, 62, "abs"], "over": [70, 90, 60, 150, 150, 8, 66, "abs"], "east": [250, 60, 34, 130, 130, 10, 62, "abs"],
	"bakery": [66.5, 89.4, 5.62, 70, 100, 5.0, 82, "abs"], "bakehouse": [64.4, 99.0, 5.62, 73.0, 94.5, 4.6, 84, "abs"], "taverna": [116.8, 67.4, 3.62, 125.5, 76, 3.0, 84, "abs"], "hotel": [146.0, 67.0, 3.62, 138, 77, 3.2, 84, "abs"], "hotel_room": [145.2, 73.6, 12.62, 138.6, 66.6, 11.8, 84, "abs"],
	"cinema": [141.0, 94.0, 5.62, 148, 108, 5.4, 82, "abs"], "library": [198.5, 121.5, 8.62, 210, 133, 8.2, 84, "abs"], "school": [110.4, 104, 5.62, 116.0, 89, 4.8, 84, "abs"], "hall": [61.0, 88.9, 5.62, 61.4, 97, 6.4, 84, "abs"],
	"hq": [159.6, 205.5, 23.62, 164.8, 217, 23.0, 84, "abs"], "safe": [160.0, 209.0, 26.62, 160, 216, 25.8, 84, "abs"], "stables": [31, 152.6, 12.62, 45, 161, 12, 82, "abs"], "warehouse": [177.4, 67.5, 3.62, 200, 76, 3.0, 78, "abs"], "boatshed": [25.4, 77.6, 3.62, 40, 67, 3.0, 80, "abs"],
	"fishmarket": [61.0, 67.0, 3.62, 72, 76, 3.0, 82, "abs"], "garage": [197, 93.4, 5.62, 204, 103, 5, 82, "abs"], "window": [113.9, 67.3, 6.62, 113, 40, 3, 74, "abs"], "clock": [150, 121, 1.62, 102, 128, 20, 72], "hole": [57.2, 91.0, 1.62, 62, 90.0, 5.6, 74],
}

func _shots() -> void:
	var dir := _arg("shots").trim_suffix("/")
	var q := int(_arg("quality", "1"))
	level.light(q)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 3000.0
	add_child(cam)
	cam.current = true
	var names := _arg("views", "landing,quay,main,square,bakery,roof,fort").split(",")
	if "hole" in names:
		await get_tree().physics_frame
		await get_tree().physics_frame
		for h in level._houses:
			if h.nm == "Bakery":
				print("hole: broke ", level.blast(h.P(-0.6, 2.4, 1.2), 4.0, 480.0))
	if _arg("opened") != "":                                  # after the fight: gates blown, radar and a gun wrecked
		level.open_gate("main_gate")
		level.open_gate("back_gate")
		level.wreck("radar")
		level.wreck("gun", 0)
	for f in 30:
		await get_tree().process_frame
	for nm in names:
		if not VIEWS.has(nm):
			print("no view ", nm)
			continue
		var v: Array = VIEWS[nm]
		var x := float(v[0]) - 130.0
		var z := 116.0 - float(v[1])
		cam.position = Vector3(x, float(v[2]) if v.size() > 7 else level.ground_at(x, z) + float(v[2]), z)
		cam.look_at(Vector3(float(v[3]) - 130.0, v[5], 116.0 - float(v[4])), Vector3.UP)
		if nm == "safe":                                      # wherever the safe ended up
			var sp: Vector3 = level.spots["safe"]
			var lk: Vector3 = level.spots["safe_look"]
			cam.position = sp - lk * 1.1 + lk.cross(Vector3.UP) * 0.7 + Vector3(0, 1.62, 0)
			cam.look_at(sp + lk + Vector3(0, 0.8, 0), Vector3.UP)
		cam.fov = v[6]
		for f in 24:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [dir, nm])
		print("saved %s  draws %d  tris %d" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	Settings.quit_game()
