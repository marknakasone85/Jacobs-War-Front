extends Node
## X: your squad is two pairs, and you send them where you want them. Look at a spot (the ground, a door, a window, a roof),
## then 1 = Alpha (machine gun and sniper: they keep the enemy's heads down), 2 = Bravo (engineer and medic: they move up),
## 3 = everybody, 4 = back to me. With the big map open the mouse moves a pointer on the map instead.
##
## They take real places there: the windows of that floor, or cover facing the enemy. They tell you when they're set.

const TEAMS := {"alpha": ["heavy", "sniper"], "bravo": ["engineer", "medic", "rifleman"]}          # (a rifleman who isn't you: only with friends)
const NAMES := {"alpha": "Alpha", "bravo": "Bravo"}
const CHOICES := [["alpha", "Alpha: gunner + sniper", "cover us"], ["bravo", "Bravo: engineer + medic", "move up"], ["all", "Everybody", ""], ["back", "Back to me", ""]]
const FAR := 95.0
const GIVE_UP := 50.0

var game: Node
var on := false
var spot := {}                       # where you're pointing: {pos, look, post, name}; empty = nowhere good
var active := {}                     # team -> {pos, t, set, name}

var _t := 0.0
var _auto_t := 20.0
var _ray := PhysicsRayQueryParameters3D.new()


func setup(g: Node) -> void:
	game = g


func toggle() -> void:
	on = not on
	spot = {}
	_t = 0.0
	if on:
		game.hud._answers = false
		game.hud.map.cursor = game.hud.map.plan(game.me.global_position)


func close() -> void:
	on = false
	spot = {}


func members(team: String) -> Array:
	var kits: Array = TEAMS["alpha"] + TEAMS["bravo"] if team == "all" else TEAMS[team]
	return game.squad().filter(func(s): return s.active() and (s.brain or s.copy and not s.is_player) and s.kit_id in kits)


static func team_of(kit: String) -> String:
	return "alpha" if kit in TEAMS["alpha"] else "bravo"


func choose(i: int) -> void:
	var what: String = CHOICES[i][0]
	if game.wire and not game.wire.host:          # a friend: the host sends them
		if what == "back" or not spot.is_empty():
			game.wire.ask("order", [what, spot.get("pos", Vector3.ZERO), spot.get("look", Vector3.ZERO), game.level.posts.find(spot.get("post", {}))])
			close()
		return
	if what == "back":
		recall("all", true)
		close()
	elif send(what):
		close()


## Everybody forgets their orders (or one pair does).
func recall(team: String, talk := false) -> void:
	for t in TEAMS:
		if team == t or team == "all":
			active.erase(t)
	for s in game.squad():
		if s.brain and (team == "all" or team_of(s.kit_id) == team):
			s.brain.recall()
	if talk:
		var who := members(team)
		if not who.is_empty():
			game.calls.say(who[0].call_sign, "Coming back to you, %s." % game.me.call_sign, 3, "", 0.0)


# ---------------------------------------------------------------- pointing
func _physics_process(dt: float) -> void:
	if game.me == null:
		return
	if on:
		if not game.me.active() or game.mission.done:
			close()
		else:
			_t -= dt
			if _t <= 0.0:
				_t = 0.08
				spot = _on_map() if game.hud.map.big else _in_view()
	if game.wire and not game.wire.host:
		return
	_watch(dt)
	if game.auto and Settings.has_arg("line-orders") and game.playing:      # tests: the test player keeps sending them about
		_auto_t -= dt
		if _auto_t <= 0.0:
			_auto_t = 14.0
			_auto()


func _auto() -> void:
	if not game.me.active() or randf() < 0.25:
		recall("all")
		return
	var near: Array = game.level.posts.filter(func(q): return (q["pos"] as Vector3).distance_to(game.me.global_position) < 30.0)
	if randf() < 0.5 and not near.is_empty():
		var q: Dictionary = near[randi() % near.size()]
		spot = {"pos": q["pos"], "look": q["look"], "post": q, "name": game.calls.where(q["pos"])}
	else:
		spot = _stand(game.me.global_position + Vector3(randf_range(-16, 16), 0, randf_range(-16, 16)), 4.0)
	var t: String = ["alpha", "bravo", "all"][randi() % 3]
	var good := send(t)
	print("ORDER %s to %s: %s" % [t, spot.get("name", "nowhere"), "sent" if good else "no"])


func _on_map() -> Dictionary:
	var c: Vector2 = game.hud.map.cursor
	var p: Vector3 = game.mission.at(c.x, c.y)
	p.y = game.level.ground_at(p.x, p.z)
	return _stand(p, 3.5)


func _in_view() -> Dictionary:
	var cam: Camera3D = game.cam
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_basis.z
	_ray.from = from
	_ray.to = from + dir * FAR
	_ray.collision_mask = 1 | 64
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(_ray)
	var reach := FAR if hit.is_empty() else from.distance_to(hit["position"])
	# a window, a door or the edge of a roof: whichever is closest to the middle of the screen
	var best := {}
	var bd := 1.0
	for q in game.level.posts:
		var w: Vector3 = (q["pos"] as Vector3) + (q["look"] as Vector3) * 0.5 + Vector3(0, 0.7 if q["kind"] == "roof" else 1.35, 0)
		var to := w - from
		var along := to.dot(dir)
		if along < 4.0 or along > reach + 2.2 or along < reach - 3.0 and not hit.is_empty():
			continue
		var off := (to - dir * along).length()
		if off < bd and (q["look"] as Vector3).dot(to) < 0.0:
			bd = off
			best = q
	if not best.is_empty():
		return {"pos": best["pos"], "look": best["look"], "post": best, "name": game.calls.where(best["pos"])}
	if hit.is_empty():
		return {}
	var p: Vector3 = hit["position"]
	if (hit["normal"] as Vector3).y < 0.6:           # a wall: the ground in front of it
		_ray.from = p + (hit["normal"] as Vector3) * 0.7
		_ray.to = _ray.from - Vector3(0, 14.0, 0)
		_ray.collision_mask = 1
		var g: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(_ray)
		if g.is_empty():
			return {}
		p = g["position"]
	return _stand(p, 2.0)


func _stand(p: Vector3, reach: float) -> Dictionary:
	var n: Vector3 = game.level.near(p) if game.level.has_method("near") else p
	if n.distance_to(p) > reach:
		return {}
	return {"pos": n, "look": Vector3.ZERO, "post": {}, "name": game.calls.where(n)}


# ---------------------------------------------------------------- sending
func send(team: String) -> bool:
	if spot.is_empty():
		return false
	var who := members(team)
	if who.is_empty():
		game.hud.note("Nobody can go")
		return false
	if game.level.path(who[0].global_position, spot["pos"]).is_empty():
		game.calls.say(who[0].call_sign, "We can't get there. Pick another spot.", 3, "", 0.0)
		return false
	recall(team)
	var places := _places(who.size())
	var i := 0
	for s in who:
		var q: Dictionary = places[mini(i, places.size() - 1)]
		s.brain.send(q["pos"], q["look"], q.get("cover", {}))
		i += 1
	var place := str(spot["name"])
	for t in TEAMS:
		if team == t or team == "all" and not members(t).is_empty():
			active[t] = {"pos": spot["pos"], "t": 0.0, "set": false, "name": place, "with": team == "all"}
	var n: String = "Everybody" if team == "all" else str(NAMES[team])
	game.calls.say(who[0].call_sign, ("%s moving: %s." % [n, place]) if place != "" else "%s moving." % n, 3, "", 0.0)
	return true


## Where the enemy probably is, seen from there.
func _danger(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for id in game.hud.map.seen:
		var q: Vector3 = game.hud.map.seen[id]["pos"]
		if q.distance_to(p) < 70.0 and (best == Vector3.INF or q.distance_to(p) < best.distance_to(p)):
			best = q
	if best == Vector3.INF:
		best = game.mission.aim
	if best == Vector3.INF or Vector2(best.x - p.x, best.z - p.z).length() < 6.0:
		best = p + (p - game.me.global_position)
	var d := best - p
	d.y = 0.0
	return d.normalized() if d.length() > 0.5 else Vector3.FORWARD


## A place for each of them: windows of the same floor, or cover that faces the danger, or simply side by side.
func _places(n: int) -> Array:
	var c: Vector3 = spot["pos"]
	var out := []
	var post: Dictionary = spot["post"]
	if not post.is_empty():
		var same: Array = game.level.posts.filter(func(q): return q["place"] == post["place"] and int(q["floor"]) == int(post["floor"]) and (q["pos"] as Vector3).distance_to(c) < 12.0)
		same.sort_custom(func(a, b): return _rank(a, post) < _rank(b, post))
		for q in same:
			if out.size() < n and not _near_one(out, q["pos"], 1.2):
				out.append({"pos": q["pos"], "look": q["look"]})
	else:
		var dir := _danger(c)
		var list := []
		var cell: Vector2i = game._cell(c)
		for x in range(cell.x - 1, cell.x + 2):
			for z in range(cell.y - 1, cell.y + 2):
				for k in game._covers.get(Vector2i(x, z), []):
					var p: Vector3 = k["pos"]
					var d := p.distance_to(c)
					if d < 6.5 and absf(p.y - c.y) < 1.5 and dir.dot(k["normal"]) > 0.5 and not game._taken.has(p):
						list.append([d + (2.5 if bool(k["high"]) else 0.0), k])
		list.sort_custom(func(a, b): return a[0] < b[0])
		for l in list:
			var p: Vector3 = l[1]["pos"]
			if out.size() < n and not _near_one(out, p, 1.3):
				out.append({"pos": p, "look": dir, "cover": l[1]})
		var side := Vector3(-dir.z, 0, dir.x)
		for off in [0.0, 1.6, -1.6, 3.2, -3.2]:
			if out.size() >= n:
				break
			var q: Vector3 = game.level.near(c + side * off) if game.level.has_method("near") else c + side * off
			if q.distance_to(c) < 4.5 and not _near_one(out, q, 1.0):
				out.append({"pos": q, "look": dir})
	if out.is_empty():
		out.append({"pos": c, "look": spot["look"]})
	return out


static func _rank(q: Dictionary, post: Dictionary) -> float:
	return (q["pos"] as Vector3).distance_to(post["pos"]) + (0.0 if (q["look"] as Vector3).dot(post["look"]) > 0.7 else 6.0)


static func _near_one(out: Array, p: Vector3, r: float) -> bool:
	return out.any(func(o): return (o["pos"] as Vector3).distance_to(p) < r)


# ---------------------------------------------------------------- are they there yet?
func _watch(dt: float) -> void:
	for t in active.keys():
		var a: Dictionary = active[t]
		var who := members(t)
		if game.squad().filter(func(s): return team_of(s.kit_id) == t and s.brain and s.brain.order != Vector3.INF).is_empty():
			active.erase(t)
			continue
		if a["set"] or who.is_empty():
			continue
		a["t"] = float(a["t"]) + dt
		var there := who.filter(func(s): return s.global_position.distance_to(s.brain.order) < 1.6).size()
		if there == who.size():
			a["set"] = true
			if Settings.has_arg("line-orders"):
				print("ORDER %s set after %.0f s" % [t, a["t"]])
			var n: String = NAMES[t]
			var place := str(a["name"])
			var text: String = ["%s's in position%s." % [n, ", " + place if place != "" else ""], "%s's set%s. Go when you're ready!" % [n, ", " + place if place != "" else ""]][randi() % 2]
			game.calls.say(who[0].call_sign, text, 3, "", 0.0, a["pos"])
		elif float(a["t"]) > GIVE_UP and there == 0:
			if Settings.has_arg("line-orders"):
				print("ORDER %s gave up" % t)
			game.calls.say(who[0].call_sign, "%s can't get through. Coming back to you." % NAMES[t], 3, "", 0.0)
			recall(t)
