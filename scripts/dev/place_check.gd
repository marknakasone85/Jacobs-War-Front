extends Node3D
## Checks and pictures of any place built from a plan (scripts/line/place_<id>.gd + design/<id>.json).
##   godot --headless --fixed-fps 60 --path . res://scenes/dev/place_check.tscn -- --place=rooftops --exit-after=900 [--bake] [--no-walk]
##   --bake         work out the walking map again and save it (after changing the plan or the code that builds it)
##   --time         only how long each part takes to build
##   --part=1..4    only some of the checks, about a minute each: 1 rooms, spots, people; 2 out of doors; 3 the edges;
##                  4 doors, posts, roads, the map, walkers, walls that break
##   --map=<png>    the walking map from above, each joined-up piece in its own colour (white = where you start)
##                  [--zoom=x,y,metres across (top left corner)] [--heights=low,high]
##   --at=x,y,h;... what does somebody standing there touch?   --way=x,y,h;x,y,h  the walk from one spot to another
##   --walls        only what a satchel charge does to seven walls
##   --weak         only the walls a gorilla can bring down (a place's `weak`), and the gates
##   --probe-ground=x,y   the solid ground against ground_at() round a spot
##   pictures (needs a hidden window): --shots=<folder> [--views=a,b | all] [--quality=2] [--stage=1..3 [--after=7]: weak walls]; the views are the plan's "views":
##                  {name: [x, y, eye height above the ground, look at x, y, h, field of view, "abs" = the eye height is absolute]}
##                  [--fell=dozer0,fuel1]  with these already blown up
## Prints one PASS or FAIL line per check and a summary. The harbour has its own: harbour_check.gd.

var level: Node3D
var plan: Dictionary
var fails := 0
var walkers: Array = []
var walking := false
var walk_t := 0.0
var land := Vector3.ZERO           # where you start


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
	var id := _arg("place", "rooftops")
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://design/%s.json" % id))
	level = (load("res://scripts/line/place_%s.gd" % id) as GDScript).new()
	level.name = "Level"
	level.force_bake = _arg("bake") != ""
	level.keep_shapes = _arg("shots") == ""
	add_child(level)
	level.build(plan, int(_arg("quality", "1")))
	print("built: ", level.stats)
	land = level.spots.get("landing", level._home_spots()[0])
	if _arg("time") != "":
		var parts := []
		for k in level._part_us.size():
			parts.append([int(level._part_us[k] / 1000), "ground" if k == 0 else ("nature" if k == 1 else ("props" if k == 2 else level._houses[k - 3].nm))])
		parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("parts (ms): ", parts)
		var sum := 0
		for p: Array in parts:
			sum += int(p[0])
		print("all parts one after the other: %d ms" % sum)
		print("quality ", level.quality, ": the same walking map as the saved one: ", int(level.stats["nav_shapes"]) == level.shape_hash())
		Settings.quit_game()
	elif _arg("map") != "":
		_map_picture(_arg("map"))
		Settings.quit_game()
	elif _arg("shots") != "":
		_shots.call_deferred()
	else:
		_check.call_deferred()


func _map_picture(file: String) -> void:
	var nm: NavigationMesh = load(level.nav_file())
	if level._tri_group.is_empty():
		level._group_map(nm)
	var vs := nm.get_vertices()
	var size := Vector2(plan["size"][0], plan["size"][1])
	var img := Image.create(1280, int(1280.0 * size.y / size.x), false, Image.FORMAT_RGB8)
	var st: Array = level._stand(land, 2.0)
	var home: int = st[1] if st else -1
	var zoom := _arg("zoom", "0,%f,%f" % [size.y, size.x]).split(",")
	var hh := _arg("heights", "-99,999").split(",")
	var sc := 1280.0 / float(zoom[2])
	var count := {}
	for k in nm.get_polygon_count():
		var p := nm.get_polygon(k)
		var gr: int = level._tri_group[k]
		count[gr] = int(count.get(gr, 0)) + 1
		var a := vs[p[0]]
		if a.y < float(hh[0]) or a.y > float(hh[1]):
			continue
		var c := Color.WHITE if gr == home else Color.from_hsv(fposmod(gr * 0.6180339, 1.0), 0.85, 0.95)
		c = c.darkened(0.25 * float(k % 3) / 2.0)
		for j in range(2, p.size()):
			var q := []
			var lo := Vector2(1.0e9, 1.0e9)
			var hi := -lo
			for v: Vector3 in [vs[p[0]], vs[p[j - 1]], vs[p[j]]]:
				var m: Vector2 = level.to_plan(v)
				var s := Vector2((m.x - float(zoom[0])) * sc, (float(zoom[1]) - m.y) * sc)
				q.append(s)
				lo = lo.min(s)
				hi = hi.max(s)
			for py in range(maxi(0, int(lo.y)), mini(img.get_height() - 1, int(hi.y) + 1) + 1):
				for px in range(maxi(0, int(lo.x)), mini(1279, int(hi.x) + 1) + 1):
					if Geometry2D.point_is_inside_triangle(Vector2(px, py), q[0], q[1], q[2]):
						img.set_pixel(px, py, c)
	img.save_png(file)
	var list := []
	for g in count:
		if int(count[g]) > 12:
			list.append([count[g], g])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("pieces: ", count.size(), " biggest ", list.slice(0, 12), " home ", home)


func _pt(s: String) -> Vector3:
	var v := s.split(",")
	var p: Vector3 = level.at(float(v[0]), float(v[1]))
	if v.size() > 2:
		p.y = float(v[2])
	return p


func _show(p: Vector3) -> String:
	var q: Vector2 = level.to_plan(p)
	return "(%.1f, %.1f) h %.2f" % [q.x, q.y, p.y]


# ================================================================ the checks
func _check() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _arg("probe-ground") != "" or _arg("at") != "" or _arg("way") != "":
		_look_closer()
		Settings.quit_game()
		return
	if _arg("weak") != "":
		await _check_weak()
		Settings.quit_game()
		return
	if _arg("walls") != "":
		await _check_breaking()
		Settings.quit_game()
		return
	var ms: Dictionary = level.stats["ms"]
	say(level.stats["nav_fresh"] or int(ms["all"]) < 4000, "build time %d ms (%s)" % [ms["all"], str(ms)])
	print("      %d triangles in %d meshes: %s" % [level.stats["tris"], level.stats["meshes"], str(level.stats["tris_by"])])
	say(int(level.stats["nav_shapes"]) == level.shape_hash(), "the walking map belongs to this place's shape (else: raise nav_version, run --bake)")
	var part := int(_arg("part", "0"))                             # 0 = everything
	if part <= 1:
		_winding()
		await _check_weak()
		_check_rooms()
		_check_spots()
		_check_route()
		_check_wire()
		_check_people()
	else:
		await _open_all()
	if part in [0, 2]:
		_check_outdoors()
	if part in [0, 3]:
		_check_edges()
	if part in [0, 4]:
		_check_paths()
		_check_doors()
		_check_standing()
		_check_names()
		_check_roads()
		_check_map()
		if _arg("no-walk") == "":
			_start_walk()
			while walking:
				await get_tree().physics_frame
			_walk_report()
		await _check_breaking()
	print("%s: %d failed" % ["ALL CHECKS PASSED" if fails == 0 else "SOME CHECKS FAILED", fails])
	Settings.quit_game(0 if fails == 0 else 1)


func _look_closer() -> void:
	var space := get_world_3d().direct_space_state
	if _arg("probe-ground") != "":
		var c := _arg("probe-ground").split(",")
		for j in 9:
			var row := ""
			for i in 9:
				var p: Vector3 = level.at(float(c[0]) + (i - 4) * 0.5, float(c[1]) - (j - 4) * 0.5)
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 3.0, 0), 1))
				row += "%.2f/%s  " % [p.y, "%.2f" % (h["position"] as Vector3).y if h else "none"]
			print("y %.1f  " % (float(c[1]) - (j - 4) * 0.5), row)
	for e in _arg("at").split(";", false):
		var pp := _pt(e)
		var qq := PhysicsShapeQueryParameters3D.new()
		var cp := CapsuleShape3D.new()
		cp.radius = 0.42
		cp.height = 1.8
		qq.shape = cp
		qq.collision_mask = 1 | 64 | 256
		qq.transform = Transform3D(Basis(), pp + Vector3(0, 1.0, 0))
		print(e, " nearest walkable ", _show(level.near(pp)), " way there: ", not level.path(land, level.near(pp)).is_empty())
		for r: Dictionary in space.intersect_shape(qq, 8):
			var bd: CollisionObject3D = r["collider"]
			var ow := bd.shape_find_owner(r["shape"])
			var sh := bd.shape_owner_get_shape(ow, 0)
			print("   touches ", bd.get_path(), " at ", _show(bd.shape_owner_get_transform(ow).origin), " ", sh.size if sh is BoxShape3D else sh)
	if _arg("way") != "":
		var e := _arg("way").split(";")
		var a := _pt(e[0])
		var b := _pt(e[1])
		print("from ", _show(level.near(a)), " to ", _show(level.near(b)))
		for p: Vector3 in level.path(a, b):
			print("   ", _show(p), "  ", level.place_name(p), " floor ", level.floor_of(p))


## Give the walking map time to take in new openings (it does so on another thread).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(level._map)
	for k in 2000:
		await get_tree().physics_frame
		if k > 3 and NavigationServer3D.map_get_iteration_id(level._map) != it:
			break


func _reach(p: Vector3) -> bool:
	return not level.path(land, p).is_empty()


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
			var n := (g.v[g.i[i + 2]] - a as Vector3).cross(g.v[g.i[i + 1]] - a)
			if n.length() < 1.0e-7:
				continue
			all += 1
			if n.normalized().dot((g.n[g.i[i]] + g.n[g.i[i + 1]] + g.n[g.i[i + 2]] as Vector3).normalized()) < -0.05:
				wrong += 1
				var kd := "kind %d near %s" % [roundi(g.c[g.i[i]].a * 255.0), _show(a)]
				if where.size() < 8:
					where[kd] = true
	say(wrong == 0, "%d triangles face the right way, %d inside out %s" % [all - wrong, wrong, str(where.keys()) if wrong else ""])


func _check_rooms() -> void:
	var rooms := 0
	var roofs := 0
	var bad := []
	for h in level._houses:
		for k in h.floors:
			for r: Dictionary in h.rooms[k]:
				rooms += 1
				if not _room_ok(h, k, r):
					bad.append("%s floor %d room %d (%s)" % [h.nm, k, r["i"], r.get("role", "hall")])
		if h.roof:
			roofs += 1
			var ok := false
			for e: Vector2 in [Vector2(0.5, 0.86), Vector2(0.5, 0.5), Vector2(0.75, 0.75), Vector2(0.3, 0.8), Vector2(0.7, 0.2)]:
				var p: Vector3 = h.P(h.w * e.x, h.d * e.y, h.floors * h.fh)
				var q: Vector3 = level.near(p)
				ok = ok or (absf(q.y - p.y) < 0.4 and Vector2(q.x - p.x, q.z - p.z).length() < 1.6 and _reach(q))
			if not ok:
				bad.append("%s roof" % h.nm)
	say(bad.is_empty(), "%d buildings, %d rooms and %d roofs can be walked to from the start %s" % [level._houses.size(), rooms, roofs, str(bad)])


func _room_ok(h, k: int, r: Dictionary) -> bool:
	var u0: float = r["u0"]
	var v0: float = r["v0"]
	var du: float = float(r["u1"]) - u0
	var dv: float = float(r["v1"]) - v0
	for e: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5, 0.25), Vector2(0.5, 0.75), Vector2(0.25, 0.5), Vector2(0.75, 0.5), Vector2(0.8, 0.8), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8)]:
		var p: Vector3 = h.P(u0 + du * e.x, v0 + dv * e.y, k * h.fh)
		var q: Vector3 = level.near(p)
		if Vector2(q.x - p.x, q.z - p.z).length() < 0.8 and absf(q.y - p.y) < 0.35 and _reach(q):
			return true
	return false


## Every Vector3 anywhere in `spots`: [name, position].
func _flat(nm: String, v: Variant, out: Array) -> void:
	if v is Vector3:
		out.append([nm, v])
	elif v is Array:
		for k in (v as Array).size():
			_flat("%s[%d]" % [nm, k], v[k], out)
	elif v is Dictionary:
		for k: Variant in v:
			if not str(k) in ["look", "tree_at"]:
				_flat("%s.%s" % [nm, k], v[k], out)


const NOT_WALKED := ["boats", "wire", "rails", "safe_look", "trucks", "car", "river", "bananas", "chair", "chair_look", "cupboard_in", "cupboard_look", "water"]

func _check_spots() -> void:
	var all := []
	for k: String in level.spots:
		if not k in NOT_WALKED:
			_flat(k, level.spots[k], all)
	var bad := []
	for e: Array in all:
		var p: Vector3 = e[1]
		if (e[0] as String).begins_with("leaves"):                 # they hang over your head: can you stand under them?
			p.y = level.ground_at(p.x, p.z)
		var q: Vector3 = level.near(p)
		if Vector2(p.x - q.x, p.z - q.z).length() > (2.6 if (e[0] as String).begins_with("sandbags") or (e[0] as String).begins_with("ammo") else 0.9) or absf(p.y - q.y) > 0.5 or not _reach(q):
			bad.append("%s %s nearest %s%s" % [e[0], _show(p), _show(q), "" if _reach(q) else ", no way there"])
	say(bad.is_empty(), "all %d spots can be walked to %s" % [all.size(), str(bad)])


func _length(p: PackedVector3Array) -> float:
	var s := 0.0
	for k in range(1, p.size()):
		s += p[k].distance_to(p[k - 1])
	return s


## The plan's route, leg by leg; and does it stay off the streets, as a roof route must?
func _check_route() -> void:
	var r: Array = level.spots.get("route", [])
	if r.size() < 2:
		return
	var legs := []
	var low := []
	var tot := 0.0
	var high := (plan["route"][0] as Array).size() > 2
	for k in range(1, r.size()):
		var a: Vector3 = level.near(r[k - 1])
		var b: Vector3 = level.near(r[k])
		var p: PackedVector3Array = level.path(a, b)
		tot += _length(p)
		if p.is_empty() or _length(p) > a.distance_to(b) * 1.9 + 6.0:
			legs.append("leg %d from %s to %s: %.0f m for %.0f m" % [k, _show(a), _show(b), _length(p), a.distance_to(b)])
		if high:
			for q in p:
				if q.y - level.ground_at(q.x, q.z) < 2.5 and level.floor_of(q) <= 0:
					low.append(_show(q))
	say(legs.is_empty(), "the route is open: %.0f m walked in %d legs %s" % [tot, r.size() - 1, str(legs)])
	if high:
		var a: Vector2 = level.to_plan(r[0])
		var b: Vector2 = level.to_plan(r[-1])
		say(low.is_empty(), "the roof route never touches the street: from %.0f m up down to %.0f m, %.0f m south %s" % [r[0].y, r[-1].y, a.y - b.y, str(low.slice(0, 6))])
		var whole: PackedVector3Array = level.path(level.near(r[0]), level.near(r[-1]))
		var lowest := 999.0
		for q in whole:
			lowest = minf(lowest, q.y - level.ground_at(q.x, q.z))
		print("      the shortest way there by itself: %.0f m, %s" % [_length(whole), "over the roofs too" if lowest > 2.0 else "through a street"])


## Somebody hanging under the wire: does anything touch them on the way down?
func _check_wire() -> void:
	if not level.spots.has("wire"):
		return
	var a: Vector3 = level.spots["wire"][0]
	var b: Vector3 = level.spots["wire"][1]
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1 | 64 | 256
	var hits := []
	var n := int(a.distance_to(b) / 0.25)
	for k in range(0, n + 1):
		q.transform = Transform3D(Basis(), a.lerp(b, float(k) / n) - Vector3(0, 1.22, 0))
		for h: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 1):
			hits.append("%s %s" % [_show(q.transform.origin), (h["collider"] as Node).get_meta("surface", "?")])
	say(hits.is_empty(), "nothing touches somebody on the wire: %.0f m long, %.0f m down %s" % [a.distance_to(b), a.y - b.y, str(hits.slice(0, 6))])


## The people the mission puts down, and the houses it names.
func _check_people() -> void:
	var bad := []
	var n := 0
	for g: String in plan.get("guards", {}):
		for e: Array in plan["guards"][g]:
			n += 1
			var p: Vector3 = level.place_of(e)
			var q: Vector3 = level.near(p)
			if p.distance_to(q) > 0.7 or not _reach(q):
				bad.append("%s %s nearest %s" % [g, _show(p), _show(q)])
	for g: String in plan.get("groups", {}):
		for nm: String in plan["groups"][g]:
			var c: int = level.posts.filter(func(q: Dictionary) -> bool: return q["place"] == nm and q["kind"] == "window").size()
			if level.house(nm) == null or c < 3:
				bad.append("%s: %s has %d windows to stand at" % [g, nm, c])
	say(bad.is_empty(), "%d guards have somewhere to stand, every named house has windows %s" % [n, str(bad)])


func _check_outdoors() -> void:
	var n := 0
	var off := 0
	var cut := []
	var r: Rect2 = level.map_rect()
	var y := 0.5
	while y < float(plan["size"][1]):
		var x := 0.5
		while x < float(plan["size"][0]):
			var p: Vector3 = level.at(x, y)
			if p.y > float(plan.get("water", -999.0)) + 0.3 and level._house_at(p + Vector3(0, 0.5, 0), 0.3) == null and r.has_point(Vector2(x, y)):
				var q: Vector3 = level.near(p)
				if Vector2(q.x - p.x, q.z - p.z).length() < 0.4 and absf(q.y - p.y) < 0.6:
					n += 1
					if not _reach(q) and _inside_edges(p):
						cut.append("(%.0f, %.0f)" % [x, y])
				else:
					off += 1
			x += 2.5
		y += 2.5
	say(cut.is_empty(), "%d spots out of doors: all connected (%d more are under things) %s" % [n, off, str(cut.slice(0, 30))])


## Is there an invisible edge between here and the start?
func _inside_edges(p: Vector3) -> bool:
	var a := p + Vector3(0, 1.2, 0)
	var b := Vector3(land.x, a.y, land.z)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 256)).is_empty()


## From everywhere you can stand, look all round at chest height: something must be in the way before the far rim.
func _check_edges() -> void:
	var space := get_world_3d().direct_space_state
	var n := 0
	var out := {}
	var y := 1.0
	while y < float(plan["size"][1]):
		var x := 1.0
		while x < float(plan["size"][0]):
			var p: Vector3 = level.at(x, y)
			var q: Vector3 = level.near(p)
			if Vector2(q.x - p.x, q.z - p.z).length() < 0.4 and absf(q.y - p.y) < 0.6 and _reach(q):
				for d in 16:
					var dir := Vector3(cos(d * TAU / 16.0), 0, sin(d * TAU / 16.0))
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + dir * 500.0, 1 | 256))
					n += 1
					if hit.is_empty() or (hit["collider"] as Node).name == "Rim":
						out["(%.0f, %.0f) looking %d" % [x, y, d]] = true
			x += 3.0
		y += 3.0
	say(out.is_empty(), "no way off the map: %d looks outwards, %d get past the edges %s" % [n, out.size(), str(out.keys().slice(0, 20))])
	if level.has_method("bank_leaks"):                             # a river you can't get out of
		var leaks: Array = level.bank_leaks()
		say(leaks.is_empty(), "nobody can slip into the river, %d holes %s" % [leaks.size(), str(leaks.slice(0, 20))])


func _check_paths() -> void:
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
	print("      a path across the place: %.2f ms on average, %.1f ms at worst" % [(Time.get_ticks_usec() - tq) / 60000.0, longest / 1000.0])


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
					if float(e["w"]) < 1.2 or float(h.OPEN[e["kind"]][2]) < 2.2:
						small.append("%s %s" % [h.nm, e["side"]])
					# does it lead anywhere? (out onto the ground, a roof or a plank)
					var o: Vector2 = h._outside(e["side"], e["at"], 0.8)
					var p: Vector3 = level._g.W(o.x, o.y, h.z0 + k * h.fh)
					var q: Vector3 = level.near(p)
					if p.distance_to(q) < 0.9 and _reach(q):
						outs += 1
					else:
						small.append("%s floor %d %s: the door opens onto nothing at %s, nearest %s" % [h.nm, k, e["side"], _show(p), _show(q)])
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
		var by := {}
		for e: Dictionary in list:
			var kk: String = str(e["kind"]) if what == "posts" else ("high" if e["high"] else "low")
			by[kk] = int(by.get(kk, 0)) + 1
			var p: Vector3 = e["pos"]
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -0.5, 0), 1))
			if hit.is_empty():
				tight += 1
				bad.append("%s %s: nothing underfoot" % [e["place"], _show(p)])
				continue
			q.transform = Transform3D(Basis(), Vector3(p.x, (hit["position"] as Vector3).y + 0.98, p.z))
			var r := space.intersect_shape(q, 2)
			if not r.is_empty():
				tight += 1
				bad.append("%s %s %s hits %s (slope %.2f)" % [e["place"], kk, _show(p), (r[0]["collider"] as Node).get_meta("surface", "?"), (hit["normal"] as Vector3).y])
		say(bad.is_empty(), "%d %s stand on something solid with room for a fighter %s %s (%d don't)" % [list.size(), what, str(by), str(bad.slice(0, 12)), tight])
	var few := []
	for h in level._houses:
		var c: int = level.posts.filter(func(e: Dictionary) -> bool: return e["place"] == h.nm).size()
		if c < 4:
			few.append("%s %d" % [h.nm, c])
	print("      buildings with fewer than four posts: ", few)


## Every street, square and house answers to its name; and how much of the map has no name at all.
func _check_names() -> void:
	var bad := []
	for h in level._houses:
		for k in h.floors:
			var p: Vector3 = h.P(h.w * 0.5, h.d * 0.5, k * h.fh + 0.1)
			var up: int = k + int(h.get("storey") if h.get("storey") != null else 0)          # (a room in the rock can be on an upper floor)
			if level.place_name(p) != h.nm or level.floor_of(p) != up:
				bad.append("%s floor %d: '%s' %d" % [h.nm, k, level.place_name(p), level.floor_of(p)])
	var none := 0
	var all := 0
	for c: Dictionary in level.covers:
		all += 1
		if str(c["place"]) == "":
			none += 1
	say(bad.is_empty(), "place names and floors (%d of %d covers are somewhere without a name) %s" % [none, all, str(bad.slice(0, 8))])


## Slide a box the size of a lorry along every road the mission drives.
func _check_roads() -> void:
	var roads := {}
	if level.spots.has("car"):
		roads["the armoured car"] = [level.spots["car"], Vector3(2.4, 1.3, 4.6)]
	for k: String in level.spots.get("trucks", {}):
		roads["truck " + k] = [level.spots["trucks"][k], Vector3(2.4, 1.6, 6.9)]
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | 64
	for nm: String in roads:
		var bx := BoxShape3D.new()
		bx.size = roads[nm][1]
		q.shape = bx
		var hits := []
		var way: Array = roads[nm][0]
		var ln := 0.0
		for k in range(1, way.size()):
			var a: Vector3 = way[k - 1]
			var b: Vector3 = way[k]
			ln += a.distance_to(b)
			var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
			var n := int(a.distance_to(b) / 0.5)
			for j in n + 1:
				var p := a.lerp(b, float(j) / n)
				var h0: float = level.ground_at(p.x - dir.x * 2.0, p.z - dir.z * 2.0)
				var h1: float = level.ground_at(p.x + dir.x * 2.0, p.z + dir.z * 2.0)
				p.y = (h0 + h1) * 0.5
				q.transform = Transform3D(Basis.looking_at(Vector3(dir.x * 4.0, h1 - h0, dir.z * 4.0).normalized(), Vector3.UP), p + Vector3(0, 0.4 + bx.size.y * 0.5, 0))
				for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 1):
					var ow := (r["collider"] as CollisionObject3D).shape_find_owner(r["shape"])
					hits.append("%s %s at %s" % [_show(p), (r["collider"] as Node).get_meta("surface", "?"), _show((r["collider"] as CollisionObject3D).shape_owner_get_transform(ow).origin)])
		say(hits.is_empty(), "the way of %s is clear, %.0f m %s" % [nm, ln, str(hits.slice(0, 5))])


func _check_map() -> void:
	var s: Array = level.map_shapes()
	var n: Array = level.map_names()
	var bad := []
	for e: Dictionary in s:
		if not e["kind"] in ["poly", "line", "circle", "house"]:
			bad.append(str(e))
	say(bad.is_empty() and s.size() > 5 and n.size() > 5, "the map draws %d shapes and %d names %s" % [s.size(), n.size(), str(bad)])
	var missing := []
	for nm: String in plan.get("spoken", {}):
		if not level.places.any(func(p: Dictionary) -> bool: return p["name"] == nm):
			missing.append(nm)
	say(missing.is_empty(), "every spoken name is a place %s" % str(missing))


## For the later parts: every weak wall down, every gate open.
func _open_all() -> void:
	var list: Variant = level.get("weak")
	if not list is Array or (list as Array).is_empty():
		return
	for e: Dictionary in list:
		level.break_wall(e["id"])
	for g: Array in plan.get("gates", []):
		level.open_gate(g[0])
	NavigationServer3D.map_set_use_async_iterations(level._map, false)
	NavigationServer3D.map_force_update(level._map)
	NavigationServer3D.map_set_use_async_iterations(level._map, true)
	await get_tree().physics_frame
	await get_tree().physics_frame


## Walls a level can bring down (a place's `weak`: {id, ring, pos, look, from, wide}, crack(), break_wall()) and its gates (the
## plan's "gates": [[id, ...], ...]): shut before, open after. Everything stays open for the checks that follow.
func _check_weak() -> void:
	var list: Variant = level.get("weak")
	if not list is Array or (list as Array).is_empty() or (list as Array)[0]["broken"]:
		return
	var up := Vector3.UP
	var shut := []
	var lanes := []
	var gates: Array = plan.get("gates", [])
	for e: Dictionary in list:
		var a: Vector3 = level.near(e["pos"])
		var b: Vector3 = level.near((e["pos"] as Vector3) + (e["look"] as Vector3) * 5.6)
		var ln := _length(level.path(a, b))
		if a.distance_to(e["pos"]) > 0.6 or _open_rays(e, 0.4) > 0 or _body_goes(e) or ln > 0.0 and ln < 30.0:
			shut.append("%s: %d rays and %s get through, the walk is %.0f m" % [e["id"], _open_rays(e, 0.4), "a body" if _body_goes(e) else "no body", ln])
		var q := PhysicsShapeQueryParameters3D.new()                 # room to charge: something 1.7 m wide and 2 m high
		var cap := CapsuleShape3D.new()
		cap.radius = 0.85
		cap.height = 2.0
		q.shape = cap
		q.collision_mask = 1 | 64 | 256
		var from: Vector3 = e.get("from", e["pos"])
		var n := int(from.distance_to(e["pos"]) / 0.4)
		for k in n + 1:
			var p := from.lerp(e["pos"], float(k) / maxf(n, 1.0))
			q.transform = Transform3D(Basis(), Vector3(p.x, level.ground_at(p.x, p.z) + 1.35, p.z))
			var hit := get_world_3d().direct_space_state.intersect_shape(q, 1)
			if not hit.is_empty():
				lanes.append("%s: %s at %s" % [e["id"], (hit[0]["collider"] as Node).get_path(), _show(p)])
				break
	say(shut.is_empty(), "%d weak walls and %d gates are shut at first %s" % [(list as Array).size(), gates.size(), str(shut)])
	say(lanes.is_empty(), "there's room to charge at every weak wall %s" % str(lanes))
	var still := []
	for stage in [1, 2]:
		for e: Dictionary in list:
			level.crack(e["id"], stage)
		await get_tree().physics_frame
		for e: Dictionary in list:
			if _open_rays(e, 0.4) > 0 or _body_goes(e):
				still.append("%s at stage %d" % [e["id"], stage])
	say(still.is_empty(), "cracked, they still hold %s" % str(still))
	var bad := []
	var ms := 0.0
	for e: Dictionary in list:
		var t := Time.get_ticks_usec()
		level.break_wall(e["id"])
		ms = maxf(ms, (Time.get_ticks_usec() - t) / 1000.0)
		await _settle()
		var a: Vector3 = level.near(e["pos"])
		var b: Vector3 = level.near((e["pos"] as Vector3) + (e["look"] as Vector3) * 5.6)
		var ln := 0.0
		for k in 90:
			ln = _length(level.path(a, b))
			if ln > 0.0 and ln < 9.0:
				break
			await get_tree().physics_frame
		var want := 13                                             # (something may stand a few steps behind it)
		if _open_rays(e, 1.0) < want or not _body_goes(e) or ln <= 0.0 or ln > 9.0:
			bad.append("%s: %d of %d rays, %s, the walk is %.1f m" % [e["id"], _open_rays(e, 1.0), want, "a body fits" if _body_goes(e) else "no body fits", ln])
	say(bad.is_empty(), "broken, every one is a way through (%.1f ms at worst for one) %s" % [ms, str(bad)])
	for g: Array in gates:
		level.open_gate(g[0])
	await _settle()
	for k in 480:
		await get_tree().physics_frame
	var all: Array = level.find_children("*", "RigidBody3D", true, false)
	var moving := all.filter(func(b: RigidBody3D) -> bool: return not b.freeze and not b.sleeping).size()
	var t0 := Time.get_ticks_msec()                              # (a worker thread clears them up, in real time: this test runs faster than that)
	while level.find_children("*", "RigidBody3D", true, false).size() > 0 and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().physics_frame
	var left: int = level.find_children("*", "RigidBody3D", true, false).size()
	say(moving == 0 and left == 0, "eight seconds later %d pieces still move, and all but %d have been cleared up" % [moving, left])
	NavigationServer3D.map_force_update(level._map)


## How many of the looks across a weak wall meet nothing: five side by side at five heights from `low` up (the lower three above 0.9).
func _open_rays(e: Dictionary, low: float) -> int:
	var n := 0
	var side := (e["look"] as Vector3).cross(Vector3.UP)
	for x in 5:
		for y in 5 if low < 0.9 else 3:
			var o: Vector3 = (e["pos"] as Vector3) + side * (x - 2) * (1.0 if low < 0.9 else 0.8) + Vector3(0, low + y * 0.62, 0)
			if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + (e["look"] as Vector3) * 5.6, 1)).is_empty():
				n += 1
	return n


## Can somebody go straight through?
func _body_goes(e: Dictionary) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1 | 64 | 256
	q.transform = Transform3D(Basis(), (e["pos"] as Vector3) + Vector3(0, 1.35, 0))
	q.motion = (e["look"] as Vector3) * 5.6
	return get_world_3d().direct_space_state.cast_motion(q)[0] > 0.99


func _check_breaking() -> void:
	var space := get_world_3d().direct_space_state
	var h = null
	for e in level._houses:                                      # a window
		if h == null and e.panes.size() > 2:
			h = e
	if h:
		var pn: Dictionary = h.panes[0]
		var c: Vector3 = pn["c"]
		var n: Vector3 = pn["n"]
		var ray := PhysicsRayQueryParameters3D.create(c + n * 0.6, c - n * 0.6, 64)
		var hit := space.intersect_ray(ray)
		var before := not hit.is_empty()
		if before:
			level.break_glass(hit["collider"], hit["position"])
		await get_tree().physics_frame
		await get_tree().physics_frame
		say(before and space.intersect_ray(ray).is_empty(), "a bullet breaks a window and the next one goes through")
	var opened := 0
	var tried := 0
	var done := false
	for e in level._houses:                                      # a wall with level ground outside
		for pd: Dictionary in e.panels:
			if done or tried > 6 or pd["side"] == "" or not (pd["op"] as Dictionary).is_empty() or pd["broken"] or float(pd["a1"]) - float(pd["a0"]) < 2.4:
				continue
			var f: Dictionary = pd["f"]
			var cc: float = (float(pd["a0"]) + float(pd["a1"])) * 0.5
			var h0: float = pd["h0"]
			var out: Vector3 = e.fp(f, cc, h0, -1.2)
			if absf(level.ground_at(out.x, out.z) - e.z0 - h0) > 0.3:
				continue
			var a: Vector3 = level.near(out)
			var b: Vector3 = level.near(e.fp(f, cc, h0, 1.5))
			if a.distance_to(out) > 0.7 or b.distance_to(e.fp(f, cc, h0, 1.5)) > 0.7:
				continue
			tried += 1
			var len0 := _length(level.path(a, b))
			level.blast(e.fp(f, cc, h0 + 1.0, -0.8), 5.6, 600.0)
			await _settle()
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(e.fp(f, cc, h0 + 1.2, -0.5), e.fp(f, cc, h0 + 1.2, 0.29), 1)).is_empty():
				opened += 1
			for k in 90:                                         # (the hole is dressed in the next frames, then the map takes it in)
				if _length(level.path(a, b)) < 4.5:
					break
				await get_tree().physics_frame
			var len1 := _length(level.path(a, b))
			if _arg("walls") != "":
				print("      %s floor %d %s bay at %s: open %s, the walk %.1f -> %.1f m" % [e.nm, pd["floor"], pd["side"], _show(out), pd["broken"], len0, len1])
			if len1 > 0.0 and len1 < 4.5:
				done = true
				print("      %s: the walk through the new hole went from %.0f m to %.1f m" % [e.nm, len0, len1])
	say(opened > 0 and done, "a satchel charge opens a wall (%d of %d) and people can walk through the hole" % [opened, tried])


# ================================================================ people really walking
func _start_walk() -> void:
	var goals := []
	for h in level._houses:                                   # up to the top of every building, each from another one's front door
		var k: int = h.floors if h.roof else h.floors - 1
		var from: Vector3 = land
		for p: Dictionary in level.posts:
			if p["kind"] == "door" and p["place"] == level._houses[(h.id * 7 + 3) % level._houses.size()].nm:
				from = p["pos"]
				break
		goals.append(["%s, %s" % [h.nm, "roof" if h.roof else "floor %d" % k], from, level.near(h.P(h.w * 0.5, h.d - 1.6, k * h.fh)), h.floors])
	var r: Array = level.spots.get("route", [])
	if r.size() > 1:
		goals.append(["the route, all of it", r, null, 0])
	for k: String in ["square", "tram_stop", "hall", "safe", "boat", "fort", "radar"]:
		if level.spots.get(k) is Vector3:
			goals.append([k, land, level.near(level.spots[k]), 0])
	var weak: Variant = level.get("weak")
	for e: Dictionary in (weak if weak is Array else []):      # through every wall that has come down
		goals.append(["through %s" % e["id"], level.near(e.get("from", e["pos"])), level.near((e["pos"] as Vector3) + (e["look"] as Vector3) * 7.0), 0])
	var rg := RandomNumberGenerator.new()
	rg.seed = 8
	for k in int(plan.get("walkers", 0)):                     # and as many more, from anywhere to anywhere
		var a: Dictionary = level.covers[rg.randi() % level.covers.size()]
		var b: Dictionary = level.posts[rg.randi() % level.posts.size()]
		goals.append(["from %s to %s" % [_show(a["pos"]), _show(b["pos"])], a["pos"], b["pos"], 0])
	for g: Array in goals:
		var p := PackedVector3Array()
		if g[1] is Array:
			for q in range(1, (g[1] as Array).size()):
				p.append_array(level.path(level.near(g[1][q - 1]), level.near(g[1][q])))
		else:
			p = level.path(g[1], g[2])
		if p.is_empty():
			walkers.append({"name": g[0], "body": null, "path": p, "i": 0, "done": false, "stuck": "no path", "floors": g[3]})
			continue
		var b := CharacterBody3D.new()
		b.collision_layer = 4
		b.collision_mask = 1 | 64 | 256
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
		walkers.append({"name": g[0], "body": b, "path": p, "i": 1, "done": false, "stuck": "", "floors": g[3], "last": p[0], "still": 0.0, "len": _length(p)})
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
			continue
		var d := p[i] - b.global_position
		d.y = 0.0
		var v := d.normalized() * minf(6.0, maxf(d.length() / dt * 0.9, 1.5))
		b.velocity = Vector3(v.x, b.velocity.y - 14.0 * dt if not b.is_on_floor() else 0.0, v.z)
		b.move_and_slide()
		if b.global_position.y < -6.0:
			w["stuck"] = "fell to " + _show(b.global_position)
		if b.global_position.distance_to(w["last"]) > 0.5:
			w["last"] = b.global_position
			w["still"] = 0.0
		else:
			w["still"] = float(w["still"]) + dt
			if float(w["still"]) > 2.5:
				w["stuck"] = "at %s, wanted %s" % [_show(b.global_position), _show(p[i])]
	if left == 0 or walk_t > 240.0:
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
func _shots() -> void:
	var dir := _arg("shots").trim_suffix("/")
	level.light(int(_arg("quality", "2")))
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 3000.0
	add_child(cam)
	cam.current = true
	var views: Dictionary = plan.get("views", {})
	for id in _arg("fell").split(",", false):                         # --fell=dozer0,fuel1: what a mission blows up, already blown up
		if level.has_method("fell"):
			level.fell(id)
	var names := Array(_arg("views", "all").split(","))
	if names == ["all"]:
		names = views.keys()
	for f in 10:
		await get_tree().process_frame
	var stage := int(_arg("stage", "0"))                          # walls that can come down: cracked (1, 2) or lying there (3)
	if stage > 0 and level.get("weak") is Array:
		for e: Dictionary in level.get("weak"):
			if stage > 2:
				level.break_wall(e["id"])
			else:
				level.crack(e["id"], stage)
		if stage > 2:
			await get_tree().create_timer(float(_arg("after", "7"))).timeout
	for nm: String in names:
		var v: Array = views.get(nm, [])
		if nm.contains(":"):                                      # one more, straight from the command line: --views=x:y:h:x:y:h:fov
			v = Array(nm.split(":")).map(func(s: String) -> float: return float(s))
			v.append("abs")
			nm = "own_%s" % nm.replace(":", "_")
		if v.is_empty():
			print("no view ", nm)
			continue
		cam.position = level.at(v[0], v[1]) + Vector3(0, float(v[2]), 0)
		if v.size() > 7:
			cam.position.y = float(v[2])
		cam.look_at(level._g.W(v[3], v[4], float(v[5])), Vector3.UP)
		cam.fov = v[6]
		for f in 7:
			await get_tree().process_frame
		RenderingServer.force_draw(false)                         # (a hidden window isn't always drawn by itself)
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
		var vp := get_viewport().get_viewport_rid()
		var cost := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(vp, kind, what)
		print("saved %s  draws %d  tris %d  (seen %d / %d, in the shadow maps %d / %d)" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			cost.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), cost.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			cost.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), cost.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	Settings.quit_game()
