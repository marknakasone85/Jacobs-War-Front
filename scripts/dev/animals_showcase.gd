extends Node3D
## Dev showcase for models_animal.gd: every kind and variant standing, walking, running, grazing and alarmed.
##   godot --headless --path . res://scenes/dev/animals_showcase.tscn -- --check        (builds + animates everything, exit 0/1)
##   godot --path . res://scenes/dev/animals_showcase.tscn -- --screenshot=<file.png> --shot-delay=1 --quit-after-shot
##       [--views=a,b,c]   (one png per view: <file>_<view>.png; views: overview, close_<kind>, var_<kind>, far)
## Layout: one block per variant (x), one row per kind (z), the five states side by side, all facing left (-X).
## The helpers of Hold the Line (pigeon, saint_bernard, giant_rat, sloth, llama, kangaroo, elephant, snow_monkey,
## polar_bear) are bigger models; look at them with
##   godot --path . --resolution 1280x720 res://scenes/dev/animals_showcase.tscn -- --shots=<folder> [--kinds=a,b] [--cards=stand,face]
## which saves <folder>/<kind>.jpg (all its cards on one sheet: next to a soldier, its face, every phase of its steps, what
## it can do) and <folder>/<kind>_<card>.jpg. --check takes --kinds too.

const Animals := preload("res://scripts/battle/models_animal.gd")

const STATES := {
	"stand": {},
	"walk": {"speed": 1.3},
	"run": {"speed": 6.0},
	"graze": {"graze": true},
	"alarm": {"alarm": 1.0},
}
const STATE_ORDER := ["stand", "walk", "run", "graze", "alarm"]
const ROW := 4.5
const COL := 3.4
const BLOCK := 19.0

## What to look at: l long, h high (m), head: where the face is, r: how much of it to show.
## cards: [name, st, seconds before the picture, from where (deg round: 0 front, 90 its right side, 180 behind; deg up),
## what: "body" "face" or "strip" (six of them, a sixth of a step apart)]
const HELPERS := {
	"pigeon": {"l": 0.34, "h": 0.28, "head": Vector3(0, 0.24, -0.09), "r": 0.075, "cards": [
		["stand", {}, 1.5, 55, 12, "body"], ["side", {}, 1.5, 90, 4, "body"], ["face", {}, 1.0, 35, 5, "face"],
		["walk", {"speed": 0.45}, 1.5, 90, 4, "strip"], ["fly", {"speed": 7.0, "fly": true, "flap": true}, 1.5, 120, 12, "strip"],
		["glide", {"speed": 7.0, "fly": true, "flap": false}, 2.5, 40, 25, "body"], ["above", {"speed": 7.0, "fly": true, "flap": true}, 1.5, 160, 60, "strip"],
		["peck", {"graze": true}, 2.0, 75, 8, "strip"]]},
	"saint_bernard": {"l": 1.35, "h": 0.98, "head": Vector3(0, 0.95, -0.72), "r": 0.24, "cards": [
		["stand", {"sit": false}, 2.0, 50, 10, "body"], ["side", {"sit": false}, 2.0, 90, 3, "body"], ["face", {"sit": false}, 2.0, 28, 4, "face"],
		["sit", {"sit": true}, 3.0, 40, 8, "body"], ["walk", {"speed": 1.2}, 2.0, 90, 3, "strip"], ["trot", {"speed": 3.1}, 2.0, 90, 3, "strip"],
		["run", {"speed": 7.0}, 2.0, 90, 3, "strip"], ["back", {"alert": true}, 2.0, 215, 14, "body"]]},
	"giant_rat": {"l": 0.8, "h": 0.19, "head": Vector3(0, 0.12, -0.22), "r": 0.085, "cards": [
		["stand", {}, 1.5, 50, 12, "body"], ["side", {}, 1.5, 90, 4, "body"], ["face", {}, 1.0, 35, 8, "face"],
		["walk", {"speed": 0.5}, 1.5, 90, 4, "strip"], ["run", {"speed": 2.4}, 1.5, 90, 4, "strip"], ["alert", {"alert": true}, 2.5, 50, 6, "body"],
		["sniff", {"sniff": true}, 2.0, 80, 5, "body"], ["back", {}, 1.5, 200, 30, "body"]]},
	"sloth": {"l": 0.75, "h": 0.4, "head": Vector3(0, 0.3, -0.3), "r": 0.13, "cards": [
		["stand", {}, 1.5, 50, 10, "body"], ["side", {}, 1.5, 90, 4, "body"], ["face", {}, 1.0, 20, 5, "face"],
		["crawl", {"speed": 0.15}, 3.0, 90, 5, "strip"], ["hang", {"hang": true}, 3.0, 55, -6, "body"],
		["hang_go", {"hang": true, "speed": 0.25}, 3.0, 90, 0, "strip"], ["hang_face", {"hang": true}, 3.0, 20, -20, "body"], ["wave", {"wave": true}, 3.0, 15, 6, "body"]]},
	"llama": {"l": 1.45, "h": 1.75, "head": Vector3(0, 1.65, -0.72), "r": 0.24, "cards": [
		["stand", {}, 1.5, 50, 6, "body"], ["side", {}, 1.5, 90, 2, "body"], ["face", {}, 1.0, 35, 3, "face"],
		["walk", {"speed": 1.3}, 1.5, 90, 2, "strip"], ["run", {"speed": 4.5}, 1.5, 90, 2, "strip"], ["ears", {"cross": true}, 1.5, 60, 4, "face"],
		["spit", {"spit": true}, 0.47, 80, 3, "body"], ["back", {}, 1.5, 215, 12, "body"]]},
	"kangaroo": {"l": 1.6, "h": 1.6, "head": Vector3(0, 1.4, -0.35), "r": 0.22, "cards": [
		["stand", {}, 3.0, 50, 6, "body"], ["side", {}, 3.0, 90, 2, "body"], ["face", {}, 3.0, 30, 3, "face"],
		["hop", {"speed": 3.1}, 1.5, 90, 2, "strip"], ["fast", {"speed": 8.0}, 1.5, 90, 2, "strip"], ["pouch", {}, 3.0, 12, 4, "body"],
		["back", {}, 3.0, 215, 10, "body"], ["slow", {"speed": 0.6}, 2.0, 90, 2, "strip"]]},
	"elephant": {"l": 3.6, "h": 2.8, "head": Vector3(0, 2.2, -1.9), "r": 0.95, "cards": [
		["stand", {}, 1.5, 50, 6, "body"], ["side", {}, 1.5, 90, 2, "body"], ["face", {}, 1.0, 25, 3, "face"],
		["walk", {"speed": 1.4}, 1.5, 90, 2, "strip"], ["push", {"speed": 0.5, "push": true}, 2.5, 60, 5, "body"],
		["pushes", {"speed": 0.5, "push": true}, 2.5, 90, 2, "strip"], ["back", {}, 1.5, 215, 12, "body"],
		["trumpet", {"trumpet": true}, 2.5, 60, 3, "body"]]},
	"snow_monkey": {"l": 0.65, "h": 0.6, "head": Vector3(0, 0.55, -0.27), "r": 0.13, "cards": [
		["stand", {"sit": false}, 1.5, 50, 8, "body"], ["side", {"sit": false}, 1.5, 90, 3, "body"], ["face", {"sit": false}, 1.0, 25, 3, "face"],
		["sit", {"sit": true}, 3.0, 40, 6, "body"], ["hold", {"hold": true, "sit": true}, 3.0, 25, 6, "body"],
		["walk", {"speed": 1.0}, 1.5, 90, 3, "strip"], ["run", {"speed": 4.0, "hold": true}, 1.5, 90, 3, "strip"], ["back", {"sit": true}, 3.0, 215, 12, "body"],
		["alert", {"alert": true}, 3.0, 50, 5, "body"]]},
	"polar_bear": {"l": 2.4, "h": 1.5, "head": Vector3(0, 1.3, -1.35), "r": 0.4, "cards": [
		["stand", {}, 1.5, 50, 6, "body"], ["side", {}, 1.5, 90, 2, "body"], ["face", {}, 1.0, 30, 2, "face"],
		["walk", {"speed": 1.3}, 1.5, 90, 2, "strip"], ["run", {"speed": 6.5}, 1.5, 90, 2, "strip"], ["roar", {"roar": true}, 2.5, 45, 3, "body"],
		["roar_face", {"roar": true}, 2.5, 30, 0, "face"], ["back", {}, 1.5, 215, 12, "body"]]},
}

var cam: Camera3D
var entries: Array = []  # [model, kind, state]


func _arg(n: String, fallback := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return a.substr(n.length() + 3)
		if a == "--" + n:
			return "1"
	return fallback


func _speed_for(kind: String, state: String) -> float:
	if state == "walk":
		return 1.3
	if state == "run":
		return {"camel": 9.0, "chicken": 4.0}.get(kind, 6.0)
	return 0.0


func _st(kind: String, state: String) -> Dictionary:
	var d: Dictionary = (STATES[state] as Dictionary).duplicate()
	d["speed"] = _speed_for(kind, state)
	return d


func _ready() -> void:
	if _arg("check") != "":
		_check()
		return
	if _arg("shots") != "":
		_helpers()
		return
	_environment()
	var kinds := Animals.KINDS
	for vi in 4:
		for ki in kinds.size():
			var kind: String = kinds[ki]
			if vi >= Animals.variants(kind):
				continue
			for si in STATE_ORDER.size():
				var m := Animals.build(kind, vi)
				m.position = Vector3(vi * BLOCK + si * COL, 0, ki * ROW)
				m.rotation.y = PI * 0.5
				add_child(m)
				entries.append([m, kind, STATE_ORDER[si]])
	# warm the animation up
	for i in 60:
		_tick(1.0 / 30.0)
	if _arg("screenshot") != "":
		_shots.call_deferred()


func _tick(dt: float) -> void:
	for e in entries:
		Animals.animate(e[0], _st(e[1], e[2]), dt)


func _process(dt: float) -> void:
	_tick(dt)


func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.35, 0.55, 0.85)
	pm.sky_horizon_color = Color(0.75, 0.82, 0.88)
	pm.ground_horizon_color = Color(0.7, 0.68, 0.6)
	sky.sky_material = pm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(400, 400)
	ground.mesh = pl
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 0.45, 0.32)
	gm.roughness = 1.0
	pl.material = gm
	ground.position = Vector3(40, 0, 10)
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)


func _view(name: String) -> void:
	var tgt := Vector3.ZERO
	var pos := Vector3.ZERO
	for e in entries:
		(e[0] as Node3D).visible = true
	var kinds := Animals.KINDS
	if name == "overview":
		tgt = Vector3(7.0, 0.6, 9.0)
		pos = Vector3(8.0, 9.0, 36.0)
		cam.fov = 50.0
	elif name == "far":
		tgt = Vector3(7.0, 0.5, 9.0)
		pos = Vector3(8.0, 3.0, 66.0)
		cam.fov = 28.0
	elif name.begins_with("close_") or name.begins_with("var_"):
		var parts := name.split("_")
		var ki := kinds.find(parts[1])
		var vi := 0
		if name.begins_with("var_"):
			vi = int(parts[2]) if parts.size() > 2 else 0
		tgt = Vector3(vi * BLOCK + 6.8, 1.0, ki * ROW)
		for e in entries:
			(e[0] as Node3D).visible = (e[1] == kinds[ki] and absf((e[0] as Node3D).position.x - tgt.x) < 9.0)
		pos = tgt + Vector3(0.5, 0.9, {"chicken": 3.6, "goat": 6.5}.get(kinds[ki], 9.5))
		if kinds[ki] == "chicken":
			tgt.y = 0.25
		cam.fov = 40.0
	cam.global_position = pos
	cam.look_at(tgt, Vector3.UP)


func _shots() -> void:
	await get_tree().create_timer(float(_arg("shot-delay", "1"))).timeout
	var base := _arg("screenshot")
	var views := _arg("views", "overview").split(",")
	for v in views:
		_view(v)
		for i in 4:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var path := base if views.size() == 1 else base.get_basename() + "_" + v + ".png"
		img.save_png(path)
		print("saved ", path)
	if _arg("quit-after-shot") != "":
		get_tree().quit()


func _finite(n: Node) -> bool:
	if n is Node3D:
		var t := (n as Node3D).transform
		for v in [t.origin, t.basis.x, t.basis.y, t.basis.z]:
			if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
				return false
	for c in n.get_children():
		if not _finite(c):
			return false
	return true


func _bounds(n: Node, bb: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		bb[0] = box if bb[0] == null else (bb[0] as AABB).merge(box)
	for c in n.get_children():
		_bounds(c, bb)


func _check() -> void:
	var ok := true
	var states := {"stand": {}, "walk": {"speed": 1.2}, "trot": {"speed": 3.5}, "run": {"speed": 6.0}, "sprint": {"speed": 9.0},
		"graze": {"graze": true}, "alarm": {"alarm": 1.0, "speed": 0.0}, "turn": {"speed": 2.0, "turn": 1.5}}
	print("kind variant tris  size(LxHxW m)  groundY")
	for kind: String in Animals.KINDS:
		if _arg("kinds") != "" and not _arg("kinds").split(",").has(kind):
			continue
		for v in Animals.variants(kind) + 2:
			var m := Animals.build(kind, v)
			if m == null:
				ok = false
				print("FAIL build ", kind, v)
				continue
			add_child(m)
			for sn: String in states:
				for i in 90:
					Animals.animate(m, states[sn], 1.0 / 30.0)
					if i % 15 == 0 and not _finite(m):
						ok = false
						print("FAIL non-finite ", kind, v, sn)
			for i in 60:
				Animals.animate(m, {}, 1.0 / 30.0)
			var bb := [null]
			_bounds(m, bb)
			var b: AABB = bb[0]
			if v < Animals.variants(kind):
				print("%-8s %d  %5d  %.2f x %.2f x %.2f   %.3f" % [kind, v, Animals.triangle_count(m), b.size.z, b.end.y, b.size.x, b.position.y])
			if b.position.y < -0.08 or b.position.y > 0.08:
				ok = false
				print("FAIL feet not on ground ", kind, v, b.position.y)
			m.queue_free()
	ok = _check_helpers() and ok
	print("Animals check: ", "OK" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


# ================================================================= the helpers of Hold the Line
const Models := preload("res://scripts/battle/models.gd")
const Look := preload("res://scripts/battle/look.gd")


func _wanted() -> Array:
	var k := _arg("kinds")
	return [] if k == "all" else (Array(k.split(",")) if k != "" else Animals.MORE)


## Every helper: does it build, how big, how many triangles, is the second one quick, does every state run, do its feet stay
## where they are while they're on the ground?
func _check_helpers() -> bool:
	var ok := true
	print("helper         tris   long  high  wide  made in / second one    feet slide (part of the way it goes)")
	for kind: String in _wanted():
		if not Animals.MORE.has(kind):
			continue
		var t0 := Time.get_ticks_usec()
		var m := Animals.build(kind, 1)
		var t1 := Time.get_ticks_usec()
		var m2 := Animals.build(kind, 2)
		var t2 := Time.get_ticks_usec()
		if m == null or m2 == null:
			ok = false
			print("FAIL build ", kind)
			continue
		m2.free()
		add_child(m)
		var d: Dictionary = HELPERS[kind]
		var bb := [null]
		_bounds(m, bb)
		var b: AABB = bb[0]
		var tris := Animals.triangle_count(m)
		var most := 12000 if kind == "elephant" else 9000
		if tris > most:
			ok = false
			print("FAIL too many triangles ", kind, " ", tris)
		if b.end.y > float(d["h"]) * 1.25 or b.end.y < float(d["h"]) * 0.75 or b.size.z > float(d["l"]) * 1.35 or b.size.z < float(d["l"]) * 0.7:
			ok = false
			print("FAIL size ", kind, " ", b)
		var states := {"nothing": {}, "slow": {"speed": 0.4}, "mission": {"speed": 3.1}, "fast": {"speed": 7.0}, "alarm": {"alarm": 1.0, "graze": true}, "turn": {"speed": 1.0, "turn": 1.5}}
		for c: Array in d["cards"]:
			states[c[0]] = c[1]
		for sn: String in states:
			for i in 120:
				Animals.animate(m, states[sn], 1.0 / 30.0)
				if i % 10 == 0 and not _finite(m):
					ok = false
					print("FAIL non-finite ", kind, " ", sn)
					break
				if i % 10 == 0 and not _finite_bones(m):
					ok = false
					print("FAIL bones ", kind, " ", sn)
					break
		var slides := ""
		for c: Array in d["cards"]:
			if c[5] == "strip" and float((c[1] as Dictionary).get("speed", 0.0)) > 0.0 and not (c[1] as Dictionary).has("fly"):
				slides += "%s %.2f  " % [c[0], _slide(m, c[1])]
		print("%-13s %5d   %.2f  %.2f  %.2f   %d ms / %.2f ms    %s" % [kind, tris, b.size.z, b.end.y, b.size.x, (t1 - t0) / 1000, (t2 - t1) / 1000.0, slides])
		m.free()
	return ok


func _finite_bones(m: Node3D) -> bool:
	var sk := m.get_node("Skeleton") as Skeleton3D
	for i in sk.get_bone_count():
		var t := sk.get_bone_global_pose(i)
		if not t.is_finite() or t.origin.length() > 12.0:
			return false
	return true


## How far a foot that's down moves over the ground, as a part of how far the animal goes meanwhile (0 = stays put).
func _slide(m: Node3D, st: Dictionary) -> float:
	var sk := m.get_node("Skeleton") as Skeleton3D
	var toes := []
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).begins_with("Toe"):
			toes.append(i)
	if toes.is_empty():
		return -1.0
	var dt := 1.0 / 60.0
	var sp: float = st["speed"]
	for i in 240:
		Animals.animate(m, st, dt)
	var was := []
	var low := []
	for t: int in toes:
		was.append(sk.get_bone_global_pose(t).origin)
		low.append(100.0)
	var all := []
	for i in 180:
		Animals.animate(m, st, dt)
		var row := []
		for k in toes.size():
			var p := sk.get_bone_global_pose(toes[k]).origin
			low[k] = minf(low[k], p.y)
			row.append([p, p.z - (was[k] as Vector3).z])
			was[k] = p
		all.append(row)
	var moved := 0.0
	var n := 0
	var air := bool(st.get("hang", false))          # on a wire the hands that hold are the highest, not the lowest
	if air:
		for k in toes.size():
			low[k] = -1000.0
			for row: Array in all:
				low[k] = maxf(low[k], (row[k][0] as Vector3).y)
	var size := float((HELPERS[m.get_meta("an")["kind"]] as Dictionary)["h"])
	for i in range(1, all.size()):
		for k in toes.size():
			var y0 := absf((all[i][k][0] as Vector3).y - float(low[k]))
			var y1 := absf((all[i - 1][k][0] as Vector3).y - float(low[k]))
			if not air and float(low[k]) > sk.get_bone_global_rest(toes[k]).origin.y + 0.03 * size:
				continue                    # a hand that carries something
			if y0 < 0.006 * size and y1 < 0.006 * size:
				moved += absf(float(all[i][k][1]) / dt - sp)
				n += 1
	return moved / maxf(1.0, n) / sp


func _stage() -> void:
	var we := WorldEnvironment.new()
	we.environment = Look.make_environment("temperate", 1)
	we.environment.volumetric_fog_enabled = false
	add_child(we)
	var sun := DirectionalLight3D.new()
	Look.setup_sun(sun, "temperate", 1)
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-42, 28, 0) if _arg("sun") == "" else Vector3(-float(_arg("sun").split(",")[0]), float(_arg("sun").split(",")[1]), 0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(300, 300)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.58, 0.48)
	gm.roughness = 1.0
	var ns := FastNoiseLite.new()
	ns.frequency = 0.03
	var im := ns.get_seamless_image(256, 256)
	im.convert(Image.FORMAT_RGB8)
	im.adjust_bcs(1.25, 0.35, 1.0)
	im.generate_mipmaps()
	gm.albedo_texture = ImageTexture.create_from_image(im)
	gm.uv1_scale = Vector3(120, 120, 1)
	pl.material = gm
	ground.mesh = pl
	ground.name = "Ground"
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 24.0
	add_child(cam)


func _aim(at: Vector3, tall: float, wide: float, yaw: float, pitch: float) -> void:
	var aspect := 16.0 / 9.0
	var half := deg_to_rad(cam.fov * 0.5)
	var dist := maxf(tall * 0.5, wide * 0.5 / aspect) / tan(half) * 1.12
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	var dir := Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))
	cam.global_position = at + dir * (dist + wide * 0.15)
	cam.near = maxf(0.02, dist * 0.02)
	cam.look_at(at, Vector3.UP)
	(get_node("Ground") as Node3D).visible = cam.global_position.y > 0.02


## Draws right now and gives the picture back, without waiting for the window: a hidden window behind a full-screen game
## gets no turn to draw at all.
func _snap() -> Image:
	_settle(self)
	for i in 4:
		RenderingServer.force_draw(false, 1.0 / 60.0)
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


func _settle(n: Node) -> void:
	if n is Node3D:
		(n as Node3D).force_update_transform()
	if n is Skeleton3D:
		n.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	for c in n.get_children():
		_settle(c)


## Six of them, a sixth of a step apart, in two rows of three.
func _strip(kind: String, d: Dictionary, c: Array, dir: String) -> Image:
	var st: Dictionary = c[1]
	var l: float = d["l"]
	var h: float = d["h"]
	var up := 0.0
	var extra: Array = []
	if bool(st.get("hang", false)):
		up = h * 2.2
		extra.append(_wire(up))
	elif st.has("fly"):
		up = h * 2.0
	var gap := l * (1.12 if not st.has("fly") else 1.6)
	var across := absf(sin(deg_to_rad(float(c[3])))) < 0.7
	var out := Image.create_empty(800, 450, false, Image.FORMAT_RGB8)
	for half in 2:
		var gone: Array = []
		for i in 3:
			var m := Animals.build(kind, i)
			add_child(m)
			gone.append(m)
			m.position = Vector3(0, up, (1 - i) * gap) if not across else Vector3((1 - i) * gap * 1.4, up, 0)
			var a: Dictionary = m.get_meta("an")
			a["bl"] = 60.0
			for k in int(float(c[2]) * 30.0):
				Animals.animate(m, st, 1.0 / 30.0)
			a["ph"] = (half * 3 + i) / 6.0
			if c[0] == "peck":
				a["pkt"] = 0.0
				for k in 2 + (half * 3 + i) * 5:
					Animals.animate(m, st, 1.0 / 30.0)
			Animals.animate(m, st, 0.0001)
		var wide := gap * 3.0 * (1.0 if not across else 1.4)
		var tall := h * 1.35 if not st.has("fly") else l * 1.8
		_aim(Vector3(0, up + (h * 0.5 if not st.has("hang") else -h * 0.6) * (0.0 if st.has("fly") else 1.0), 0), tall * 2.0, wide, c[3], c[4])
		var img := _snap().get_region(Rect2i(0, 180, 1280, 360))
		img.save_jpg("%s/%s_%s_%d.jpg" % [dir, kind, c[0], half + 1], 0.93)
		img.resize(800, 225, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(img, Rect2i(0, 0, 800, 225), Vector2i(0, half * 225))
		for x: Node in gone:
			x.free()
	for x: Node in extra:
		x.free()
	return out


func _wire(y: float) -> Node3D:
	var wire := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.012
	cy.bottom_radius = 0.012
	cy.height = 30.0
	wire.mesh = cy
	wire.rotation.x = PI * 0.5
	wire.position.y = y
	add_child(wire)
	return wire


## --kinds=all: the whole family in one picture, the way a player sees them (eyes at 1.62 m), near and further off.
func _family(dir: String) -> void:
	var row := [["pigeon", -1.5, 4.2], ["giant_rat", -4.0, 1.5], ["saint_bernard", -3.1, 0.1], ["llama", -4.9, -1.6], ["elephant", 0.4, -4.4],
		["kangaroo", -0.7, 0.2], ["snow_monkey", 0.7, 1.0], ["polar_bear", 2.7, -0.4], ["sloth", 2.0, 1.7]]
	for q: Array in row:
		var m := Animals.build(q[0], 1)
		add_child(m)
		m.position = Vector3(q[1], 0, q[2])
		m.rotation.y = PI * 0.82
		for k in 90:
			Animals.animate(m, {"hold": q[0] == "snow_monkey", "turn": 0.0}, 1.0 / 30.0)
	var man := Models.build_soldier("assault", 1, "woodland")
	add_child(man)
	man.position = Vector3(4.9, 0, 0.4)
	man.rotation.y = PI * 0.9
	for k in 20:
		Models.animate_soldier(man, {"speed": 0.0}, 1.0 / 30.0)
	for v: Array in [["near", 9.0, 62.0], ["far", 26.0, 40.0]]:
		cam.fov = v[2] * 0.66
		cam.global_position = Vector3(0.3, 1.62, v[1])
		cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
		_snap().save_jpg("%s/all_%s.jpg" % [dir, v[0]], 0.93)
		print("SHEET ", dir, "/all_", v[0], ".jpg")


func _helpers() -> void:
	_stage()
	var dir := _arg("shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var only := _arg("cards")
	if _arg("kinds") == "all":
		_family(dir)
	for kind: String in _wanted():
		var d: Dictionary = HELPERS[kind]
		var pics: Array = []
		var t0 := Time.get_ticks_msec()
		Animals.build(kind, 0).free()
		print("BUILD ", kind, " ", Time.get_ticks_msec() - t0, " ms")
		for c: Array in d["cards"]:
			if only != "" and not only.split(",").has(c[0]):
				continue
			seed(7)
			var st: Dictionary = c[1]
			var what: String = c[5]
			if what == "strip":
				pics.append(_strip(kind, d, c, dir))
				continue
			var n := 1
			var gone: Array = []
			var l: float = d["l"]
			var h: float = d["h"]
			var hang := bool(st.get("hang", false))
			var up := 0.0
			if hang:
				up = h * 2.2
				gone.append(_wire(up))
			elif st.has("fly"):
				up = h * 2.0
			for i in n:
				var m := Animals.build(kind, i)
				add_child(m)
				gone.append(m)
				m.position = Vector3(0, up, 0)
				var steps := int(float(c[2]) * 30.0)
				var a: Dictionary = m.get_meta("an")
				a["bl"] = 60.0
				if what == "face":
					a["lk"] = 60.0
				for k in steps:
					Animals.animate(m, st, 1.0 / 30.0)
			if what == "body" and up == 0.0:
				var man := Models.build_soldier("assault", 1, "woodland")
				add_child(man)
				gone.append(man)
				var yaw := deg_to_rad(float(c[3]))
				var right := Vector3(-cos(yaw), 0, -sin(yaw))
				man.position = right * -(l * 0.62 + 0.5) - Vector3(sin(yaw), 0, -cos(yaw)) * 0.3
				man.rotation.y = -yaw + PI * 0.12 + PI
				man.rotation.y = atan2(-(sin(yaw)), cos(yaw))
				for k in 20:
					Models.animate_soldier(man, {"speed": 0.0}, 1.0 / 30.0)
			if what == "face":
				var head: Vector3 = d["head"]
				if (gone[0] as Node).has_node("Skeleton"):
					var sk := (gone[0] as Node).get_node("Skeleton") as Skeleton3D
					var hb := sk.find_bone("Head")
					if hb >= 0:
						head += sk.get_bone_global_pose(hb).origin - sk.get_bone_global_rest(hb).origin
				_aim(head, float(d["r"]) * 2.0, 0.0, c[3], c[4])
			else:
				_aim(Vector3(0, up + h * (0.47 if not hang else -0.55), 0), h * 1.25, l * 1.5 + (0.6 if up == 0.0 else 0.0), c[3], c[4])
			var img := _snap()
			img.save_jpg("%s/%s_%s.jpg" % [dir, kind, c[0]], 0.93)
			img.resize(800, 450, Image.INTERPOLATE_LANCZOS)
			pics.append(img)
			for x: Node in gone:
				x.free()
		if pics.is_empty():
			continue
		var rows := ceili(pics.size() / 2.0)
		var sheet := Image.create_empty(1600, 450 * rows, false, (pics[0] as Image).get_format())
		for i in pics.size():
			sheet.blit_rect(pics[i], Rect2i(0, 0, 800, 450), Vector2i((i % 2) * 800, (i / 2) * 450))
		sheet.save_jpg("%s/%s.jpg" % [dir, kind], 0.92)
		print("SHEET ", dir, "/", kind, ".jpg")
	get_tree().quit()
