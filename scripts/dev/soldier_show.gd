extends Node3D
## The people of "Hold the Line" (scripts/line/soldier_model.gd): a check, and pictures.
##   godot --headless --path . res://scenes/dev/soldier_show.tscn -- --check --profile=test
##   open -g -j -n -W -a /Applications/Godot.app --args --path <repo> --resolution 1600x900 res://scenes/dev/soldier_show.tscn --
##       --shots=<folder> --profile=test [--views=old_new,distance,detail,squad,scorns,faces,villains,walk,poses,acts,fly,friendly]
## The pictures are drawn by the scene itself, so a hidden window will do, and it always closes itself.

const Old := preload("res://scripts/battle/models.gd")
const New := preload("res://scripts/line/soldier_model.gd")
const Light := preload("res://scripts/line/town_light.gd")
const KITS := ["assault", "medic", "heavy", "scout", "engineer"]

var cam: Camera3D
var men: Array[Node3D] = []


func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.substr(k.length() + 3)
	return d


func _ready() -> void:
	if "--check" in OS.get_cmdline_user_args():
		_check()
		Settings.quit_game()
		return
	get_tree().create_timer(170.0).timeout.connect(func() -> void: OS.kill(OS.get_process_id()))
	var we := WorldEnvironment.new()
	we.environment = Light.environment(1)
	add_child(we)
	var sun := Light.sun(1)
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.light_color = Color(1.0, 0.94, 0.86)
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	fl.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.5, 0.47, 0.42)
	fl.material_override = mt
	add_child(fl)
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	for v in _arg("views", "old_new,distance,detail,squad,scorns,faces,villains,walk,poses,acts,fly,friendly").split(","):
		await call("_v_" + v)
		clear()
	print("done")
	await get_tree().create_timer(0.3).timeout
	OS.kill(OS.get_process_id())          # (a hidden window sometimes hangs in the engine's own goodbye)


## Somebody new at pos, after secs of doing st.
func put(cls: String, team: int, seed_: int, pos: Vector3, turn: float, st: Dictionary, secs := 1.2) -> Node3D:
	var m := New.build("assault" if cls == "medic" else cls, team, str(st.get("look", "medic" if cls == "medic" else ("scorn" if team == 0 else "desert"))), seed_)
	m.position = pos
	m.rotation.y = turn
	add_child(m)
	for i in int(secs * 60.0):
		New.animate(m, st, 1.0 / 60.0)
	men.append(m)
	return m


func put_old(cls: String, team: int, pos: Vector3, turn: float, st: Dictionary) -> Node3D:
	var m := Old.build_soldier("assault" if cls == "medic" else cls, team, "scorn" if team == 0 else "desert")
	m.position = pos
	m.rotation.y = turn
	add_child(m)
	for i in 70:
		Old.animate_soldier(m, st, 1.0 / 60.0)
	men.append(m)
	return m


func clear() -> void:
	for m in men:
		m.free()
	men.clear()


func look(from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.look_at_from_position(from, to)
	cam.fov = fov


func _shot(n: String) -> void:
	for i in 4:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(_arg("shots", "/tmp") + "/" + n + ".png")


# ================================================================= the pictures
func _v_old_new() -> void:
	for i in 4:
		var c: String = ["assault", "heavy", "scout", "engineer"][i]
		put_old(c, 1, Vector3(i * 2.0 - 3.5, 0, 0), PI - 0.4, {})
		put(c, 1, 0, Vector3(i * 2.0 - 2.6, 0, 0), PI - 0.4, {"weapon": New.CARRY[c][0], "aim": 0.0 if i % 2 == 1 else 1.0})
	look(Vector3(0, 1.45, 7.2), Vector3(0, 0.95, 0), 33)
	await _shot("old_new_us")
	clear()
	for i in 4:
		var c: String = ["assault", "heavy", "scout", "engineer"][i]
		put_old(c, 0, Vector3(i * 2.0 - 3.5, 0, 0), PI - 0.4, {})
		put(c, 0, i, Vector3(i * 2.0 - 2.6, 0, 0), PI - 0.4, {"weapon": New.CARRY[c][0], "aim": 0.0 if i % 2 == 1 else 1.0})
	await _shot("old_new_them")
	clear()
	put_old("assault", 1, Vector3(-0.42, 0, 0), PI - 0.35, {})
	put("assault", 1, 0, Vector3(0.42, 0, 0), PI - 0.35, {"aim": 0.0})
	look(Vector3(0, 1.62, 1.65), Vector3(0, 1.45, 0), 45)
	await _shot("old_new_close")
	clear()
	put_old("assault", 0, Vector3(-0.42, 0, 0), PI - 0.35, {})
	put("assault", 0, 0, Vector3(0.42, 0, 0), PI - 0.35, {"aim": 0.0})
	await _shot("old_new_close_them")


## As in the game: its field of view, from 1.5, 5 and 20 metres.
func _v_distance() -> void:
	for d: float in [1.5, 5.0, 20.0]:
		put_old("assault", 1, Vector3(-1.05, 0, -d), PI - 0.4, {})
		put("assault", 1, 0, Vector3(-0.35, 0, -d), PI - 0.4, {})
		put_old("assault", 0, Vector3(0.35, 0, -d), PI + 0.4, {})
		put("assault", 0, 0, Vector3(1.05, 0, -d), PI + 0.4, {})
		look(Vector3(0, 1.62, 0), Vector3(0, 1.30 if d < 3.0 else 1.1, -d), 75 if d < 3.0 else (45 if d < 10.0 else 16))
		await _shot("dist_%d" % int(d * 10))
		clear()


## The three levels of detail, all drawn as big as each other.
func _v_detail() -> void:
	for k in 3:
		for q in 3:
			var m := put(["assault", "engineer", "assault"][q], 1 if q < 2 else 0, 0, Vector3(k * 1.0 - 1.0 + q * 3.4 - 3.4, 0, 0), PI - 0.45, {"weapon": "rifle" if q != 1 else "carbine"})
			for g in m.get_node("Skeleton").get_children():
				if g is GeometryInstance3D:
					(g as GeometryInstance3D).lod_bias = [100.0, 1.0, 0.0001][k]
					if k == 1:                      # the middle one: worth exactly between the two limits
						(g as GeometryInstance3D).lod_bias = 0.55
	look(Vector3(0, 1.4, 8.4), Vector3(0, 0.95, 0), 34)
	await _shot("detail")
	look(Vector3(-3.4, 1.5, 3.0), Vector3(-3.4, 1.15, 0), 50)
	await _shot("detail_close")
	look(Vector3(3.6, 1.5, 3.0), Vector3(3.6, 1.15, 0), 50)
	await _shot("detail_close2")


func _v_squad() -> void:
	for i in 5:
		put(KITS[i], 1, 0, Vector3(i * 1.0 - 2.0, 0, 0), PI - 0.35, {"weapon": New.CARRY[KITS[i]][0], "aim": 0.0})
	look(Vector3(0, 1.3, 4.4), Vector3(0, 0.93, 0), 36)
	await _shot("squad")
	for m in men:
		m.rotation.y += PI
	await _shot("squad_back")
	clear()
	for i in 5:
		put(KITS[i], 1, 3, Vector3(i * 1.0 - 2.0, 0, 0), PI - 0.35, {"look": ["winter", "medic:winter", "winter", "woodland", "jungle"][i], "weapon": New.CARRY[KITS[i]][0]})
	await _shot("squad_cloths")
	clear()
	for i in 5:
		put(KITS[i], 1, 0, Vector3(i * 1.0 - 2.0, 0, 0), PI - 0.35 + PI, {"weapon": New.CARRY[KITS[i]][0], "aim": 0.0})
	for m in men:
		m.rotation.y -= PI - 0.3
	for i in 5:
		look(Vector3(i - 2.25, 1.62, 1.35), Vector3(i - 2.0, 1.42, 0), 40)
		await _shot("close_" + KITS[i])


func _v_scorns() -> void:
	for i in 4:
		put(["assault", "heavy", "scout", "engineer"][i], 0, i, Vector3(i * 1.0 - 1.5, 0, 0), PI + 0.25, {"weapon": ["rifle", "lmg", "sniper", "smg"][i], "aim": 0.0})
	look(Vector3(0, 1.3, 4.0), Vector3(0, 0.93, 0), 36)
	await _shot("scorns")
	for m in men:
		m.rotation.y += PI
	await _shot("scorns_back")
	clear()
	for i in 2:
		put("heavy", 0, i, Vector3(i * 1.1 - 0.55, 0, 0), PI + 0.3 - i * 2.6, {"look": "scorn:armor", "weapon": "rifle", "aim": 0.0})
	look(Vector3(0, 1.4, 3.0), Vector3(0, 1.0, 0), 40)
	await _shot("scorn_plates")
	clear()
	for i in 4:
		put(["assault", "heavy", "scout", "engineer"][i], 0, i, Vector3(i * 1.0 - 1.5, 0, 0), PI + 0.25 + PI, {"weapon": ["rifle", "lmg", "sniper", "smg"][i], "aim": 0.0})
	for m in men:
		m.rotation.y -= PI - 0.1
	for i in 4:
		look(Vector3(i - 1.75, 1.62, 1.35), Vector3(i - 1.5, 1.42, 0), 40)
		await _shot("closes_%d" % i)
	clear()
	for i in 14:
		put(["assault", "assault", "engineer", "assault", "heavy", "scout", "assault"][i % 7], 0, i, Vector3((i % 7) * 1.1 - 3.3 + (i / 7) * 0.5, 0, -(i / 7) * 2.2), PI + 0.2 * sin(i * 2.0), {"aim": float(i % 3 > 0), "speed": 4.2 if i % 4 == 1 else 0.0, "crouch": 1.0 if i % 5 == 3 else 0.0}, 1.0 + i * 0.13)
	look(Vector3(-1.0, 1.7, 6.0), Vector3(0, 0.9, -1.0), 48)
	await _shot("scorn_crowd")


func _v_faces() -> void:
	for who in 8:
		var kit: String = ["assault", "engineer", "scout", "heavy"][who % 4]
		for q in range(1, 40):                     # any seed that gives this face
			if New._who(kit, 1, "desert", q)["face"] == who:
				put(kit, 1, q, Vector3((who % 4) * 0.80 - 1.2, 0, -(who / 4) * 3.0), PI - 0.30, {"aim": 0.0})
				break
	look(Vector3(0, 1.62, 1.75), Vector3(0, 1.55, 0), 42)
	await _shot("faces_a")
	look(Vector3(0, 1.62, -1.25), Vector3(0, 1.55, -3), 42)
	await _shot("faces_b")
	look(Vector3(-1.32, 1.62, 0.75), Vector3(-1.2, 1.61, 0), 26)
	await _shot("face_1")
	look(Vector3(-0.54, 1.58, 0.75), Vector3(-0.40, 1.57, 0), 26)
	await _shot("face_2")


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
	put("assault", 0, 0, Vector3(-0.9, 0, 0), PI - 0.3, {"look": "falconer"})
	put("assault", 0, 0, Vector3(0.0, 0, 0), PI + 0.3, {"look": "colonel"})
	put("assault", 0, 0, Vector3(-1.8, 0, 0), PI - 0.2, {"look": "admiral"})
	put("assault", 0, 3, Vector3(0.9, 0, 0), PI - 0.2, {"look": "scorn:face", "captive": true})
	put("assault", 0, 6, Vector3(1.8, 0, 0), PI - 0.2, {"look": "scorn:face"})
	look(Vector3(0.0, 1.35, 4.2), Vector3(0.0, 1.05, 0), 40)
	await _shot("villains2")


func _v_fly() -> void:
	for i in 6:
		put("assault", 0, i, Vector3(-3.4 + i * 1.35, 0, 0), PI - 0.7, {"flying": true}, 0.2 + i * 0.3)
	look(Vector3(0, 1.3, 6.4), Vector3(0, 0.95, 0), 42)
	await _shot("fly")


## Six moments of a step, side by side.
func _v_walk() -> void:
	var rows := [["walk", "assault", 0, {"speed": 1.4, "aim": 0.0}, 1.05], ["run", "assault", 1, {"speed": 4.2}, 0.70], ["sprint", "scout", 1, {"speed": 6.2, "sprint": true}, 0.565],
		["back", "medic", 1, {"speed": 3.3, "move": Vector2(0, -1)}, 0.79], ["side", "engineer", 0, {"speed": 4.0, "move": Vector2(1, 0)}, 0.72], ["creep", "assault", 1, {"speed": 2.0, "crouch": 1.0}, 0.73]]
	for r: Array in rows:
		for i in 7:
			var m := put(r[1], r[2], 0, Vector3(-3.6 + i * 1.2, 0, 0), -PI * 0.5 if r[0] != "side" else PI, r[3], 0.0)
			(m.get_meta("rig")).ph = 0.0
			for k in 120:
				New.animate(m, r[3], 1.0 / 60.0)
			(m.get_meta("rig")).ph = i / 7.0
			New.animate(m, r[3], 0.0001)
		look(Vector3(0, 1.1, 7.8), Vector3(0, 0.9, 0), 34)
		await _shot("step_" + str(r[0]))
		clear()


func _v_poses() -> void:
	var a := [{"dead": true, "seed": 0}, {"dead": true, "seed": 1}, {"dead": true, "seed": 2}, {"dead": true, "seed": 3}, {"dead": true, "seed": 4}, {"downed": true}, {"downed": true, "gentle": true}, {"dead": true, "gentle": true}]
	for i in 8:
		put("assault", 1 if i % 2 == 0 else 0, i, Vector3((i % 4) * 2.2 - 3.3, 0, -(i / 4) * 2.4), PI - 0.6, a[i], 3.0)
	look(Vector3(0, 2.6, 6.0), Vector3(0, 0.3, -1.0), 50)
	await _shot("lying")
	clear()
	# on the way down
	for i in 7:
		put("assault", 0, i, Vector3(-3.6 + i * 1.2, 0, 0), PI - 0.7, {"dead": true, "seed": 1}, 0.05 + i * 0.13)
		put("assault", 1, i, Vector3(-3.6 + i * 1.2, 0, -2.4), PI - 0.7, {"dead": true, "seed": 0}, 0.05 + i * 0.13)
	look(Vector3(0, 1.9, 6.8), Vector3(0, 0.5, -1.0), 44)
	await _shot("falling")
	clear()
	put("medic", 1, 0, Vector3(0.0, 0, 0.0), PI * 0.5, {"help": true, "crouch": 1.0}, 2.0)
	put("assault", 1, 0, Vector3(-0.75, 0, 0.1), PI + 0.4, {"downed": true}, 3.0)
	look(Vector3(-0.6, 1.4, 2.8), Vector3(-0.3, 0.55, 0), 42)
	await _shot("helping")


func _v_acts() -> void:
	for i in 7:
		put("assault", 1, 0, Vector3(-3.6 + i * 1.2, 0, 0), PI - 0.7, {"reload": 0.08 + i * 0.14}, 0.4)
		put("assault", 1, 0, Vector3(-3.6 + i * 1.2, 0, -2.0), PI - 0.7, {"throw": 0.10 + i * 0.13}, 0.4)
	look(Vector3(0, 1.9, 6.8), Vector3(0, 0.8, -0.8), 42)
	await _shot("acts")
	clear()
	var a := [{"aim_pitch": 0.8}, {"aim_pitch": -0.8}, {"air": true}, {"weapon": "at_rocket"}, {"weapon": "pistol"}, {"weapon": "lmg", "crouch": 1.0}, {"hurt": 1.0}]
	for i in 7:
		put("heavy" if i in [3, 5] else "assault", 1, 0, Vector3(-3.6 + i * 1.2, 0, 0), PI - 0.7, a[i], 1.4 if i < 6 else 0.12)
	look(Vector3(0, 1.7, 6.8), Vector3(0, 0.9, 0), 38)
	await _shot("acts2")


## The friendly things: gun on the back, stroking an animal (a ball stands in for it), waving, saluting.
func _dot(p: Vector3, r := 0.02) -> void:
	var m := MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = r
	b.height = r * 2.0
	m.mesh = b
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.75, 0.30, 0.15)
	m.material_override = mt
	m.position = p
	add_child(m)
	men.append(m)


func _v_friendly() -> void:
	for side in 2:
		var turn := PI * 0.5 if side == 1 else PI - 0.35
		for kneel in 2:
			for i in 4:
				var at := Vector3([0.10, 0.0, -0.08, 0.05][i], ([0.25, 0.75, 1.20, 1.75] if kneel == 0 else [0.15, 0.55, 0.95, 1.35])[i], [-0.60, -0.70, -0.75, -0.60][i])
				var pos := Vector3(-2.7 + i * 1.8, 0, 0)
				var m := put(KITS[(i + kneel * 2) % 5], 1, 0, pos, turn, {"slung": true, "pet": 1.0, "pet_at": at, "kneel": kneel == 1}, 4.0 + i * 0.7)
				_dot(m.to_global(at + Vector3(0, -0.10, -0.03) * (1.0 if at.y < 1.1 else 0.0) + Vector3(0, 0, -0.10) * (1.0 if at.y >= 1.1 else 0.0)), 0.10)
			look(Vector3(0, 1.3, 6.6), Vector3(0, 0.80, 0), 36)
			await _shot("pet_%s_%s" % ["side" if side == 1 else "front", "kneel" if kneel == 1 else "stand"])
			clear()
	for i in 5:
		put(KITS[i], 1, 0, Vector3(-2.4 + i * 1.2, 0, 0), PI - 0.4, [{"slung": true}, {"wave": true}, {"salute": true}, {"wave": true, "speed": 1.4, "slung": true}, {"slung": true, "speed": 1.4}][i], 3.0 + i * 0.2)
	look(Vector3(0, 1.3, 5.6), Vector3(0, 0.95, 0), 36)
	await _shot("free_front")
	for m in men:
		m.rotation.y += PI
	await _shot("free_back")
	clear()
	for i in 7:                                    # the gun on its way to the back
		put("assault", 1, 0, Vector3(-3.6 + i * 1.2, 0, 0), PI - 0.7, {}, 1.0)
		for k in 6 + i * 8:
			New.animate(men[men.size() - 1], {"slung": true}, 1.0 / 60.0)
	look(Vector3(0, 1.5, 6.8), Vector3(0, 0.9, 0), 40)
	await _shot("to_the_back")
	clear()
	put("assault", 1, 0, Vector3(-0.55, 0, 0), PI - 0.2, {"salute": true}, 3.0)
	put("scout", 1, 0, Vector3(0.45, 0, 0), PI + 0.2, {"wave": true, "look_at": Vector3(-0.8, 1.2, -1.0)}, 3.0)
	look(Vector3(0, 1.6, 2.3), Vector3(0, 1.42, 0), 40)
	await _shot("free_close")
	clear()
	put("medic", 1, 0, Vector3.ZERO, PI - 0.9, {"kneel": true, "pet": 1.0, "pet_at": Vector3(0.05, 0.72, -0.62)}, 4.0)
	_dot(men[0].to_global(Vector3(0.05, 0.60, -0.66)), 0.12)
	look(Vector3(-0.7, 1.15, 1.9), Vector3(-0.25, 0.70, 0), 40)
	await _shot("pet_close")
	clear()
	for i in 7:                                    # looking here and there
		put("scout", 1, i, Vector3(-1.8 + i * 0.6, 0, 0), PI, {"slung": true, "look_at": Vector3([-2, -1, -0.4, 0, 0.4, 1, 0][i], [1.6, 1.6, 0.4, 1.6, 2.6, 1.6, 0.2][i], [-0.3, -1, -1, -2, -1, -1, -0.6][i])}, 2.5)
	look(Vector3(0, 1.62, 3.0), Vector3(0, 1.55, 0), 38)
	await _shot("look_at")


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
	all.append(["assault", 0, "falconer", 0])
	all.append(["assault", 0, "colonel", 0])
	all.append(["assault", 0, "admiral", 0])
	all.append(["assault", 0, "scorn:face", 4])
	all.append(["heavy", 0, "scorn:armor", 0])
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
	for k: String in ["assault||0|m", "medic||1|f", "heavy||7|m", "scout||2|b", "engineer||5|b", "assault|scorn|-1|m", "heavy|scorn|-1|m", "scout|scorn|-1|m", "engineer|scorn|-1|m", "heavy|scorn|-1|m|steel", "marshal", "scorn_boss"]:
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
	# the eyes: where the game thinks they are (fighter.gd EYE 1.62, EYE_LOW 1.05; hits over 1.48 / 0.92 count as the head)
	for sn: String in ["stand", "run", "crouch", "creep", "sprint"]:
		var m := New.build("assault", 1, "desert", 0)
		add_child(m)
		for i in 80:
			New.animate(m, states[sn], 1.0 / 60.0)
		var hd := (m.get_node("Skeleton") as Skeleton3D).transform * (m.get_node("Skeleton") as Skeleton3D).get_bone_global_pose(R.NECK)
		var eye := (hd * Vector3(0, 0.133, -0.08)).y
		var chin := (hd * Vector3(0, 0.01, -0.07)).y
		var low: bool = sn == "crouch" or sn == "creep"
		_say(absf(eye - (1.05 if low else 1.62)) < 0.14 and chin > (0.90 if low else 1.38), "%-8s eyes at %.2f m, chin at %.2f m" % [sn, eye, chin])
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
	_friendly_check()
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
			for k: String in ["slung", "kneel", "wave", "salute"]:
				if rng.randf() < 0.18:
					st[k] = true
			if rng.randf() < 0.35:
				st["pet"] = rng.randf_range(0.2, 1.0)
				st["pet_at"] = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 2.5), rng.randf_range(-1.5, 0.5))
			if rng.randf() < 0.3:
				st["look_at"] = Vector3(rng.randf_range(-3, 3), rng.randf_range(-1, 4), rng.randf_range(-3, 3))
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


## The friendly things: is the hand really there, does nothing jump?
func _friendly_check() -> void:
	const FEET := {R.FOOT_L: 1, R.FOOT_R: 1, R.TOE_L: 1, R.TOE_R: 1}
	for kneel: bool in [false, true]:
		var worst := 0.0
		var stray := 0.0
		var where := ""
		var stood := 0
		var n := 0
		var low := 9.0
		var high := -9.0
		for who: Array in [["assault", "desert", 0], ["assault", "medic", 0], ["heavy", "desert", 0], ["scout", "desert", 0], ["engineer", "desert", 0]]:
			for y: float in [0.1, 0.3, 0.55, 0.8, 1.0, 1.2, 1.4, 1.6, 1.9]:
				for q: Vector2 in [Vector2(0.0, -0.45), Vector2(0.12, -0.62), Vector2(-0.15, -0.75), Vector2(0.05, -0.90)]:
					var at := Vector3(q.x, y, q.y)
					if y > 1.7 and q.y < -0.7:
						at.z = -0.7
					var m := New.build(who[0], 1, who[1], who[2])
					add_child(m)
					var sk: Skeleton3D = m.get_node("Skeleton")
					var st := {"slung": true, "pet": 1.0, "pet_at": at, "kneel": kneel}
					for i in 200:
						New.animate(m, st, 1.0 / 60.0)
					var mean := Vector3.ZERO
					var axis := Vector3.ZERO
					var pts := PackedVector3Array()
					for i in 164:                      # one stroke there and back
						New.animate(m, st, 1.0 / 60.0)
						var p := sk.transform * sk.get_bone_global_pose(R.HAND_R) * Move.PALM
						pts.append(p)
						mean += p / 164.0
						axis = (sk.transform.basis * sk.get_bone_global_pose(R.HAND_R).basis.y).normalized()
					var e := mean.distance_to(at)
					for p in pts:
						var d := p - at
						e = maxf(e, (d - axis * d.dot(axis)).length())
						stray = maxf(stray, absf(d.dot(axis)))
					n += 1
					if kneel and (m.get_meta("rig")).kn < 0.5:
						stood += 1
					if e > worst:
						worst = e
						where = "%s at %.2v" % [who[0], at]
					if y in [0.1, 0.8, 1.6]:
						var g := _low(m, "Mesh", true)
						low = minf(low, g)
						high = maxf(high, g)
					m.free()
		_say(worst < 0.02 and stray < 0.075 and low > -0.05 and high < 0.02, "pet %-8s the palm is at most %.1f mm beside the point (%s), strokes %.1f cm either way; %d of %d had to stand up for it; lowest point %.1f .. %.1f cm" % ["kneeling" if kneel else "standing", worst * 1000.0, where, stray * 100.0, stood, n, low * 100.0, high * 100.0])
	var t0 := Time.get_ticks_usec()
	for i in 40:
		Move.posture(Vector3(0.05, 0.1 + i * 0.045, -0.7), i % 2 == 0)
	print("     finding a posture: %.1f ms (only when the point has moved 2 cm)" % ((Time.get_ticks_usec() - t0) / 40000.0))
	# salute, wave, the gun on the back
	for who: Array in [["assault", "desert"], ["assault", "medic"], ["heavy", "desert"], ["scout", "desert"], ["engineer", "desert"]]:
		var m := New.build(who[0], 1, who[1], 0)
		add_child(m)
		var sk: Skeleton3D = m.get_node("Skeleton")
		for i in 160:
			New.animate(m, {"salute": true}, 1.0 / 60.0)
		var tip := sk.get_bone_global_pose(R.HAND_R) * Move.TIP
		var e := tip.distance_to(sk.get_bone_global_pose(R.NECK) * Move.EDGE)
		var near := 9.0
		var hat := _skinned(m, 1)
		for p in hat:                                  # the finger touches the helmet or cap, or nearly
			if p.y > 1.60 * sk.scale.x and p.x < 0.2:
				near = minf(near, p.distance_to(sk.transform * (sk.get_bone_global_pose(R.NECK) * Move.EDGE)))
		for i in 160:
			New.animate(m, {"wave": true, "slung": true}, 1.0 / 60.0)
		var h := sk.get_bone_global_pose(R.HAND_R)
		var palm := -h.basis.x
		var chest := sk.get_bone_global_pose(R.SPINE)
		var g := sk.get_bone_global_pose(R.HOLD)
		var inf := Guns.info((m.get_meta("rig")).weapon)
		var behind := minf((chest.affine_inverse() * g * (inf["muzzle"] as Vector3)).z, (chest.affine_inverse() * g * Vector3(0, 0.02, 0.24)).z)
		_say(e < 0.02 and near < 0.03 and h.origin.y > sk.get_bone_global_pose(R.ARM_R).origin.y + 0.15 and palm.z < -0.8 and behind > 0.10 and (m.get_meta("rig")).strap.visible,
			"%-8s salute: fingertips %.1f mm from the edge (%.1f mm to the cloth); wave: hand %.2f m up, palm forward %.2f; gun %.0f cm behind the spine" % [who[1] if who[1] == "medic" else who[0], e * 1000.0, near * 1000.0, h.origin.y, -palm.z, behind * 100.0])
		m.free()
	# nothing jumps when one thing melts into another
	var m := New.build("assault", 1, "desert", 0)
	add_child(m)
	var sk: Skeleton3D = m.get_node("Skeleton")
	var p1 := {"pet": 1.0, "pet_at": Vector3(0.05, 0.7, -0.6)}
	var story := [["to the back", {"slung": true}], ["kneel", {"slung": true, "kneel": true}], ["pet", {"slung": true, "kneel": true}.merged(p1)], ["look", {"slung": true, "kneel": true, "look_at": Vector3(-1, 1, -1)}.merged(p1)], ["let go", {"slung": true, "kneel": true}], ["up", {"slung": true}],
		["pet standing", {"slung": true, "pet": 1.0, "pet_at": Vector3(0.1, 1.2, -0.7)}], ["salute", {"slung": true, "salute": true}], ["wave", {"slung": true, "wave": true}], ["walk off waving", {"slung": true, "wave": true, "speed": 1.4}], ["walk", {"slung": true, "speed": 1.4}], ["stop", {"slung": true}], ["gun again", {}], ["straight to pet", p1], ["fire!", {"firing": true}], ["salute at once", {"salute": true}], ["down", {"downed": true}], ["up again", {}]]
	for i in 120:
		New.animate(m, {}, 1.0 / 60.0)
	var big := 0.0
	var far := 0.0
	var line := ""
	for q: Array in story:
		var was: Array[Transform3D] = []
		for i in 130:
			New.animate(m, q[1], 1.0 / 60.0)
			var now: Array[Transform3D] = []
			for b in R.COUNT:
				now.append(sk.get_bone_global_pose(b))
			if not was.is_empty() and q[0] != "down" and q[0] != "up again":
				for b in R.COUNT:
					var d := now[b].origin.distance_to(was[b].origin)
					var r := Quaternion(now[b].basis.orthonormalized()).angle_to(Quaternion(was[b].basis.orthonormalized()))
					if d > far:
						far = d
						line = "%s, %s, step %d" % [q[0], R.NAMES[b], i]
					big = maxf(big, r)
			was = now
	_say(far < 0.10 and big < 0.60, "one thing melts into the next: at most %.1f cm and %.0f degrees in one step (%s)" % [far * 100.0, rad_to_deg(big), line])
	m.free()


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
