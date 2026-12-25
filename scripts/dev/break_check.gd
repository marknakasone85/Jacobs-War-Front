extends SceneTree
## Blows up one of everything that can break in a level and looks what happens: does it fall, does everybody get out, is the walking map
## right, do bullets leave it alone (breakables.gd, place_base.gd blast())?
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/break_check.gd -- --line-hands --profile=test --no-fx --line-level=5
##       [--all]              every single one, not one of each kind (nobody on them)
##       [--only=tower]       only this kind ("walls": only the walls)
##       [--looks=<folder>]   pictures (needs a window): before, while it falls, after        [--quick] without the walls
## Prints PASS / FAIL lines and BREAKS n failed.

const G := preload("res://scripts/line/guns.gd")
var g: Node
var m: Node
var lv: Node
var br: Node
var out := ""
var bad := 0
var home := Vector3.ZERO


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("%s %s %s" % ["PASS" if good else "FAIL", what, more])
	bad += 0 if good else 1


func wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func arg(n: String, d := "") -> String:
	return root.get_node("Settings").arg(n, d)


func has(n: String) -> bool:
	return root.get_node("Settings").has_arg(n)


func snap(n: String) -> void:
	if out == "":
		return
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.92)


## Your eyes, wherever we like.
func look_from(p: Vector3, to: Vector3) -> void:
	g.cam.global_position = p
	g.cam.look_at(to)


func calm() -> void:
	for u in g.foes(false):
		g.fighters.erase(u)
		u.queue_free()


func length(w: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, w.size()):
		l += w[i].distance_to(w[i - 1])
	return l


## Is there a way there and is it a walk that ends there?
func reach(a: Vector3, b: Vector3) -> bool:
	var w: PackedVector3Array = lv.path(a, b)
	return not w.is_empty() and w[-1].distance_to(b) < 1.2


func hit(a: Vector3, b: Vector3) -> Dictionary:
	return g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 512))


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	g = current_scene
	m = g.mission
	lv = g.level
	br = lv.breakables
	out = arg("looks")
	await wait(0.5)
	m._skip_to(3)
	await wait(0.5)
	m.set_physics_process(false)
	m.set_process(false)
	g.playing = true
	for u in [g.me] + g.squad():                      # (off the boat, the helicopter)
		u.riding = null
		u.set_physics_process(true)
		u.global_position = lv.near(m.checkpoint()) + Vector3(0, 0.2, 0)
	calm()
	for w in (lv.get("weak") if lv.get("weak") is Array else []):          # the fortress: every wall and gate open, so there's a way everywhere
		lv.break_wall(w["id"])
	if lv.get("weak") is Array:
		for e in lv.plan.get("gates", []):
			lv.open_gate(e[0] if e is Array else e)
	await wait(2.0)
	home = lv.near(m.checkpoint())
	for s in g.squad():
		if s.brain:
			s.brain.mode = "still"
			s.set_physics_process(true)
	var kinds := {}
	for b in br.list:
		kinds[b["kind"]] = int(kinds.get(b["kind"], 0)) + 1
	print("on the list: ", br.list.size(), " ", kinds)
	var only := arg("only")
	var seen := {}
	for b in br.list.duplicate():
		if b["gone"] or only != "" and b["kind"] != only:
			continue
		if seen.has(b["kind"]) and not has("all"):
			continue
		seen[b["kind"]] = true
		await _one(b)
	if (only == "" and not has("quick")) or only == "walls":
		await _walls()
	if m.get("troop") != null and only in ["", "tower", "apes"]:
		await _apes()
	_fences()
	if only == "":
		for b in br.list:                                    # an elephant walks through one of the small things
			if not b["gone"] and b["fall"] == "burst":
				ok("something huge walks through %s: it gives way" % b["name"], br.trample(b["foot"], 1.0) >= 1 and b["gone"])
				break
	var still := 0.0
	while br.is_physics_processing() and still < 16.0:
		await wait(0.5)
		still += 0.5
	await wait(0.2)
	var bodies := 0
	for c in br.get_children():
		if c is RigidBody3D:
			bodies += 1
	ok("everything lies still in the end", bodies == 0 and not br.is_physics_processing(), "%d bodies, after %.1f s" % [bodies, still])
	ok("the way from the start to every goal of the route is open", _route())
	print("BREAKS %d failed" % bad)
	root.get_node("Settings").quit_game()


func _route() -> bool:
	for p in lv.spots.get("route", []):
		if not reach(home, lv.near(p)):
			return false
	return true


func _one(b: Dictionary) -> void:
	var foot: Vector3 = b["foot"]
	var box: AABB = b["box"]
	var topple: bool = b["fall"] == "topple"
	var who := "%s at %s" % [str(b.get("house", b["kind"])), str(g.plan_of(foot).snappedf(0.1))]
	# where the bang goes: beside it, on the side with room
	var side := Vector3.ZERO
	var inner: AABB = b.get("inner", box)
	for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var half := absf(inner.size.dot(d.abs())) * 0.5
		var q := inner.get_center() + d * (half + 0.45)
		q.y = lv.ground_at(q.x, q.z) + 0.12
		if side == Vector3.ZERO or absf(q.y - foot.y) < 0.5 and hit(q + Vector3(0, 0.3, 0), q + d * 3.0 + Vector3(0, 0.3, 0)).is_empty():
			side = q
	var me: Node = g.me
	var pal: Node = g.squad()[0] if not g.squad().is_empty() else null
	var foe: Node = null
	var under: Node = null
	var deck := foot + Vector3(0, float(b["legs"]) + 0.1, 0)
	var up: Vector3 = lv.near(deck)
	var stand: bool = topple and absf(up.y - deck.y) < 0.6 and b.has("house")
	if stand and not has("all"):
		foe = m._put("e_rifle", "post", deck + Vector3(0.8, 0.1, -0.6), Vector3.FORWARD)
		under = m._put("e_rifle", "guard", foot + Vector3(0.5, 0.1, 0.3), Vector3.FORWARD)
		me.global_position = deck + Vector3(-0.8, 0.1, 0.6)
		me.velocity = Vector3.ZERO
		if pal:
			pal.global_position = deck + Vector3(0.6, 0.1, 0.9)
		me.hp = me.max_hp
		me.armor = 0.0
	var before := _shut_in(b)                                    # (the top of a mountain has no way down on foot: that's not our doing)
	# bullets do nothing
	var c := box.get_center()
	var gun := G.state("mg")
	var was := float(b["hurt"])                                  # (something may have gone off near it before)
	for k in 60:
		var a := side + (side - c).normalized() * 3.0 * Vector3(1, 0, 1) + Vector3(randf_range(-1, 1), randf_range(0.8, 2.0), randf_range(-1, 1))
		g.shots._bullet(me, gun["g"], a, (c + Vector3(randf_range(-0.8, 0.8), randf_range(-0.5, 0.5), randf_range(-0.8, 0.8)) - a).normalized(), a, false)
	ok("bullets leave %s alone" % who, not b["gone"] and float(b["hurt"]) == was)
	if stand and not has("all"):
		ok("  it can be climbed before", reach(home, up), "h %.1f" % (up.y - foot.y))
	if out != "":
		await _picture(b, "%s_0" % b["kind"], 0.0)
	var n := 0
	while not b["gone"] and n < 8:
		n += 1
		g.shots.explode(side, float(G.GRENADE["dmg"]), float(G.GRENADE["blast"]), me, 1)
		if out != "" and not b["gone"]:
			await wait(0.8)
			await _picture(b, "%s_1_hurt" % b["kind"], 0.0)
		await wait(0.1)
	ok("grenades bring down %s" % who, b["gone"], "%d of them" % n)
	if topple and float(b["takes"]) > 190.0:
		ok("  one alone doesn't", n >= 2 and n <= 3)
	var t := 0.0
	var crash := [0.0, br._t]
	var on_land := func(x: Dictionary) -> void:
		if x["id"] == b["id"]:
			crash[0] = br._t - crash[1]
	br.landed.connect(on_land)
	var shots := 0
	while t < (4.4 if topple else 1.2):
		await physics_frame
		t += 1.0 / 60.0
		if out != "" and topple and t > shots * 0.45 and t < 4.0:
			shots += 1
			await _picture(b, "%s_2_%02d" % [b["kind"], shots], 0.0)
		elif out != "" and not topple and t > shots * 0.12 and shots < 5:
			shots += 1
			await _picture(b, "%s_2_%02d" % [b["kind"], shots], 0.0)
	br.landed.disconnect(on_land)
	if topple:
		ok("  it takes about three seconds", crash[0] > 1.6 and crash[0] < 4.0, "%.1f s" % crash[0])
	# nothing solid left of it
	var left := []
	for k in 24:
		var a := box.position + Vector3(randf(), 0, randf()) * box.size
		var y0 := foot.y + 0.75
		var h := hit(Vector3(a.x, box.end.y + 0.3, a.z), Vector3(a.x, y0, a.z)) if topple else {}
		if not h.is_empty() and (h["position"] as Vector3).y > y0 + 0.1:
			left.append("%s %.1f" % [str((h["collider"] as Node).name), (h["position"] as Vector3).y - foot.y])
	ok("  nothing solid is left of it", left.size() <= (6 if b["kind"] == "treehouse" else 0), str(left.slice(0, 4)))
	if stand and not has("all"):
		ok("  the one on it is out", not is_instance_valid(foe) or not foe.alive)
		ok("  and came down with it", not is_instance_valid(foe) or foe.global_position.y < foot.y + 1.2, "" if not is_instance_valid(foe) else "%.1f m up" % (foe.global_position.y - foot.y))
		ok("  the one under it too", not is_instance_valid(under) or not under.alive)
		for u: Node in [me, pal]:
			if u == null:
				continue
			ok("  %s got clear" % ("you" if u == me else "your squadmate"), u.alive and u.is_on_floor() and reach(u.global_position, home) and absf(u.global_position.y - foot.y) < 2.6 and u.hp > u.max_hp * 0.55,
				"hp %.0f of %.0f, %.1f m away" % [u.hp, u.max_hp, u.global_position.distance_to(foot)])
	if topple and b.has("house"):
		await wait(0.6)
		ok("  nobody plans a walk up there any more", not reach(home, up) or absf(up.y - lv.near(up).y) > 1.0 or lv.near(up).distance_to(up) > 1.5)
		ok("  no posts, no covers on it", lv.posts.all(func(q: Dictionary) -> bool: return q["place"] != b["house"] or q["pos"].y < foot.y + 1.0))
	var stuck := _shut_in(b).filter(func(q: Vector2) -> bool: return not before.any(func(o: Vector2) -> bool: return o.distance_to(q) < 1.5))
	ok("  no place without a way out where it stood", stuck.is_empty(), str(stuck))
	if out != "":
		await wait(4.5)
		await _picture(b, "%s_3_after" % b["kind"], 0.0)
	calm()


## The gorillas: look at a tower, press F, and they push it over.
func _apes() -> void:
	g.set_process(true)
	var t: Node = m.troop
	t.friends = true
	t.wild_t = 0.0
	t.rest_t = 0.0
	if not (load("res://scripts/line/troop.gd") as GDScript).source_code.contains("breakables"):
		print("     (troop.gd doesn't offer the towers to the gorillas)")
		return
	for b in br.list:
		if b["gone"] or b["kind"] != "tower":
			continue
		var foot: Vector3 = b["foot"]
		var at := Vector3.INF
		for k in 16:
			var p := foot + Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * 13.0
			p.y = lv.ground_at(p.x, p.z)
			var q: Vector3 = lv.near(p)
			if q.distance_to(p) < 0.8 and reach(q, lv.near(foot)) and hit(q + Vector3(0, 1.6, 0), foot + Vector3(0, 1.6, 0)).is_empty():
				at = q
				break
		if at == Vector3.INF:
			continue
		g.me.global_position = at + Vector3(0, 0.1, 0)
		var d := foot + Vector3(0, 3.0, 0) - at - Vector3(0, 1.6, 0)
		g._yaw = atan2(-d.x, -d.z)
		g._pitch = atan2(d.y, Vector2(d.x, d.z).length())
		for i in t.apes.size():
			t.apes[i]["pos"] = at + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			if t.apes[i]["job"] != "ride":
				t.apes[i]["job"] = "follow"
		await wait(0.6)
		var w: Dictionary = t.look()
		ok("the gorillas are offered %s" % b["house"], w.get("kind", "") == "wall" and (w["ref"] as Dictionary).get("id", "") == b["id"], str(w.get("name", "nothing")))
		t.go_wild(w if not w.is_empty() else {"kind": "soldier", "ref": null, "pos": foot})
		var s := 0.0
		while not b["gone"] and s < 16.0:
			await wait(0.1)
			s += 0.1
		ok("  and push it over", b["gone"], "after %.1f s" % s)
		t.call_back()
		return


## A fence that can go must have a way round it already: else it was the end of the map.
func _fences() -> void:
	var n := 0
	for b in br.list:
		if not b.get("edge", false) or b["gone"]:
			continue
		n += 1
		var box: AABB = b["box"]
		var d := Vector3(1, 0, 0) if box.size.x < box.size.z else Vector3(0, 0, 1)
		var on: Array = []
		for s: float in [-1.0, 1.0]:
			on.append(lv.near((b["foot"] as Vector3) + d * s * (minf(box.size.x, box.size.z) * 0.5 + 0.8)))
		if not reach(on[0], home) or not reach(on[1], home):
			ok("there's a way round the fence at %s" % str(g.plan_of(b["foot"]).snappedf(0.1)), false)
	if n > 0:
		print("     fences looked at: %d" % n)


## Everywhere round it, on the map people walk by: is there a way home?
func _shut_in(b: Dictionary) -> Array:
	var box: AABB = b["box"]
	var foot: Vector3 = b["foot"]
	var far := []
	for x in range(-1, 2):
		for z in range(-1, 2):
			var p := foot + Vector3(x * (box.size.x * 0.5 + 0.8), 0, z * (box.size.z * 0.5 + 0.8))
			p.y = lv.ground_at(p.x, p.z)
			var q: Vector3 = lv.near(p)
			if q.distance_to(p) < 0.6 and not reach(q, home):
				far.append(g.plan_of(q).snappedf(0.1))
	return far


func _picture(b: Dictionary, n: String, _more: float) -> void:
	var foot: Vector3 = b["foot"]
	var high := float(b["high"])
	var dist := 6.0 + high * 1.25
	g.set_process(false)
	if g.view:
		g.view.visible = false
	g.hud.visible = false
	var best := Vector3.ZERO
	if not b.has("eye"):
		for k in 24:
			var d := Vector3(sin(TAU * k / 24.0), 0, cos(TAU * k / 24.0)) * dist
			var p := foot + d
			p.y = lv.ground_at(p.x, p.z) + 1.7
			var h := hit(p, foot + Vector3(0, high * 0.5, 0) + d.normalized() * 2.5)
			var h2 := hit(p, foot + Vector3(0, 1.0, 0) + d.normalized() * 2.5)
			if h.is_empty() and h2.is_empty() and absf(p.y - foot.y - 1.7) < 2.0:
				best = p
				break
		b["eye"] = best if best != Vector3.ZERO else foot + Vector3(dist * 0.7, 3.0, dist * 0.7)
	look_from(b["eye"], foot + Vector3(0, high * 0.42, 0))
	await snap(n)


# ---------------------------------------------------------------- walls
func _walls() -> void:
	var done := {}
	for h in lv._houses:
		for pd: Dictionary in h.panels:
			if pd["broken"] or int(pd["floor"]) != 0 or float(pd["a1"]) - float(pd["a0"]) < 2.2 or lv._earth_behind(h, pd):
				continue
			var kind := "an inner wall"
			var need: float = lv._wall_takes(h, pd)
			if pd["side"] != "":
				kind = {lv.WALL_HP["thin"]: "a wall of boards or tin", lv.WALL_HP["concrete"]: "a concrete wall", lv.WALL_HP["stone"]: "a stone wall"}[need]
			var plain: bool = (pd["op"] as Dictionary).is_empty()
			if done.has(kind) or (pd["side"] != "" and not plain) or float(pd.get("hurt", 0.0)) > 0.0 or lv._earth_behind(h, pd):
				continue
			var f: Dictionary = pd["f"]
			var cc: float = (float(pd["a0"]) + float(pd["a1"])) * 0.5
			var at: Vector3 = h.fp(f, cc, float(pd["h0"]) + 0.15, -0.55)
			if pd["side"] != "" and absf(lv.ground_at(at.x, at.z) - at.y) > 0.5:
				continue
			if not hit(at + Vector3(0, 0.5, 0), at + Vector3(0, 0.5, 0) + (f["N"] as Vector3) * 5.0).is_empty() and pd["side"] != "":
				continue
			var inside: Vector3 = h.fp(f, cc, float(pd["h0"]), float(pd["th"]) + 0.8)            # (no wardrobe right behind it)
			if (lv.near(inside) as Vector3).distance_to(inside) > 0.4 or not hit(h.fp(f, cc, float(pd["h0"]) + 1.0, float(pd["th"]) + 0.7), h.fp(f, cc, float(pd["h0"]) + 1.0, float(pd["th"]) + 0.01)).is_empty():
				continue
			done[kind] = true
			var want: Array = {"an inner wall": [1, 1], "a wall of boards or tin": [1, 1], "a concrete wall": [2, 2], "a stone wall": [3, 3]}[kind]
			var eye := {"foot": h.fp(f, cc, pd["h0"], -0.1), "high": 3.0, "eye": h.fp(f, cc + 1.9, float(pd["h0"]) + 1.7, -4.6)}
			if out != "":
				await _picture(eye, "wall_%s_0" % kind.replace(" ", "_"), 0.0)
			var gun := G.state("sniper")
			var was := float(pd.get("hurt", 0.0))
			for k in 40:
				g.shots._bullet(g.me, gun["g"], at + (f["N"] as Vector3) * 3.0 + Vector3(0, 1, 0), (-(f["N"] as Vector3) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))).normalized(), at, false)
			ok("bullets leave %s alone (%s)" % [kind, h.nm], not pd["broken"] and float(pd.get("hurt", 0.0)) == was)
			var n := 0
			while not pd["broken"] and n < 6:
				n += 1
				g.shots.explode(at, float(G.GRENADE["dmg"]), float(G.GRENADE["blast"]), g.me, 1)
				await wait(1.6 if out != "" else 0.2)
				if out != "":
					await _picture(eye, "wall_%s_%d" % [kind.replace(" ", "_"), n], 0.0)
				if not pd["broken"]:
					ok("  it's cracked after %d" % n, int(pd.get("cracks", 0)) >= (1 if n == 1 else 2) or kind == "a stone wall", "stage %d" % int(pd.get("cracks", 0)))
			ok("%s: grenades open it" % kind, n >= int(want[0]) and n <= int(want[1]), "%d of them" % n)
			await wait(0.3)
			var way := hit(h.fp(f, cc, float(pd["h0"]) + 1.0, -0.5), h.fp(f, cc, float(pd["h0"]) + 1.0, float(pd["th"]) + 0.1))
			ok("  you can go through", way.is_empty(), "" if way.is_empty() else "%s %s %s" % [str(way["collider"].name), str(way["position"]), str(at)])
	# one rocket on a stone wall
	for h in lv._houses:
		for pd: Dictionary in h.panels:
			if pd["broken"] or pd["side"] == "" or lv._wall_takes(h, pd) != lv.WALL_HP["stone"] or int(pd["floor"]) != 0 or float(pd.get("hurt", 0.0)) > 0.0 or lv._earth_behind(h, pd):
				continue
			var f: Dictionary = pd["f"]
			lv.blast(h.fp(f, (float(pd["a0"]) + float(pd["a1"])) * 0.5, float(pd["h0"]) + 1.2, -0.15), 5.5 * 0.62, 260.0)
			ok("one rocket opens a stone wall", pd["broken"])
			return
