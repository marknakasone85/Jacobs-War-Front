extends Node3D
## Test scene for the first-person hands and guns (scripts/line/viewmodel.gd) and the soldiers' new poses.
##   godot --headless --path . res://scenes/dev/viewmodel_show.tscn -- --check
##   ... -- --check --combos  every gun with everything that fits on it: sights, muzzle, hands;  --combos=p45 only that gun
##   (pictures need a window) ... -- --shots=<folder> [--only=rifle,smg+holo+grip] [--views=hip,aim,...] [--fov=75]
##   ... -- --shop --shots=<folder> [--only=...]    the guns by themselves, as the armoury shows them (view_guns.gd display)
##       --light=town     the harbour's own sunrise instead of the grey studio;  --yaw=90  turn round (where the sun stands)
## Views: hip aim run crouch wall sideL sideR sideU sideB sideT, and with a number = hundredths of a second after it began:
##   fire2 (a shot from the hip), sight2 (a shot in the sights), burst20_30 (20 shots, then 0.30 s), floor20 (looking down after
##   20 shots), throw12, stab17, cycle30, scope (the picture the HUD draws); with a number = per cent of the way: reload40, reloade40 (from an empty gun).

const View := preload("res://scripts/line/viewmodel.gd")
const Hand := preload("res://scripts/line/view_hand.gd")
const Guns := preload("res://scripts/line/view_guns.gd")
const Models := preload("res://scripts/battle/models.gd")
const Scope := preload("res://scripts/line/view_guns_scope.gd")

var cam: Camera3D
var view: View
var side_cam: Camera3D


func _arg(n: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
		if a == "--" + n:
			return "1"
	return fallback


func _ready() -> void:
	_world()
	cam = Camera3D.new()
	cam.fov = float(_arg("fov", "75"))
	cam.near = 0.05
	cam.position = Vector3(0, 1.62, 0)
	add_child(cam)
	cam.rotation.y = deg_to_rad(float(_arg("yaw", "0")))
	cam.current = true
	side_cam = Camera3D.new()
	side_cam.near = 0.01
	add_child(side_cam)
	view = View.new()
	cam.add_child(view)
	var t0 := Time.get_ticks_msec()
	view.setup("blue")
	print("setup %d ms" % (Time.get_ticks_msec() - t0))
	view.fx.set_process(false)          # here time only moves when _run() says so
	if _arg("soldiers") != "":
		_soldiers()
		return
	if _arg("combos") != "":
		_combos(_arg("combos"))
		return
	if _arg("check") != "":
		_check()
		return
	# never leave a hidden window behind
	get_tree().create_timer(float(_arg("limit", "150"))).timeout.connect(func() -> void:
		print("out of time")
		_gone())
	if _arg("shop") != "":
		_shop()
		return
	_pictures()


func _world() -> void:
	if _arg("light") == "town":
		var tl := load("res://scripts/line/town_light.gd") as GDScript
		var w2 := WorldEnvironment.new()
		w2.environment = tl.call("environment", 2)
		add_child(w2)
		add_child(tl.call("sun", 2))
		_street()
		return
	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.30, 0.42, 0.60)
	psm.sky_horizon_color = Color(0.70, 0.72, 0.74)
	psm.ground_horizon_color = Color(0.5, 0.48, 0.45)
	psm.ground_bottom_color = Color(0.25, 0.24, 0.22)
	sky.sky_material = psm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.75, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	add_child(sun)
	_street()


func _street() -> void:
	# a street corner: something behind the gun, and a wall close enough to poke
	_block(Vector3(0, -0.1, 10), Vector3(60, 0.2, 130), Color(0.42, 0.40, 0.36))
	_block(Vector3(-7, 3, -14), Vector3(8, 6, 10), Color(0.66, 0.58, 0.46))
	_block(Vector3(8, 4, -18), Vector3(9, 8, 12), Color(0.58, 0.50, 0.42))
	_block(Vector3(0, 2.5, -40), Vector3(26, 5, 4), Color(0.50, 0.47, 0.44))


func _block(p: Vector3, s: Vector3, c: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	m.mesh = b
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.roughness = 0.95
	m.material_override = mt
	m.position = p
	add_child(m)
	var body := StaticBody3D.new()
	body.set_meta("surface", "stone")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	body.add_child(cs)
	m.add_child(body)


var bad := 0


func _fail(t: String) -> void:
	bad += 1
	print("  FAIL: " + t)


## How far (mm) a hand's finger pads and bones are from what they hold.
func _touch(t: Transform3D, mir: bool, ps: PackedFloat32Array, shapes: Array) -> String:
	var o := ""
	for f in 5:
		var k := Hand.fk(ps, f)
		var pts := [k[1][0], k[1][1], k[1][2], k[2]]
		var rr: Array = Hand.F_RAD[f] if f < 4 else Hand.T_RAD
		var near := 1.0
		for j in 3:
			for q in 4:
				var u := (q + 1) / 4.0
				var p: Vector3 = (pts[j] as Vector3).lerp(pts[j + 1], u)
				if mir:
					p.x = -p.x
				near = minf(near, Hand._dist(shapes, t * p) - lerpf(rr[j], rr[j + 1], u))
		o += " %5.1f" % (near * 1000.0)
	return o


## Is every number of the gun, its parts and both arms a sane one?
func _sane(where: String) -> bool:
	var root: Node3D = view.gun["root"]
	var all := [root.transform, view.muzzle().transform]
	for n: String in view.gun["parts"]:
		all.append((view.gun["parts"][n] as Node3D).transform)
	for arm in [view.arm_r, view.arm_l]:
		for i in arm.sk.get_bone_count():
			all.append(Transform3D(Basis(arm.sk.get_bone_pose_rotation(i)), arm.sk.get_bone_pose_position(i)))
	for t: Transform3D in all:
		if not t.is_finite() or t.origin.length() > 3.0:
			_fail("%s: a part is lost at %s" % [where, t.origin])
			return false
	return true


## Do all parts sit where they belong again?
func _at_rest(where: String) -> void:
	for n: String in view.gun["parts"]:
		var p: Node3D = view.gun["parts"][n]
		if p.position.distance_to(view.gun["pivots"][n]) > 0.0006 and n != "Shell" and p.visible:
			_fail("%s: %s is %.1f mm out of place" % [where, n, p.position.distance_to(view.gun["pivots"][n]) * 1000.0])


## Do both hands hold this gun? Fingers that hold must touch it: not float (3 mm) and not sink in (7 mm; a thumb is soft).
func _hands_on(w: String, g: Dictionary, say := false) -> void:
	var ps: Dictionary = g["poses"]
	var trig := Hand._miss(g["hand_r"], false, ps["r_on"], 0, g["trigger"], []) * 1000.0
	var sl: Array = g["shape_l"]
	if g.has("over_right"):
		sl = sl + Hand.finger_shapes(g["hand_r"], false, ps["r_on"])
	var r := _touch(g["hand_r"], false, ps["r_on"], g["shape_r"])
	var l := _touch(g["hand_l"], true, ps["l"], sl)
	if say:
		print("  right hand, mm from the grip (index .. little, thumb):", r, "  trigger finger's pad %.1f mm from the trigger" % trig)
		print("  left hand:", l)
	if trig > 6.0:
		_fail("%s: the trigger finger misses the trigger by %.1f mm" % [w, trig])
	for hand in 2:
		var d := (r if hand == 0 else l).split_floats(" ", false)
		for f in range(1 if hand == 0 else 0, 5):
			if d[f] > (3.0 if f < 4 else 5.0) or d[f] < (-7.0 if f < 4 else -14.0):
				_fail("%s: finger %d of the %s hand is %.1f mm from what it holds" % [w, f, "right" if hand == 0 else "left", d[f]])
	for n: String in g.get("more_hands", {}):
		var t := _touch(g["more_hands"][n][0], true, ps[n], g["more_hands"][n][1])
		if say:
			print("  left hand on its %s:" % n, t)
		if n != "rod" and t.split_floats(" ", false)[1] > 4.0:
			_fail("%s: the left hand doesn't touch the %s" % [w, n])


## Where the barrel really ends: the furthest point of the gun close to the line of its bore. And is the view through the
## sights free? (Rays along the sight line, `lift` above it, against every triangle.)
func _measure(g: Dictionary, lift: float) -> Array:
	var mz: Vector3 = g["muzzle"]
	var s: Vector3 = g["sight"]
	var end := 0.0
	var hit := ""
	var wide := 0.026 if str(g["id"]) == "gl40" else 0.013
	for n: String in g["meshes"]:
		if (g.get("spare", []) as Array).has(n):
			continue
		var v: PackedVector3Array = (g["meshes"][n] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var pv: Vector3 = g["pivots"][n]
		var q := Vector2(s.x - pv.x, s.y + lift - pv.y)
		for i in range(0, v.size(), 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			if absf(a.x + pv.x - mz.x) < wide and absf(a.y + pv.y - mz.y) < wide:
				end = minf(end, a.z + pv.z)
			if hit == "" and minf(a.x, minf(b.x, c.x)) < q.x and maxf(a.x, maxf(b.x, c.x)) > q.x and minf(a.y, minf(b.y, c.y)) < q.y and maxf(a.y, maxf(b.y, c.y)) > q.y:
				if Geometry2D.point_is_inside_triangle(q, Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y)):
					hit = "%s at %.0f mm" % [n, -(a.z + pv.z) * 1000.0]
	return [end - mz.z, hit]


## Every gun with everything that may be on it.
func _combos(only: String) -> void:
	var arms: Dictionary = (load("res://scripts/line/arms.gd") as GDScript).get_script_constant_map()["PARTS"]
	for p: String in Guns.FITS:
		var a: Array = (arms[p]["for"] as Array).duplicate()
		var b: Array = (Guns.FITS[p] as Array).duplicate()
		a.sort()
		b.sort()
		if a != b or str(arms[p]["place"]) != Guns.PLACE_OF[p]:
			_fail("%s: arms.gd says %s for %s, view_guns.gd %s" % [p, arms[p]["place"], a, b])
		if absf(float((arms[p].get("set", {}) as Dictionary).get("zoom", 0.0)) - float(Guns.ZOOM.get(p, 0.0))) > 0.001:
			_fail("%s: another zoom in arms.gd" % p)
	if arms.size() != Guns.FITS.size():
		_fail("arms.gd has other parts than view_guns.gd")
	Guns.plain = true
	var n := 0
	for id: String in Guns.ALL:
		if only != "1" and not only.split(",").has(id):
			continue
		var fits := [{}]
		for place: String in Guns.PLACES:
			var more := []
			for p: String in Guns.FITS:
				if Guns.PLACE_OF[p] == place and Guns.key(id, {place: p}) != id:
					for f: Dictionary in fits:
						var q := f.duplicate()
						q[place] = p
						more.append(q)
			fits.append_array(more)
		var bare: Dictionary = {}
		var most := 0
		for f: Dictionary in fits:
			var w: String = Guns.key(id, f)
			view._next = ""
			view._act = ""
			view._swap(w)
			view._up = 1.0
			var g := view.gun
			most = maxi(most, int(g["tris"]))
			if bare.is_empty():
				bare = g
			_hands_on(w, g)
			_run(1.2, _st({"aim": 1.0}))
			var worst := 0.0
			for i in 12:
				view.update(0.05, _st({"aim": 1.0}))
				var t := (g["root"] as Node3D).transform
				for at_: Vector3 in [t * (g["sight"] as Vector3), t * (g["front"] as Vector3)]:
					worst = maxf(worst, Vector2(at_.x, at_.y).length() * 1000.0)
			if worst > 0.4:
				_fail("%s: sights off by %.2f mm" % [w, worst])
			var optic := str(f.get("optic", ""))
			var m := _measure(g, 0.0035 if optic == "" or id == "gl40" else 0.0)
			if absf(m[0]) > 0.0035 and id != "launcher":            # (its rocket sticks out)
				_fail("%s: the muzzle is %.1f mm off the barrel's end" % [w, float(m[0]) * 1000.0])
			if m[1] != "" and not view.is_scope() and (optic != "" or id in Guns.SIDES or id == "gl40"):
				_fail("%s: something's in the way of the sights: %s" % [w, m[1]])
			if str(f.get("muzzle", "")) != "" and id != "gl40" and (g["muzzle"] as Vector3).z > (bare["muzzle"] as Vector3).z - 0.01:
				_fail(w + ": the muzzle hasn't moved")
			if absf(view.sight_zoom() - float(Guns.ZOOM.get(optic, view.FEEL[id]["zoom"]) if id != "gl40" else view.FEEL[id]["zoom"])) > 0.001 or view.is_scope() != ((optic in ["x3", "x10"] and id != "gl40") or (id == "sniper" and optic == "")):
				_fail(w + ": wrong zoom or scope")
			for empty in [false, true]:
				view.fire()
				_run(0.1, _st())
				view.reload(0.8, empty)
				for i in 17:
					view.update(0.05, _st())
					if not _sane(w + " reloading"):
						break
				if view.busy():
					_fail(w + ": still busy after its reload")
				_at_rest(w + " after a reload")
			n += 1
			# don't keep them all
			for k: String in view.guns.keys():
				if k != w and k != str(bare["key"]):
					(view.guns[k]["root"] as Node3D).queue_free()
					view.guns.erase(k)
			if n % 10 == 0:
				await get_tree().process_frame
		print("%-9s %d ways to fit it out, at most %d triangles (%d bare)" % [id, fits.size(), most, bare["tris"]])
	print("done, %d combinations, %d failed" % [n, bad])
	Settings.quit_game(1 if bad else 0)


## The machine gun's belt: does it feed? Every shot moves it one place, it's level again before the next one, and it runs out.
func _belt() -> void:
	print("--- the machine gun's belt")
	view._next = ""
	view._act = ""
	view._swap("mg")
	view._up = 1.0
	_run(1.0, _st({"ammo": 40}))
	var b: Node3D = view.gun["parts"]["Belt"]
	var shown := func() -> int:
		var n := 0
		for c in b.get_children():
			n += 1 if c.visible else 0
		return n
	var say := func(good: bool, what: String) -> void:
		print("%s %s" % ["ok  " if good else "BAD ", what])
		bad += 0 if good else 1
	say.call(shown.call() == 10, "%d rounds hang between the box and the gun" % shown.call())
	var c4 := b.get_child(4) as Node3D
	var rest := c4.position
	var next := (b.get_child(5) as Node3D).position
	view.fire()
	var far := 0.0
	for i in 6:
		view.update(0.016, _st({"ammo": 39}))
		far = maxf(far, c4.position.distance_to(rest))
	say.call(far > rest.distance_to(next) * 0.6, "a shot moves a round %.0f mm of the %.0f to the next place" % [far * 1000.0, rest.distance_to(next) * 1000.0])
	_run(0.4, _st({"ammo": 39}))
	say.call(c4.position.distance_to(rest) < 0.0005, "and then the next one hangs where it was")
	for i in 30:                               # a burst at its real speed: it keeps up
		view.fire()
		_run(60.0 / 620.0, _st({"ammo": 38 - i}))
	say.call(view._feed_to - view._fed < 1.01, "it keeps up with a long burst (%.2f behind)" % (view._feed_to - view._fed))
	_run(0.5, _st({"ammo": 3}))
	say.call(shown.call() == 3, "with 3 left you see %d" % shown.call())
	_run(0.5, _st({"ammo": 0}))
	say.call(shown.call() == 0, "and with none left the box is empty")
	view.reload(5.2, true)
	_run(5.2 * 0.40, _st({"ammo": 0}))
	say.call(shown.call() == 0, "the old box goes away empty")
	_run(5.2 * 0.20, _st({"ammo": 0}))
	say.call(shown.call() == 10, "the new one comes with a full belt")
	view._act = ""


func _check() -> void:
	print("--- hands: %d triangles an arm (glove, guards, sleeve)" % int((Hand.meshes("blue")[0] as Mesh).get_meta("tris")))
	print("--- guns: how the hands hold them")
	for w in Guns.ALL:
		view.warm([w])
		var g: Dictionary = view.guns[w]
		print("%s: %d triangles" % [w, g["tris"]])
		_hands_on(w, g, true)
	print("--- in the sights: how far the sights are from the middle of the screen (mm, at the sight)")
	for w in Guns.ALL:
		for fov: float in [60.0, 75.0, 90.0]:
			cam.fov = fov
			view._next = ""
			view._act = ""
			view._swap(w)
			view._up = 1.0
			_run(3.0, _st({"aim": 1.0}))
			var worst := 0.0
			var wf := 0.0
			for i in 200:            # also while breathing
				view.update(0.016, _st({"aim": 1.0}))
				var t := (view.gun["root"] as Node3D).transform
				var r: Vector3 = t * (view.gun["sight"] as Vector3)
				var f: Vector3 = t * (view.gun["front"] as Vector3)
				worst = maxf(worst, Vector2(r.x, r.y).length() * 1000.0)
				wf = maxf(wf, Vector2(f.x, f.y).length() * 1000.0)
			# the muzzle node must be where the tip of the barrel is drawn
			var g2 := (view.gun["root"] as Node3D).transform
			var tip: Vector3 = g2 * (view.gun["muzzle"] as Vector3)
			var kv := tan(deg_to_rad(54.0) * 0.5)
			var kc := tan(deg_to_rad(fov) * 0.5)
			var seen := Vector2(tip.x, tip.y) / (-tip.z * kv)
			var node := view.muzzle().position
			var at_ := Vector2(node.x, node.y) / (-node.z * kc)
			var off := (seen - at_).length() * 360.0
			if fov == 75.0:
				print("  %-9s back sight %.3f  front sight %.3f   muzzle node %.2f pixels from the barrel's tip, %.2f m out" % [w, worst, wf, off, -node.z])
			if worst > 0.4 or wf > 0.4:
				_fail("%s: sights off by %.2f / %.2f mm" % [w, worst, wf])
			if off > 0.5 or absf(node.z - tip.z) > 0.0001:
				_fail("%s: muzzle off by %.1f pixels" % [w, off])
	cam.fov = 75
	print("--- everything it can do, start to finish")
	for w in Guns.ALL:
		view.show_weapon(w)
		_run(0.8, _st())
		if view.id != w or view.busy():
			_fail(w + ": not up after 0.8 s")
		_run(1.0, _st({"speed": 4.2}))
		_run(1.0, _st({"speed": 6.2, "sprint": true}))
		_run(0.5, _st({"speed": 2.0, "crouch": 1.0}))
		_run(0.4, _st({"air": true}))
		_run(0.5, _st())
		_sane(w + " moving")
		for i in 12:
			view.fire()
			_run(0.09, _st({"aim": 1.0 if i > 5 else 0.0, "look": Vector2(30, -12)}))
			_sane(w + " firing")
		_run(1.4, _st())
		_at_rest(w + " after firing")
		for empty in [false, true]:
			for secs: float in [1.5, 3.4]:
				view.reload(secs, empty)
				var t := 0.0
				while t < secs - 0.03:
					view.update(0.016, _st({"speed": 4.2 * float(empty)}))
					t += 0.016
					if not _sane(w + " reloading"):
						break
				if view._act != "reload":
					_fail("%s: a reload of %.1f s was over early" % [w, secs])
				_run(0.1, _st())
				if view.busy():
					_fail("%s: still busy after a reload of %.1f s" % [w, secs])
				_at_rest("%s after a reload" % w)
		var thrown := [0]
		var count := func() -> void: thrown[0] += 1
		view.grenade_released.connect(count)
		view.throw_grenade()
		_run(1.2, _st())
		view.grenade_released.disconnect(count)
		if thrown[0] != 1 or view.busy():
			_fail(w + ": the throw didn't finish")
		_at_rest(w + " after a throw")
		view.stab()
		_run(0.8, _st())
		if view.busy():
			_fail(w + ": the stab didn't finish")
		_at_rest(w + " after a stab")
	# everything at once, in any order
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 6000:
		match rng.randi() % 90:
			0:
				view.show_weapon(Guns.ALL[rng.randi() % Guns.ALL.size()])
			1:
				view.reload(rng.randf_range(0.2, 4.0), rng.randf() < 0.5)
			2:
				view.throw_grenade()
			8:
				view.stab()
			3, 4, 5, 6, 7:
				view.fire()
		view.update(rng.randf_range(0.001, 0.12), {"speed": rng.randf_range(0, 7), "sprint": rng.randf() < 0.3, "crouch": rng.randf(), "aim": float(rng.randf() < 0.5), "air": rng.randf() < 0.1,
			"look": Vector2(rng.randf_range(-400, 400), rng.randf_range(-400, 400))})
		if not _sane("all mixed up, step %d" % i):
			break
	view.update(0.016, {})
	print("--- soldiers: old classes and the masked ones, every pose")
	for cls in ["assault", "heavy", "scout", "engineer"]:
		for camo in ["desert", "scorn"]:
			var m := Models.build_soldier(cls, 1 if camo == "desert" else 0, camo)
			add_child(m)
			for st: Dictionary in [{"speed": 5.0}, {"speed": 0.0, "crouch": 1.0}, {"speed": 2.0, "crouch": 1.0, "move": Vector2(1, 0)}, {"downed": true}, {"downed": true, "dead": true}, {"speed": 7.0, "sprint": true}, {"dead": true}, {"speed": 0.0}]:
				for i in 50:
					Models.animate_soldier(m, st, 0.016)
				var sk: Skeleton3D = m.get_node("Skeleton")
				for q in sk.get_bone_count():
					if not sk.get_bone_pose(q).is_finite():
						_fail("%s %s: broken bone in %s" % [cls, camo, st])
			print("  %-9s %-7s %d triangles" % [cls, camo, Models.triangle_count(m)])
			m.queue_free()
	_belt()
	print("done, %d failed" % bad)
	Settings.quit_game(1 if bad else 0)


const STILL := {"speed": 0.0, "sprint": false, "crouch": 0.0, "aim": 0.0, "air": false, "look": Vector2.ZERO}


func _st(over := {}) -> Dictionary:
	var s := STILL.duplicate()
	s.merge(over, true)
	return s


func _run(secs: float, st: Dictionary) -> void:
	var n := int(secs / 0.016)
	for i in n:
		view.update(0.016, st)


func _pictures() -> void:
	var dir := _arg("shots", "/tmp")
	var only: Array = Array(_arg("only", ",".join(Guns.ALL)).split(",")).map(func(x: String) -> String: return Guns.key(x))
	var views := _arg("views", "hip,aim").split(",")
	for i in 8:
		await get_tree().process_frame
	view.show_weapon(only[0])
	for w: String in only:
		var t0 := Time.get_ticks_msec()
		view.warm([w])
		print("%s: %d ms, %d triangles" % [w, Time.get_ticks_msec() - t0, view.guns[w]["tris"]])
		for v in views:
			view._next = ""
			view._act = ""
			view._swap(w)
			view._up = 1.0
			var base := cam.fov
			var name_ := v
			if v == "hip":
				_run(0.6, _st())
			elif v == "aim":
				_run(0.6, _st({"aim": 1.0}))
			elif v == "run":
				_run(0.75, _st({"speed": 6.2, "sprint": true}))
			elif v == "crouch":
				_run(0.6, _st({"crouch": 1.0}))
			elif v.begins_with("fire") or v.begins_with("sight"):
				var how := _st({"aim": 1.0}) if v.begins_with("sight") else _st()
				_run(0.6, how)
				view.fire()
				view.update(0.001, how)
				_run(float(v.trim_prefix("fire").trim_prefix("sight")) / 100.0, how)
			elif v.begins_with("belt"):          # belt3_04: 3 rounds left, 0.04 s after a shot
				var bn := v.trim_prefix("belt").split("_")
				_run(0.6, _st({"ammo": int(bn[0])}))
				view.fire()
				_run(float(bn[1]) / 100.0 if bn.size() > 1 else 0.02, _st({"ammo": int(bn[0])}))
			elif v.begins_with("burst") or v.begins_with("floor"):
				_run(0.5, _st())
				var nums := v.substr(5).split("_")
				var every := 60.0 / float(({"rifle": 680, "smg": 850, "mg": 620, "sniper": 45, "shotgun": 72, "pistol": 320, "launcher": 40, "p45": 260, "p57": 340, "wheel": 105, "gl40": 40} as Dictionary)[view.id])
				for i in int(nums[0]):
					view.fire()
					_run(every, _st())
				_run(float(nums[1]) / 100.0 if nums.size() > 1 else 1.2, _st())
				if v.begins_with("floor"):
					side_cam.look_at_from_position(cam.global_transform * Vector3(0.5, -0.75, 0.5), cam.global_transform * Vector3(1.3, -1.62, -0.25), Vector3.UP)
					side_cam.fov = 50.0
					side_cam.current = true
					view.visible = false
			elif v == "wall":                    # nose against a wall
				_run(0.5, _st())
				cam.position = Vector3(-7, 1.62, -8.6)
			elif v.begins_with("reload"):         # reload40 = 40% of the way through, reloade40 with an empty gun
				var emp := v.begins_with("reloade")
				_run(0.5, _st())
				view.reload(2.0, emp)
				_run(2.0 * float(v.trim_prefix("reloade" if emp else "reload")) / 100.0, _st())
			elif v.begins_with("throw"):
				_run(0.5, _st())
				view.throw_grenade()
				_run(float(v.trim_prefix("throw")) / 100.0, _st())
			elif v.begins_with("stab"):
				_run(0.5, _st())
				view.stab()
				_run(float(v.trim_prefix("stab")) / 100.0, _st())
			elif v.begins_with("cycle"):
				_run(0.5, _st())
				view.fire()
				_run(float(v.trim_prefix("cycle")) / 100.0, _st())
			elif v.begins_with("side"):           # sideL sideR sideU sideB: look at the grip from another side
				_run(0.6, _st())
				var g: Transform3D = (view.gun["root"] as Node3D).global_transform
				var dv: Vector3 = {"sideL": Vector3(-0.42, 0.10, 0.12), "sideR": Vector3(0.42, 0.10, 0.05), "sideU": Vector3(-0.10, -0.40, 0.10), "sideB": Vector3(0.05, 0.12, 0.42), "sideT": Vector3(-0.16, 0.0, 0.03)}.get(v, Vector3(-0.4, 0, 0))
				var aim: Vector3 = Vector3(0, -0.02, -0.12) if v != "sideT" else Vector3(0, -0.02, -0.05)
				side_cam.look_at_from_position(g * (aim + dv), g * aim, Vector3.UP)
				side_cam.fov = 75.0
				side_cam.current = true
			elif v == "scope":                   # through the scope, with the picture the HUD draws
				_run(0.6, _st({"aim": 1.0}))
				view.visible = false
				cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) / view.sight_zoom()))
				var lay := CanvasLayer.new()
				var pic := Control.new()
				pic.set_anchors_preset(Control.PRESET_FULL_RECT)
				pic.draw.connect(func() -> void: Scope.paint(pic, pic.size, view.scope_kind(), ThemeDB.fallback_font))
				lay.add_child(pic)
				add_child(lay)
				await _shot("%s/%s_%s.png" % [dir, w.replace("+", "_"), name_])
				lay.queue_free()
				view.visible = true
				cam.fov = base
				continue
			elif v.begins_with("look"):           # look40_-20: turned so many degrees round the gun's own middle, from close by
				_run(0.6, _st())
				var deg := v.trim_prefix("look").split("_")
				var g: Transform3D = (view.gun["root"] as Node3D).global_transform
				var mid := g * Vector3(0, 0.03, -0.06)
				var from := mid + g.basis.orthonormalized() * (Basis(Vector3.UP, deg_to_rad(float(deg[0]))) * Basis(Vector3.RIGHT, deg_to_rad(float(deg[1])))) * Vector3(0, 0, 0.36)
				side_cam.look_at_from_position(from, mid, Vector3.UP)
				side_cam.fov = 60.0
				side_cam.current = true
			await _shot("%s/%s_%s.png" % [dir, w.replace("+", "_"), name_])
			view.visible = true
			cam.current = true
			cam.position = Vector3(0, 1.62, 0)
			cam.fov = base
	print("done")
	_gone()


## The guns by themselves, lying in the light of a shop: three quarters from the front, left and right.
func _shop() -> void:
	var dir := _arg("shots", "/tmp")
	view.visible = false
	cam.current = false
	side_cam.current = true
	side_cam.fov = 30.0
	for w: String in _arg("only", ",".join(Guns.ALL)).split(","):
		var st: Node3D = Guns.display(w)
		add_child(st)
		st.position = Vector3(0, 1.6, -3.0)
		while not st.has_meta("size"):
			await get_tree().process_frame
		var size: Vector3 = st.get_meta("size")
		for q in 2:
			var d := maxf(size.z * 1.05, 0.30) / tan(deg_to_rad(15.0)) * 0.36
			side_cam.look_at_from_position(st.position + Vector3(-1.0 if q == 0 else 1.0, 0.28, -0.42 if q == 0 else 0.30).normalized() * d, st.position, Vector3.UP)
			await _shot("%s/shop_%s_%s.png" % [dir, w.replace("+", "_"), "L" if q == 0 else "R"])
		print("%s: %.0f x %.0f x %.0f mm" % [w, size.x * 1000.0, size.y * 1000.0, size.z * 1000.0])
		st.queue_free()
	print("done")
	_gone()


## Leave at once: a hidden window sometimes hangs in the engine's own goodbye (shaders still being made), and it must not stay.
func _gone() -> void:
	await get_tree().create_timer(0.3).timeout
	OS.kill(OS.get_process_id())


## Pictures of the soldiers' new poses and the masked enemy.
func _soldiers() -> void:
	var dir := _arg("shots", "/tmp")
	view.visible = false
	var men := []
	var put := func(cls: String, camo: String, team: int, pos: Vector3, turn: float, st: Dictionary) -> void:
		var m := Models.build_soldier(cls, team, camo)
		m.position = pos
		m.rotation.y = turn
		add_child(m)
		var full := {"speed": 0.0, "move": Vector2(0, 1), "aim_pitch": 0.0, "sprint": false, "air": false, "firing": false, "dead": false}
		full.merge(st, true)
		for i in 80 + int(st.get("frames", 0)):
			Models.animate_soldier(m, full, 0.016)
		men.append(m)
	var clear := func() -> void:
		for m: Node3D in men:
			m.queue_free()
		men.clear()
	# face to face: ours, then theirs, turned a little to the camera (models face -Z)
	put.call("assault", "desert", 1, Vector3(-1.5, 0, -4.6), PI - 0.25, {})
	put.call("assault", "scorn", 0, Vector3(-0.5, 0, -4.6), PI - 0.2, {})
	put.call("heavy", "scorn", 0, Vector3(0.5, 0, -4.6), PI - 0.1, {"weapon": "lmg"})
	put.call("engineer", "scorn", 0, Vector3(1.45, 0, -4.6), PI + 0.15, {})
	put.call("scout", "scorn", 0, Vector3(2.4, 0, -4.6), PI + 0.3, {})
	cam.fov = 48
	cam.position = Vector3(0.45, 1.35, 0)
	cam.rotation = Vector3(-0.05, 0, 0)
	await _shot(dir + "/scorn_front.png")
	for m: Node3D in men:
		m.rotation.y += PI * 0.75
	await _shot(dir + "/scorn_back.png")
	# the four heads from the side and the front: they must be told apart by outline
	(men[0] as Node3D).visible = false
	for q in 2:
		for i in range(1, 5):
			(men[i] as Node3D).rotation.y = -PI * 0.5 if q == 0 else PI + 0.35
			(men[i] as Node3D).position.x = -2.4 + i * 1.15
		cam.fov = 26
		cam.rotation = Vector3.ZERO
		cam.position = Vector3(0.475, 1.55, 1.0)
		await _shot(dir + ("/heads_side.png" if q == 0 else "/heads_front.png"))
	clear.call()
	cam.fov = 48
	cam.rotation = Vector3(-0.05, 0, 0)
	cam.position = Vector3(0.1, 1.2, 0)
	# poses: crouched still, crouched walking, half way, wounded from two sides
	put.call("assault", "desert", 1, Vector3(-2.2, 0, -4.4), -PI * 0.5, {"crouch": 1.0})
	put.call("assault", "desert", 1, Vector3(-1.2, 0, -4.4), PI + 0.5, {"crouch": 1.0})
	put.call("assault", "desert", 1, Vector3(-0.1, 0, -4.4), -PI * 0.5, {"crouch": 1.0, "speed": 2.0, "frames": 12})
	put.call("engineer", "scorn", 0, Vector3(1.0, 0, -4.4), PI + 0.3, {"crouch": 1.0})
	put.call("assault", "desert", 1, Vector3(2.2, 0, -4.4), -PI * 0.5, {"crouch": 0.5})
	cam.position = Vector3(0.1, 1.2, 0)
	await _shot(dir + "/crouch.png")
	clear.call()
	put.call("assault", "desert", 1, Vector3(-1.6, 0, -3.6), PI + 0.5, {"downed": true})
	put.call("engineer", "desert", 1, Vector3(0.1, 0, -3.6), -PI * 0.5, {"downed": true, "frames": 40})
	put.call("scout", "desert", 1, Vector3(1.5, 0, -3.6), PI - 0.6, {"downed": true, "frames": 70})
	put.call("assault", "scorn", 0, Vector3(0.75, 0, -5.4), PI, {"downed": true, "frames": 20})
	cam.position = Vector3(0.1, 1.3, 0)
	cam.rotation.x = -0.2
	await _shot(dir + "/downed.png")
	clear.call()
	# 25 m: can you read the sign? Then pairs at 80 m at the game's field of view: on a white wall, and in shadow
	put.call("assault", "desert", 1, Vector3(-1.2, 0, -25), PI, {})
	put.call("assault", "scorn", 0, Vector3(0.0, 0, -25), PI, {})
	put.call("heavy", "scorn", 0, Vector3(1.3, 0, -25), PI, {"weapon": "lmg"})
	cam.rotation = Vector3.ZERO
	cam.position = Vector3(0, 1.62, 0)
	cam.fov = 75
	await _shot(dir + "/far25_shade.png")
	for m: Node3D in men:
		m.position.z += 60.0
	cam.position.z = 60.0
	await _shot(dir + "/far25.png")
	clear.call()
	_block(Vector3(-24, 3, -24), Vector3(6, 6, 4), Color(0.9, 0.89, 0.86))
	cam.position = Vector3(-11, 1.62, 60)
	put.call("assault", "desert", 1, Vector3(-25, 0, -20), PI, {})
	put.call("assault", "scorn", 0, Vector3(-23, 0, -20), PI, {})
	put.call("assault", "desert", 1, Vector3(-0.8, 0, -20), PI, {})
	put.call("engineer", "scorn", 0, Vector3(1.0, 0, -20), PI, {})
	cam.fov = 75
	await _shot(dir + "/far80.png")
	cam.fov = 75.0 / 1.5
	await _shot(dir + "/far80_sights.png")
	print("done")
	_gone()


## The scene draws the picture itself: a hidden window behind a full-screen game is never drawn by the system.
func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
		RenderingServer.force_draw(false, 0.016)
	get_viewport().get_texture().get_image().save_png(path)
