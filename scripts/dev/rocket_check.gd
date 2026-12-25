extends SceneTree
## Crouching behind sandbags, eyes just over them: does a rocket fly, or does it blow up in your face?
##   -s res://scripts/dev/rocket_check.gd -- --line-hands --line-level=1 --kit=heavy --profile=test
func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or current_scene.get("me") == null:
		await physics_frame
	var g := current_scene
	for i in 20:
		await physics_frame
	g.mission._skip_to(4)
	g.mission.set_physics_process(false)
	for u in g.foes() + g.squad():
		g.fighters.erase(u)
		u.queue_free()
	await physics_frame
	var me: Node3D = g.me
	me.global_position = g.mission.at(131, 134) + Vector3(0, 0.1, 0)
	for i in 20:
		await physics_frame
	var ground: float = me.global_position.y
	var way := Vector3.ZERO                    # somewhere with 28 m of nothing in front
	for k in 48:
		var d := Vector3(cos(TAU * k / 48.0), 0.02, sin(TAU * k / 48.0)).normalized()
		var e: Vector3 = me.global_position + Vector3(0, 1.1, 0)
		if way == Vector3.ZERO and g.clear_line(e, e + d * 28.0) and g.clear_line(e - Vector3(0, 0.4, 0), e - Vector3(0, 0.4, 0) + d * 28.0):
			way = d
	print("free way: %s" % way)
	var flat := Vector3(way.x, 0, way.z).normalized()
	var wall := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3.0, 1.06, 0.5)
	c.shape = b
	wall.add_child(c)
	wall.collision_layer = 1
	g.add_child(wall)
	wall.global_position = Vector3(me.global_position.x, ground + 0.53, me.global_position.z) + flat * 0.95
	wall.rotation.y = atan2(flat.x, flat.z)
	for i in 10:
		await physics_frame
	var bad := 0
	for low: float in [0.99, 1.01, 1.03]:
		var from := Vector3(me.global_position.x, ground + 1.11, me.global_position.z)
		var tube := Node3D.new()
		g.add_child(tube)
		tube.global_position = Vector3(from.x, ground + low, from.z) + flat * 0.35
		var s: Dictionary = (load("res://scripts/line/guns.gd") as GDScript).state("launcher")
		var hp: float = me.hp
		var n: int = g.shots.flying.size() if "flying" in g.shots else -1
		g.shots.fire_from(me, s, 0.0, from, way, tube)
		for i in 12:
			await physics_frame
		var ok: bool = me.hp >= hp
		bad += 0 if ok else 1
		print("%s tube at %.2f m behind a 1.06 m wall: %s" % ["PASS" if ok else "FAIL", low, "it flew" if ok else "it blew up in your face"])
		me.hp = me.max_hp
		tube.queue_free()
	print("ROCKET %d failed" % bad)
	root.get_node("Settings").quit_game(bad)
