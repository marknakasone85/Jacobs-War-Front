extends Node3D
const Old := preload("res://scripts/battle/models.gd")
const New := preload("res://scripts/line/soldier_model.gd")
const Light := preload("res://scripts/line/town_light.gd")
var cam: Camera3D
var men: Array[Node3D] = []

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.substr(k.length() + 3)
	return d

func put(cls: String, team: int, seed_: int, pos: Vector3, turn: float, st: Dictionary, secs := 1.2) -> Node3D:
	var m := New.build(cls, team, str(st.get("look", "scorn" if team == 0 else "desert")), seed_)
	m.position = pos
	m.rotation.y = turn
	add_child(m)
	var n := int(secs * 60.0)
	for i in n:
		New.animate(m, st, 1.0 / 60.0)
	men.append(m)
	return m

func clear() -> void:
	for m in men:
		m.free()
	men.clear()

func look(from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.look_at_from_position(from, to)
	cam.fov = fov

func _ready() -> void:
	if "--check" in OS.get_cmdline_user_args():
		_check()
		get_tree().quit()
		return
	var we := WorldEnvironment.new()
	we.environment = Light.environment(1)
	add_child(we)
	var sun := Light.sun(1)
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.light_color = Color(1.0, 0.94, 0.86)
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.5, 0.47, 0.42)
	fl.material_override = mt
	add_child(fl)
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	for v in _arg("views", "stand").split(","):
		await call("_v_" + v)
	OS.kill(OS.get_process_id())

func _v_stand() -> void:
	clear()
	put("assault", 1, 0, Vector3(-1.5, 0, 0), PI - 0.6, {})
	put("heavy", 0, 0, Vector3(-0.3, 0, 0), PI + 0.9, {})
	put("assault", 1, 1, Vector3(0.9, 0, 0), -PI * 0.5, {})
	put("engineer", 0, 1, Vector3(2.0, 0, 0), 0.4, {"aim": 0.0})
	look(Vector3(0.1, 1.35, 5.0), Vector3(0.1, 0.95, 0), 36)
	await _shot("stand")
	look(Vector3(-1.2, 1.55, 1.7), Vector3(-1.45, 1.35, 0), 42)
	await _shot("stand2")
	clear()
	var c := ["assault", "medic", "heavy", "scout", "engineer"]
	for i in 5:
		put("assault" if c[i] == "medic" else c[i], 1, 0, Vector3(i * 1.0 - 2.0, 0, 0), PI - 0.35, {"look": "medic" if c[i] == "medic" else "desert", "weapon": New.CARRY[c[i]][0], "aim": 0.0})
	look(Vector3(0, 1.3, 4.4), Vector3(0, 0.93, 0), 36)
	await _shot("us")
	for m in men:
		m.rotation.y += PI
	await _shot("us_back")
	clear()
	for i in 4:
		put(["assault", "heavy", "scout", "engineer"][i], 0, i, Vector3(i * 1.0 - 1.5, 0, 0), PI + 0.25, {"weapon": ["rifle", "lmg", "sniper", "smg"][i], "aim": 0.0})
	await _shot("them")
	for m in men:
		m.rotation.y += PI
	await _shot("them_back")
	clear()

func _v_close() -> void:
	var c := ["assault", "medic", "heavy", "scout", "engineer"]
	for i in 5:
		put("assault" if c[i] == "medic" else c[i], 1, 0, Vector3(i * 1.0 - 2.0, 0, 0), PI, {"look": "medic" if c[i] == "medic" else "desert", "weapon": New.CARRY[c[i]][0], "aim": 0.0})
	for i in 5:
		look(Vector3(i - 2.25, 1.62, 1.35), Vector3(i - 2.0, 1.42, 0), 40)
		await _shot("close_%d" % i)
	clear()
	for i in 4:
		put(["assault", "heavy", "scout", "engineer"][i], 0, i, Vector3(i * 1.0 - 1.5, 0, 0), PI + 0.35, {"weapon": ["rifle", "lmg", "sniper", "smg"][i], "aim": 0.0})
	for i in 4:
		look(Vector3(i - 1.75, 1.62, 1.35), Vector3(i - 1.5, 1.42, 0), 40)
		await _shot("closes_%d" % i)
	clear()

func _v_villains() -> void:
	put("assault", 0, 0, Vector3(-0.9, 0, 0), PI - 0.3, {"look": "marshal"})
	put("assault", 0, 0, Vector3(0.0, 0, 0), PI + 0.3, {"look": "scorn_boss"})
	put("assault", 0, 0, Vector3(0.9, 0, 0), PI - 0.2, {"look": "marshal", "captive": true})
	put("assault", 0, 0, Vector3(1.8, 0, 0), PI + 0.4, {"look": "scorn_boss", "captive": true, "speed": 1.4})
	put("assault", 0, 0, Vector3(-1.9, 0, 0), PI + 0.4, {"captive": true, "speed": 1.4})
	look(Vector3(0, 1.3, 4.6), Vector3(0, 0.93, 0), 38)
	await _shot("villains")
	look(Vector3(-1.05, 1.66, 0.9), Vector3(-0.9, 1.58, 0), 34)
	await _shot("marshal")
	look(Vector3(0.12, 1.70, 0.9), Vector3(0.0, 1.62, 0), 34)
	await _shot("boss")
	look(Vector3(0.7, 1.35, 1.1), Vector3(0.9, 1.05, 0), 42)
	await _shot("tie")
	clear()
	for i in 6:
		put("assault", 0, i, Vector3(-3.4 + i * 1.35, 0, 0), PI - 0.7, {"flying": true}, 0.2 + i * 0.3)
	look(Vector3(0, 1.3, 6.4), Vector3(0, 0.95, 0), 42)
	await _shot("fly")
	clear()

func _v_walk() -> void:
	for i in 6:
		put("assault", 1, i, Vector3(-3.0 + i * 1.2, 0, 0), -PI * 0.5, {"speed": 4.2, "move": Vector2(0, 1)}, 2.0 + i * 0.7 / 6.0)
	look(Vector3(0, 1.1, 7.5), Vector3(0, 0.9, 0), 34)
	await _shot("run")
	clear()
	for i in 6:
		put("assault", 0, i, Vector3(-3.0 + i * 1.2, 0, 0), -PI * 0.5, {"speed": 1.4, "move": Vector2(0, 1), "aim": 0.0}, 2.0 + i * 1.05 / 6.0)
	await _shot("walk")
	clear()
	for i in 6:
		put("scout", 1, i, Vector3(-3.0 + i * 1.2, 0, 0), -PI * 0.5, {"speed": 6.2, "move": Vector2(0, 1), "sprint": true}, 2.0 + i * 0.56 / 6.0)
	await _shot("sprint")
	clear()
	for i in 6:
		put("assault", 1, i, Vector3(-3.0 + i * 1.2, 0, 0), -PI * 0.5, {"speed": 2.0 if i > 1 else 0.0, "move": Vector2(0, 1), "crouch": 1.0 if i != 1 else 0.5}, 2.0 + i * 0.7 / 6.0)
	await _shot("crouch")
	clear()

func _v_poses() -> void:
	var a := [{"dead": true, "seed": 0}, {"dead": true, "seed": 1}, {"dead": true, "seed": 2}, {"dead": true, "seed": 3}, {"dead": true, "seed": 4}, {"downed": true}, {"downed": true, "gentle": true}, {"dead": true, "gentle": true}]
	for i in 8:
		put("assault", 1 if i % 2 == 0 else 0, i, Vector3((i % 4) * 2.2 - 3.3, 0, -(i / 4) * 2.4), PI - 0.6, a[i], 3.0)
	look(Vector3(0, 2.6, 6.0), Vector3(0, 0.3, -1.0), 50)
	await _shot("lie")
	look(Vector3(-2.0, 2.0, 3.0), Vector3(-2.2, 0.2, 0.0), 50)
	await _shot("lie_a")
	look(Vector3(2.4, 2.0, 3.0), Vector3(2.2, 0.2, 0.0), 50)
	await _shot("lie_b")
	look(Vector3(-2.0, 1.6, 0.8), Vector3(-2.2, 0.4, -2.4), 50)
	await _shot("lie_c")
	look(Vector3(2.4, 1.6, 0.8), Vector3(2.2, 0.4, -2.4), 50)
	await _shot("lie_d")
	clear()
	for i in 6:
		put("assault", 1, i, Vector3(-3.4 + i * 1.35, 0, 0), PI - 0.7, {"reload": 0.15 + i * 0.15}, 0.4)
	for i in 6:
		put("assault", 1, i, Vector3(-3.4 + i * 1.35, 0, -1.8), PI - 0.7, {"throw": 0.15 + i * 0.13}, 0.4)
	look(Vector3(0, 1.9, 6.4), Vector3(0, 0.8, -0.6), 42)
	await _shot("act")
	clear()
	for i in 6:
		put("assault", 1, i, Vector3(-3.4 + i * 1.35, 0, 0), PI - 0.7, [{"help": true, "crouch": 1.0}, {"aim_pitch": 0.8}, {"aim_pitch": -0.8}, {"air": true}, {"speed": 4.2, "move": Vector2(1, 0)}, {"speed": 3.4, "move": Vector2(0, -1)}][i], 1.4)
	await _shot("act2")
	clear()

func _shot(n: String) -> void:
	for i in 4:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(_arg("shots") + "/" + n + ".png")


# ================================================================= the check
const R := preload("res://scripts/line/soldier_rig.gd")
const Move := preload("res://scripts/line/soldier_move.gd")
const Guns := preload("res://scripts/line/soldier_guns.gd")
const Body := preload("res://scripts/line/soldier_body.gd")
const Plates := preload("res://scripts/line/plates.gd")
var fails := 0
var _pts := {}                      # mesh -> [points, bones, weights]


func _say(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])


## The skin as the graphics card draws it now: every n-th point, in the soldier's space.
func _skinned(m: Node3D, n := 5, which := "Mesh", body := false) -> PackedVector3Array:
	var sk: Skeleton3D = m.get_node("Skeleton")
	var mi: MeshInstance3D = sk.get_node(which)
	if not _pts.has(mi.mesh):
		var arr := mi.mesh.surface_get_arrays(0)
		_pts[mi.mesh] = [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_BONES], arr[Mesh.ARRAY_WEIGHTS], arr[Mesh.ARRAY_CUSTOM0]]
	var d: Array = _pts[mi.mesh]
	var v: PackedVector3Array = d[0]
	var bn: PackedInt32Array = d[1]
	var bw: PackedFloat32Array = d[2]
	var mat: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		mat.append(sk.get_bone_global_pose(mi.skin.get_bind_bone(i)) * mi.skin.get_bind_pose(i))
	var o := PackedVector3Array()
	var c0: PackedByteArray = d[3]
	for i in range(0, v.size(), n):
		if body and not int(c0[i * 4 + 1] / 255.0 * 11.0) in [0, 1, 3, 4]:
			continue
		var p := Vector3.ZERO
		for k in 4:
			var w := bw[i * 4 + k]
			if w > 0.0:
				p += mat[bn[i * 4 + k]] * v[i] * w
		o.append(sk.transform * p)
	return o


func _low(m: Node3D, which := "Mesh", body := false) -> float:
	var y := 9.0
	for p in _skinned(m, 3, which, body):
		y = minf(y, p.y)
	return y


func _check() -> void:
	# 1: everybody can be built; bones and nodes; how many triangles
	var all := []
	for cls: String in ["assault", "heavy", "scout", "engineer"]:
		for look_: String in ["desert", "scorn", "winter"]:
			for s in 9:
				all.append([cls, 0 if look_ == "scorn" else 1, look_, s])
	for s in 9:
		all.append(["assault", 1, "medic", s])
	all.append(["assault", 0, "marshal", 0])
	all.append(["assault", 0, "scorn_boss", 0])
	var t0 := Time.get_ticks_msec()
	New.prepare(all)
	print("made %d different people in %d ms (all cores)" % [New._meshes.size(), Time.get_ticks_msec() - t0])
	var names := ["Body", "Hips", "LegL", "KneeL", "FootL", "LegR", "KneeR", "FootR", "Spine", "Neck", "Aim", "Recoil", "ArmL", "ElbowL", "ArmR", "ElbowR"]
	var seen := {}
	var bad := 0
	var most := [0, 0, 0]
	var least := [99999, 99999, 99999]
	var tb := 0
	for q: Array in all:
		var t := Time.get_ticks_usec()
		var m := New.build(q[0], q[1], q[2], q[3])
		tb += Time.get_ticks_usec() - t
		add_child(m)
		var sk := m.get_node_or_null("Skeleton") as Skeleton3D
		var ok := sk != null and m.has_node("Muzzle1") and m.has_node("Muzzle2") and m.has_node("CamTarget") and sk.has_node("Mesh")
		if ok:
			for n: String in names:
				ok = ok and sk.find_bone(n) >= 0
			for w: String in {"assault": ["rifle"], "heavy": ["lmg", "at_rocket"], "scout": ["sniper", "smg"], "engineer": ["carbine", "repair"]}[q[0]]:
				ok = ok and sk.find_bone("W_" + w) >= 0 and sk.find_bone("S_" + w) >= 0
			var mi: MeshInstance3D = sk.get_node("Mesh")
			seen[mi.mesh.resource_name] = mi.mesh.get_meta("tris")
			for p in _skinned(m, 40):
				ok = ok and p.is_finite() and p.length() < 3.0
		bad += 0 if ok else 1
		m.free()
	_say(bad == 0, "%d builds, all nodes and bones there; one more copy costs %.2f ms" % [all.size(), tb / 1000.0 / all.size()])
	var kinds := seen.keys()
	kinds.sort()
	for k: String in kinds:
		var t: Array = seen[k]
		for i in 3:
			most[i] = maxi(most[i], t[i])
			least[i] = mini(least[i], t[i])
	for g: String in Guns.INFO:
		var t: Array = New.gun_mesh(g).get_meta("tris")
		print("     gun %-10s %5d %5d %4d triangles" % [g, t[0], t[1], t[2]])
	for k: String in ["assault||0|m", "medic||1|f", "heavy||7|m", "scout||2|b", "engineer||5|b", "assault|scorn|-1|m", "heavy|scorn|-1|m", "scout|scorn|-1|m", "engineer|scorn|-1|m", "marshal", "scorn_boss"]:
		print("     %-22s %5d %5d %4d triangles" % [k, seen[k][0], seen[k][1], seen[k][2]])
	_say(most[0] < 22500 and most[1] < 5600 and most[2] < 1500, "triangles: near %d-%d, middle %d-%d, far %d-%d" % [least[0], most[0], least[1], most[1], least[2], most[2]])
	# 2: muzzles at the end of the barrel, hands on the gun, in every pose that has a gun in the hands
	var worst_m := 0.0
	var worst_h := 0.0
	var where_h := ""
	var states := {"stand": {}, "lowered": {"aim": 0.0}, "up": {"aim_pitch": 1.0}, "down": {"aim_pitch": -1.0}, "walk": {"speed": 1.4}, "run": {"speed": 4.2}, "side": {"speed": 4.0, "move": Vector2(1, 0.1)},
		"back": {"speed": 3.3, "move": Vector2(0.2, -1)}, "sprint": {"speed": 6.2, "sprint": true}, "crouch": {"crouch": 1.0}, "creep": {"crouch": 1.0, "speed": 2.0}, "fire": {"firing": true}, "air": {"air": true}, "hurt": {"hurt": 1.0}}
	for id: String in ["rifle", "smg", "lmg", "sniper", "carbine", "at_rocket", "pistol"]:
		for sn: String in states:
			var m := New.build("heavy" if id in ["lmg", "at_rocket"] else "assault", 1, "desert", 0)
			add_child(m)
			var st: Dictionary = (states[sn] as Dictionary).duplicate()
			st["weapon"] = id
			for i in 90:
				New.animate(m, st, 1.0 / 60.0)
				if i < 60 or i % 5 != 0:
					continue
				var sk: Skeleton3D = m.get_node("Skeleton")
				var hold := sk.transform * sk.get_bone_global_pose(R.HOLD)
				worst_m = maxf(worst_m, (hold * (Guns.info(id)["muzzle"] as Vector3)).distance_to((m.get_node("Muzzle1") as Node3D).position))
				for left: bool in [true, false]:
					var want := hold * (Body.bone_for(Guns.left_hand(id) if left else Guns.right_hand(), left).origin as Vector3)
					var got := (sk.transform * sk.get_bone_global_pose(R.HAND_L if left else R.HAND_R)).origin
					var e := want.distance_to(got)
					if e > worst_h:
						worst_h = e
						where_h = "%s %s %s" % [id, sn, "left" if left else "right"]
			m.free()
	_say(worst_m < 0.002, "muzzles where the barrel ends: at most %.1f mm off" % (worst_m * 1000.0))
	_say(worst_h < 0.02, "hands on the gun: at most %.1f mm off (%s)" % [worst_h * 1000.0, where_h])
	# the modelled gun really ends there
	for id: String in ["rifle", "smg", "lmg", "sniper", "carbine", "at_rocket", "pistol"]:
		var tip := -9.0
		for p: Vector3 in (New.gun_mesh(id).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			tip = maxf(tip, -p.z)
		_say(absf(tip + (Guns.info(id)["muzzle"] as Vector3).z) < 0.006, "%s: the mesh ends %.1f mm from the muzzle" % [id, absf(tip + (Guns.info(id)["muzzle"] as Vector3).z) * 1000.0])
	# 3: the feet: on the ground, never through it, and a standing foot doesn't slide
	for sn: String in states:
		if sn == "air":
			continue
		var m := New.build("assault", 1, "desert", 2)
		add_child(m)
		var st: Dictionary = states[sn]
		var lo := 9.0
		var hi := -9.0
		var slide := 0.0
		var was := [Vector3.INF, Vector3.INF]
		var sk: Skeleton3D = m.get_node("Skeleton")
		var v := float(st.get("speed", 0.0)) / sk.scale.x
		var mv: Vector2 = (st.get("move", Vector2(0, 1)) as Vector2).normalized()
		var vel := Vector3(mv.x, 0, -mv.y) * v
		var slides := 0
		var n := 0
		for i in 180:
			New.animate(m, st, 1.0 / 60.0)
			if i < 90:
				continue
			if i % 6 == 0:
				var y := _low(m)
				lo = minf(lo, y)
				hi = maxf(hi, y)
			for k in 2:
				var ball := sk.get_bone_global_pose(R.TOE_L if k == 0 else R.TOE_R).origin
				if ball.y < 0.034 and (was[k] as Vector3) != Vector3.INF:
					var d := (ball - (was[k] as Vector3)) * 60.0 + vel
					d.y = 0.0
					slide = maxf(slide, d.length()) if d.length() < 1.2 else slide
					slides += 1 if d.length() > 0.5 else 0
					n += 1
				was[k] = ball if ball.y < 0.034 else Vector3.INF
		_say(lo > -0.025 and hi < (0.02 if v < 2.5 else 0.135), "%-8s lowest point %.1f .. %.1f cm; %d of %d standing-foot steps slide" % [sn, lo * 100.0, hi * 100.0, slides, n])
		m.free()
	# 4: sitting and lying: on the ground, not in it; hands where they should be
	for q: Array in [["out 0", {"dead": true, "seed": 0}], ["out 1", {"dead": true, "seed": 1}], ["out 2", {"dead": true, "seed": 2}], ["out 3", {"dead": true, "seed": 3}], ["out 4", {"dead": true, "seed": 4}], ["wounded", {"downed": true}], ["dizzy", {"downed": true, "gentle": true}], ["sits out", {"dead": true, "gentle": true}]]:
		for who: Array in [["assault", 1, "desert"], ["engineer", 1, "desert"], ["assault", 0, "scorn"], ["heavy", 0, "scorn"]]:
			var m := New.build(who[0], who[1], who[2], 0)
			add_child(m)
			for i in 40:
				New.animate(m, {}, 1.0 / 60.0)
			var deep := 9.0
			for i in 150:
				New.animate(m, q[1], 1.0 / 60.0)
				if i % 10 == 0:
					deep = minf(deep, _low(m, "Mesh", true))
			var y := _low(m, "Mesh", true)
			var sk: Skeleton3D = m.get_node("Skeleton")
			var hl := sk.get_bone_global_pose(R.HAND_L).origin
			var hr := sk.get_bone_global_pose(R.HAND_R).origin
			_say(y > -0.06 and y < 0.03 and deep > -0.08, "%-8s %-8s %-6s lowest %.1f cm (on the way %.1f), gun %.1f cm; hands %.2v %.2v head %.2f" % [q[0], who[0], who[2], y * 100.0, deep * 100.0, _low(m, "Gun") * 100.0, hl, hr, sk.get_bone_global_pose(R.NECK).origin.y])
			m.free()
	# 5: anything at all, 5000 times: no errors, nothing infinite, no stretched skin
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var crowd: Array[Node3D] = []
	for i in 10:
		var w: Array = [["assault", 1, "desert"], ["heavy", 0, "scorn"], ["scout", 1, "desert"], ["engineer", 0, "scorn"], ["assault", 1, "medic"], ["assault", 0, "marshal"], ["scout", 0, "scorn"], ["assault", 0, "scorn_boss"], ["heavy", 1, "desert"], ["engineer", 1, "desert"]][i]
		var m := New.build(w[0], w[1], w[2], i)
		add_child(m)
		crowd.append(m)
	var wrong := 0
	var st := {}
	for i in 5000:
		var m: Node3D = crowd[i % 10]
		if i % 10 == 0 and rng.randf() < 0.3 or st.is_empty():
			st = {}
			for k: String in ["speed", "aim_pitch", "crouch", "aim", "hurt", "help"]:
				if rng.randf() < 0.5:
					st[k] = rng.randf_range(-1.5, 1.5) if k == "aim_pitch" else rng.randf() * (6.5 if k == "speed" else 1.0)
			for k: String in ["reload", "throw"]:
				if rng.randf() < 0.2:
					st[k] = rng.randf()
			for k: String in ["sprint", "air", "firing", "downed", "dead", "gentle", "captive", "flying"]:
				if rng.randf() < 0.13:
					st[k] = true
			if rng.randf() < 0.7:
				st["move"] = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if rng.randf() < 0.5:
				st["weapon"] = ["rifle", "smg", "lmg", "sniper", "carbine", "at_rocket", "gl40", "pistol", "nonsense"][rng.randi() % 9]
			st["seed"] = rng.randi() % 50
		m.rotation.y += rng.randf_range(-0.2, 0.2)
		New.animate(m, st, rng.randf_range(0.004, 0.05))
		if i % 7 == 0:
			var sk: Skeleton3D = m.get_node("Skeleton")
			for b in sk.get_bone_count():
				var g := sk.get_bone_global_pose(b)
				if not g.is_finite() or absf(g.basis.determinant() - 1.0) > 0.02 or g.origin.length() > 4.0:
					wrong += 1
	_say(wrong == 0, "5000 random steps: %d bad bones" % wrong)
	for m in crowd:
		m.free()
	# 6: plates of the armoured soldier still find their bones
	var arm := New.build("heavy", 0, "scorn", 0)
	add_child(arm)
	Plates.put_on(arm)
	_say(arm.get_node("Skeleton").get_child_count() >= 10, "plates.gd hangs its plates on the new skeleton")
	arm.free()
	_cost()
	print("---- %s ----" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))


## What a step costs, against the old soldiers.
func _cost() -> void:
	var cases := {"stand": {"speed": 0.0}, "run": {"speed": 4.2, "move": Vector2(0, 1)}, "creep": {"speed": 2.0, "crouch": 1.0, "move": Vector2(0, 1)}, "sprint": {"speed": 6.2, "sprint": true, "move": Vector2(0, 1)}, "lying": {"dead": true}}
	for new_: bool in [false, true]:
		var men_: Array[Node3D] = []
		for i in 32:
			var c: String = ["assault", "heavy", "scout", "engineer"][i % 4]
			var m: Node3D = New.build(c, i % 2, "scorn" if i % 2 == 0 else "desert", i) if new_ else Old.build_soldier(c, i % 2, "scorn" if i % 2 == 0 else "desert")
			add_child(m)
			men_.append(m)
		var line := "NEW" if new_ else "OLD"
		for cn: String in cases:
			for k in 90:
				for m in men_:
					if new_:
						New.animate(m, cases[cn], 0.016)
					else:
						Old.animate_soldier(m, cases[cn], 0.016)
			var best := 1e9
			for rep in 10:
				var t := Time.get_ticks_usec()
				for k in 10:
					for m in men_:
						if new_:
							New.animate(m, cases[cn], 0.016)
						else:
							Old.animate_soldier(m, cases[cn], 0.016)
				best = minf(best, (Time.get_ticks_usec() - t) / 320.0)
			line += "  %s %.1f" % [cn, best]
		print(line + "  (microseconds a soldier a step)")
		for m in men_:
			m.free()
