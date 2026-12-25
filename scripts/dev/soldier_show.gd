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
