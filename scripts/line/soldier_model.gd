extends RefCounted
## The people of "Hold the Line", made in code: our squad with their own faces, and Scorn's masked army.
##   const Soldiers := preload("res://scripts/line/soldier_model.gd")
##   var man := Soldiers.build("assault", 1, "desert", seed)      # cls: assault heavy scout engineer; look: a cloth of
##                                                                # models_mats.gd ("desert", "winter"...), "medic", "scorn"
##   Soldiers.animate(man, {"speed": 4.2, "move": Vector2(0, 1), "weapon": "rifle"}, delta)
##   Soldiers.prepare([["assault", 1, "desert", 0], ...])         # make them beforehand, on other threads
## The old soldiers (models_soldier.gd) stay as they are for the vehicle battles; this has the same way in, the same node
## names (Skeleton, Muzzle1, Muzzle2, CamTarget) and the same bones, so plates.gd and the thermal coat fit it too.
## One skinned mesh and one gun a person, one material a side, three levels of detail (see DETAIL). Every kind of person is
## built once and kept.
## The parts: soldier_rig.gd (bones), soldier_mesh.gd (sheets), soldier_body.gd (clothes, hands), soldier_head.gd,
## soldier_gear.gd, soldier_guns.gd, soldier_mats.gd (the shader), soldier_move.gd (how they move).

const R := preload("res://scripts/line/soldier_rig.gd")
const M := preload("res://scripts/line/soldier_mesh.gd")
const Body := preload("res://scripts/line/soldier_body.gd")
const Head := preload("res://scripts/line/soldier_head.gd")
const Gear := preload("res://scripts/line/soldier_gear.gd")
const Guns := preload("res://scripts/line/soldier_guns.gd")
const Mats := preload("res://scripts/line/soldier_mats.gd")
const Move := preload("res://scripts/line/soldier_move.gd")
const GD := preload("res://scripts/data/game_data.gd")

## Levels of detail: the coarser ones come in when edges this long (metres) are smaller than a pixel: about 11 and 36 m
## away on a 1920 wide screen, further on a sharper one or through a sight. This is the one place to change it.
const DETAIL := [0.0160, 0.0520]

## What they carry: [in the hands, slung or in a holster].
const CARRY := {"assault": ["rifle", ""], "medic": ["smg", ""], "heavy": ["lmg", "at_rocket"], "scout": ["sniper", "smg"], "engineer": ["carbine", ""]}
## Shapes of people: w chest, sh shoulders, hip, limb, belly, bust.
const SHAPES := {
	"m": {"w": 1.0, "sh": 1.0, "hip": 1.0, "limb": 1.0}, "b": {"w": 1.06, "sh": 1.04, "hip": 1.02, "limb": 1.07, "belly": 0.006}, "s": {"w": 0.95, "sh": 0.96, "hip": 0.98, "limb": 0.95},
	"f": {"w": 0.93, "sh": 0.93, "hip": 1.03, "limb": 0.92, "bust": 0.012}}
## Scorn's men: [shape, size].
const RANKS := [["m", 1.0], ["s", 0.975], ["b", 1.03], ["m", 1.045]]
## With no seed everybody in the squad still has a face of their own.
const FACES := {"assault": 0, "medic": 1, "scout": 2, "engineer": 5, "heavy": 7}

static var _meshes := {}
static var _guns := {}
static var _skin: Skin
static var _gun_skin: Skin
static var _sling_skin: Skin
static var _lock := Mutex.new()


# ================================================================= building
## Which person this is: [key, class, look, cloth, face or -1, shape, size].
static func _who(cls: String, team: int, look: String, seed_: int) -> Dictionary:
	if not CARRY.has(cls):
		cls = "assault"
	var scorn := look == "scorn" or (team == 0 and not Mats.K.CAMOS.has(look))
	var medic := look.begins_with("medic")
	var cloth := "scorn" if scorn else ("desert" if medic or not Mats.K.CAMOS.has(look) else look)
	if medic and look.contains(":"):
		cloth = look.get_slice(":", 1)
	var o := {"cls": cls, "kit": "medic" if medic else cls, "scorn": scorn, "cloth": cloth}
	if scorn:
		var r: Array = RANKS[absi(seed_) % RANKS.size()]
		o["shape"] = r[0]
		o["size"] = r[1]
		o["face"] = -1
	else:
		var f := (absi(seed_) * 3 + int(FACES[o["kit"]])) % Head.PEOPLE.size() if seed_ > 0 else int(FACES[o["kit"]])
		o["face"] = f
		o["shape"] = Head.PEOPLE[f]["body"]
		o["size"] = Head.PEOPLE[f]["tall"]
	o["key"] = "%s|%s|%d|%s" % [o["kit"], "scorn" if scorn else "", o["face"], o["shape"]]
	return o


static func build(cls: String, team: int, look: String, seed_ := 0) -> Node3D:
	var w := _who(cls, team, look, seed_)
	var made: Dictionary = _person(w)
	var root := Node3D.new()
	root.name = cls
	var sk := Skeleton3D.new()
	sk.name = "Skeleton"
	for i in R.COUNT:
		sk.add_bone(R.NAMES[i])
		sk.set_bone_parent(i, R.PARENT[i])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, R.rest_at(i)))
	# the places of the class's own two weapons, under their old names
	var held: Array = GD.CLASSES[w["cls"]]["weapons"]
	for id: String in held:
		if Guns.INFO.has(id):
			for q: Array in [["W_", R.RECOIL, Guns.info(id)["at"]], ["S_", R.SPINE, Vector3(0, 0.24, 0.19)]]:
				var i := sk.add_bone(str(q[0]) + id)
				sk.set_bone_parent(i, q[1])
				sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, q[2]))
	sk.reset_bone_poses()
	root.add_child(sk)
	if _skin == null:
		_skin = Skin.new()
		var g := R.bind_pose()
		for i in R.COUNT:
			_skin.add_bind(i, g[i].affine_inverse())
		_gun_skin = Skin.new()
		_gun_skin.add_bind(R.HOLD, Transform3D.IDENTITY)
		_sling_skin = Skin.new()
		_sling_skin.add_bind(R.SLING, Transform3D.IDENTITY)
	var mat := Mats.of(w["cloth"], team)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = made["mesh"]
	mesh.skin = _skin
	mesh.material_override = mat
	sk.add_child(mesh)
	mesh.skeleton = NodePath("..")
	var gun := MeshInstance3D.new()
	gun.name = "Gun"
	gun.skin = _gun_skin
	gun.material_override = mat
	sk.add_child(gun)
	gun.skeleton = NodePath("..")
	var slung := MeshInstance3D.new()
	slung.name = "Slung"
	slung.skin = _sling_skin
	slung.material_override = mat
	sk.add_child(slung)
	slung.skeleton = NodePath("..")
	for n: String in ["Muzzle1", "Muzzle2", "CamTarget"]:
		var k := Marker3D.new()
		k.name = n
		root.add_child(k)
	(root.get_node("CamTarget") as Node3D).position = Vector3(0.35, 1.6, 0)
	var size: float = w["size"]
	sk.scale = Vector3.ONE * size
	var a := Move.bind(root, sk, gun, slung, w["kit"], team, seed_, made["pack"], size)
	root.set_meta("take", _take)
	root.set_meta("tris", (made["tris"] as Array)[0] + (gun_mesh(CARRY[w["kit"]][0]).get_meta("tris") as Array)[0])
	_take(a, CARRY[w["kit"]][0])
	Move.animate(a, {}, 0.016)
	return root


## Another gun in the hands; the other one of the pair goes on the back.
static func _take(a: Move.Rig, id: String) -> void:
	a.gun.mesh = gun_mesh(id)
	Move.arm_with(a, id)
	var pair: Array = CARRY[a.cls]
	var back := ""
	if a.team == 1 or a.cls != "heavy":
		if pair[1] != "":
			back = pair[1] if id != pair[1] else pair[0]
	elif id == "at_rocket":
		back = "smg"                          # the rocket soldier's other gun
	elif id == "smg":
		back = "at_rocket"
	a.slung.visible = back != ""
	if back != "":
		a.slung.mesh = gun_mesh(back)
		var t := Gear.sling_at(back, a.pack)
		a.sk.set_bone_pose_position(R.SLING, t.origin)
		a.sk.set_bone_pose_rotation(R.SLING, t.basis.get_rotation_quaternion())


## st: see soldier_move.gd. Harmless when something is missing.
static func animate(model: Node3D, st: Dictionary, delta: float) -> void:
	if model != null:
		Move.animate(model.get_meta("rig"), st, delta)


static func gun_mesh(id: String) -> ArrayMesh:
	id = Guns.ALIAS.get(id, id)
	_lock.lock()
	var have: ArrayMesh = _guns.get(id)
	_lock.unlock()
	if have:
		return have
	var b := M.Buf.new()
	Guns.add(b, id, 0)
	b.bake(0.010, 0.55)
	var m := b.finish(id, DETAIL, 1.2)
	_lock.lock()
	_guns[id] = m
	_lock.unlock()
	return m


static func _person(w: Dictionary) -> Dictionary:
	var key: String = w["key"]
	_lock.lock()
	var have: Dictionary = _meshes.get(key, {})
	_lock.unlock()
	if not have.is_empty():
		return have
	var b := M.Buf.new()
	var bd: Dictionary = (SHAPES[w["shape"]] as Dictionary).duplicate()
	var pack: float
	if w["scorn"]:
		pack = Gear.dress_scorn(b, w["cls"], bd)
	else:
		pack = Gear.dress(b, w["kit"], bd, Head.PEOPLE[w["face"]])
	b.bake()
	var made := {"mesh": b.finish(key, DETAIL), "tris": [b.tris(0), b.tris(1), b.tris(2)], "pack": pack}
	_lock.lock()
	_meshes[key] = made
	_lock.unlock()
	return made


## Make these people before they're needed: a list of [cls, team, look, seed]. Works on all cores; blocks until done.
static func prepare(list: Array) -> void:
	for t: String in ["fold", "camo", "weave", "grit"]:
		Mats.tex(t)
	R.bind_pose()
	var todo := {}
	for q: Array in list:
		var w := _who(q[0], q[1], q[2], q[3] if q.size() > 3 else 0)
		if not _meshes.has(w["key"]):
			todo[w["key"]] = w
	var ws := todo.values()
	if ws.size() < 2:
		for w: Dictionary in ws:
			_person(w)
		return
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void: _person(ws[i]), ws.size())
	WorkerThreadPool.wait_for_group_task_completion(id)
