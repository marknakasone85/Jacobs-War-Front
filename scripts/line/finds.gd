extends Node3D
## Things to find: ammo, grenades and armour plates in the houses and the streets. Walk over them and they're yours (if you
## have room for them). Enemies drop some too, and after a wave Home Plate sends a crate down on a parachute.

const G := preload("res://scripts/line/guns.gd")
const Plates := preload("res://scripts/line/plates.gd")
const FALL := 5.5                    # metres a second under a parachute
const LOOK := {"ammo": Color(0.45, 0.9, 0.45), "grenade": Color(1.0, 0.62, 0.2), "armor": Color(0.55, 0.78, 1.0), "banana": Color(1.0, 0.85, 0.25), "leaf": Color(0.5, 0.95, 0.35)}
const Banana := preload("res://scripts/line/banana.gd")

var game: Node
var items: Array = []                # {kind, pos, node, mat, id}
var _next_id := 1
var _mesh := {}
var _drops: Array = []               # crates on their way down: {node, to, t}
var _full_t := 0.0


func setup(g: Node) -> void:
	game = g
	if g.wire and not g.wire.host:          # a friend's computer: the host says what lies where
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 211
	var share: float = {"easy": 0.95, "normal": 0.75, "hard": 0.5}[g.difficulty]
	# one or two in most houses: just inside a window, on any floor
	var by := {}
	for p in g.level.posts:
		if str(p["kind"]) == "window":
			if not by.has(p["place"]):
				by[p["place"]] = []
			by[p["place"]].append(p)
	var n := 0
	for place in by:
		for k in (2 if by[place].size() > 9 else 1):
			if rng.randf() > share:
				continue
			var p: Dictionary = by[place][rng.randi() % by[place].size()]
			_put_near((p["pos"] as Vector3) - (p["look"] as Vector3) * 0.8, ["ammo", "armor", "ammo", "grenade"][n % 4])
			n += 1
	# and some behind the walls and crates outside
	var out: Array = g.level.covers.filter(func(c): return not bool(c["high"]))
	for i in int(16 * share):
		if out.is_empty():
			break
		var c: Dictionary = out[rng.randi() % out.size()]
		_put_near(c["pos"], ["ammo", "grenade", "armor"][i % 3])


func _put_near(p: Vector3, kind: String) -> void:
	var q: Vector3 = game.level.near(p) if game.level.has_method("near") else p
	if q.distance_to(p) > 1.6 or items.any(func(o): return (o["pos"] as Vector3).distance_to(q) < 5.0):
		return
	add(kind, q)


func add(kind: String, p: Vector3, id := 0) -> void:
	var g: Dictionary = game.ground_under(p + Vector3(0, 0.4, 0)) if not kind in ["banana", "leaf"] else {}          # (bananas hang)
	if not g.is_empty():
		p = g["position"]
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = {"ammo": Color(0.17, 0.27, 0.13), "grenade": Color(0.20, 0.22, 0.13), "armor": Color(0.40, 0.44, 0.50), "banana": Color(0.94, 0.74, 0.10), "leaf": Color(0.30, 0.55, 0.16)}[kind]
	mat.roughness = 0.6
	mat.metallic = 0.5 if kind == "armor" else 0.0
	if kind == "leaf":
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = true
	mat.emission = LOOK[kind]
	if kind == "banana":
		var b := Banana.bunch(7)
		b.scale = Vector3.ONE * 1.35
		n.add_child(b)
	for part in _parts(kind):
		var m := MeshInstance3D.new()
		m.mesh = part[0]
		m.material_override = mat
		m.transform = part[1]
		m.visibility_range_end = 60.0
		n.add_child(m)
	add_child(n)
	n.global_position = p
	n.rotation.y = randf() * TAU
	if id == 0 and game.wire and not game.wire.host:          # (a friend's computer hears from the host what lies where)
		n.queue_free()
		return
	if id == 0:
		id = _next_id
		_next_id += 1
		if game.wire:
			game.wire.tell("find", [id, kind, p])
	items.append({"kind": kind, "pos": p, "node": n, "mat": mat, "id": id})


## Wi-Fi: somebody has picked this one up.
func gone(id: int) -> void:
	for o in items.duplicate():
		if int(o["id"]) == id:
			(o["node"] as Node3D).queue_free()
			items.erase(o)


func _parts(kind: String) -> Array:
	if _mesh.has(kind):
		return _mesh[kind]
	var out := []
	match kind:
		"ammo":                       # three magazines lying together
			for i in 3:
				var b := BoxMesh.new()
				b.size = Vector3(0.075, 0.05, 0.22)
				out.append([b, Transform3D(Basis(Vector3.UP, -0.16 + i * 0.16), Vector3(-0.1 + i * 0.1, 0.03, 0.0))])
			var p := BoxMesh.new()
			p.size = Vector3(0.34, 0.13, 0.16)
			out.append([p, Transform3D(Basis(), Vector3(0, 0.065, 0.2))])
		"grenade":
			for i in 2:
				var s := SphereMesh.new()
				s.radius = 0.055
				s.height = 0.13
				out.append([s, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(-0.08 + i * 0.16, 0.055, i * 0.05))])
				var c := CylinderMesh.new()
				c.top_radius = 0.018
				c.bottom_radius = 0.022
				c.height = 0.05
				out.append([c, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(-0.08 + i * 0.16, 0.08, 0.075 + i * 0.05))])
		"leaf":                       # a twig with seven big leaves
			for i in 7:
				var q := QuadMesh.new()
				q.size = Vector2(0.13, 0.26)
				var a := TAU * i / 7.0
				out.append([q, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 1.0 + 0.12 * (i % 3)), Vector3(sin(a) * 0.11, 0.02 * (i % 3), cos(a) * 0.11))])
		"armor":
			out.append([Plates._plate(0.24, 0.85, 0.34, 0.9), Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(0, -0.05, 0.05))])
	_mesh[kind] = out
	return out


## A soldier who falls sometimes leaves something; the armoured ones always leave their plates.
func from_body(u: Node) -> void:
	if u.kit.has("plates"):
		add("armor", u.global_position + Vector3(0.7, 0.2, 0.3))
	elif u.team == 0 and randf() < 0.22:
		add("ammo" if randf() < 0.65 else "grenade", u.global_position + Vector3(0.6, 0.2, -0.3))


# ---------------------------------------------------------------- the parachute
func drop(to: Vector3) -> void:
	if game.wire:
		game.wire.did("finds", "drop", [to])
	var n := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.17, 0.27, 0.13)
	var box := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.95, 0.6, 0.7)
	b.material = wood
	box.mesh = b
	box.position.y = 0.3
	n.add_child(box)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.86, 0.82, 0.70)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.9
	var top := MeshInstance3D.new()
	top.name = "Top"
	var s := SphereMesh.new()
	s.is_hemisphere = true
	s.radius = 2.3
	s.height = 1.9
	s.material = cloth
	top.mesh = s
	top.position.y = 4.2
	n.add_child(top)
	for i in 6:
		var a := TAU * i / 6.0
		var from := Vector3(cos(a) * 2.2, 4.25, sin(a) * 2.2)
		var line := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.012
		c.bottom_radius = 0.012
		c.height = from.distance_to(Vector3(0, 0.6, 0))
		c.material = wood
		line.mesh = c
		line.position = (from + Vector3(0, 0.6, 0)) * 0.5
		line.quaternion = Quaternion(Vector3.UP, (from - Vector3(0, 0.6, 0)).normalized())
		n.add_child(line)
	add_child(n)
	n.global_position = to + Vector3(5.0, 48.0, 3.0)
	_drops.append({"node": n, "to": to, "t": 0.0})


func _physics_process(dt: float) -> void:
	for d in _drops.duplicate():
		var n: Node3D = d["node"]
		d["t"] = float(d["t"]) + dt
		var to: Vector3 = d["to"]
		var h := n.global_position.y - to.y - FALL * dt
		if h <= 0.0:
			_drops.erase(d)
			n.queue_free()
			if game.wire == null or game.wire.host:
				game.mission._ammo_box(to)
			game.bank.play("break/wood", to, -4.0, 0.7)
			if game.fx:
				game.fx.impact(to + Vector3(0, 0.1, 0), Vector3.UP, "dirt", 0.8)
			continue
		n.global_position = Vector3(to.x + 5.0 * h / 48.0 + sin(float(d["t"]) * 0.9) * 0.5, to.y + h, to.z + 3.0 * h / 48.0)
		n.rotation = Vector3(sin(float(d["t"]) * 1.3) * 0.10, float(d["t"]) * 0.12, cos(float(d["t"]) * 1.1) * 0.10)
	_full_t = maxf(0.0, _full_t - dt)
	var me: Node = game.me
	if me == null or not me.active() or not game.playing:
		return
	for o in items:
		var p: Vector3 = o["pos"]
		if absf(p.y - me.global_position.y) < (1.3 if not o["kind"] in ["banana", "leaf"] else 3.4) and Vector2(p.x - me.global_position.x, p.z - me.global_position.z).length() < 1.15:
			if game.wire and not game.wire.host and fits(o["kind"]):          # a friend: the host gives it, so that only one of you gets it
				game.wire.take(o)
				return
			if _take(o["kind"]):
				(o["node"] as Node3D).queue_free()
				items.erase(o)
				if game.wire:
					game.wire.tell("found", [int(o["id"])])
				game.bank.play_flat("reload/rifle_b", 0.0, 1.15)
				return
			elif _full_t <= 0.0:
				_full_t = 6.0
				game.hud.note({"ammo": "Your pockets are full", "grenade": "You can't carry more grenades", "armor": "Your armour is still good", "banana": "Your pack is full of bananas", "leaf": "You have all the leaves you can carry"}[o["kind"]])


func _process(_dt: float) -> void:
	for o in items:
		if game.near_camera(o["pos"], 45.0):
			(o["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.09 + 0.07 * sin(game.clock * 3.5)


## Have you room for it?
func fits(kind: String) -> bool:
	var me: Node = game.me
	match kind:
		"ammo":
			return me.guns.any(func(s): return int(s["spare"]) < int(s["g"]["mag"]) * int(s["g"]["spare"]))
		"grenade":
			return me.grenades < int(me.kit.get("grenades", 0)) + 2
		"armor":
			return me.armor <= me.max_armor - 5.0
		"banana":
			return is_instance_valid(game.mission.get("troop")) and game.mission.troop.bananas < game.mission.troop.MOST
		"leaf":
			return is_instance_valid(game.mission.get("flash")) and game.mission.flash.leaves < game.mission.flash.MOST
	return true


func _take(kind: String) -> bool:
	var me: Node = game.me
	match kind:
		"ammo":
			var got := false
			for s in me.guns:
				var g: Dictionary = s["g"]
				var most := int(g["mag"]) * int(g["spare"])
				if int(s["spare"]) < most:
					s["spare"] = mini(most, int(s["spare"]) + int(g["mag"]) * (2 if s == me.gun() else 1))
					got = true
			if got:
				game.hud.note("Ammo")
			return got
		"grenade":
			if me.grenades >= int(me.kit.get("grenades", 0)) + 2:
				return false
			me.grenades += 1
			game.hud.note("A grenade")
			return true
		"armor":
			if me.armor > me.max_armor - 5.0:
				return false
			me.armor = minf(me.max_armor, me.armor + 45.0)
			game.hud.note("Armour plate")
			return true
		"leaf":
			return is_instance_valid(game.mission.get("flash")) and game.mission.flash.found_leaves()
		"banana":
			return is_instance_valid(game.mission.get("troop")) and game.mission.troop.found_bananas()
	return false
