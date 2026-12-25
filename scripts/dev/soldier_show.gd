extends Node3D
const Old := preload("res://scripts/battle/models.gd")
const New := preload("res://scripts/line/soldier_model.gd")
const Light := preload("res://scripts/line/town_light.gd")
var cam: Camera3D

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.substr(k.length() + 3)
	return d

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
	for i in 8:
		var m := New.build(["assault", "engineer", "scout", "heavy"][i % 4], 1, "desert", i)
		m.position = Vector3((i % 4) * 0.62, 0, -(i / 4) * 3.0)
		m.rotation.y = PI - 0.25
		add_child(m)
	cam.look_at_from_position(Vector3(0.93, 1.66, 1.6), Vector3(0.93, 1.64, 0))
	cam.fov = 40
	await _shot("a")
	cam.look_at_from_position(Vector3(0.0, 1.66, 0.62), Vector3(0.0, 1.655, 0))
	cam.fov = 40
	await _shot("b")
	cam.look_at_from_position(Vector3(0.93, 1.66, -1.4), Vector3(0.93, 1.64, -3.0))
	await _shot("c")
	for i in 8:
		var m := New.build(["assault", "engineer", "scout", "heavy"][i % 4], 0, "scorn", i)
		m.position = Vector3((i % 4) * 0.62, 0, 2.4 + (i / 4) * 2.0)
		m.rotation.y = (PI if i < 4 else PI * 0.4) - 0.35
		add_child(m)
	cam.look_at_from_position(Vector3(0.93, 1.66, 7.0), Vector3(0.93, 1.6, 4.4))
	await _shot("d")
	for i in 4:
		get_child(get_child_count() - 1 - i).visible = false
	cam.look_at_from_position(Vector3(0.93, 1.66, 4.4), Vector3(0.93, 1.6, 2.4))
	await _shot("e")
	OS.kill(OS.get_process_id())

func _shot(n: String) -> void:
	for i in 4:
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(_arg("shots") + "/" + n + ".png")
