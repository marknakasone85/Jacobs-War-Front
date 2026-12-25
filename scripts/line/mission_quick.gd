extends "res://scripts/line/mission_base.gd"
## QUICK BATTLE and CAPTURE THE FLAG on the campaign's own maps (the owner, 2026-12-25: "the same maps, but doing campaigns against
## like a force, a quick campaign from like Goat Wars... and capture the flag, like different areas of the map against bots").
## No story: a map, an army, and your fire team. It finds the two bases and the flags by itself, on any map with a walking map:
## places in the open, on the ground, with a way to them, near houses, and far enough from each other.
##   Profile.data["line_mode"] = "force" | "flags"      Profile.data["line_army"] = a key of ARMIES      (tests: --line-mode= --army=)
## force: beat the whole army. flags: stand on a flag to take it; whoever holds more wears the other side down.
## `quick` tells the display and the end screen that this is no campaign level: no medals, nothing unlocked, only coins.

const ARMIES := {
	"rifles": {"name": "The Rifles", "about": "Ordinary soldiers. A good place to start.", "kits": ["e_rifle", "e_rifle", "e_storm", "e_rifle"], "many": 1.0},
	"storm": {"name": "The Storm", "about": "They run at you. Fast.", "kits": ["e_storm", "e_storm", "e_rifle", "e_storm", "e_rocket"], "many": 1.1},
	"iron": {"name": "The Iron Guard", "about": "Steel plates, slow, stubborn. Aim for the helmet.", "kits": ["e_armor", "e_rifle", "e_armor", "e_mg"], "many": 0.8},
	"all": {"name": "Everything", "about": "All of them, with machine guns, snipers, rockets and drones.", "kits": ["e_rifle", "e_storm", "e_mg", "e_armor", "e_sniper", "e_rocket", "e_storm"], "many": 1.25}}
const HOW_MANY := {"easy": 45, "normal": 70, "hard": 95}
const AT_ONCE := {"easy": 8, "normal": 11, "hard": 16}
const LETTERS := ["A", "B", "C", "D", "E"]
const REACH := 9.0                 # this close to a flag counts
const POINTS := 100.0              # what you start with when there are flags
const RED := Color(0.86, 0.20, 0.16)
const BLUE := Color(0.20, 0.46, 0.92)

var quick := true
var won := false
var fight := "force"
var army := {}
var reserve := 0                   # of them still to come
var at_first := 1                  # how many there were at the start
var points := POINTS
var flags: Array = []              # {pos, name, own (-1 theirs, 0 nobody's, 1 ours), k (-1..1), cloth, mat}
var _ours := Vector3.ZERO
var _theirs := Vector3.ZERO
var _cands: Array = []             # every good place in the open: {pos, far (from our base), near (houses round it)}
var _send_t := 3.0
var _tick := 0.0
var _lead_t := 0.0
var _drone_t := 40.0
var _said_half := false


## (With friends the host has picked it: Net.battle_cfg.)
static func mode() -> String:
	if is_instance_valid(Net.wire):
		return str(Net.battle_cfg.get("fight", "story"))
	return Settings.arg("line-mode", str(Profile.data.get("line_mode", "story")))


func _set_up() -> void:
	fight = "flags" if mode() == "flags" else "force"
	army = ARMIES.get(str(Net.battle_cfg.get("army", "rifles")) if game.wire else Settings.arg("army", str(Profile.data.get("line_army", "rifles"))), ARMIES["rifles"])
	reserve = int(float(HOW_MANY[game.difficulty]) * float(army["many"]))
	at_first = reserve
	_find()
	_check = _ours
	if game.wire:                              # the same luck on every computer
		seed(int(Net.battle_cfg.get("epoch", 0)) * 977 + int(info.get("n", 1)))
	for d in _some_places(5, 22.0):
		game.shots.add_drum(d)
	if game.wire:
		randomize()
	for c in [_ours] + ([] if flags.is_empty() else flags.map(func(f): return f["pos"])):
		_ammo_box(_by(c, Vector3(2.6, 0, 1.8)))


## Somewhere in the middle of it all, not on a flag.
func shared() -> Array:
	return ["reserve", "points", "won", "state"]


var state: Array = []              # with friends: whose every flag is, and how much of it [own, k]


## A friend's computer: the flags as the host sees them, and how far you are with the one you stand on.
func _follow(dt: float) -> void:
	super(dt)
	progress = -1.0
	for i in mini(flags.size(), state.size()):
		if not state[i] is Array or state[i].size() != 2:
			continue
		var f: Dictionary = flags[i]
		f["k"] = clampf(float(state[i][1]), -1.0, 1.0)
		if int(f["own"]) != int(state[i][0]):
			f["own"] = clampi(int(state[i][0]), -1, 1)
			_paint_flag(f)
		_lift(f)
		_standing_on(i)


func _some_places(n: int, away: float) -> Array:
	var out: Array = []
	var list := _cands.filter(func(c): return flags.all(func(f): return (f["pos"] as Vector3).distance_to(c["pos"]) > 10.0) and _ours.distance_to(c["pos"]) > away)
	list.shuffle()
	for c in list:
		if out.size() < n and out.all(func(p): return p.distance_to(c["pos"]) > away):
			out.append(c["pos"])
	return out


# ---------------------------------------------------------------- where
func _open(p: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var from := p + Vector3(0, 0.7, 0)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 26, 0), 1)).is_empty():
		return false
	var room := 0
	for k in 8:
		var d := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
		room += 1 if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 4.5, 1 | 256)).is_empty() else 0
	return room >= 6


func _way_long(a: Vector3, b: Vector3) -> float:
	var w: PackedVector3Array = level.path(a, b)
	if w.is_empty() or Vector2(w[-1].x - b.x, w[-1].z - b.z).length() > 2.5 or absf(w[-1].y - b.y) > 2.0:
		return -1.0
	var l := 0.0
	for i in range(1, w.size()):
		l += w[i].distance_to(w[i - 1])
	return l


func _find() -> void:
	var s: Array = plan.get("size", [260, 232])
	var houses: Array = level.places.map(func(p): return (p["box"] as AABB).get_center())
	var spots_: Array = []
	var x := 12.0
	while x < float(s[0]) - 10.0:
		var y := 12.0
		while y < float(s[1]) - 10.0:
			var g := at(x, y)
			var q: Vector3 = level.near(g)
			if Vector2(q.x - g.x, q.z - g.z).length() < 4.0 and absf(q.y - level.ground_at(q.x, q.z)) < 0.7 and _open(q):
				var near := 0
				for h in houses:
					near += 1 if Vector2(h.x - q.x, h.z - q.z).length() < 32.0 else 0
				spots_.append({"pos": q, "near": near})
			y += 11.0
		x += 11.0
	# the biggest part of the map you can walk about in (gates and water cut some of it off)
	var best: Array = []
	var tried := 0
	for seed_ in spots_:
		if best.any(func(c): return c["pos"] == seed_["pos"]) or tried >= 6:
			continue
		tried += 1
		var here: Array = []
		for c in spots_:
			var l := 0.0 if c == seed_ else _way_long(seed_["pos"], c["pos"])
			if l >= 0.0:
				here.append(c)
		if here.size() > best.size():
			best = here
		if best.size() > spots_.size() * 0.5:
			break
	_cands = best
	if _cands.is_empty():
		_cands = [{"pos": _by(at(float(s[0]) * 0.5, float(s[1]) * 0.5)), "near": 0}]
	# the middle of the fight is where the houses are; the bases stand on both sides of it, about 85 m away
	var mid := Vector3.ZERO
	var sum := 0.0
	for c in _cands:
		var w := 1.0 + float(c["near"])
		mid += (c["pos"] as Vector3) * w
		sum += w
	mid /= sum
	var pair := [_cands[0], _cands[-1]]
	var top := -1e9
	for i in _cands.size():
		for j in range(i + 1, _cands.size()):
			var a: Vector3 = _cands[i]["pos"]
			var b: Vector3 = _cands[j]["pos"]
			var d := a.distance_to(b)
			var score := -absf(d - 165.0) - ((a + b) * 0.5).distance_to(mid) * 1.3
			if score > top:
				top = score
				pair = [_cands[i], _cands[j]]
	var st: Array = plan.get("steps", [])          # you come from where the campaign comes from
	var home: Vector3 = _pt(st[0]["at"]) if not st.is_empty() and st[0].get("at") is Array else pair[0]["pos"]
	if (pair[1]["pos"] as Vector3).distance_to(home) < (pair[0]["pos"] as Vector3).distance_to(home):
		pair.reverse()
	_ours = pair[0]["pos"]
	_theirs = pair[1]["pos"]
	if fight == "flags":
		_plant()


func _plant() -> void:
	var gap := _ours.distance_to(_theirs)
	var n := 5 if gap > 130.0 and _cands.size() > 40 else 3
	var took: Array = []
	for i in n:
		var best := {}
		var top := -1e9
		for c in _cands:
			var p: Vector3 = c["pos"]
			var a := p.distance_to(_ours)
			var b := p.distance_to(_theirs)
			if a < 26.0 or b < 30.0 or a + b > gap * 1.75:
				continue
			var room := minf(a, b)
			for t in took:
				room = minf(room, p.distance_to(t["pos"]))
			var score := minf(room, 60.0) + minf(float(c["near"]), 4.0) * 5.0 - (absf(a - b) * 0.5 if i == 0 else 0.0)
			if room > 24.0 and score > top:
				top = score
				best = c
		if best.is_empty():
			break
		took.append(best)
	took.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(_ours) < (b["pos"] as Vector3).distance_to(_ours))
	for i in took.size():
		_flag(took[i]["pos"], i)


## A mast with a flag: grey for nobody, ours blue, theirs red. It goes down and up again as it changes hands.
func _flag(p: Vector3, i: int) -> void:
	var n := Node3D.new()
	game.add_child(n)
	n.global_position = p
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.73, 0.75)
	steel.metallic = 0.5
	steel.roughness = 0.4
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.06
	pole.height = 6.4
	n.add_child(_part(pole, steel, Vector3(0, 3.2, 0), Vector3.ZERO))
	var foot := CylinderMesh.new()
	foot.top_radius = 0.30
	foot.bottom_radius = 0.42
	foot.height = 0.22
	n.add_child(_part(foot, steel, Vector3(0, 0.11, 0), Vector3.ZERO))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.75, 0.72)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	var cloth := MeshInstance3D.new()
	cloth.mesh = _wave_mesh()
	cloth.material_override = mat
	cloth.position = Vector3(0.05, 5.6, 0)
	n.add_child(cloth)
	var ring := TorusMesh.new()              # how close is close enough
	ring.inner_radius = REACH - 0.10
	ring.outer_radius = REACH + 0.02
	ring.rings = 64
	ring.ring_segments = 4
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.8, 0.8, 0.75, 0.55)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var r := _part(ring, glow, Vector3(0, 0.06, 0), Vector3.ZERO)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(r)
	var where: String = level.place_name(p)
	if where in ["", "outside"]:
		where = game.calls.where(p)
	flags.append({"pos": p, "name": where, "own": 0, "k": 0.0, "cloth": cloth, "mat": mat, "ring": glow})


static func _wave_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := i / 10.0
		var b := (i + 1) / 10.0
		var za := sin(a * 7.0) * 0.16 * a
		var zb := sin(b * 7.0) * 0.16 * b
		for v in [Vector3(a * 1.9, 0.6, za), Vector3(b * 1.9, 0.6, zb), Vector3(b * 1.9, -0.6, zb), Vector3(a * 1.9, 0.6, za), Vector3(b * 1.9, -0.6, zb), Vector3(a * 1.9, -0.6, za)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- it begins
func _ride() -> void:
	var look := _theirs - _ours
	put_us(_ours, atan2(-look.x, -look.z))
	_begin.call_deferred(1)


func _step(_n: int) -> void:
	title = "Capture the flags" if fight == "flags" else "Beat %s" % army["name"]
	hint = "Stand on a flag to take it. Hold more of them than they do." if fight == "flags" else str(army["about"])
	say("hq", "All call signs, Home Plate. %s." % ("%d flags out there, and they want all of them" % flags.size() if fight == "flags" else "%s is on the move. Stop them, all of them" % army["name"]), "go")
	say("heavy", "No speeches today? I like it.", "go2")
	if fight == "force":                       # some of them are waiting in the houses between you
		var mid := (_ours + _theirs) * 0.5
		var near: Array = level.places.duplicate()
		near.sort_custom(func(a, b): return (a["box"] as AABB).get_center().distance_to(mid) < (b["box"] as AABB).get_center().distance_to(mid))
		var before: int = game.foes().size()
		for pl in near.slice(0, 4):
			_posts(str(pl["name"]), 2, _ours, army["kits"])
		reserve = maxi(10, reserve - (game.foes().size() - before))
	else:
		_group(5, _nearest_flag(_theirs, -1))
		_group(4, _nearest_flag(_theirs, -1, 1))
	_paint_tasks()


func _nearest_flag(p: Vector3, not_of: int, skip_ := 0) -> Vector3:
	var list := flags.filter(func(f): return int(f["own"]) != not_of)
	if list.is_empty():
		list = flags
	if list.is_empty():
		return game.me.global_position
	list.sort_custom(func(a, b): return (a["pos"] as Vector3).distance_to(p) < (b["pos"] as Vector3).distance_to(p))
	return list[mini(skip_, list.size() - 1)]["pos"]


## Where the next ones come from: as near to their base as it goes, but never where you'd see them appear.
func _gate() -> Vector3:
	var me: Vector3 = game.me.global_position
	var best := _theirs
	var top := 1e9
	for c in _cands:
		var p: Vector3 = c["pos"]
		var d := p.distance_to(me)
		for u in game.people():                # with friends: in nobody's back yard
			d = minf(d, p.distance_to(u.global_position))
		if d < 55.0 or d < 95.0 and game.cam.is_position_in_frustum(p + Vector3(0, 1, 0)) and _sees(p):
			continue
		var s := p.distance_to(_theirs) + maxf(0.0, d - 130.0) * 0.6
		if s < top:
			top = s
			best = p
	return best


func _sees(p: Vector3) -> bool:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(game.cam.global_position, p + Vector3(0, 1.4, 0), 1)).is_empty()


func _group(n: int, to: Vector3) -> void:
	n = mini(n, reserve)
	if n <= 0:
		return
	reserve -= n
	var from := _gate()
	for i in n:
		_one(str((army["kits"] as Array)[randi() % (army["kits"] as Array).size()]), from, to)


# ---------------------------------------------------------------- while it goes on
func _run(dt: float, me: Vector3) -> void:
	_mine = _mine.filter(func(u): return is_instance_valid(u) and u.alive and not u.is_queued_for_deletion())
	var alive := _mine.size()
	_send_t -= dt
	if _send_t <= 0.0:
		_send_t = 2.0
		if reserve > 0 and alive < int(AT_ONCE[game.difficulty]):
			var n := clampi(int(AT_ONCE[game.difficulty]) - alive, 2, 5)
			if n >= 4 or alive <= 4:
				_send_t = {"easy": 9.0, "normal": 6.0, "hard": 4.0}[game.difficulty]
				var to := me
				if fight == "flags":
					var ours := flags.filter(func(f): return int(f["own"]) >= 0)
					to = (ours[randi() % ours.size()]["pos"] if randf() < 0.75 else _nearest_flag(me, -1)) if not ours.is_empty() else me
				_group(n, to)
	if str(army["name"]) == "Everything":
		_drone_t -= dt
		if _drone_t <= 0.0 and reserve > 6:
			_drone_t = 55.0
			add_drone(["scout", "gun", "bomb"][randi() % 3], _theirs + Vector3(0, 22, 0))
	_flush(dt, reserve + alive)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		if fight == "flags":
			_flags(0.25)
		_paint_tasks()
	var left := reserve + alive
	if not _said_half and left < int(HOW_MANY[game.difficulty]) / 2:
		_said_half = true
		say("sniper", "Half of them. They're starting to look at each other.", "half")
	if left <= 0:
		won = true
		_finish()
	elif fight == "flags" and points <= 0.0:
		won = false
		_finish()


func _flags(dt: float) -> void:
	var held := [0, 0]
	for i in flags.size():
		var f: Dictionary = flags[i]
		var p: Vector3 = f["pos"]
		var b := 0
		var r := 0
		for u in [game.me] + game.squad():
			b += 1 if u.active() and _on(u, p) else 0
		for u in _mine:
			r += 1 if u.brain and _on(u, p) else 0
		var push := clampf(float(mini(b, 3) - mini(r, 3)), -3.0, 3.0)
		if b > 0 and r > 0 and b == r:
			push = 0.0
		f["k"] = clampf(float(f["k"]) + push * dt / 9.0, -1.0, 1.0)
		var was := int(f["own"])
		if was == 0 and absf(f["k"]) >= 1.0:
			_owner(i, int(signf(f["k"])))
		elif was != 0 and float(f["k"]) * was <= 0.0:
			_owner(i, 0)
		held[0] += 1 if int(f["own"]) == 1 else 0
		held[1] += 1 if int(f["own"]) == -1 else 0
		_lift(f)
	if game.wire:
		state = flags.map(func(f): return [f["own"], snappedf(f["k"], 0.01)])
	var lead: int = held[0] - held[1]
	if lead != 0:
		_lead_t += dt * absi(lead)
		if _lead_t >= (5.0 if lead > 0 else 2.4):
			_lead_t = 0.0
			if lead > 0:
				reserve = maxi(0, reserve - 1)
			else:
				points = maxf(0.0, points - 1.0)
	# the one you're standing on
	progress = -1.0
	for i in flags.size():
		_standing_on(i)


func _lift(f: Dictionary) -> void:
	(f["cloth"] as Node3D).position.y = lerpf(1.6, 5.6, absf(float(f["k"])) if int(f["own"]) != 0 or absf(float(f["k"])) > 0.02 else 1.0)


func _standing_on(i: int) -> void:
	if _on(game.me, flags[i]["pos"]):
		var k := float(flags[i]["k"])
		progress = absf(k)
		progress_text = "%s is ours" % LETTERS[i] if int(flags[i]["own"]) == 1 and k >= 1.0 else ("Taking %s" % LETTERS[i] if int(flags[i]["own"]) >= 0 else "Pulling down their flag at %s" % LETTERS[i])


func _on(u: Node, p: Vector3) -> bool:
	return Vector2(u.global_position.x - p.x, u.global_position.z - p.z).length() < REACH and absf(u.global_position.y - p.y) < 4.0


func _paint_flag(f: Dictionary) -> void:
	var who := int(f["own"])
	(f["mat"] as StandardMaterial3D).albedo_color = BLUE if who == 1 else (RED if who == -1 else Color(0.75, 0.75, 0.72))
	(f["ring"] as StandardMaterial3D).albedo_color = Color(BLUE if who == 1 else (RED if who == -1 else Color(0.8, 0.8, 0.75)), 0.6)


func _owner(i: int, who: int) -> void:
	var f: Dictionary = flags[i]
	var was := int(f["own"])
	f["own"] = who
	_paint_flag(f)
	var where := "%s, %s" % [LETTERS[i], f["name"]] if str(f["name"]) != "" else str(LETTERS[i])
	if who == 1:
		_check = _by(f["pos"], Vector3(2, 0, 2))
		game.hud.banner("%s is ours!" % LETTERS[i], str(f["name"]))
		game.calls.say(_who(["heavy", "medic", "engineer", "sniper"][randi() % 4]), ["Flag %s is ours!" % where, "We've got %s!" % where, "%s is blue again." % where][randi() % 3], 4, "", 0.0)
	elif who == -1:
		game.calls.say(HQ, ["They've taken %s." % where, "We lost %s. Get it back when you can." % where][randi() % 2], 4, "", 0.0)
	elif was == 1:
		game.calls.say(_who("sniper"), "They're pulling our flag down at %s!" % where, 4, "", 0.0, f["pos"])


func _paint_tasks() -> void:
	var left := reserve + _mine.size()
	counter = "%d of them left" % left
	if fight != "flags":
		aim = _nearest_foe(_theirs) if left <= 6 or _mine.any(func(u): return u.global_position.distance_to(game.me.global_position) < 40.0) else _theirs + Vector3(0, 1.5, 0)
		aim_name = "" if left <= 6 else "Their side"
		return
	counter = ""                               # (the row of letters at the top of the screen says it all: hud._paint_flags)
	aim = Vector3.INF


## Everybody down costs something here.
func give_up(all := false) -> void:
	if game.me.downed:
		points = maxf(0.0, points - 8.0)
	super.give_up(all)


func goodbye() -> String:
	return ""


## No medals and nothing unlocked: coins, and what you did.
func _finish() -> void:
	if done:
		return
	if game.wire:                              # (who has won comes first)
		game.wire.tell_news()
		game.wire.finish()
	done = true
	game.playing = false
	title = ""
	hint = ""
	counter = ""
	tasks = []
	progress = -1.0
	aim = Vector3.INF
	print("QUICK %s %s t=%.0f %s" % [fight, "WON" if won else "LOST", game.clock, str(game.stats)])
	print("MISSION DONE t=%.0f %s" % [game.clock, str(game.stats)])
	Sfx.music_sting("victory" if won else "defeat")
	info["end"] = ("THE FLAGS ARE OURS" if fight == "flags" else "%s IS BEATEN" % str(army["name"]).to_upper()) if won else "THEY HELD THE FLAGS"
	info["story"] = "%s, %s." % [info["name"], str(game.difficulty)] if won else "That happens to everybody. Try to hold more flags than they do:\nsend your fire team to one with X while you take the next."
	coins = Gear.reward_quick(game.stats, game.difficulty, won)
	if Profile.has_method("save"):
		Profile.save()
	game.hud.show_end()
	if game.auto and Settings.has_arg("probe"):
		await get_tree().create_timer(2.0).timeout
		Settings.quit_game()


func _auto() -> Vector3:
	aim = _nearest_flag(game.me.global_position, 1) if fight == "flags" else aim
	if fight == "flags":
		var here := flags.filter(func(f): return _on(game.me, f["pos"]) and (int(f["own"]) != 1 or absf(float(f["k"])) < 1.0))
		return here[0]["pos"] if not here.is_empty() else _by(aim)
	return _by(_nearest_foe(_theirs))
