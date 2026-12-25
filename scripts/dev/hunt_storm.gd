extends SceneTree
## Monster Hunt, the rough way: the test player fights, and in the middle of its attacks something always comes between: it's stunned, stopped,
## it roars, everybody is down, the phase is over. Whatever an attack has begun must end with it (a ring that went on closing after its phase
## was an error every step), and afterwards it must go on fighting.
##   godot --headless --fixed-fps 60 --path . -s res://scripts/dev/hunt_storm.gd -- --line-auto --line-mode=hunt --hunt=5 --profile=test --no-fx [--secs=300]

var g: Node
var m: Node
var b: Node
var did := {}


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/line.tscn")
	_run.call_deferred()


func _run() -> void:
	var settings := root.get_node("Settings")
	var secs := float(settings.arg("secs", "300"))
	seed(int(settings.arg("seed", "1")))
	while g == null or not is_instance_valid(g.get("mission")) or g.mission.get("beast") == null or not is_instance_valid(g.mission.beast):
		await physics_frame
		g = current_scene
	m = g.mission
	b = m.beast
	var t := 0.0
	var next := 6.0
	var quiet := 0.0            # so long it hasn't begun anything
	var longest := 0.0
	var acts := 0
	var last_phase := 0.0
	while t < secs and is_instance_valid(b) and not m.done:
		await physics_frame
		t += 1.0 / 60.0
		if m.filming():
			m.skip_film()
			continue
		if b.mood in ["sleep", "film", "own", "gone"]:
			quiet = 0.0
			continue
		for u in [g.me] + g.squad():
			if u.active():
				u.hp = maxf(u.hp, u.max_hp * 0.7)
		var n := 0
		for k in b.seen_acts:
			n += int(b.seen_acts[k])
		quiet = 0.0 if n != acts or b.mood == "stun" or b.calm_t > 0.0 else quiet + 1.0 / 60.0
		acts = n
		longest = maxf(longest, quiet)
		if quiet > 15.0 and int(quiet * 60.0) % 300 == 0:          # what does it do all that time?
			var who = b.target
			print("STORM quiet %.0f s: %s '%s' at %s goal %s, wait %.1f calm %.1f, target %s %.0f m away, sees %s, cooldowns %s" % [quiet, b.mood, b.action, str(g.plan_of(b.global_position).round()), "none" if b.goal == Vector3.INF else str(g.plan_of(b.goal).round()), b._wait, b.calm_t, who.kit_id if is_instance_valid(who) else "nobody", who.global_position.distance_to(b.global_position) if is_instance_valid(who) else 0.0, str(b._sees(who)), str(b._cds)])
		next -= 1.0 / 60.0
		if next > 0.0 or b.action == "":
			continue
		next = randf_range(0.4, 5.0)
		var what: String = ["stunned", "stopped", "roars", "again", "stunned", "stopped", "all down"].pick_random()
		if t - last_phase > secs / 3.6 and b.action != "":
			what = "phase over"
			last_phase = t
		if what == "stunned" and b.get("air") == true and str(settings.arg("hunt")) == "8":          # (water only reaches the dragon on the ground)
			what = "again"
		var key := "%s: %s" % [b.action, what]
		did[key] = int(did.get(key, 0)) + 1
		match what:
			"stunned": b.stun(randf_range(0.3, 1.5))
			"stopped": b._stop_act()
			"roars": b.roar()
			"again": b.again(0.3)
			"phase over":
				b.tricked = true
				b.calm_t = 0.0
				b._lose(1e6, "me")
			"all down":
				g.safe_until.clear()
				for u in [g.me] + g.squad():
					u.hp = 1.0
					u.armor = 0.0
					u.take_hit(500.0, b.global_position, b.uid, u.chest(), "beast")
				next = 9.0
		b._cds.clear()
	print("STORM hunt %s: %d s, phase %d, done %s, attacks %s" % [settings.arg("hunt", "1"), int(t), b.phase if is_instance_valid(b) else 0, str(m.done), str(b.seen_acts) if is_instance_valid(b) else ""])
	print("STORM in the middle of: %s" % str(did))
	print("%s it always goes on fighting (longest pause %.0f s)" % ["PASS" if longest < 60.0 else "FAIL", longest])
	settings.quit_game()
