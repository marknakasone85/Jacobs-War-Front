extends Node3D
## What explosions and big animals bring down: guard towers, tree houses, water tanks, tents, stalls, fences, crates.
## Bullets only leave holes in them. Every place has one of these (level.breakables, made by place_base.gd).
##
## How something gets on the list:
##   a house of the plan      its script has   func breaks() -> Dictionary: return {"kind": "tower"}      (all watchtowers do)
##   a thing of the props     by its name in the plan's "things": THINGS says how. Or in the code that draws it:
##                                var k := mark()
##                                ... draw it with geo() and sol ...
##                                breakable(k, "steel_tower", {"legs": 8.4})
##   a node of its own        level.breakables.add({"kind": "tower", "nodes": [node], "bodies": [body], "geos": [geo arrays], "box": AABB})
## More keys (they can all be left out): name, make, takes, fall, legs (how high its floor is), box.
##
##   blast(p, radius, power)      place_base.gd blast() passes every explosion on. `takes` is the damage that brings it down: it adds
##                                up, a grenade is 190 where it goes off, a 40 mm shell 165, a rocket 260, a bomb pack 600
##   smash(id, by, dir)           an animal does it            offers(eye)      what it could have a go at (troop.gd)
##   trample(p, r, by)            something huge walks through
##   signal fell(b), landed(b)    b: the dictionary (kind, name, foot, high)
##
## When it goes: its shapes are gone at once (nobody gets stuck in it), so are its posts and its covers, the walking map follows; the
## pieces fall as real things for a few seconds and then lie there as one still picture without bodies. Whoever of theirs is on it is
## out; ours get thrown clear.

signal fell(b: Dictionary)
signal landed(b: Dictionary)

const Kit := preload("res://scripts/line/town_kit.gd")
const Crew := preload("res://scripts/crew.gd")

## what to call it, what it's made of, how much it takes, how it falls: topple (legs buckle, it tips over), burst (flies apart), drop (straight
## down, in pieces), slump (cloth)
const KINDS := {
	"tower": ["the guard tower", "wood", 225.0, "topple"],
	"steel_tower": ["the steel tower", "metal", 420.0, "topple"],
	"treehouse": ["the tree house", "wood", 225.0, "topple"],
	"water_tank": ["the water tank", "wood", 200.0, "topple"],
	"mast": ["the lamp mast", "metal", 210.0, "topple"],
	"pole": ["the pole", "metal", 110.0, "topple"],
	"tent": ["the tent", "cloth", 100.0, "slump"],
	"porch": ["the porch roof", "wood", 215.0, "drop"],
	"kiosk": ["the kiosk", "wood", 230.0, "burst"],
	"shed": ["the shed", "wood", 170.0, "burst"],
	"stall": ["the stall", "wood", 95.0, "burst"],
	"table": ["the table", "wood", 60.0, "burst"],
	"bench": ["the bench", "wood", 70.0, "burst"],
	"cart": ["the cart", "wood", 120.0, "burst"],
	"crates": ["the crates", "wood", 125.0, "burst"],
	"crates_big": ["the crates", "wood", 165.0, "burst"],
	"barrels": ["the barrels", "wood", 115.0, "burst"],
	"barricade": ["the barricade", "wood", 185.0, "burst"],
	"wood": ["the firewood", "wood", 130.0, "burst"],
	"fence": ["the fence", "wood", 60.0, "burst"],
	"boat": ["the old boat", "wood", 185.0, "burst"],
	"wall": ["the garden wall", "stone", 230.0, "burst"],
	"planter": ["the planter", "stone", 190.0, "burst"],
	"sledge": ["the sledge", "wood", 80.0, "burst"],
}
## things of the plans that are on the list by themselves: their kind here
const THINGS := {"stall": "stall", "crates": "crates", "bigcrates": "crates_big", "crates_big": "crates_big", "barrels": "barrels", "cart": "cart", "bench": "bench", "table": "table", "parasol": "table",
	"wood": "wood", "woodpile": "wood", "planks": "wood", "boat": "boat", "boat2": "boat", "wall": "wall", "planter": "planter", "kiosk": "kiosk", "barricade": "barricade", "water_tank": "water_tank", "mast": "mast", "windsock": "pole",
	"sledge": "sledge", "target": "bench", "pots": "barrels", "hay": "crates"}
const TAG := 10000000                 # Sol tags from here on are ours (a house's panels: id * 1000 + n)

const STILL := 4.0                    # after this long the pieces lie still
const BODIES := 84                    # never more falling pieces than this at once
const HEAPS := 4                      # nor more heaps lying about: the two nearest become one picture (each is drawn again for every shadow map)
const G := 11.0                       # fighters fall this fast

var place: Node3D                     # place_base.gd
var list: Array = []
var _mid := PackedVector3Array()     # where they are and how big: most of them are far from any bang
var _wide := PackedFloat32Array()
var quiet := false                    # (a test: no tips, no pictures)
var _dry := false                     # nothing to look at: no window
var _falls: Array = []                # towers on their way down
var _loose: Array = []                # pieces falling and lying about: see _body()
var _tossed: Array = []               # ours in the air: {u, v, t, to}
var _heaps: Array = []
var _off: Array = []                  # shapes to switch off, all in one go
var _t := 0.0                         # our own clock: it stands still when nothing falls and when the game is paused


func _ready() -> void:
	_dry = DisplayServer.get_name() == "headless"
	set_physics_process(false)
	if place and place.has_signal("wall_broke"):
		place.connect("wall_broke", func(p: Vector3, _n: Vector3) -> void: _say_it(p))


## The first time something breaks near you.
func _say_it(p: Vector3) -> void:
	var g := _game()
	if g and g.hud and not quiet and g.near_camera(p, 60.0):
		g.hud.tip("breaks", "Explosions bring down towers and walls. Bullets don't.", 7.0)


# ================================================================ the list
func add(b: Dictionary) -> Dictionary:
	var k: Array = KINDS.get(str(b.get("kind", "tower")), KINDS["tower"])
	for e: Array in [["name", k[0]], ["make", k[1]], ["takes", k[2]], ["fall", k[3]], ["legs", 0.0], ["geos", []], ["nodes", []], ["bodies", []], ["draws", []], ["shapes", []]]:
		if not b.has(e[0]):
			b[e[0]] = e[1]
	b["id"] = "break:%d" % list.size()
	b["hurt"] = 0.0
	b["gone"] = false
	if not b.has("box"):
		b["box"] = _box_of(b["geos"])
	var box: AABB = b["box"]
	var c := box.get_center()
	b["foot"] = b.get("foot", Vector3(c.x, box.position.y, c.z))
	b["high"] = box.end.y - (b["foot"] as Vector3).y
	list.append(b)
	_mid.append(c)
	_wide.append(box.size.length() * 0.5)
	return b


static func _box_of(geos: Array) -> AABB:
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := -lo
	for g: Array in geos:
		for p: Vector3 in (g[0] as PackedVector3Array):
			lo = lo.min(p)
			hi = hi.max(p)
	return AABB(lo, hi - lo) if hi.x >= lo.x else AABB()


## Towers are taken apart while the place is built, on all cores: when one goes there's no time for it.
func prepare_all() -> void:
	var big := list.filter(func(b: Dictionary) -> bool: return b["fall"] == "topple" and not b.has("pieces"))
	if big.is_empty():
		return
	var up: Array = big.map(func(b: Dictionary) -> AABB: return _up_there(b))
	var ways: Array = []
	var kinds := PackedInt32Array()                               # (0: taking one apart, 1: looking through the walking map)
	kinds.resize(big.size())
	kinds.append(1)
	var job := func(i: int) -> void:
		if i < big.size():
			prepare(big[i])
		else:
			ways.append_array(place.ways_in(place._nav, up))
	WorkerThreadPool.wait_for_group_task_completion(Crew.start(job, big.size() + 1, "what breaks", true, kinds))
	for k in big.size():
		big[k]["ways"] = ways[k]


## The floor of a tower and its steps, for the walking map.
func _up_there(b: Dictionary) -> AABB:
	var box: AABB = b["box"]
	return AABB(Vector3(box.position.x - 0.3, (b["foot"] as Vector3).y + 0.45, box.position.z - 0.3), Vector3(box.size.x + 0.6, box.size.y + 1.0, box.size.z + 0.6))


func near_to(p: Vector3, r: float) -> Array:
	return list.filter(func(b: Dictionary) -> bool: return not b["gone"] and _far(b, p) < r)


func by_name(nm: String) -> Dictionary:
	for b: Dictionary in list:
		if str(b.get("house", "")) == nm or str(b["id"]) == nm:
			return b
	return {}


## How far outside it p is.
static func _far(b: Dictionary, p: Vector3) -> float:
	var d := _off_box(b["box"], p)
	if b.has("inner"):                                           # the tower counts for more than the steps up to it
		var i: AABB = b["inner"]
		var box: AABB = b["box"]
		d = minf(d + 1.2, _off_box(AABB(i.position, Vector3(i.size.x, box.size.y, i.size.z)), p))
	return d


static func _off_box(box: AABB, p: Vector3) -> float:
	return ((p - box.get_center()).abs() - box.size * 0.5).max(Vector3.ZERO).length()


# ================================================================ explosions, animals
func blast(p: Vector3, radius: float, power: float) -> int:
	var n := 0
	for k in list.size():
		if p.distance_to(_mid[k]) > _wide[k] + radius:
			continue
		var b: Dictionary = list[k]
		if b["gone"]:
			continue
		var d := _far(b, p)
		if d >= radius:
			continue
		var hurt := power * (1.0 - maxf(0.0, d - 0.3) / radius)
		if hurt < 35.0:
			continue
		b["hurt"] = float(b["hurt"]) + hurt
		if float(b["hurt"]) >= float(b["takes"]):
			if _only_shown():          # (a friend's computer: the host says that it goes, and which way)
				continue
			_go(b, p, _who(), Vector3.ZERO)
			n += 1
		else:
			_hurt(b, p)
	_switch_off()
	return n


## Wi-Fi, a friend's computer: what falls here falls when the host says so.
func _only_shown() -> bool:
	var g := _game()
	return g != null and g.wire != null and not g.wire.host


## Wi-Fi: number `k` comes down on the host's computer, this way (Vector3.ZERO: not one that tips over).
func go(k: int, p: Vector3, by: int, way: Vector3) -> void:
	if k >= 0 and k < list.size() and not list[k]["gone"]:
		_go(list[k], p, _game().by_uid(by), way)
		_switch_off()


## An animal: it goes at once, towards `dir`.
func smash(id: String, by: Node = null, dir := Vector3.ZERO) -> bool:
	for b: Dictionary in list:
		if b["id"] == id and not b["gone"]:
			_go(b, (b["foot"] as Vector3) - dir * 2.0 + Vector3(0, 1.0, 0), by, dir)
			_switch_off()
			return true
	return false


## Something huge walks here (an elephant, the creature from the tank): whatever is within `r` of its feet gives way. Cheap: ask every step.
func trample(p: Vector3, r: float, by: Node = null) -> int:
	var n := 0
	for k in list.size():
		if p.distance_to(_mid[k]) > _wide[k] + r:
			continue
		var b: Dictionary = list[k]
		if not b["gone"] and _far(b, p) < r:
			_go(b, p, by, Vector3.ZERO)
			n += 1
	_switch_off()
	return n


## A hit that doesn't bring it down yet (an animal leaning on it): it shakes and creaks.
func rattle(id: String) -> void:
	for b: Dictionary in list:
		if b["id"] == id and not b["gone"]:
			b["hurt"] = maxf(float(b["hurt"]), float(b["takes"]) * 0.4)
			_hurt(b, b["foot"], false)


## What a gorilla, an elephant ... could knock over: big things only. The same dictionaries as a place's weak walls.
func offers(eye: Vector3, reach := 75.0) -> Array:
	var out := []
	for b: Dictionary in list:
		if b["gone"] or not b["fall"] == "topple" or (b["foot"] as Vector3).distance_to(eye) > reach:
			continue
		if not b.has("as_wall"):                                   # where they stand to push it, and which way they push
			b["as_wall"] = {"id": b["id"], "breaks": true, "name": b["name"], "broken": false, "ring": -1, "pos": b["foot"], "look": Vector3.FORWARD}
		var w: Dictionary = b["as_wall"]
		var box: AABB = b["box"]
		var to := (b["foot"] as Vector3) - eye
		to.y = 0.0
		to = Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.z) else Vector3(0, 0, signf(to.z))
		w["look"] = to
		w["pos"] = (b["foot"] as Vector3) - to * (minf(box.size.x, box.size.z) * 0.5 - 0.2)
		out.append(w)
	return out


func _game() -> Node:
	var g := place.get_parent() if place else null
	return g if g and g.get("fighters") != null else null


func _who() -> Node:
	var g := _game()
	return g._blaster if g and is_instance_valid(g._blaster) else null


## It holds, but not for long: it leans, bits fly off, it creaks. "One more!"
func _hurt(b: Dictionary, p: Vector3, bang := true) -> void:
	var share := float(b["hurt"]) / float(b["takes"])
	var g := _game()
	if share < 0.3:
		return
	var c := (b["box"] as AABB).get_center()
	var at := p.lerp(c, 0.4)
	_bits(b, at, 14, 3.0)
	if g:
		g.bank.play("break/metal" if b["make"] == "metal" else "break/wood", at, 2.0, 0.75)
	if b["fall"] != "topple":
		return
	if not b.has("axis"):
		var away := ((b["foot"] as Vector3) - p) * Vector3(1, 0, 1)
		b["axis"] = Vector3.UP.cross(away.normalized() if away.length() > 0.2 else Vector3.RIGHT).normalized()
	var ax: Vector3 = b["axis"]
	var was := float(b.get("lean", 0.0))
	var tw := create_tween()
	for a: float in [0.045, 0.012, 0.034, 0.026]:                  # it sways, and stays crooked
		tw.tween_method(func(v: float) -> void: _lean(b, ax, v), was, a, 0.22).set_trans(Tween.TRANS_SINE)
		was = a
	if bang and g and g.me and _who() == g.me and not quiet:
		var nm := str(b["name"])
		g.hud.note("%s is wobbling. One more!" % (nm.left(1).to_upper() + nm.substr(1)))


func _lean(b: Dictionary, ax: Vector3, a: float) -> void:
	b["lean"] = a
	if b["gone"]:
		return
	var foot: Vector3 = b["foot"]
	var bs := Basis(ax, a)
	for n: Node in b["nodes"]:
		if is_instance_valid(n):
			(n as Node3D).transform = Transform3D(bs, foot - bs * foot)


# ================================================================ down it comes
func _go(b: Dictionary, p: Vector3, by: Node, dir: Vector3) -> void:
	b["gone"] = true
	b["by"] = by
	if b.has("as_wall"):
		b["as_wall"]["broken"] = true
	var foot: Vector3 = b["foot"]
	var g := _game()
	# what you saw and what you could touch
	for n: Node in b["nodes"]:
		if is_instance_valid(n):
			(n as Node3D).visible = b["fall"] == "slump"
	for d: Array in b["draws"]:
		place._blank(d[0], d[1], d[2])
	for body: Node in b["bodies"]:
		if is_instance_valid(body):
			(body as CollisionObject3D).collision_layer = 0
			body.queue_free()
	_off.append_array(b["shapes"])
	var on := _people_on(b)
	var gone := _dead_on(b)
	var way := dir
	if b["fall"] == "topple":
		_switch_off()                                              # (or it would see its own legs in the way)
		if way == Vector3.ZERO:
			way = _way(b, p)
	if g and g.wire:
		g.wire.did("breakables", "go", [int(str(b["id"]).get_slice(":", 1)), p, int(by.uid) if by and is_instance_valid(by) and "uid" in by else 0, way if b["fall"] == "topple" else dir])
	_forget_spots(b)
	_walking(b)
	match str(b["fall"]):
		"topple":
			_topple(b, way)
		"slump":
			_slump(b)
		_:
			_burst(b, p)
	_people_off(b, on, way, by)
	for u: Node in gone:                                             # whoever lay on it comes down with it
		u.velocity = way * 1.5 + Vector3(0, 0.5, 0)
		u.move_and_slide()
	_finds_down(b)
	if g:
		var db := clampf(float(b["high"]) * 1.4 - 2.0, 0.0, 7.0)
		g.bank.play({"metal": "break/metal", "stone": "break/rock"}.get(b["make"], "break/wood"), foot + Vector3(0, 1.0, 0), db, 0.9)
		_say_it(foot)
	fell.emit(b)
	set_physics_process(true)


## Changing the shapes of a body in the world builds it anew every time: take it out first, change them all, put it back.
func _switch_off() -> void:
	if _off.is_empty():
		return
	var homes := {}
	for e: Array in _off:
		var body := e[0] as StaticBody3D
		if not homes.has(body):
			homes[body] = PhysicsServer3D.body_get_space(body.get_rid())
			PhysicsServer3D.body_set_space(body.get_rid(), RID())
		body.shape_owner_set_disabled(e[1], true)
	for body: StaticBody3D in homes:
		PhysicsServer3D.body_set_space(body.get_rid(), homes[body])
	_off.clear()


## Which way does it fall? Where there's room, away from the bang, not onto you, and best of all so that you see it from the side.
func _way(b: Dictionary, p: Vector3) -> Vector3:
	var foot: Vector3 = b["foot"]
	var g := _game()
	var away := ((foot - p) * Vector3(1, 0, 1)).normalized()
	var you := Vector3.ZERO
	if g and g.cam:
		you = ((g.cam.global_position - foot) * Vector3(1, 0, 1))
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for body: Node in b["bodies"]:
		if is_instance_valid(body):
			skip.append((body as CollisionObject3D).get_rid())
	var half := minf((b["box"] as AABB).size.x, (b["box"] as AABB).size.z) * 0.5
	var best := Vector3.RIGHT
	var bs := -1.0e9
	for k in 16:
		var d := Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0))
		var side := d.cross(Vector3.UP)
		var free := 7.0
		for off: float in [-1.7, 0.0, 1.7]:
			for h: float in [1.3, 3.2]:
				var a := foot + d * (half * 0.6) + side * off + Vector3(0, h, 0)
				var q := PhysicsRayQueryParameters3D.create(a, a + d * 7.0, 1 | 512)
				q.exclude = skip
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					free = minf(free, a.distance_to(hit["position"]))
		var land := foot + d * 4.5
		var drop := absf(place.ground_at(land.x, land.z) - foot.y)
		var s := minf(free, 6.0) * 1.3 + away.dot(d) * 1.1 - clampf(drop - 1.0, 0.0, 4.0)
		if you.length() > 0.5:
			s += 1.2 * (1.0 - absf(you.normalized().dot(d))) - (6.0 if you.length() < 11.0 and you.normalized().dot(d) > 0.55 else 0.0)
		if g:
			for u: Node in g.fighters:
				if u.team == 1 and u.alive and Vector2(u.global_position.x - land.x, u.global_position.z - land.z).length() < 3.2:
					s -= 2.0
		if s > bs:
			bs = s
			best = d
	return best


# ---------------------------------------------------------------- people
## Somebody on their own feet? (Cars, trucks, helicopters and drones are in the same list.)
static func _walks(u: Node) -> bool:
	return "riding" in u and u.riding == null


func _people_on(b: Dictionary) -> Array:
	var g := _game()
	var out := []
	if g == null or b["fall"] == "slump":
		return out
	var box: AABB = b["box"]
	var inner: AABB = b.get("inner", box)
	for u: Node in g.fighters:
		var q: Vector3 = u.global_position
		if not _walks(u) or not u.alive or not box.grow(0.35).has_point(q + Vector3(0, 0.3, 0)):
			continue
		if q.y > (b["foot"] as Vector3).y + 0.7 or (b.has("inner") and _off_box(inner, Vector3(q.x, inner.position.y, q.z)) < 0.2):
			out.append(u)                                            # up on it, or between its legs
	return out


func _dead_on(b: Dictionary) -> Array:
	var g := _game()
	if g == null:
		return []
	var box := (b["box"] as AABB).grow(0.4)
	return g.fighters.filter(func(u: Node) -> bool: return _walks(u) and not u.alive and box.has_point(u.global_position + Vector3(0, 0.3, 0)) and u.global_position.y > (b["foot"] as Vector3).y + 0.5)


func _people_off(b: Dictionary, on: Array, way: Vector3, by: Node) -> void:
	var g := _game()
	var foot: Vector3 = b["foot"]
	for u: Node in on:
		if not is_instance_valid(u) or not u.alive:
			continue
		if g and g.wire and g.wire.not_mine(u):          # his own computer throws him clear; whoever is out, the host says
			continue
		var up: float = u.global_position.y - foot.y
		if u.team == 0:
			if b["fall"] != "topple" and up < 1.2:
				continue                                              # (beside or on a crate: the bang itself has hurt him)
			var d: Vector3 = ((u.global_position - foot) * Vector3(1, 0, 1)).normalized() * 0.5 + way
			_out(u, d.normalized() * randf_range(2.6, 4.2) + Vector3(0, randf_range(2.2, 3.4), 0), by)
		elif b["fall"] == "topple" or up > 1.5:
			throw_clear(u, foot, way)
	if g and g.mounted and is_instance_valid(g.mounted) and (b["box"] as AABB).has_point(g.mounted.global_position + Vector3(0, 0.3, 0)):
		g.off_mount()


## He's out of the fight and flies off. (FAMILY: he lands and is gone in a puff of dust, as after a gorilla.)
func _out(u: Node, push: Vector3, by: Node) -> void:
	if u.brain == null and not u.is_player:
		return
	u.fling(push, by.uid if by and is_instance_valid(by) else 0, "tower")
	u.velocity = push
	u.move_and_slide()                                             # (or he believes he's still standing on it, and hangs in the air)
	u._dead_t = minf(u._dead_t, -0.8)


## One of ours goes with it: they fly in an arc to a good spot beside it, and get up with a few scratches.
func throw_clear(u: Node, foot: Vector3, way: Vector3) -> void:
	var to: Vector3 = u.global_position
	var back: Vector3 = (-way if way != Vector3.ZERO else ((u.global_position - foot) * Vector3(1, 0, 1)).normalized())
	if back.length() < 0.1:
		back = Vector3.RIGHT
	var home := _home()
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, PI]:
		var q: Vector3 = foot + back.rotated(Vector3.UP, a) * 5.2
		q.y = place.ground_at(q.x, q.z)
		var n: Vector3 = place.near(q)
		if Vector2(n.x - q.x, n.z - q.z).length() > 1.2 or absf(n.y - foot.y) > 2.0:
			continue
		if home != Vector3.INF and (place.path(n, home) as PackedVector3Array).is_empty():
			continue
		to = n
		break
	var t := 1.05
	var d := to - (u.global_position as Vector3)
	var v := Vector3(d.x / t, d.y / t + 0.5 * G * t, d.z / t)
	u.velocity = v
	_tossed.append({"u": u, "v": v, "t": t, "to": to, "wait": 1.2})
	set_physics_process(true)


func _home() -> Vector3:
	var g := _game()
	if g and g.mission:
		return place.near(g.mission.checkpoint())
	return Vector3.INF


func _fly(dt: float) -> void:
	for e: Dictionary in _tossed.duplicate():
		var u: Node = e["u"]
		if not is_instance_valid(u) or not u.alive:
			_tossed.erase(e)
			continue
		if float(e["t"]) > 0.0:
			e["t"] = float(e["t"]) - dt
			var v: Vector3 = e["v"]
			u.velocity.x = v.x
			u.velocity.z = v.z
			u._fall = minf(u._fall, 7.0)
			if float(e["t"]) <= 0.0:
				u.velocity.x *= 0.3
				u.velocity.z *= 0.3
				u.take_hit(12.0, u.global_position - v, 0, u.chest(), "fall")
			continue
		u._fall = minf(u._fall, 7.0)
		e["wait"] = float(e["wait"]) - dt
		if float(e["wait"]) <= 0.0:                                  # not where they should be: between things, or still in the air
			_tossed.erase(e)
			var at: Vector3 = u.global_position
			var n: Vector3 = place.near(at)
			if Vector2(n.x - at.x, n.z - at.z).length() > 0.8 or absf(n.y - at.y) > 1.2:
				u.global_position = (e["to"] as Vector3) + Vector3(0, 0.15, 0)
				u.velocity = Vector3.ZERO


# ---------------------------------------------------------------- what others know about it
## Its windows to shoot from, the cover behind it, guns and boxes on it: gone.
func _forget_spots(b: Dictionary) -> void:
	var box: AABB = b["box"]
	var foot: Vector3 = b["foot"]
	var topple: bool = b["fall"] == "topple"
	var in_it := func(p: Vector3) -> bool: return box.grow(0.25).has_point(p + Vector3(0, 0.3, 0)) and p.y > foot.y + 0.9
	var g := _game()
	if topple:
		place.posts = place.posts.filter(func(q: Dictionary) -> bool: return not in_it.call(q["pos"]))
	var near := box.grow(0.85)
	var c := box.get_center()
	var gone: Array = place.covers.filter(func(k: Dictionary) -> bool:
		var p: Vector3 = k["pos"]
		return near.has_point(p + Vector3(0, 0.4, 0)) and (topple or ((c - p) * Vector3(1, 0, 1)).dot(k["normal"]) > 0.0))
	if not gone.is_empty():
		place.covers = place.covers.filter(func(k: Dictionary) -> bool: return not k in gone)
	if g == null:
		return
	for u: Node in g.fighters:
		if not _walks(u) or u.brain == null:
			continue
		if not u.brain._cover.is_empty() and u.brain._cover in gone:
			u.brain._leave_cover()
		if topple and u.brain.post != Vector3.INF and in_it.call(u.brain.post):
			u.brain.post = place.near(foot)
			u.brain.mode = "guard" if u.brain.mode == "post" else u.brain.mode
	for k: Dictionary in gone:                                     # (game.gd has its own table of the same covers: this takes them out of reach)
		g._taken.erase(k["pos"])
		k["pos"] = Vector3(0, -9000, 0)
	if not topple:
		return
	for m: Node in g.mounts.duplicate():
		if is_instance_valid(m) and in_it.call(m.global_position):
			if g.mounted == m:
				g.off_mount()
			g.mounts.erase(m)
			g.uses = g.uses.filter(func(q: Dictionary) -> bool: return q.get("mount") != m)
			m.queue_free()


## Ammunition and plates that lay up there (whoever was shot there has dropped some too) lie below now.
func _finds_down(b: Dictionary) -> void:
	var g := _game()
	if g == null or g.finds == null:
		return
	var box := (b["box"] as AABB).grow(0.8)
	var foot: Vector3 = b["foot"]
	for it: Dictionary in g.finds.items:
		var at: Vector3 = it["pos"]
		if box.has_point(at) and at.y > foot.y + 0.7:
			var p: Vector3 = place.near(Vector3(at.x, foot.y, at.z))
			it["pos"] = p
			if is_instance_valid(it["node"]):
				(it["node"] as Node3D).global_position = p


# ---------------------------------------------------------------- the walking map
## The floor up there and its steps are taken out of the walking map; where it stood, people can walk again.
func _walking(b: Dictionary) -> void:
	if b["fall"] == "topple":
		if not b.has("ways"):
			b["ways"] = place.ways_in(place._nav, [_up_there(b)])[0] if place._nav else PackedInt32Array()
		place.close_ways(b["ways"])
	get_tree().create_timer(0.4, true, true).timeout.connect(_open_ways.bind(b))          # (its shapes have to be gone first)


func _open_ways(b: Dictionary) -> void:
	var foot: Vector3 = b["foot"]
	var box: AABB = b["box"]
	var c := Vector3(box.get_center().x, foot.y, box.get_center().z)
	var space := get_world_3d().direct_space_state
	b["links"] = 0
	for e: Array in [[Vector3(1, 0, 0), box.size.x, box.size.z], [Vector3(0, 0, 1), box.size.z, box.size.x]]:
		var d: Vector3 = e[0]
		var along := d.cross(Vector3.UP)
		var n := maxi(1, int(float(e[2]) / 2.2))
		for k in n:
			var m := c + along * (((k + 0.5) / n - 0.5) * float(e[2]))
			var p0 := m - d * (float(e[1]) * 0.5 + 0.65)
			var p1 := m + d * (float(e[1]) * 0.5 + 0.65)
			p0.y = place.ground_at(p0.x, p0.z)
			p1.y = place.ground_at(p1.x, p1.z)
			if absf(p0.y - p1.y) > 0.45 or absf(p0.y - foot.y) > 0.6:
				continue
			var a: Vector3 = place.near(p0)
			var z: Vector3 = place.near(p1)
			if a.distance_to(p0) > 0.7 or z.distance_to(p1) > 0.7:
				continue
			var free := true                                         # a tree, another crate, the edge of the map?
			for off: Vector3 in [Vector3(0, 0.45, 0) + along * 0.36, Vector3(0, 0.45, 0) - along * 0.36, Vector3(0, 1.4, 0)]:
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a + off, z + off, 1 | 256)).is_empty():
					free = false
			if free:
				place._add_link(a, z)
				b["links"] = int(b["links"]) + 1


## A wall held, but it shows (place_base.gd).
func cracked(p: Vector3) -> void:
	var g := _game()
	if g and not quiet and _who() == g.me and g.near_camera(p, 40.0):
		g.hud.tip("cracks", "The wall is cracked. One more bang in the same place opens it!", 6.0)


# ================================================================ taking it apart
## A few boards, posts and sheets that stay together: corners three by three.
class Part:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := Vector3(-1.0e9, -1.0e9, -1.0e9)
	var zone := 0

	func put(p: Vector3, nn: Vector3, col: Color, l: Vector2) -> void:
		v.append(p)
		n.append(nn)
		c.append(col)
		t.append(l)
		lo = lo.min(p)
		hi = hi.max(p)

	func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, col: Color, l: Vector2) -> void:
		if (d - a).cross(b - a).dot(nn) < 0.0:
			var sw := b
			b = d
			d = sw
		put(a, nn, col, l)
		put(b, nn, col, l)
		put(d, nn, col, l)

	func inside() -> void:
		for q in range(0, v.size(), 3):
			for e: int in [0, 2, 1]:
				v.append(v[q + e])
				n.append(-n[q + e])
				c.append(Color(c[q + e].r * 0.5, c[q + e].g * 0.5, c[q + e].b * 0.5, c[q + e].a))
				t.append(t[q + e])

	func join(o: Part) -> void:
		v.append_array(o.v)
		n.append_array(o.n)
		c.append_array(o.c)
		t.append_array(o.t)
		lo = lo.min(o.lo)
		hi = hi.max(o.hi)

	func mid() -> Vector3:
		return (lo + hi) * 0.5

	func size() -> Vector3:
		return hi - lo

	func area() -> float:
		var s := hi - lo
		return s.x * s.y + s.y * s.z + s.z * s.x


## Everything that belongs to one thing, sorted into the boards, posts and sheets it was made of: b["pieces"] = [{part, xf, size, zone}].
static func prepare(b: Dictionary) -> void:
	var parts := _boards(b["geos"])
	var most := {0: 14}
	if b["kind"] == "water_tank":                                 # you can look into it when it has burst
		for p: Part in parts:
			if p.size().y > 1.0 and p.size().x > 1.8:
				p.inside()
	if b["fall"] == "topple":
		parts = _zones(b, parts)
		most = {0: 34, 1: 10, 2: 12}
	elif b["fall"] == "drop":                                     # a long roof breaks every few metres
		var todo := parts
		parts = []
		while not todo.is_empty():
			var p: Part = todo.pop_back()
			var s := p.size()
			if maxf(s.x, s.z) > 4.2:
				todo.append_array(_cut(p, 0 if s.x > s.z else 2, p.mid().x if s.x > s.z else p.mid().z))
			else:
				parts.append(p)
		most = {0: 22}
	elif b["fall"] == "burst":
		parts = _smaller(b, parts)
		most = {0: 18 if (b["box"] as AABB).size.length() > 2.0 else 10}
	var out: Array = []
	for zone: int in most:
		var some: Array = []
		for p: Part in parts:
			if p.zone == zone:
				some.append(p)
		for p: Part in _gather(some, int(most[zone]), 0.12 if zone == 2 else 0.6):          # (every step of the stairs falls by itself)
			var fit := _fit(p)
			out.append({"part": p, "xf": fit[0], "size": fit[1], "zone": zone})
	b["pieces"] = out


## What shares a corner belongs together: a board is a board, a post is a post.
static func _boards(geos: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var idx := PackedInt32Array()
	for g: Array in geos:
		var base: int = v.size() - int(g[5] if g.size() > 5 else 0)
		v.append_array(g[0])
		n.append_array(g[1])
		c.append_array(g[2])
		t.append_array(g[3])
		for k: int in (g[4] as PackedInt32Array):
			idx.append(base + k)
	var at := {}
	var up := PackedInt32Array()
	up.resize(v.size())
	for k in v.size():
		var p: Vector3 = v[k]
		var key := Vector3i(roundi(p.x * 400.0), roundi(p.y * 400.0), roundi(p.z * 400.0))
		if at.has(key):
			var first: int = at[key]
			up[k] = first
		else:
			at[key] = k
			up[k] = k
	for q in range(0, idx.size(), 3):
		var r: int = up[idx[q]]
		while up[r] != r:
			r = up[r]
		for e in 2:
			var s: int = up[idx[q + 1 + e]]
			while up[s] != s:
				s = up[s]
			if s != r:
				up[s] = r
	var which := {}
	var out: Array = []
	for q in range(0, idx.size(), 3):
		var r: int = up[idx[q]]
		while up[r] != r:
			r = up[r]
		up[idx[q]] = r
		var part: Part
		if which.has(r):
			part = which[r]
		else:
			part = Part.new()
			which[r] = part
			out.append(part)
		for e in 3:
			var k: int = idx[q + e]
			part.put(v[k], n[k], c[k], t[k])
	return out


## A crate is six lids, a barrel its staves, a wall some lumps: nothing flies off in one closed piece.
static func _smaller(b: Dictionary, parts: Array) -> Array:
	var out: Array = []
	var todo := parts.duplicate()
	var stone: bool = b["make"] == "stone"
	while not todo.is_empty():
		var p: Part = todo.pop_back()
		var s := p.size()
		var least := minf(s.x, minf(s.y, s.z))
		var longest := maxf(s.x, maxf(s.y, s.z))
		if stone and longest > 0.85 and least > 0.2:
			var axis := 0 if s.x == longest else (1 if s.y == longest else 2)
			todo.append_array(_cut(p, axis, p.mid()[axis] + longest * 0.09 * (1.0 if todo.size() % 2 else -1.0)))
		elif not stone and least > 0.36:
			out.append_array(_sides(p, b["kind"] == "barrels"))
		else:
			out.append(p)
	return out


## The skin of something hollow in flat pieces (round: in staves), with a back to them.
static func _sides(p: Part, round_: bool) -> Array:
	var by := {}
	var m := p.mid()
	for q in range(0, p.v.size(), 3):
		var nn: Vector3 = p.n[q] + p.n[q + 1] + p.n[q + 2]
		var key := 0
		if absf(nn.y) > maxf(absf(nn.x), absf(nn.z)):
			key = 100 if nn.y > 0.0 else 101
		elif round_:
			key = int(fposmod(atan2(nn.z, nn.x), TAU) / TAU * 6.0)
		else:
			key = (0 if nn.x > 0.0 else 1) if absf(nn.x) > absf(nn.z) else (2 if nn.z > 0.0 else 3)
		if not by.has(key):
			by[key] = Part.new()
		var part: Part = by[key]
		var back := nn.normalized() * -0.035
		for e in 3:
			part.put(p.v[q + e], p.n[q + e], p.c[q + e], p.t[q + e])
		for e: int in [0, 2, 1]:
			part.put(p.v[q + e] + back, -p.n[q + e], p.c[q + e] * Color(0.8, 0.8, 0.8, 1.0), p.t[q + e])
	return by.values()


## A tower: what's above the knees tips over in one piece, the lower half of the legs folds, the steps outside come off by themselves.
static func _zones(b: Dictionary, parts: Array) -> Array:
	var foot: Vector3 = b["foot"]
	var legs := float(b["legs"])
	if legs <= 0.0:
		legs = float(b["high"]) * 0.6
	var knee := foot.y + legs * 0.45
	var deck := foot.y + legs - 0.3
	var inner: AABB = b.get("inner", b["box"])
	b["knee"] = knee
	var out: Array = []
	var todo := parts.duplicate()
	while not todo.is_empty():
		var p: Part = todo.pop_back()
		var s := p.size()
		var m := p.mid()
		if p.hi.y < foot.y + 0.02:
			continue                                                  # its feet stay in the ground
		if p.lo.y < foot.y - 0.12:
			todo.append((_cut(p, 1, foot.y - 0.02) as Array)[-1])
			continue
		if m.x < inner.position.x - 0.16 or m.x > inner.end.x + 0.16 or m.z < inner.position.z - 0.16 or m.z > inner.end.z + 0.16:
			if maxf(s.x, s.z) > 3.4 and s.y > 1.5:                       # a string of the stairs: broken in two
				todo.append_array(_cut(p, 0 if s.x > s.z else 2, m.x if s.x > s.z else m.z))
				continue
			if s.y > 2.6 and maxf(s.x, s.z) < 0.6:                       # a post under them
				todo.append_array(_cut(p, 1, m.y))
				continue
			p.zone = 2
		elif s.y > 1.2 and p.lo.y < knee - 0.4 and p.hi.y > knee + 0.4 and s.y > legs * 0.55:
			todo.append_array(_cut(p, 1, knee))
			continue
		elif s.y > 1.2 and p.lo.y < deck - 0.4 and p.hi.y > deck + 0.8 and maxf(s.x, s.z) < 1.0:
			todo.append_array(_cut(p, 1, deck))
			continue
		elif s.y < 1.2 and maxf(s.x, s.z) > 3.2 and minf(s.x, s.z) > 1.0 and p.lo.y > knee:          # the floor, the roof
			todo.append_array(_cut(p, 0 if s.x > s.z else 2, m.x if s.x > s.z else m.z))
			continue
		elif m.y < knee:
			p.zone = 1
		out.append(p)
	return out


## Cut across at `at` along an axis (0 x, 1 y, 2 z). The broken ends are jagged.
static func _cut(p: Part, axis: int, at: float) -> Array:
	var a := Part.new()                                          # below
	var b := Part.new()
	var ends: Array = []
	var col := Color.WHITE
	for q in range(0, p.v.size(), 3):
		var below := 0
		for e in 3:
			if p.v[q + e][axis] < at:
				below += 1
		if below == 3 or below == 0:
			var to := a if below == 3 else b
			for e in 3:
				to.put(p.v[q + e], p.n[q + e], p.c[q + e], p.t[q + e])
			continue
		var one := 0                                              # the corner that's alone on its side
		for e in 3:
			if (p.v[q + e][axis] < at) == (below == 1):
				one = e
		var i0 := q + one
		var i1 := q + (one + 1) % 3
		var i2 := q + (one + 2) % 3
		var k1 := (at - p.v[i0][axis]) / (p.v[i1][axis] - p.v[i0][axis])
		var k2 := (at - p.v[i0][axis]) / (p.v[i2][axis] - p.v[i0][axis])
		var m1 := p.v[i0].lerp(p.v[i1], k1)
		var m2 := p.v[i0].lerp(p.v[i2], k2)
		var small := a if below == 1 else b
		var rest := b if below == 1 else a
		col = p.c[i0]
		var l: Vector2 = p.t[i0]
		var nn: Vector3 = p.n[i0]
		small.tri(p.v[i0], m1, m2, nn, col, l)
		rest.tri(m1, p.v[i1], p.v[i2], nn, col, l)
		rest.tri(m1, p.v[i2], m2, nn, col, l)
		ends.append([m1, m2])
	if ends.size() < 3 or a.v.is_empty() or b.v.is_empty():
		return [p] if a.v.is_empty() or b.v.is_empty() else [a, b]
	var mid := Vector3.ZERO
	for e: Array in ends:
		mid += (e[0] as Vector3) + (e[1] as Vector3)
	mid /= ends.size() * 2.0
	var up := Vector3.ZERO
	up[axis] = 1.0
	var raw := Color(minf(col.r * 1.5, 1.0), minf(col.g * 1.4, 1.0), minf(col.b * 1.25, 1.0), col.a)
	var k := 0
	for e: Array in ends:
		k += 1
		var tip := mid + up * (0.10 if k % 2 == 0 else 0.03)
		a.tri(e[0], e[1], tip, up, raw, Vector2(1, 0))
		b.tri(e[0], e[1], mid - up * (0.09 if k % 2 == 0 else 0.02), -up, raw, Vector2(1, 0))
	return [a, b]


## The biggest `most` pieces take the others along: each goes with the one it makes the least bigger, so boards stay boards. What would make
## all of them much bigger is a piece of its own (a few of those), or too small to miss.
static func _gather(parts: Array, most: int, grow: float) -> Array:
	if parts.size() <= most:
		return parts
	parts.sort_custom(func(a: Part, b: Part) -> bool: return a.area() > b.area())
	var out := parts.slice(0, most)
	for k in range(most, parts.size()):
		var p: Part = parts[k]
		var best: Part = out[0]
		var bd := 1.0e9
		for s: Part in out:
			var d := (s.hi.max(p.hi) - s.lo.min(p.lo)).length() - (s.hi - s.lo).length()
			if d < bd:
				bd = d
				best = s
		if bd < grow:
			best.join(p)
		elif out.size() < most + 14:
			out.append(p)
	return out


## A box round a piece, turned the way it lies if it's a slanting one: [where, how big].
static func _fit(p: Part) -> Array:
	var least := Vector3(0.05, 0.05, 0.05)
	var s := p.size()
	var c := Vector3.ZERO
	for q: Vector3 in p.v:
		c += q
	c /= maxf(p.v.size(), 1.0)
	var xx := 0.0
	var yy := 0.0
	var zz := 0.0
	var xy := 0.0
	var xz := 0.0
	var yz := 0.0
	for q: Vector3 in p.v:
		var d := q - c
		xx += d.x * d.x
		yy += d.y * d.y
		zz += d.z * d.z
		xy += d.x * d.y
		xz += d.x * d.z
		yz += d.y * d.z
	var x := Vector3(0.9, 0.7, 0.8).normalized()                     # the way it's longest
	for k in 24:
		x = Vector3(xx * x.x + xy * x.y + xz * x.z, xy * x.x + yy * x.y + yz * x.z, xz * x.x + yz * x.y + zz * x.z).normalized()
	if x.length() < 0.5:
		return [Transform3D(Basis(), p.mid()), s.max(least)]
	var u := x.cross(Vector3.UP if absf(x.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := x.cross(u)
	var uu := 0.0
	var ww := 0.0
	var uw := 0.0
	for q: Vector3 in p.v:
		var d := q - c
		var du := d.dot(u)
		var dw := d.dot(w)
		uu += du * du
		ww += dw * dw
		uw += du * dw
	var y := u.rotated(x, 0.5 * atan2(2.0 * uw, uu - ww))
	var bs := Basis(x, y, x.cross(y)).orthonormalized()
	var inv := bs.inverse()
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := -lo
	for q: Vector3 in p.v:
		var e := inv * (q - c)
		lo = lo.min(e)
		hi = hi.max(e)
	var s2 := (hi - lo).max(least)
	s = s.max(least)
	if s2.x * s2.y * s2.z > s.x * s.y * s.z * 0.85:
		return [Transform3D(Basis(), p.mid()), s]
	return [Transform3D(bs, c + bs * ((lo + hi) * 0.5)), s2]


static func _mesh(e: Dictionary) -> Mesh:
	var p: Part = e["part"]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p.v
	arr[Mesh.ARRAY_NORMAL] = p.n
	arr[Mesh.ARRAY_COLOR] = p.c
	arr[Mesh.ARRAY_TEX_UV] = p.t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Kit.material())
	return m


# ================================================================ falling
## The knees give way, the top tips over (slowly at first), and after about three seconds it hits the ground and breaks up.
func _topple(b: Dictionary, dir: Vector3) -> void:
	if not b.has("pieces"):
		prepare(b)
	var foot: Vector3 = b["foot"]
	var inner: AABB = b.get("inner", b["box"])
	var half := absf(dir.x) * inner.size.x * 0.5 + absf(dir.z) * inner.size.z * 0.5
	var mid := Vector3(inner.get_center().x, foot.y, inner.get_center().z)
	var knee := float(b["knee"]) - foot.y
	var k0 := mid + dir * half * 0.85 + Vector3(0, knee, 0)
	var top := Node3D.new()
	add_child(top)
	top.position = k0
	var f := {"b": b, "t": 0.0, "dir": dir, "axis": Vector3.UP.cross(dir).normalized(), "k0": k0, "k": k0, "knee": knee, "top": top, "a": float(b.get("lean", 0.0)) + 0.02, "w": 0.0, "upper": [], "legs": [], "steps": [], "foot": foot}
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := -lo
	for e: Dictionary in b["pieces"]:
		var p: Part = e["part"]
		var n := Node3D.new()
		if not _dry:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(e)
			n.add_child(mi)
		match int(e["zone"]):
			0:
				top.add_child(n)
				n.position = -k0                                      # (their corners are where they stood in the world: the wood's grain stays put)
				f["upper"].append([n, e])
				lo = lo.min(p.lo)
				hi = hi.max(p.hi)
			1:
				add_child(n)
				var hinge := Vector3(p.mid().x, foot.y, p.mid().z)
				f["legs"].append([n, e, hinge, randf_range(0.8, 1.15)])
			_:
				add_child(n)
				f["steps"].append([n, e])
	f["corners"] = []
	for k in 8:
		f["corners"].append(Vector3(lo.x if k & 1 else hi.x, lo.y if k & 2 else hi.y, lo.z if k & 4 else hi.z) - k0)
	_falls.append(f)
	_bits(b, foot + Vector3(0, knee, 0), 26, 4.0)
	_dust(foot + Vector3(0, 0.5, 0), 16, 1.5)
	var g := _game()
	if g:
		g.bank.play("break/metal" if b["make"] == "metal" else "break/wood", foot + Vector3(0, 3.0, 0), 5.0, 0.55)


func _tip(f: Dictionary, dt: float) -> bool:
	var t := float(f["t"]) + dt
	f["t"] = t
	var dir: Vector3 = f["dir"]
	var axis: Vector3 = f["axis"]
	# it tips like a falling pole, and the knees fold back under it
	var a := float(f["a"])
	var w := float(f["w"]) + (2.5 * sin(a) + (0.10 if t < 0.6 else 0.0)) * dt
	a += w * dt
	f["a"] = a
	f["w"] = w
	var fold := 1.45 * pow(clampf(t / 2.6, 0.0, 1.0), 1.7)
	var knee := float(f["knee"])
	var last: Vector3 = f["k"]
	var k: Vector3 = (f["k0"] as Vector3) - dir * sin(fold) * knee * 0.75 + Vector3(0, (cos(fold) - 1.0) * knee, 0)
	f["k"] = k
	f["v"] = (k - last) / dt
	var shake := Vector3(sin(t * 61.0), 0, cos(t * 53.0)) * 0.035 * maxf(0.0, 1.0 - t / 0.7)
	var top: Node3D = f["top"]
	top.transform = Transform3D(Basis(axis, a), k + shake)
	for e: Array in f["legs"]:
		var h: Vector3 = e[2]
		var bs := Basis(axis, -minf(1.45, fold * float(e[3])))
		(e[0] as Node3D).transform = Transform3D(bs, h - bs * h)
	if not (f["steps"] as Array).is_empty() and t > 0.35:           # the steps come off
		for e: Array in f["steps"]:
			var p: Dictionary = e[1]
			var out := (((p["xf"] as Transform3D).origin - (f["foot"] as Vector3)) * Vector3(1, 0, 1)).normalized()
			_body(e[0], p, Transform3D.IDENTITY, out * randf_range(0.6, 1.6), Vector3.UP.cross(out) * randf_range(0.7, 1.6) + axis * randf_range(-0.5, 0.5))
		f["steps"] = []
	if t < 0.8:
		return false
	if t > 3.8 or a > 1.75:
		return true
	for q: Vector3 in f["corners"]:
		var p := top.transform * q
		if p.y < place.ground_at(p.x, p.z) + 0.05:
			return true
	return false


func _crash(f: Dictionary) -> void:
	var b: Dictionary = f["b"]
	var top: Node3D = f["top"]
	var k: Vector3 = f["k"]
	var spin: Vector3 = (f["axis"] as Vector3) * minf(float(f["w"]), 2.6)
	var v: Vector3 = f.get("v", Vector3.ZERO)
	var at := Vector3.ZERO
	var heavy := 0.0
	for e: Array in f["upper"]:
		var n: Node3D = e[0]
		var p: Dictionary = e[1]
		var was := n.global_transform
		var c := was * (p["xf"] as Transform3D).origin
		var m := (p["part"] as Part).area()
		at += c * m
		heavy += m
		n.reparent(self)
		var push := v * 0.5 + spin.cross(c - k) * 0.85 + Vector3(randf_range(-1.6, 1.6), randf_range(0.2, 2.4), randf_range(-1.6, 1.6))
		_body(n, p, was, push, spin * randf_range(0.2, 0.9) + Vector3(randf_range(-2, 2), randf_range(-1.5, 1.5), randf_range(-2, 2)))
	for e: Array in f["legs"]:
		_body(e[0], e[1], (e[0] as Node3D).transform, Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)), Vector3.ZERO)
	top.queue_free()
	at = at / maxf(heavy, 0.01)
	at.y = place.ground_at(at.x, at.z)
	b["heap_at"] = at
	var g := _game()
	_bits(b, at + Vector3(0, 0.8, 0), 60, 6.0)
	_dust(at + Vector3(0, 0.4, 0), 46, 2.6)
	if g:
		g.bank.play("break/metal" if b["make"] == "metal" else "break/wood", at, 9.0, 0.7)
		g.bank.play("break/rock", at, 0.0, 0.7)
		g.bank.play("boom/distant", at, 4.0, 1.15)
		g.shake(at, 9.0)
		_under_it(b, f, at)
	if b["kind"] == "water_tank":
		_gush(at)
	landed.emit(b)


## Whoever stands where it comes down: theirs are out, ours get pushed aside.
func _under_it(b: Dictionary, f: Dictionary, at: Vector3) -> void:
	var g := _game()
	var dir: Vector3 = f["dir"]
	var foot: Vector3 = f["foot"]
	for u: Node in g.fighters.duplicate():
		if not is_instance_valid(u) or not u.alive or ("riding" in u and u.riding != null) or g.wire and g.wire.not_mine(u):
			continue
		var d := (u.global_position as Vector3) - foot
		var along := d.dot(dir)
		var side := d - dir * along
		side.y = 0.0
		if along < -0.5 or along > at.distance_to(foot) + 2.4 or side.length() > 2.8 or absf(d.y) > 2.2:
			continue
		var out := side.normalized() if side.length() > 0.2 else dir.cross(Vector3.UP)
		if _walks(u) and u.team == 0:
			_out(u, out * 4.0 + Vector3(0, 3.0, 0), _by_of(b))
		elif u.team == 0:
			u.take_hit(220.0, at, _by_of(b).uid if _by_of(b) else 0, u.global_position, "blast")
		else:
			u.velocity += out * 5.5 + Vector3(0, 2.2, 0)
			_tossed.append({"u": u, "v": out * 5.5, "t": 0.35, "to": place.near(u.global_position + out * 2.5), "wait": 1.0})
			g.shake(at, 14.0)


func _by_of(b: Dictionary) -> Node:
	var by: Variant = b.get("by")
	return by if is_instance_valid(by) else null


## Straight into pieces: a stall, a crate, a garden wall.
func _burst(b: Dictionary, p: Vector3) -> void:
	if not b.has("pieces"):
		prepare(b)
	var c := (b["box"] as AABB).get_center()
	var room := BODIES - _loose.size()
	var stone: bool = b["make"] == "stone"
	for e: Dictionary in b["pieces"]:
		if room <= 0:
			break
		room -= 1
		var n := Node3D.new()
		if not _dry:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(e)
			n.add_child(mi)
		add_child(n)
		var o := (e["xf"] as Transform3D).origin
		var away := (o - p).normalized() + (o - c).normalized() * 0.5
		var k := (0.55 if stone else 1.0) * clampf(3.4 / maxf(o.distance_to(p), 0.8), 0.6, 2.2)
		if b["fall"] == "drop":                                   # only what's near the bang flies, the rest comes down where it was
			k = clampf(1.6 - o.distance_to(p) * 0.3, 0.05, 1.0)
		_body(n, e, Transform3D.IDENTITY, away * randf_range(1.6, 3.0) * k + Vector3(0, randf_range(1.6, 3.6) * k, 0), Vector3(randf_range(-5, 5), randf_range(-4, 4), randf_range(-5, 5)) * (0.4 if stone else 1.0))
	_bits(b, c, 22, 5.0)
	_dust(c, 9 if not stone else 16, 1.2)
	b["heap_at"] = c


## Cloth: the poles give way and it sinks onto whatever stands in it.
func _slump(b: Dictionary) -> void:
	var foot: Vector3 = b["foot"]
	var tw := create_tween()
	var down := func(k: float) -> void:
		var bs := Basis.from_scale(Vector3(1.0 + 0.07 * k, lerpf(1.0, 0.17, k), 1.0 + 0.05 * k)) * Basis(Vector3(0.3, 1, 0.2).normalized(), 0.10 * k)
		for n: Node in b["nodes"]:
			if is_instance_valid(n):
				(n as Node3D).transform = Transform3D(bs, foot - bs * foot)
	tw.tween_method(down, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_dust(foot + Vector3(0, 0.6, 0), 14, 1.6)
	b["heap_at"] = foot


# ---------------------------------------------------------------- pieces
func _body(n: Node3D, e: Dictionary, was: Transform3D, v: Vector3, spin: Vector3) -> void:
	var xf: Transform3D = e["xf"]
	var r := RigidBody3D.new()
	r.collision_layer = 0                                          # nobody trips over them
	r.collision_mask = 1
	r.physics_material_override = _stuff()
	r.mass = 30.0
	var s: Vector3 = e["size"]
	var cs := CollisionShape3D.new()
	var most := s.max_axis_index()
	var thick := maxf(s[(most + 1) % 3], s[(most + 2) % 3])
	if s[most] > 1.0 and thick < 0.4:                              # a post, a pole: round ends, or it would stay standing on them
		var cap := CapsuleShape3D.new()
		cap.radius = thick * 0.45
		cap.height = s[most]
		cs.shape = cap
		cs.rotation = [Vector3(0, 0, PI * 0.5), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)][most]
	else:
		cs.shape = Kit.box_shape((s * 0.94).max(Vector3(0.05, 0.05, 0.05)))
	r.add_child(cs)
	add_child(r)
	r.global_transform = was * xf
	r.linear_velocity = v
	r.angular_velocity = spin
	r.angular_damp = 0.6
	if n.get_parent() != null:
		n.get_parent().remove_child(n)
	r.add_child(n)
	n.transform = xf.affine_inverse()
	_loose.append([r, e, _t + STILL + randf() * 0.2, 0, _t + 1.6])          # [body, piece, lies still from, pushes or 9 = it slips down, look again at]
	set_physics_process(true)


static var _rough: PhysicsMaterial

static func _stuff() -> PhysicsMaterial:
	if _rough == null:
		_rough = PhysicsMaterial.new()
		_rough.friction = 0.95
		_rough.bounce = 0.06
	return _rough


## How high the lowest and the highest corner of a piece is above the ground.
func _reach(r: RigidBody3D, e: Dictionary) -> Vector2:
	var h := (e["size"] as Vector3) * 0.5
	var bs := r.global_basis
	var up := absf(bs.x.y) * h.x + absf(bs.y.y) * h.y + absf(bs.z.y) * h.z
	var y: float = r.global_position.y - place.ground_at(r.global_position.x, r.global_position.z)
	return Vector2(y - up, y + up)


## A frame or a sheet that has come to stand on its edge gets a push, over its thin side.
func _push_over(e: Array) -> void:
	var r: RigidBody3D = e[0]
	if r.linear_velocity.length() > 1.5:
		e[4] = _t + 0.3
		return
	e[4] = _t + 1.4
	var s: Vector3 = (e[1] as Dictionary)["size"]
	var thin := s.min_axis_index()
	var tall := _reach(r, e[1]).y
	if tall < 0.85 or tall < 1.3 and absf(r.global_basis[thin].y) > 0.6:          # (it lies flat, or it's a small thing)
		return
	e[3] = int(e[3]) + 1
	var along := Vector3.RIGHT
	var most := 0.0
	for k in 3:
		var flat := r.global_basis[k] * Vector3(1, 0, 1)
		if flat.length() * s[k] > most:
			most = flat.length() * s[k]
			along = flat.normalized()
	r.sleeping = false
	r.angular_velocity = along * (3.0 if randf() < 0.5 else -3.0)
	e[2] = maxf(float(e[2]), _t + 1.6)


## What hangs in a tree or on a wall slips down through it.
func _hangs(e: Array) -> bool:
	var r: RigidBody3D = e[0]
	if int(e[3]) == 9 or not is_instance_valid(r) or _reach(r, e[1]).x < 0.7:
		return false
	e[3] = 9
	r.collision_mask = 0
	r.sleeping = false
	r.linear_velocity = Vector3(0, -1.0, 0)
	e[2] = _t + 1.6
	return true


## All the pieces that lie still become one picture without bodies.
func _settle() -> void:
	var now := _t
	for e: Array in _loose:
		if int(e[3]) < 3 and now > float(e[4]) and is_instance_valid(e[0]):
			_push_over(e)
		elif int(e[3]) == 9 and is_instance_valid(e[0]) and not (e[0] as RigidBody3D).freeze and _reach(e[0], e[1]).x < 0.03:
			(e[0] as RigidBody3D).freeze = true          # (it has slipped down to the ground)
	var due := false
	var soon := false
	var late := false
	for e: Array in _loose:
		var left := float(e[2]) - now
		due = due or left <= 0.0
		late = late or left < -1.5
		soon = soon or (left > 0.0 and left < 0.4)
	if not due or (soon and not late):                              # (what's nearly there goes into the same picture)
		return
	var done: Array = []
	var stay: Array = []
	for e: Array in _loose:
		(stay if float(e[2]) > now or _hangs(e) else done).append(e)
	_loose = stay
	if done.is_empty():
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	for e: Array in done:
		var r: RigidBody3D = e[0]
		if not is_instance_valid(r):
			continue
		var p: Part = (e[1] as Dictionary)["part"]
		var xf := r.global_transform * ((e[1] as Dictionary)["xf"] as Transform3D).affine_inverse()
		r.queue_free()
		var y := _reach(r, e[1])
		if _dry or y.y < -0.4 or y.x > 1.2:
			continue
		v.append_array(xf * p.v)
		n.append_array(Transform3D(xf.basis, Vector3.ZERO) * p.n)
		c.append_array(p.c)
		t.append_array(p.t)
	if v.is_empty():
		return
	_heap(v, n, c, t)


func _heap(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, t: PackedVector2Array) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Kit.material())
	var mi := MeshInstance3D.new()
	mi.name = "Heap"
	mi.mesh = m
	mi.visibility_range_end = 150.0 + m.get_aabb().size.length() * 0.5
	add_child(mi)
	_heaps.append([mi, m.get_aabb().get_center(), v, n, c, t])
	if _heaps.size() <= HEAPS:
		return
	var one := 0
	var two := 1
	var bd := 1.0e9
	for i in _heaps.size():
		for k in range(i + 1, _heaps.size()):
			var d: float = (_heaps[i][1] as Vector3).distance_to(_heaps[k][1])
			if d < bd:
				bd = d
				one = i
				two = k
	var a: Array = _heaps[one]
	var b: Array = _heaps[two]
	_heaps.remove_at(two)
	_heaps.remove_at(one)
	(a[0] as Node).queue_free()
	(b[0] as Node).queue_free()
	_heap((a[2] as PackedVector3Array) + (b[2] as PackedVector3Array), (a[3] as PackedVector3Array) + (b[3] as PackedVector3Array),
		(a[4] as PackedColorArray) + (b[4] as PackedColorArray), (a[5] as PackedVector2Array) + (b[5] as PackedVector2Array))


func _physics_process(dt: float) -> void:
	_t += dt
	for f: Dictionary in _falls.duplicate():
		if _tip(f, dt):
			_falls.erase(f)
			_crash(f)
	_fly(dt)
	_settle()
	if _falls.is_empty() and _loose.is_empty() and _tossed.is_empty():
		set_physics_process(false)


# ================================================================ dust, splinters, water
const LOOK := {"wood": Color(0.42, 0.31, 0.20), "metal": Color(0.36, 0.37, 0.36), "stone": Color(0.58, 0.53, 0.45), "cloth": Color(0.36, 0.34, 0.25)}

func _fx(p: Vector3) -> Node:
	var g := _game()
	return g.fx if g and g.fx and g.near_camera(p, 140.0) else null


func _bits(b: Dictionary, p: Vector3, n: int, fast: float) -> void:
	var fx := _fx(p)
	if fx == null:
		return
	var col: Color = LOOK.get(b["make"], LOOK["wood"])
	var low: float = place.ground_at(p.x, p.z)
	var long: bool = b["make"] == "wood"
	for k in n:
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.3), randf_range(-1, 1)) * fast
		fx._chunk(p + Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.7), randf_range(-0.7, 0.7)), v, col * randf_range(0.7, 1.25),
			Vector3(randf_range(0.02, 0.05), randf_range(0.02, 0.05), randf_range(0.10, 0.34)) if long else Vector3.ONE * randf_range(0.04, 0.13), randf_range(1.4, 2.6), low, 0.25, 9.0)


func _dust(p: Vector3, n: int, big: float) -> void:
	var fx := _fx(p)
	if fx == null:
		return
	var g := _game()
	var under: Dictionary = g.ground_under(p + Vector3(0, 0.8, 0))
	var col: Color = {"snow": Color(0.90, 0.92, 0.96, 0.55), "ice": Color(0.90, 0.92, 0.96, 0.5), "grass": Color(0.42, 0.38, 0.28, 0.5), "sand": Color(0.70, 0.60, 0.43, 0.55)}.get(str(under.get("surface", "")), Color(0.56, 0.49, 0.38, 0.52))
	for k in n:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		fx._puff(p + out * randf_range(0.0, 1.2) * big * 0.5 + Vector3(0, randf_range(-0.3, 0.6), 0), out * randf_range(0.4, 2.4) * big * 0.7 + Vector3(0, randf_range(0.2, 1.3), 0),
			col, 0.45 * big, randf_range(1.1, 1.9) * big, randf_range(1.2, 3.0), 0.12, 1.6, 0.0, 1.8)


## A tank full of water: a splash, and a puddle that spreads.
func _gush(p: Vector3) -> void:
	var fx := _fx(p)
	var g := _game()
	if g:
		g.bank.play("step/mud", p, 16.0, 0.5)
	if fx:
		for k in 60:
			var a := randf() * TAU
			var v := Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 6.5) + Vector3(0, randf_range(1.0, 5.0), 0)
			fx._puff(p + Vector3(0, 0.6, 0), v, Color(0.80, 0.88, 0.93, 0.5), 0.14, randf_range(0.5, 1.2), randf_range(0.5, 1.1), -0.9, 1.4, 0.0, 3.0)
	if _dry:
		return
	var puddle := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 0.02
	c.radial_segments = 40
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.12, 0.12, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.8
	c.material = m
	puddle.mesh = c
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puddle)
	puddle.global_position = p + Vector3(0, 0.02, 0)
	puddle.scale = Vector3(0.4, 1, 0.3)
	var tw := create_tween()
	tw.tween_property(puddle, "scale", Vector3(3.6, 1, 2.9), 3.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
