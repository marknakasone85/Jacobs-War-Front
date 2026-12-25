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
## what: "body" "face" "strip" (six of them, a sixth of a step apart) or "times" (six of them, at those six times after st
## began), and maybe which variant]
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
	"quokka": {"l": 0.36, "h": 0.45, "head": Vector3(0, 0.345, -0.05), "r": 0.105, "most": 3500, "gap": 1.35, "cards": [
		["sit", {}, 1.5, 35, 6, "body"], ["side", {}, 1.5, 90, 3, "body"], ["face", {}, 1.0, 2, 2, "face"], ["carry", {"carry": true}, 1.5, 28, 6, "body"],
		["offer", {"carry": true, "offer": 1.0}, 2.0, 30, 8, "body"], ["scared", {"scared": true}, 1.5, 50, 10, "body"], ["slow", {"speed": 0.8}, 1.5, 90, 4, "strip"], ["hop", {"speed": 2.5}, 1.5, 90, 4, "strip"],
		["fast", {"speed": 5.0, "carry": true}, 1.5, 90, 4, "strip"], ["happy", {"happy": 1.0}, [0.12, 0.26, 0.36, 0.48, 0.60, 0.80], 20, 6, "times"], ["one", {"hop": true}, [0.05, 0.12, 0.18, 0.24, 0.30, 0.38], 70, 5, "times"]]},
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
	"gorilla": {"l": 1.9, "h": 1.75, "head": Vector3(0, 1.45, -0.95), "r": 0.36, "cards": [
		["stand", {}, 1.5, 45, 6, "body"], ["side", {}, 1.5, 90, 2, "body"], ["front", {}, 1.5, 4, 3, "body"], ["back", {}, 1.5, 215, 14, "body"],
		["face", {}, 1.0, 28, 0, "face"], ["face_front", {}, 1.0, 0, -2, "face"], ["face_side", {}, 1.0, 82, 2, "face"], ["hoot", {"hoot": true}, 1.55, 40, 0, "face"], ["hoot_side", {"hoot": true}, 1.58, 80, 0, "face"],
		["walk", {"speed": 1.3}, 1.5, 90, 3, "strip"], ["walk34", {"speed": 1.3}, 1.5, 40, 5, "strip"],
		["gallop", {"speed": 6.0}, 1.5, 90, 3, "strip"], ["charge", {"speed": 7.5, "charge": true}, 1.5, 40, 5, "strip"],
		["up", {"up": 1.0}, 2.5, 35, 3, "body"], ["beat", {"beat": true}, 2.03, 14, 3, "body"], ["upwalk", {"up": 1.0, "speed": 0.9}, 2.0, 60, 3, "strip"],
		["beats", {"beat": true}, [0.1, 0.3, 0.55, 1.5, 1.6, 1.7], 30, 3, "times"],
		["sit", {"sit": true}, 2.6, 35, 5, "body"], ["sit_front", {"sit": true}, 2.6, 0, 4, "body"], ["sit_side", {"sit": true}, 2.6, 90, 3, "body"],
		["reach", {"sit": true, "reach": 1.0}, 2.5, 40, 5, "body"], ["reach_front", {"sit": true, "reach": 1.0}, 2.5, 8, 5, "body"], ["reach_up", {"reach": 1.0}, 2.5, 60, 5, "body"],
		["peel", {"sit": true, "eat": true}, 1.12, 20, 3, "body"], ["bite", {"sit": true, "eat": true}, 2.75, 40, 2, "body"],
		["eats", {"sit": true, "eat": true}, [0.5, 1.05, 1.65, 2.4, 2.75, 3.6], 25, 4, "times"],
		["slam", {"slam": 1}, [0.10, 0.20, 0.28, 0.35, 0.45, 0.60], 90, 4, "times"], ["slam34", {"slam": 1}, [0.10, 0.20, 0.28, 0.35, 0.45, 0.60], 35, 6, "times"],
		["swing", {"swing": 1}, [0.08, 0.16, 0.24, 0.30, 0.38, 0.50], 25, 12, "times"], ["throw", {"throw": 1}, [0.12, 0.24, 0.36, 0.50, 0.62, 0.75], 70, 5, "times"],
		["push", {"push": true}, [0.3, 1.0, 1.3, 1.6, 1.9, 2.2], 75, 4, "times"], ["hands", {}, 1.0, 40, 6, "hands"], ["hands_side", {}, 1.0, 95, 4, "hands"], ["held", {"sit": true, "reach": 1.0}, 2.5, 30, 18, "held"], ["held_peel", {"sit": true, "eat": true}, 1.1, 15, 5, "held"], ["held_bite", {"sit": true, "eat": true}, 2.75, 40, 2, "held"], ["held_beat", {"beat": true}, 2.03, 10, 2, "held"],
		["mama", {}, 1.5, 45, 6, "body", 1], ["mama_side", {}, 1.5, 90, 3, "body", 1], ["mama_face", {}, 1.0, 25, 0, "face", 1], ["rider", {"speed": 1.0}, 1.5, 60, 12, "body", 1], ["rider_face", {}, 1.5, 55, 12, "rider", 1],
		["knuckles", {}, 1.5, 45, 6, "body", 2], ["knuckles_face", {}, 1.0, 25, 0, "face", 2],
		["pepper", {}, 1.5, 45, 6, "body", 3], ["pepper_face", {}, 1.0, 25, 0, "face", 3], ["moto", {"sit": true}, 2.5, 30, 6, "body", 4], ["moto_face", {}, 1.0, 25, 0, "face", 4],
		["biscuit", {}, 1.5, 45, 6, "body", 5], ["biscuit_side", {}, 1.5, 90, 3, "body", 5], ["biscuit_face", {}, 1.0, 20, 0, "face", 5], ["biscuit_sit", {"sit": true, "reach": 1.0, "hat": true}, 2.5, 25, 6, "body", 5],
		["biscuit_run", {"speed": 2.5}, 1.5, 60, 5, "strip", 5], ["mama_eat", {"sit": true, "eat": true}, 1.1, 20, 4, "body", 1], ["knuckles_beat", {"beat": true}, 2.03, 20, 3, "body", 2], ["pepper_beat", {"beat": true}, 2.0, 25, 3, "body", 3], ["biscuit_eat", {"sit": true, "eat": true}, 2.75, 30, 5, "body", 5],
		["far", {}, 1.5, 60, 4, "far"], ["troop", {}, 2.0, 0, 0, "troop"]]},
	"barnaby": {"l": 1.65, "h": 1.5, "head": Vector3(0, 1.20, -0.86), "r": 0.27, "most": 14000, "cards": [
		["stand", {}, 1.5, 50, 6, "body"], ["side", {}, 1.5, 90, 3, "body"], ["front", {}, 1.5, 8, 4, "body"], ["back", {"bags": false}, 1.5, 200, 24, "body"],
		["face", {}, 1.0, 48, 2, "face"], ["face_front", {}, 1.0, 6, 4, "face"], ["face_side", {}, 1.0, 90, 2, "face"], ["nuzzle_face", {"nuzzle": 1.0}, 2.5, 48, 2, "face"],
		["bare", {"bags": false}, 1.5, 60, 8, "body"], ["nuzzle", {"nuzzle": 1.0, "bags": false}, 2.5, 80, 3, "body"], ["graze", {"graze": true}, 3.5, 75, 5, "body"], ["alert", {"alert": true}, 2.0, 40, 3, "body"],
		["walk", {"speed": 1.1}, 1.5, 90, 3, "strip"], ["trot", {"speed": 2.8}, 1.5, 90, 3, "strip"], ["run", {"speed": 6.5}, 1.5, 90, 3, "strip"], ["walk34", {"speed": 1.1}, 1.5, 35, 6, "strip"],
		["bags", {}, 1.5, 70, 16, "bags"], ["far", {}, 1.5, 60, 4, "far"]]},
	"duchess": {"l": 2.95, "h": 2.3, "head": Vector3(0, 2.25, -1.72), "r": 0.38, "most": 14000, "cards": [
		["stand", {}, 1.5, 50, 5, "body"], ["side", {}, 1.5, 90, 3, "body"], ["front", {}, 1.5, 8, 4, "body"], ["back", {"bags": false}, 1.5, 205, 16, "body"],
		["face", {}, 1.0, 48, 0, "face"], ["face_front", {}, 1.0, 6, 2, "face"], ["face_side", {}, 1.0, 90, 2, "face"], ["nuzzle_face", {"nuzzle": 1.0}, 2.5, 48, 2, "face"],
		["bare", {"bags": false}, 1.5, 60, 8, "body"], ["nuzzle", {"nuzzle": 1.0, "bags": false}, 2.5, 80, 3, "body"], ["graze", {"graze": true}, 3.5, 75, 5, "body"], ["alert", {"alert": true}, 2.0, 40, 3, "body"],
		["walk", {"speed": 1.3}, 1.5, 90, 3, "strip"], ["trot", {"speed": 3.4}, 1.5, 90, 3, "strip"], ["run", {"speed": 7.0}, 1.5, 90, 3, "strip"], ["walk34", {"speed": 1.3}, 1.5, 35, 6, "strip"],
		["bags", {}, 1.5, 70, 14, "bags"], ["far", {}, 1.5, 60, 4, "far"]]},
	"flash": {"l": 0.42, "h": 0.95, "head": Vector3(0, 0.755, -0.08), "r": 0.20, "most": 14000, "gap": 2.1, "cards": [
		["stand", {}, 1.5, 35, 5, "body"], ["side", {}, 1.5, 90, 3, "body"], ["front", {}, 1.5, 4, 4, "body"], ["back", {}, 1.5, 205, 14, "body"],
		["face", {}, 1.0, 30, 2, "face"], ["face_front", {}, 1.0, 0, 0, "face"], ["eat", {"sit": true, "eat": true}, 3.6, 25, 5, "body"], ["eat_face", {"eat": true}, 3.6, 20, 2, "face"],
		["sit", {"sit": true}, 3.0, 35, 8, "body"], ["reach", {"reach": 1.0}, 3.5, 40, 5, "body"], ["shrug", {"shrug": true}, 2.0, 12, 4, "body"], ["wave", {"wave": true}, 3.0, 15, 4, "body"],
		["walk", {"speed": 0.5}, 2.0, 90, 4, "strip"], ["walk34", {"speed": 0.5}, 2.0, 35, 5, "strip"], ["sneak", {"speed": 0.9, "sneak": true}, 2.4, 50, 5, "strip"], ["waddle", {"speed": 1.2}, 2.0, 30, 5, "strip"],
		["shh", {"speed": 0.0, "sneak": true}, 2.65, 20, 4, "body"], ["plant", {"plant": true}, [0.2, 0.5, 0.8, 1.0, 1.15, 1.32], 60, 8, "times"],
		["slap", {"slap": 1}, [0.55, 1.20, 1.66, 1.82, 1.94, 2.40], 25, 6, "times"], ["slap2", {"slap": 1}, [1.72, 1.76, 1.79, 1.82, 1.86, 1.90], 25, 6, "times"], ["slap_side", {"slap": 1}, [0.30, 0.90, 1.50, 1.82, 2.05, 2.15], 75, 6, "times"],
		["hang", {"hang": true}, 3.0, 55, -4, "body"], ["hang_wave", {"hang": true, "wave": true}, 3.4, 20, -8, "body"], ["hang_go", {"hang": true, "speed": 0.25}, 3.0, 90, 0, "strip"], ["far", {}, 1.5, 40, 4, "far"]]},
	"wobble": {"l": 7.2, "h": 3.6, "head": Vector3(0, 2.6, -2.6), "r": 1.45, "most": 14000, "gap": 0.85, "cards": [
		["stand", {}, 1.5, 40, 5, "body"], ["side", {}, 1.5, 90, 4, "body"], ["front", {}, 1.5, 4, 4, "body"], ["back", {}, 1.5, 210, 14, "body"],
		["face", {}, 1.0, 32, 2, "face"], ["face_front", {}, 1.0, 0, -4, "face"], ["shy", {"shy": true}, 3.4, 20, 4, "body"], ["shy_face", {"shy": true}, 3.4, 8, 2, "face"],
		["wave", {"wave": true}, 3.0, 15, 4, "body"], ["sniff", {"sniff": true}, 2.6, 50, 4, "body"], ["walk", {"speed": 2.4}, 2.0, 90, 4, "strip"], ["walk34", {"speed": 2.4}, 2.0, 35, 6, "strip"],
		["night", {}, 1.5, 38, 4, "night"], ["far", {}, 1.5, 40, 4, "far"]]},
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
		Settings.quit_game()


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
	Settings.quit_game(0 if ok else 1)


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
		if d.has("most"):
			most = d["most"]
			tris = _near_triangles(m)
			var far := Animals.triangle_count(m) - tris
			print("  %s: %d triangles near, %d far" % [kind, tris, far])
			if far > 4500:
				ok = false
				print("FAIL too many triangles far away")
		if kind == "gorilla":
			ok = _check_gorillas() and ok
			most = 14500
			tris = _near_triangles(m)
			d = _sized(d, m)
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


## HELPERS' numbers for a gorilla of another size.
func _sized(d: Dictionary, m: Node3D) -> Dictionary:
	var k: float = m.get_meta("size", 1.0)
	if k == 1.0:
		return d
	var o := d.duplicate()
	for n: String in ["l", "h", "r"]:
		o[n] = float(d[n]) * k
	o["head"] = (d["head"] as Vector3) * k
	if m.get_meta("who") == "biscuit":           # short arms and legs, a big head
		o["head"] = Vector3(0, 1.22, -1.0) * k
		o["r"] = 0.46 * k
	return o


## What's drawn up close: without the simple skin for far away.
func _near_triangles(n: Node) -> int:
	var c := 0
	if n is MeshInstance3D and (n as MeshInstance3D).visibility_range_begin < 1.0:
		c = Animals.triangle_count(n)
	for ch in n.get_children():
		c += _near_triangles(ch)
	return c


## Each of the six: size, triangles near and far, do the feet stay put at every speed, do the fists and the open hand get
## where the game is told they are, does anything jump from one frame to the next?
func _check_gorillas() -> bool:
	var G: GDScript = load("res://scripts/battle/models_animal_gorilla.gd")
	var ok := true
	print("  gorilla    tris (far)   long  high  wide  hat at   made in   feet slide at 0.8, 1.5, 3, 6, 9 m/s   biggest jump of a hand in a frame (m, at what)")
	for v in 6:
		var t0 := Time.get_ticks_usec()
		var m := Animals.build("gorilla", v)
		var t1 := Time.get_ticks_usec()
		add_child(m)
		var k: float = m.get_meta("size")
		var sk := m.get_node("Skeleton") as Skeleton3D
		var near := _near_triangles(m)
		var all := Animals.triangle_count(m)
		var b := sk.transform * (sk.get_node("Mesh") as MeshInstance3D).get_aabb()
		var most: int = [14500, 14500, 14500, 14500, 14500, 14500][v]
		if near > most or all - near > 4500:
			ok = false
			print("FAIL too many triangles ", m.get_meta("who"), " ", near, " ", all - near)
		for n: String in ["Hold", "Hold2", "Carry", "Hat"] + (["Rider"] if v == 1 else []):
			if m.get_node_or_null(n) == null:
				ok = false
				print("FAIL no node ", n)
		for i in 60:
			Animals.animate(m, {"slam": 0}, 1.0 / 60.0)
		var hat := (m.get_node("Hat") as Node3D).position.y
		var slides := ""
		for sp: float in [0.8, 1.5, 3.0, 6.0, 9.0]:
			var sl := _slide(m, {"speed": sp})
			slides += "%.2f " % sl
			if sl > 0.08 or sl < 0.0:
				ok = false
				print("FAIL feet slide ", m.get_meta("who"), " ", sp, " ", sl)
		# everything one after another, at 60 frames a second: nothing may jump
		var n := {"slam": 0, "swing": 0, "throw": 0}
		var worst := 0.0
		var at := ""
		var was: Array = []
		for step: Array in [["still", {}, 1.0, ""], ["walk", {"speed": 1.4}, 1.5, ""], ["run", {"speed": 7.0, "charge": true}, 1.5, ""], ["stop", {}, 0.8, ""], ["slam", {}, 0.9, "slam"], ["slam", {}, 0.45, "slam"],
				["slam again", {}, 0.4, "slam"], ["swing", {}, 0.3, "swing"], ["throw", {}, 1.0, "throw"], ["beat", {"beat": true}, 1.5, ""], ["slam up", {"up": 1.0}, 0.9, "slam"], ["sit", {"sit": true}, 2.0, ""],
				["reach", {"sit": true, "reach": 1.0}, 1.5, ""], ["eat", {"sit": true, "eat": true}, 5.0, ""], ["push", {"push": true}, 1.5, ""], ["swing on the run", {"speed": 6.0}, 1.0, "swing"], ["hoot", {"hoot": true}, 1.0, ""], ["ride", {"ride": true}, 1.0, ""], ["still", {}, 1.0, ""]]:
			if step[3] != "":
				n[step[3]] += 1
			var st: Dictionary = (step[1] as Dictionary).duplicate()
			st.merge(n)
			var low := 100.0
			for f in int(float(step[2]) * 60.0):
				Animals.animate(m, st, 1.0 / 60.0)
				var p := [(m.get_node("Hold") as Node3D).position / k, (m.get_node("Hold2") as Node3D).position / k, (m.get_node("Hat") as Node3D).position / k]
				if not was.is_empty():
					for i in 3:
						var j: float = (p[i] as Vector3).distance_to(was[i]) * (0.6 if i < 2 else 1.6)
						if j > worst:
							worst = j
							at = step[0] + " %.2f s" % (f / 60.0)
				was = p
			if step[0] == "beat" and v == 0:
				var tall := (m.get_node("Hat") as Node3D).position.y
				print("  upright he is %.2f m" % tall)
				if absf(tall - 2.1) > 0.15:
					ok = false
					print("FAIL he should be 2.1 m upright")
			if step[0] == "reach":
				var h := (m.get_node("Hold") as Node3D).global_position
				if v == 0 and absf(h.y - 1.1) > 0.12:
					ok = false
					print("FAIL the open hand is at ", h)
			if not _finite_bones(m):
				ok = false
				print("FAIL bones ", step[0])
		# the fists land when the table says so
		for i in 60:
			Animals.animate(m, n, 1.0 / 60.0)
		n["slam"] += 1
		var down := -1.0
		var tm := 0.0
		for f in 42:
			Animals.animate(m, n, 1.0 / 60.0)
			var y := sk.get_bone_global_pose(sk.find_bone("ToeFR")).origin.y
			if down < 0.0 and tm > 0.2 and y < 0.12:
				down = tm
			tm += 1.0 / 60.0
		if absf(down - float(G.TIMES["slam"]["hit"])) > 0.034:
			ok = false
			print("FAIL the fists land at ", down)
		print("  %-9s %5d (%d)   %.2f  %.2f  %.2f   %.2f    %d ms    %s   %.2f %s" % [m.get_meta("who"), near, all - near, b.size.z, b.end.y, b.size.x, hat, (t1 - t0) / 1000, slides, worst, at])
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
	var sp: float = float(st["speed"]) / sk.scale.x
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
	var who := int(c[6]) if c.size() > 6 else 0
	var times: Array = c[2] if c[2] is Array else []
	var l: float = d["l"]
	var h: float = d["h"]
	var up := 0.0
	var extra: Array = []
	if bool(st.get("hang", false)):
		up = h * 2.2
		extra.append(_wire(up))
	elif st.has("fly"):
		up = h * 2.0
	var gap := l * (1.12 if not st.has("fly") else 1.6) * float(d.get("gap", 1.0))
	if kind == "flash" and st.has("slap"):
		gap *= 2.0
	var across := absf(sin(deg_to_rad(float(c[3])))) < 0.7
	var out := Image.create_empty(800, 450, false, Image.FORMAT_RGB8)
	for half in 2:
		var gone: Array = []
		for i in 3:
			var m := Animals.build(kind, who)
			add_child(m)
			gone.append(m)
			m.position = Vector3(0, up, (1 - i) * gap) if not across else Vector3((1 - i) * gap * 1.4, up, 0)
			var a: Dictionary = m.get_meta("an")
			a["bl"] = 60.0
			if not times.is_empty():
				_until(m, st, times[half * 3 + i])
				_props(m, st, times[half * 3 + i])
				continue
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
		if kind == "gorilla" and (st.has("up") or not times.is_empty()):
			tall = h * 1.6
			wide *= 1.1
		if kind == "flash" and st.has("slap"):
			tall = h * 2.3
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


## Standing still for two seconds, and then t seconds of st.
func _until(m: Node3D, st: Dictionary, t: float) -> void:
	seed(7)
	for k in 60:
		Animals.animate(m, {}, 1.0 / 30.0)
	Animals.animate(m, st, 1.0 / 60.0)
	for k in roundi(t * 60.0):
		Animals.animate(m, st, 1.0 / 60.0)


## Only for the pictures: a banana in the hand, a barrel over the head.
func _props(m: Node3D, st: Dictionary, t := 100.0) -> void:
	if m.name.begins_with("flash") and (st.has("eat") or st.has("plant")):
		var n := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		if st.has("eat"):                    # a twig with leaves
			var im := ImmediateMesh.new()
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			im.surface_set_normal(Vector3(0, 0, 1))
			for i in 6:
				var y := 0.03 + i * 0.026
				var x := -1.0 if i % 2 == 0 else 1.0
				for p: Vector3 in [Vector3(0, y, 0), Vector3(x * 0.03, y + 0.032, 0.01), Vector3(x * 0.052, y + 0.018, 0), Vector3(0, y, 0), Vector3(x * 0.052, y + 0.018, 0), Vector3(x * 0.03, y - 0.004, 0.012)]:
					im.surface_add_vertex(p)
			for p: Vector3 in [Vector3(-0.004, -0.06, 0), Vector3(0.004, -0.06, 0), Vector3(0, 0.19, 0)]:
				im.surface_add_vertex(p)
			im.surface_end()
			n.mesh = im
			mat.albedo_color = Color(0.36, 0.60, 0.20)
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.get_node("Hold").add_child(n)
		else:
			var b := BoxMesh.new()
			b.size = Vector3(0.17, 0.12, 0.12)
			n.mesh = b
			mat.albedo_color = Color(0.36, 0.38, 0.22)
			if t < 0.8:
				m.get_node("Carry").add_child(n)
			else:
				m.add_child(n)
				n.position = Vector3(0, 0.06, -0.60)
		n.material_override = mat
	if not m.has_meta("who"):
		return
	var k: float = m.get_meta("size")
	if (st.has("reach") and st.get("sit", false)) or st.has("eat"):
		var b := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 10:
			for j in 8:
				var q: Array = []
				for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var f := (i + e.x) / 10.0
					var an := (f - 0.35) * 1.5
					var c := Vector3(0, sin(an) * 0.16, 0.05 - cos(an) * 0.05)
					var r := 0.021 * pow(maxf(0.02, sin(PI * clampf(f, 0.03, 0.97))), 0.45)
					var u := TAU * (j + e.y) / 8.0
					q.append([c + Vector3(cos(u) * r, 0, sin(u) * r), Vector3(cos(u), 0, sin(u))])
				for e: int in [0, 2, 1, 0, 3, 2]:
					im.surface_set_normal(q[e][1])
					im.surface_add_vertex(q[e][0])
		im.surface_end()
		b.mesh = im
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.96, 0.80, 0.16) if not st.has("eat") or t < 1.9 else Color(0.97, 0.92, 0.74)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		b.material_override = bm
		m.get_node("Hold").add_child(b)
	if st.has("hat"):
		var h := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.075
		cy.bottom_radius = 0.085
		cy.height = 0.06
		h.mesh = cy
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(0.30, 0.36, 0.22)
		h.material_override = hm
		h.position.y = 0.01
		m.get_node("Hat").add_child(h)
	if st.has("throw") and t > 0.23 and t < 0.63:
		var l := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.2 * k
		cy.bottom_radius = 0.2 * k
		cy.height = 0.75 * k
		l.mesh = cy
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color(0.45, 0.28, 0.16)
		l.material_override = lm
		l.rotation.z = PI * 0.5
		m.get_node("Carry").add_child(l)


## The whole troop, the way a player sees them.
func _troop(dir: String) -> Image:
	var gone: Array = []
	for q: Array in [[0, 0.0, 0.0, PI, {"sit": true}], [1, -1.75, -0.2, PI * 0.86, {}], [2, 1.9, -0.4, PI * 1.16, {}], [3, -2.7, 1.5, PI * 0.80, {"sit": true}], [4, 2.5, 1.5, PI * 1.25, {}]]:
		var m := Animals.build("gorilla", q[0])
		add_child(m)
		gone.append(m)
		m.position = Vector3(-float(q[1]), 0, -float(q[2]))
		m.rotation.y = float(q[3]) - PI
		for k in 80:
			Animals.animate(m, q[4], 1.0 / 30.0)
		if q[0] == 1:
			var b := Animals.build("gorilla", 5)
			m.get_node("Rider").add_child(b)
			for k in 60:
				Animals.animate(b, {"ride": true}, 1.0 / 30.0)
	cam.fov = 36.0
	cam.global_position = Vector3(0.0, 1.62, -7.2)
	cam.look_at(Vector3(0, 0.85, 0), Vector3.UP)
	(get_node("Ground") as Node3D).visible = true
	var img := _snap()
	img.save_jpg("%s/gorilla_troop.jpg" % dir, 0.93)
	cam.fov = 24.0
	for x: Node in gone:
		x.free()
	img.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	return img


func _night(on: bool) -> void:
	for n in get_children():
		if n is DirectionalLight3D:
			(n as DirectionalLight3D).light_energy = 0.04 if on else float(n.get_meta("was", 1.0))
			if on and not n.has_meta("was"):
				n.set_meta("was", 1.2)
		elif n is WorldEnvironment:
			var e := (n as WorldEnvironment).environment
			if on:
				e.set_meta("was", [e.background_energy_multiplier, e.ambient_light_energy])
				e.background_energy_multiplier = 0.02
				e.ambient_light_energy = 0.05
			else:
				e.background_energy_multiplier = e.get_meta("was")[0]
				e.ambient_light_energy = e.get_meta("was")[1]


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


const U_UP := ["up", "beat", "knuckles_beat", "pepper_beat"]
var _probes := {}


func _probe(v: int) -> Node3D:
	if not _probes.has(v):
		_probes[v] = Animals.build("gorilla", v)
	return _probes[v]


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
			var who := int(c[6]) if c.size() > 6 else 0
			if kind == "gorilla":
				d = _sized(HELPERS[kind], _probe(who))
			if what == "strip" or what == "times":
				pics.append(_strip(kind, d, c, dir))
				continue
			if what == "troop":
				pics.append(_troop(dir))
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
				var m := Animals.build(kind, who)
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
				_props(m, st, c[2])
				if c[0] == "rider" or what == "rider":
					var b := Animals.build("gorilla", 5)
					m.get_node("Rider").add_child(b)
					for k in 60:
						Animals.animate(b, {"ride": true}, 1.0 / 30.0)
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
						head += (sk.get_bone_global_pose(hb).origin - sk.get_bone_global_rest(hb).origin) * sk.scale.x
				_aim(head, float(d["r"]) * 2.0, 0.0, c[3], c[4])
			elif what == "rider":
				_aim((gone[0] as Node).get_node("Rider").global_position + Vector3(0, 0.12, 0), 0.75, 0.0, c[3], c[4])
			elif what == "bags":
				_aim(Vector3(0, h * 0.62, 0.05), h * 0.52, 0.0, c[3], c[4])
			elif what == "night":                # only its own light, and the moon
				_night(true)
				_aim(Vector3(0, h * 0.5, 0), h * 1.15, l * 1.1, c[3], c[4])
			elif what == "far":                 # 40 m away through a long lens: the simple skin
				cam.fov = rad_to_deg(2.0 * atan(maxf(h * 1.2, l * 0.65) * 0.56 / 40.0))
				_aim(Vector3(0, h * 0.5, 0), maxf(h * 1.2, l * 0.65), 0.0, c[3], c[4])
			elif what == "held":
				_aim((gone[0] as Node).get_node("Hold").global_position, 0.85, 0.0, c[3], c[4])
			elif what == "hands":
				_aim(Vector3(0, 0.16, -0.65), 0.62, 0.0, c[3], c[4])
			elif kind == "gorilla":
				var tall := 1.35 if U_UP.has(c[0]) else 1.12
				_aim(Vector3(0, h * 0.5 * tall, 0), h * tall * 1.06, l * 1.35, c[3], c[4])
			else:
				_aim(Vector3(0, up + h * (0.47 if not hang else -0.55), 0), h * 1.25, l * 1.5 + (0.6 if up == 0.0 else 0.0), c[3], c[4])
			var img := _snap()
			cam.fov = 24.0
			if what == "night":
				_night(false)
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
	for v: int in _probes:
		(_probes[v] as Node).free()
	Settings.quit_game()
