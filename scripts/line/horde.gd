extends Node3D
## Hundreds of Scorn's soldiers at once, for the end of the story: they run up the mountain roads in columns, with trucks between
## them. They're too many to be real soldiers: every group is one picture that runs in step (the soldiers' own far-away shape,
## in eight moments of a stride). They don't shoot; the ones who do are real (mission_fortress sends those).
##   setup(game, ways, each)      ways: roads as lists of points; each: how many people a road
##   fall(p, r) -> int            whoever is within r is thrown up and gone; trucks burn
##   left() -> int                how many are still coming     front() -> how close the nearest is to the end of its road (0..1)

const Soldiers := preload("res://scripts/line/soldier_model.gd")
const TruckModel := "res://scripts/line/truck_model.gd"
const POSES := 8
const RUN := 3.9
const ROWS := 4                       # abreast
const GAP := 1.45
const SLOT := 17.0                    # at the end of its road every group has its own place in the column

static var _poses: Array = []        # [kind][pose] -> Mesh
static var _mats: Array = []

var game: Node
var groups: Array = []               # {mm, node, way, len, s: [], off: [], alive: [], phase}
var trucks: Array = []               # {node, way, len, s, up}
var pace := 1.0
var _t := 0.0
var _home := false
var _flying: Array = []              # {node, p, v, spin, t}
var _tick := 0


func setup(g: Node, ways: Array, each := 60) -> void:
	game = g
	_bake()
	var tm := load(TruckModel) as GDScript
	for w in ways:
		var way := PackedVector3Array(w)
		var total := 0.0
		for i in way.size() - 1:
			total += way[i].distance_to(way[i + 1])
		var n := each
		var k := 0
		while n > 0:
			var here := mini(20, n)
			n -= here
			var mmi := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _poses[k % _poses.size()][0]
			mm.instance_count = here
			mmi.multimesh = mm
			mmi.material_override = _mats[k % _mats.size()]
			mmi.layers = 4
			mmi.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 300, 800))
			add_child(mmi)
			var gr := {"mm": mm, "node": mmi, "kind": k % _poses.size(), "way": way, "len": total, "s": PackedFloat32Array(), "off": PackedFloat32Array(), "y": PackedFloat32Array(), "alive": PackedByteArray(), "phase": k * 3 % POSES, "stop": total - k * SLOT}
			for i in here:
				gr["s"].append(-float(k) * 11.5 - float(i / ROWS) * GAP * 1.25 + randf_range(-0.35, 0.35))
				gr["off"].append((float(i % ROWS) - (ROWS - 1) * 0.5) * GAP + randf_range(-0.3, 0.3))
				gr["y"].append(-999.0)
				gr["alive"].append(1)
			groups.append(gr)
			k += 1
			if k % 2 == 0:                    # a truck after every second group
				var tn: Node3D = tm.build()
				add_child(tn)
				trucks.append({"node": tn, "way": way, "len": total, "s": -float(k) * 11.5 + 5.0, "up": true, "stop": total - k * SLOT + 3.6})


## Whoever is left has had enough: they turn round and run home.
func flee() -> void:
	_home = true
	pace = 1.5


## So many metres further along, all of them (they were on their way before you saw them).
func ahead(d: float) -> void:
	for gr in groups:
		var s: PackedFloat32Array = gr["s"]
		for i in s.size():
			s[i] += d
		gr["s"] = s
	for t in trucks:
		t["s"] = float(t["s"]) + d


## The far-away shape of a soldier, bent into eight moments of a run: the lowest level of detail of the real one, skinned here.
static func _bake() -> void:
	if not _poses.is_empty():
		return
	for q in [["assault", "scorn", 0], ["heavy", "scorn:armor", 1], ["scout", "scorn", 2]]:
		var man: Node3D = Soldiers.build(q[0], 0, q[1], q[2])
		var sk: Skeleton3D = man.get_node("Skeleton")
		var body: MeshInstance3D = null
		for c in man.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			if mi.mesh is ArrayMesh and mi.skin != null and (body == null or (mi.mesh as ArrayMesh).surface_get_array_len(0) > (body.mesh as ArrayMesh).surface_get_array_len(0)):
				body = mi
		var arr: Array = body.mesh.surface_get_arrays(0)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var sd: Dictionary = RenderingServer.mesh_get_surface(body.mesh.get_rid(), 0)
		var lods: Array = sd.get("lods", [])
		if not lods.is_empty():
			var raw: PackedByteArray = lods[-1]["index_data"]
			var wide: bool = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
			idx = PackedInt32Array()
			var step := 4 if wide else 2
			for i in raw.size() / step:
				idx.append(raw.decode_u32(i * 4) if wide else raw.decode_u16(i * 2))
		# only the corners that are used
		var map := {}
		var use := PackedInt32Array()
		var inds := PackedInt32Array()
		for i in idx:
			if not map.has(i):
				map[i] = use.size()
				use.append(i)
			inds.append(map[i])
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / vs.size()
		var made := []
		var st := {"speed": 5.0, "move": Vector2(0, 1), "aim": 0.0, "weapon": "rifle", "sprint": true}
		for i in 30:
			Soldiers.animate(man, st, 1.0 / 30.0)
		for p in POSES:
			for i in 3:
				Soldiers.animate(man, st, 0.72 / POSES / 3.0)
			var tf: Array[Transform3D] = []
			for b in body.skin.get_bind_count():
				var bi := body.skin.get_bind_bone(b)
				if bi < 0:
					bi = sk.find_bone(body.skin.get_bind_name(b))
				tf.append(sk.get_bone_global_pose(bi) * body.skin.get_bind_pose(b))
			var nv := PackedVector3Array()
			var nn := PackedVector3Array()
			for i in use:
				var v := Vector3.ZERO
				var n := Vector3.ZERO
				for w in per:
					var k: float = weights[i * per + w]
					if k > 0.0:
						var t := tf[bones[i * per + w]]
						v += t * vs[i] * k
						n += t.basis * ns[i] * k
				nv.append(v)
				nn.append(n.normalized())
			var out := []
			out.resize(Mesh.ARRAY_MAX)
			out[Mesh.ARRAY_VERTEX] = nv
			out[Mesh.ARRAY_NORMAL] = nn
			out[Mesh.ARRAY_INDEX] = inds
			for key in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				if arr[key] == null:
					continue
				match typeof(arr[key]):
					TYPE_PACKED_COLOR_ARRAY:
						var c := PackedColorArray()
						for i in use:
							c.append(arr[key][i])
						out[key] = c
					TYPE_PACKED_VECTOR2_ARRAY:
						var c := PackedVector2Array()
						for i in use:
							c.append(arr[key][i])
						out[key] = c
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
			made.append(m)
		_poses.append(made)
		var plain := StandardMaterial3D.new()          # (from this far away cloth is just grey, and the helmets darker)
		plain.albedo_color = Color(0.20, 0.205, 0.22)
		plain.roughness = 0.85
		_mats.append(plain)
		man.free()


static func _on(way: PackedVector3Array, s: float) -> Array:
	s = maxf(0.0, s)
	for i in way.size() - 1:
		var l := way[i].distance_to(way[i + 1])
		if s <= l or i == way.size() - 2:
			var d := (way[i + 1] - way[i]) / maxf(l, 0.001)
			return [way[i] + d * minf(s, l), d]
		s -= l
	return [way[0], Vector3.FORWARD]


func _physics_process(dt: float) -> void:
	if game == null:
		return
	_t += dt
	_tick += 1
	var v := RUN * pace
	var frame := int(_t * POSES / 0.72 * pace)
	for gi in groups.size():
		var g: Dictionary = groups[gi]
		var mm: MultiMesh = g["mm"]
		mm.mesh = _poses[g["kind"]][(frame + int(g["phase"])) % POSES]
		var s: PackedFloat32Array = g["s"]
		var off: PackedFloat32Array = g["off"]
		var y: PackedFloat32Array = g["y"]
		var alive: PackedByteArray = g["alive"]
		var way: PackedVector3Array = g["way"]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i in s.size():
			if alive[i] == 0:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
				continue
			s[i] = s[i] - v * dt if _home else minf(float(g["stop"]) - float(i / ROWS) * 1.5, s[i] + v * dt)
			if s[i] < 0.0:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
				continue
			var a := _on(way, s[i])
			var d: Vector3 = a[1]
			var p: Vector3 = a[0] + Vector3(-d.z, 0, d.x) * off[i]
			if y[i] < -900.0 or (_tick + i + gi) % 12 == 0:
				y[i] = game.level.ground_at(p.x, p.z)
			p.y = lerpf(p.y, y[i], 1.0 if absf(y[i] - p.y) < 3.0 else 0.0)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z) + (PI if _home else 0.0)), p))
			lo = lo.min(p)
			hi = hi.max(p)
		g["s"] = s
		g["y"] = y
		var mi := g["node"] as MultiMeshInstance3D            # only where they are: else all of them are drawn into every shadow map
		mi.visible = lo.x < INF
		if mi.visible:
			mi.custom_aabb = AABB(lo - Vector3(2, 1, 2), hi - lo + Vector3(4, 4, 4))
	for t in trucks:
		if not t["up"] or _home:
			continue
		t["s"] = minf(minf(float(t["stop"]), float(t["len"]) - 9.0), float(t["s"]) + v * dt)
		var n: Node3D = t["node"]
		n.visible = float(t["s"]) > 0.0
		var a := _on(t["way"], t["s"])
		var d: Vector3 = a[1]
		var p: Vector3 = a[0]
		p.y = game.level.ground_at(p.x, p.z)
		n.global_position = p
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 3.0))
		n.rotation.x = lerp_angle(n.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()), minf(1.0, dt * 3.0))          # the roads climb
	for f in _flying.duplicate():
		f["t"] = float(f["t"]) + dt
		f["v"] = (f["v"] as Vector3) - Vector3(0, 12.0, 0) * dt
		f["p"] = (f["p"] as Vector3) + (f["v"] as Vector3) * dt
		var n: Node3D = f["node"]
		n.global_position = f["p"]
		n.rotation += (f["spin"] as Vector3) * dt
		if float(f["t"]) > 1.4:
			_puff(f["p"], 3)
			n.queue_free()
			_flying.erase(f)


func _puff(p: Vector3, n: int) -> void:
	if game.fx:
		for i in n:
			game.fx._puff(p + Vector3(randf_range(-0.4, 0.4), 0.4, randf_range(-0.4, 0.4)), Vector3(randf_range(-0.8, 0.8), 0.9, randf_range(-0.8, 0.8)), Color(0.7, 0.66, 0.6, 0.5), 0.3, 1.5, 0.9, 0.2, 2.0, 0.0, 1.0)


func fall(p: Vector3, r: float) -> int:
	var n := 0
	for g in groups:
		var mm: MultiMesh = g["mm"]
		var alive: PackedByteArray = g["alive"]
		for i in alive.size():
			if alive[i] == 0 or float(g["s"][i]) < 0.0:
				continue
			var q := mm.get_instance_transform(i).origin
			if q.distance_to(p) > r:
				continue
			alive[i] = 0
			n += 1
			if Settings.blood and _flying.size() < 46:             # some of them you see fly; the rest are gone in the dust
				var mi := MeshInstance3D.new()
				mi.mesh = _poses[g["kind"]][(i * 3) % POSES]
				mi.material_override = _mats[g["kind"]]
				mi.layers = 4
				add_child(mi)
				var away := (q - p) * Vector3(1, 0, 1)
				_flying.append({"node": mi, "p": q + Vector3(0, 0.3, 0), "v": away.normalized() * randf_range(3.0, 8.0) + Vector3(0, randf_range(6.0, 11.0), 0), "spin": Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4)), "t": 0.0})
		g["alive"] = alive
	for t in trucks:
		if t["up"] and (t["node"] as Node3D).global_position.distance_to(p) < r + 3.0 and float(t["s"]) > 0.0:
			t["up"] = false
			n += 8
			(load(TruckModel) as GDScript).set_wrecked(t["node"])
			if game.fx:
				game.fx.wreck_fire((t["node"] as Node3D).global_position + Vector3(0, 1.3, 0), 1.6, 3600.0)
	return n


func left() -> int:
	var n := 0
	for g in groups:
		for a in g["alive"]:
			n += int(a)
	return n


func front() -> float:
	var best := 0.0
	for g in groups:
		for i in g["alive"].size():
			if g["alive"][i] == 1:
				best = maxf(best, float(g["s"][i]) / float(g["len"]))
	return best
