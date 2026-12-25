extends RefCounted
## The people of "Hold the Line", made in code: our squad with their own faces, and Scorn's masked army.
##   const Soldiers := preload("res://scripts/line/soldier_model.gd")
##   var man := Soldiers.build("assault", 1, "desert", seed)      # cls: assault heavy scout engineer; look: a cloth of
##                                                                # models_mats.gd ("desert", "winter"...), "medic",
##                                                                # "medic:winter", "scorn", "scorn:face" (mask off), "scorn:armor",
##                                                                # "marshal", "falconer", "colonel", "admiral", "scorn_boss"
##   Soldiers.animate(man, {"speed": 4.2, "move": Vector2(0, 1), "weapon": "rifle"}, delta)
##   Soldiers.prepare([["assault", 1, "desert", 0], ...])         # make them beforehand, on other threads
## The old soldiers (models_soldier.gd) stay as they are for the vehicle battles; this has the same way in, the same node
## names (Skeleton, Muzzle1, Muzzle2, CamTarget) and the same bones, so plates.gd and the thermal coat fit it too.
## One skinned mesh and one gun a person, one material a side, three levels of detail (see DETAIL). Every kind of person is
## built once and kept.
## The parts: soldier_rig.gd (bones), soldier_mesh.gd (sheets), soldier_body.gd (clothes, hands), soldier_head.gd,
## soldier_gear.gd, soldier_guns.gd, soldier_mats.gd (the shader), soldier_move.gd (how they move).

const Crew := preload("res://scripts/crew.gd")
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
const CARRY := {"marshal": ["", ""], "scorn_boss": ["", ""], "falconer": ["", ""], "colonel": ["", ""], "admiral": ["", ""], "assault": ["rifle", ""], "medic": ["smg", ""], "heavy": ["lmg", "at_rocket"], "scout": ["sniper", "smg"], "engineer": ["carbine", ""]}
## The villains with faces, as on the wall map.
const FACED := {"marshal": Head.MARSHAL, "scorn_boss": Head.BOSS, "falconer": Head.FALCONER, "colonel": Head.COLONEL, "admiral": Head.ADMIRAL}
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
	if FACED.has(look):
		var d: Dictionary = FACED[look]
		return {"cls": "assault", "kit": look, "scorn": false, "cloth": "scorn", "shape": d["body"], "size": d["tall"], "face": -1, "key": look}
	var scorn := look.begins_with("scorn") or (team == 0 and not Mats.K.CAMOS.has(look))
	var medic := look.begins_with("medic")
	var cloth := "scorn" if scorn else ("desert" if medic or not Mats.K.CAMOS.has(look) else look)
	if medic and look.contains(":"):
		cloth = look.get_slice(":", 1)
	var o := {"cls": cls, "kit": "medic" if medic else cls, "scorn": scorn, "cloth": cloth, "steel": look == "scorn:armor"}
	if scorn:
		var r: Array = RANKS[absi(seed_) % RANKS.size()]
		o["shape"] = r[0]
		o["size"] = r[1]
		o["face"] = absi(seed_) % Head.PEOPLE.size() if look == "scorn:face" else -1
	else:
		var f := (absi(seed_) * 3 + int(FACES[o["kit"]])) % Head.PEOPLE.size() if seed_ > 0 else int(FACES[o["kit"]])
		o["face"] = f
		o["shape"] = Head.PEOPLE[f]["body"]
		o["size"] = Head.PEOPLE[f]["tall"]
	o["key"] = "%s|%s|%d|%s%s" % [o["kit"], "scorn" if scorn else "", o["face"], o["shape"], "|steel" if o["steel"] else ""]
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
	a.mesh = mesh
	root.set_meta("take", _take)
	root.set_meta("strap", _strap)
	root.set_meta("back", Gear.back_at)
	root.set_meta("tie", _tie)
	root.set_meta("tris", made["tris"])
	_take(a, CARRY[w["kit"]][0])
	Move.animate(a, {}, 0.016)
	return root


## Another gun in the hands; the other one of the pair goes on the back.
static func _take(a: Move.Rig, id: String) -> void:
	if id == "":
		a.gun.visible = false
		a.slung.visible = false
		return
	a.gun.visible = true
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


## The strap the gun hangs on while his hands are free, made the first time it's needed.
static func _strap(a: Move.Rig) -> void:
	var side := 1.0 if a.slung.visible else -1.0
	var key := "strap|%s|%d" % [a.mesh.mesh.resource_name, side]
	if not _guns.has(key):
		_guns[key] = Gear.sling_strap(a.mesh.mesh.surface_get_arrays(0), side)
	if a.strap == null:
		a.strap = MeshInstance3D.new()
		a.strap.name = "Strap"
		a.strap.skin = _skin
		a.strap.material_override = a.mesh.material_override
		a.strap.layers = a.mesh.layers
		a.sk.add_child(a.strap)
		a.strap.skeleton = NodePath("..")
	a.strap.mesh = _guns[key]


## The white strap round the wrists of somebody you've caught.
static func _tie(a: Move.Rig) -> void:
	if not _guns.has("tie"):
		var b := M.Buf.new()
		b.mat(M.HARD, Color(0.90, 0.90, 0.88), 0.45)
		b.lods([2, 1], [])
		var rows := []
		for q: Array in [[0.0, -0.005], [0.0022, -0.004], [0.0022, 0.004], [0.0, 0.005]]:
			var r := PackedVector3Array()
			for j in 24:
				var t := TAU * j / 24.0
				var c := cos(t)
				r.append(Vector3(signf(c) * 0.034 + c * (0.033 + float(q[0])), sin(t) * (0.031 + float(q[0])) - 0.004 * (1.0 - absf(c)), q[1]))
			rows.append(r)
		b.grid(rows, true)
		b.pad(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.010, 0.0275, 0.0)), 0.012, 0.012, 0.007, 0.002)
		b.cord(PackedVector3Array([Vector3(0.012, 0.034, 0.0), Vector3(0.030, 0.050, 0.004), Vector3(0.052, 0.058, 0.010)]), 0.0022, 4)
		_guns["tie"] = b.finish("tie", DETAIL, 1.2)
	a.gun.mesh = _guns["tie"]
	a.gun.visible = true
	a.slung.visible = false


## The names models.gd uses, so a script can change over by changing its preload.
static func build_soldier(cls: String, team: int, look: String, seed_ := 0) -> Node3D:
	return build(cls, team, look, seed_)


static func animate_soldier(model: Node3D, st: Dictionary, delta: float) -> void:
	animate(model, st, delta)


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
	match str(w["kit"]):
		"marshal":
			Gear.dress_marshal(b, bd)
		"scorn_boss":
			Gear.dress_boss(b, bd)
		"falconer":
			Gear.dress_falconer(b, bd)
		"colonel":
			Gear.dress_colonel(b, bd)
		"admiral":
			Gear.dress_admiral(b, bd)
	if FACED.has(w["kit"]):
		pass
	elif w["scorn"]:
		pack = Gear.dress_scorn(b, w["cls"], bd, Head.PEOPLE[w["face"]] if int(w["face"]) >= 0 else {}, w["steel"])
	else:
		pack = Gear.dress(b, w["kit"], bd, Head.PEOPLE[w["face"]])
	b.bake()
	var made := {"mesh": b.finish(key, DETAIL), "tris": [b.tris(0), b.tris(1), b.tris(2)], "pack": pack}
	_lock.lock()
	_meshes[key] = made
	_lock.unlock()
	return made


## Everybody who can turn up on Scorn's side, for prepare().
static func scorns() -> Array:
	var o := []
	for c: String in ["assault", "heavy", "scout", "engineer"]:
		for i in RANKS.size():
			o.append([c, 0, "scorn", i])
	for i in RANKS.size():
		o.append(["heavy", 0, "scorn:armor", i])
	return o


## Make these people before they're needed: a list of [cls, team, look, seed]. Works on all cores; blocks until done.
static func prepare(list: Array) -> void:
	for t: String in ["fold", "camo", "weave", "grit"]:
		Mats.tex(t)
	for w: Array in CARRY.values():
		for id: String in w:
			if id != "":
				gun_mesh(id)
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
	var id := Crew.start(func(i: int) -> void: _person(ws[i]), ws.size(), "soldiers", false)
	WorkerThreadPool.wait_for_group_task_completion(id)
