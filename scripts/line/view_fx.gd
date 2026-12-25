extends Node3D
## What comes out of your own gun (viewmodel.gd): the muzzle flash, its light, powder smoke, sparks, the thread of smoke
## from a hot barrel, the barrel's glow, dust under a rocket launcher, and the empty cases, which fly out of the port,
## bounce with a tinkle and stay on the ground for a while.
## The flash belongs to the gun and is drawn with the gun's own field of view. Everything else is in the world: it starts
## where you SEE the muzzle or the port, and then the world's own camera takes over.
##   swap(id, gun)   shot(g, aim)   eject(kind, g, force)   update(dt, g, aim)
##   drop(kind, places, g)   cases that fall out by themselves (a revolver's five, the launcher's fat one)
##   laser(on, dt)           the green dot of a laser on the gun: where your bullets go, up to LASER metres away
## Draw calls: one for the flash (two or three frames), one for all puffs and sparks, one for the smoke thread, one for
## every kind of case lying about, one for the laser's dot. Nothing is made while you play: all of it is pools.

const Mats := preload("res://scripts/line/view_mats.gd")
const VM := preload("res://scripts/line/view_mesh.gd")

const LIFE := 0.042                 # a flash lasts this long: two or three frames
const PUFFS := 96
const THREAD := 30                  # points of the smoke thread (the same number as in the shader)
const STEP := 0.055
const LASER := 40.0
const CASES := [16, 32, 48]         # how many of each kind may lie about, by quality

## The flash of each gun. ball: radius of the fire at the muzzle; glow: radius of the light in the air; tongue: length and
## width of the flame straight ahead; jets: [degrees round the barrel (0 right, 90 up), degrees forwards, metres behind the
## tip, length, width]. light: [energy, range]; lit: how brightly it lights gun and gloves; smoke: how much each shot adds
## to the thread; heat: the same for the barrel; puffs, sparks: a shot's share.
const FIRE := {
	"rifle": {"ball": 0.070, "glow": 0.26, "tongue": [0.26, 0.050], "light": [2.3, 7.0], "lit": 0.30, "smoke": 0.16, "heat": 0.017, "puffs": 1.4, "sparks": 0.5,
		"jets": [[0, 18, 0.031, 0.190, 0.040], [180, 18, 0.031, 0.190, 0.040], [0, 36, 0.016, 0.150, 0.036], [180, 36, 0.016, 0.150, 0.036], [90, 22, 0.024, 0.165, 0.038], [52, 45, 0.010, 0.115, 0.030], [128, 45, 0.010, 0.115, 0.030], [238, 50, 0.004, 0.095, 0.028], [302, 50, 0.004, 0.095, 0.028]]},
	"smg": {"ball": 0.058, "glow": 0.20, "tongue": [0.16, 0.044], "light": [1.7, 6.0], "lit": 0.20, "smoke": 0.11, "heat": 0.012, "puffs": 1.0, "sparks": 0.3,
		"jets": [[20, 42, 0.0, 0.095, 0.026], [100, 42, 0.0, 0.105, 0.026], [170, 42, 0.0, 0.095, 0.026], [250, 42, 0.0, 0.085, 0.025], [310, 42, 0.0, 0.085, 0.025]]},
	"mg": {"ball": 0.088, "glow": 0.32, "tongue": [0.62, 0.085], "light": [2.6, 8.0], "lit": 0.36, "smoke": 0.10, "heat": 0.0135, "puffs": 1.5, "sparks": 0.8,
		"jets": [[17, 34, 0.026, 0.210, 0.044], [89, 34, 0.026, 0.225, 0.044], [161, 34, 0.026, 0.210, 0.044], [233, 34, 0.026, 0.170, 0.040], [305, 34, 0.026, 0.170, 0.040]]},
	"sniper": {"ball": 0.080, "glow": 0.34, "tongue": [0.34, 0.060], "light": [3.4, 10.0], "lit": 0.42, "smoke": 1.0, "heat": 0.05, "puffs": 7.0, "sparks": 2.0,
		"jets": [[0, 4, 0.052, 0.240, 0.040], [180, 4, 0.052, 0.240, 0.040], [0, 14, 0.034, 0.270, 0.044], [180, 14, 0.034, 0.270, 0.044], [0, 26, 0.016, 0.200, 0.038], [180, 26, 0.016, 0.200, 0.038]]},
	"pistol": {"ball": 0.044, "glow": 0.15, "tongue": [0.12, 0.034], "light": [1.3, 5.0], "lit": 0.13, "smoke": 0.34, "heat": 0.01, "puffs": 1.2, "sparks": 0.4,
		"jets": [[60, 45, 0.0, 0.072, 0.021], [130, 45, 0.0, 0.072, 0.021], [270, 50, 0.0, 0.055, 0.020]]},
	"shotgun": {"ball": 0.150, "glow": 0.42, "tongue": [0.40, 0.150], "light": [3.4, 9.0], "lit": 0.46, "smoke": 0.9, "heat": 0.03, "puffs": 7.0, "sparks": 9.0,
		"jets": [[10, 58, 0.0, 0.190, 0.055], [80, 58, 0.0, 0.200, 0.055], [155, 58, 0.0, 0.190, 0.055], [225, 58, 0.0, 0.180, 0.055], [300, 58, 0.0, 0.180, 0.055]]},
	"launcher": {"ball": 0.175, "glow": 0.60, "tongue": [0.50, 0.12], "light": [4.2, 12.0], "lit": 0.42, "smoke": 1.3, "heat": 0.0, "puffs": 9.0, "sparks": 6.0,
		"jets": [[20, 52, 0.0, 0.270, 0.075], [80, 52, 0.0, 0.270, 0.075], [140, 52, 0.0, 0.270, 0.075], [200, 52, 0.0, 0.260, 0.075], [260, 52, 0.0, 0.260, 0.075], [320, 52, 0.0, 0.260, 0.075]]},
	"p45": {"ball": 0.054, "glow": 0.18, "tongue": [0.15, 0.044], "light": [1.6, 5.5], "lit": 0.16, "smoke": 0.42, "heat": 0.012, "puffs": 1.8, "sparks": 0.8,
		"jets": [[50, 45, 0.0, 0.088, 0.026], [130, 45, 0.0, 0.088, 0.026], [215, 50, 0.0, 0.070, 0.024], [325, 50, 0.0, 0.070, 0.024]]},
	# hardly any powder, all of it burning fast: a thin white needle
	"p57": {"ball": 0.036, "glow": 0.17, "tongue": [0.20, 0.022], "light": [1.7, 5.5], "lit": 0.15, "smoke": 0.20, "heat": 0.009, "puffs": 0.8, "sparks": 0.8,
		"jets": [[45, 38, 0.0, 0.074, 0.013], [135, 38, 0.0, 0.074, 0.013], [270, 42, 0.0, 0.060, 0.013]]},
	# the revolver also spits fire from both sides of the gap in front of its cylinder
	"wheel": {"ball": 0.112, "glow": 0.38, "tongue": [0.42, 0.095], "light": [3.4, 9.0], "lit": 0.42, "smoke": 1.0, "heat": 0.03, "puffs": 6.0, "sparks": 5.0,
		"jets": [[45, 50, 0.0, 0.180, 0.050], [135, 50, 0.0, 0.180, 0.050], [225, 50, 0.0, 0.160, 0.048], [315, 50, 0.0, 0.160, 0.048], [2, 6, 0.1955, 0.105, 0.026], [178, 6, 0.1955, 0.105, 0.026], [70, 4, 0.1955, 0.070, 0.020], [110, 4, 0.1955, 0.070, 0.020]]},
	"gl40": {"ball": 0.050, "glow": 0.22, "tongue": [0.13, 0.055], "light": [1.3, 6.0], "lit": 0.14, "smoke": 1.0, "heat": 0.0, "puffs": 8.0, "sparks": 1.5,
		"jets": [[40, 50, 0.0, 0.070, 0.030], [140, 50, 0.0, 0.070, 0.030], [270, 50, 0.0, 0.060, 0.028]]},
}
const GLOW := Vector3(1.0, 0.60, 0.27)

## Dust off the ground, by what you stand on (level.gd's surfaces).
const DUST := {"sand": Color(0.80, 0.67, 0.49), "gravel": Color(0.62, 0.56, 0.47), "grass": Color(0.46, 0.43, 0.30), "wood": Color(0.55, 0.47, 0.37), "water": Color(0.80, 0.84, 0.88)}
## How cases sound on it: [pitch, decibels].
const RING := {"wood": [0.78, -1.0], "sand": [0.6, -60.0], "grass": [0.6, -60.0], "gravel": [0.86, -7.0], "water": [0.6, -60.0], "metal": [1.12, 2.0]}


## One case on its way down.
class Case extends RefCounted:
	var kind := ""
	var slot := 0
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var axis := Vector3.RIGHT
	var spin := 0.0
	var t := 0.0
	var s0 := 1.0                    # drawn this big at first, so it matches the gun it comes out of
	var hits := 0
	var lie := -1.0                  # since when it has been lying down
	var flat := Quaternion.IDENTITY


static var _flash_mesh := {}
static var _case_mesh := {}
static var _sounds := {}

var view: Node3D
var world: Node3D                   # what stays behind in the world
var quality := 2

var _id := ""
var _gun := {}
var _f := {}                        # its row of FIRE, changed by what sits on the muzzle
var _dot: MeshInstance3D
var _dot_on := 0.0
var _flash: MeshInstance3D
var _light: OmniLight3D
var _t := 9.0                       # since the last shot
var _lit := false
var _power := 1.0
var _clock := 0.0
var _puff: MultiMesh
var _puff_i := 0
var _thread: MeshInstance3D
var _pts := PackedVector4Array()
var _step := 0.0
var _smoke := 0.0
var _swing := 0.0                   # how fast the muzzle moves (m/s)
var _tip := Vector3.ZERO
var _idle := 0.0                    # since the gun was last updated
var _heat := {}
var _hot := 0.0
var _heaps := {}                    # kind -> {mm, next}
var _flying: Array[Case] = []
var _ear: Array[AudioStreamPlayer3D] = []
var _ear_i := 0
var _rang := 0.0
var _q := PhysicsRayQueryParameters3D.new()
var _was := Vector3.ZERO
var _speed := Vector3.ZERO          # how fast you move: cases keep it
var _rng := RandomNumberGenerator.new()


func setup(v: Node3D) -> void:
	view = v
	_rng.randomize()
	var st := get_node_or_null("/root/Settings")
	if st and "quality" in st:
		quality = clampi(int(st.get("quality")), 0, 2)
	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	_flash.material_override = Mats.effect("flash")
	_flash.visible = false
	_plain(_flash)
	add_child(_flash)
	_pts.resize(THREAD)
	for i in 6:
		_tinkle("brass", i % 4)
		_tinkle("hull", i % 2)


static func _plain(g: GeometryInstance3D) -> void:
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.layers = 2
	g.extra_cull_margin = 4.0
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## Smoke and cases must not hide with the gun (behind a scope), so they hang from the camera's own parent.
func _open() -> bool:
	if world != null:
		return true
	var cam := view.get_parent()
	if cam == null or cam.get_parent() == null or not view.is_inside_tree():
		return false
	world = Node3D.new()
	world.name = "GunFx"
	world.top_level = true
	cam.get_parent().add_child(world)
	world.global_transform = Transform3D.IDENTITY
	_light = OmniLight3D.new()
	_light.visible = false
	_light.light_color = Color(1.0, 0.76, 0.48)
	_light.light_specular = 0.3
	_light.omni_attenuation = 1.25
	_light.shadow_enabled = false
	_light.light_cull_mask = 0xFFFFF & ~2           # the gun and gloves are lit by their own shader
	world.add_child(_light)
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	_puff = MultiMesh.new()
	_puff.transform_format = MultiMesh.TRANSFORM_3D
	_puff.mesh = qm
	_puff.instance_count = PUFFS
	for i in PUFFS:
		_puff.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3(-100, 1, 0)), Vector3.ZERO))
	var pm := MultiMeshInstance3D.new()
	pm.name = "Puffs"
	pm.multimesh = _puff
	pm.material_override = Mats.effect("puff")
	pm.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 1200, 8000))
	_plain(pm)
	world.add_child(pm)
	var strip := PackedVector3Array()
	for i in THREAD:
		strip.append(Vector3(i, -1, 0))
		strip.append(Vector3(i, 1, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = strip
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	_thread = MeshInstance3D.new()
	_thread.name = "Thread"
	_thread.mesh = am
	_thread.material_override = Mats.effect("thread")
	_thread.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 1200, 8000))
	_thread.visible = false
	_plain(_thread)
	world.add_child(_thread)
	for i in 4:
		var a := AudioStreamPlayer3D.new()
		a.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		a.unit_size = 2.2
		a.max_distance = 14.0
		world.add_child(a)
		_ear.append(a)
	_was = view.global_position
	return true


func close() -> void:
	for a in _ear:
		if is_instance_valid(a):
			a.stop()
			a.stream = null
	_ear.clear()
	if is_instance_valid(world):
		world.queue_free()
	world = null
	Mats.light_up(Vector3.ZERO, 0.0, GLOW)


# ================================================================= the flash
func swap(id: String, gun: Dictionary) -> void:
	_id = id
	_gun = gun
	var on := str((gun.get("fit", {}) as Dictionary).get("muzzle", "")) if id != "gl40" else ""
	_f = _with(FIRE[id], on)
	_flash.mesh = _fire_mesh(id + ("+" + on if on != "" else ""), _f)
	_flash.visible = false
	_smoke = 0.0
	_t = 9.0
	_hot = -1.0


## The same fire through something: a suppressor swallows nearly all of it and smokes a little more, a brake throws it out to
## both sides and up.
static func _with(f: Dictionary, on: String) -> Dictionary:
	if on == "":
		return f
	var o := f.duplicate(true)
	var tg: Array = o["tongue"]
	var li: Array = o["light"]
	if on == "suppressor":
		o["ball"] = float(f["ball"]) * 0.22
		o["glow"] = float(f["glow"]) * 0.26
		o["tongue"] = [float(tg[0]) * 0.10, float(tg[1]) * 0.24]
		o["light"] = [float(li[0]) * 0.05, float(li[1]) * 0.45]
		o["lit"] = float(f["lit"]) * 0.05
		o["jets"] = []
		o["sparks"] = 0.0
		o["smoke"] = float(f["smoke"]) * 1.7
		o["puffs"] = float(f["puffs"]) * 1.5 + 0.8
		return o
	var l := float(tg[0]) * 0.62 + 0.10
	o["tongue"] = [float(tg[0]) * 0.55, float(tg[1]) * 0.85]
	o["jets"] = (o["jets"] as Array).filter(func(j: Array) -> bool: return float(j[2]) > 0.1)          # what comes out further back stays there
	for j: Array in o["jets"]:
		j[2] = float(j[2]) + 0.035
	for q: Array in [[0.020, 1.0], [0.048, 0.8]]:
		for a: float in [4.0, 176.0]:
			(o["jets"] as Array).append([a, 2.0, q[0], l * float(q[1]), 0.045])
			(o["jets"] as Array).append([a, 28.0, q[0], l * 0.7 * float(q[1]), 0.040])
		(o["jets"] as Array).append([90.0, 12.0, q[0], l * 0.5 * float(q[1]), 0.032])
	return o


## The cards of a gun's flash: see FLASH in view_mats.gd.
static func _fire_mesh(id: String, f: Dictionary) -> ArrayMesh:
	if _flash_mesh.has(id):
		return _flash_mesh[id]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var cu := PackedFloat32Array()
	var ix := PackedInt32Array()
	var num := [0]
	var card := func(at: Vector3, dir: Vector3, l: float, w: float, kind: float) -> void:
		var b := v.size()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(at)
			n.append(dir.normalized())
			uv.append(c)
			cu.append_array([l, w, float(num[0]), kind])
		ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		num[0] += 1
	card.call(Vector3(0, 0, -0.02), Vector3.FORWARD, float(f["glow"]), 0.0, 2.0)
	for j: Array in f["jets"]:
		var a := deg_to_rad(float(j[0]))
		var t := deg_to_rad(float(j[1]))
		card.call(Vector3(cos(a) * 0.006, sin(a) * 0.006, float(j[2])), Vector3(cos(a) * cos(t), sin(a) * cos(t), -sin(t)), float(j[3]), float(j[4]), 0.0)
	var tg: Array = f["tongue"]
	card.call(Vector3.ZERO, Vector3(0.05, 0.03, -1.0), float(tg[0]), float(tg[1]), 0.0)
	card.call(Vector3.ZERO, Vector3(-0.09, -0.04, -1.0), float(tg[0]) * 0.7, float(tg[1]) * 0.8, 0.0)
	card.call(Vector3(0, 0, -float(f["ball"]) * 0.45), Vector3.FORWARD, float(f["ball"]), 0.0, 1.0)
	card.call(Vector3(0, 0, -float(tg[0]) * 0.32), Vector3.FORWARD, float(f["ball"]) * 0.72, 0.0, 1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_flash_mesh[id] = m
	return m


## A shot. g: the gun in front of the eye, aim: 0 from the hip .. 1 in the sights.
func shot(g: Transform3D, aim: float) -> void:
	if _id == "" or not _open():
		return
	var f := _f
	_t = 0.0
	_power = _rng.randf_range(0.8, 1.15)
	var m := Mats.effect("flash")
	m.set_shader_parameter("seed", _rng.randf())
	m.set_shader_parameter("size", _rng.randf_range(0.88, 1.14) * lerpf(1.0, 0.72, aim))
	_smoke = minf(_smoke + float(f["smoke"]), 1.35)
	if float(f["heat"]) > 0.0:
		_heat[_id] = minf(float(_heat.get(_id, 0.0)) + float(f["heat"]), 1.0)
	var mz := (view.call("muzzle") as Node3D).global_transform
	var fwd := -mz.basis.z.normalized()
	var li: Array = f["light"]
	_light.global_position = mz.origin + fwd * 0.12 + Vector3(0, 0.04, 0)
	_light.omni_range = float(li[1])
	if quality > 0:
		var n := _some(float(f["puffs"]) * (1.0 if quality > 1 else 0.6))
		for i in n:
			var side := _ball() * 0.55
			if i % 2 == 1:
				side += mz.basis.x.normalized() * _rng.randf_range(-1.4, 1.4)
			_emit(mz.origin + fwd * 0.05, (fwd * _rng.randf_range(0.8, 3.4) + side) * (1.0 if n < 4 else 1.5) + _speed, 0.022, _rng.randf_range(0.10, 0.19) * (1.0 if n < 4 else 1.7), 0, _rng.randf_range(0.5, 1.1))
		for i in _some(float(f["sparks"])):
			_emit(mz.origin + fwd * 0.03, (fwd + _ball() * 0.35) * _rng.randf_range(5.0, 13.0), 0.0016, 0.010, 2, _rng.randf_range(0.07, 0.22))
	if _id == "launcher":
		_back_blast(g)
	elif _id == "sniper" and quality > 0:
		_ground_dust(5, 1.0)


## A rocket leaves: flame out of the back, dust off the ground all round you, smoke rolling past.
func _back_blast(_g: Transform3D) -> void:
	var c := view.global_transform
	var back := c.basis.z
	_light.global_position = c * Vector3(0.35, 0.05, 0.15)       # it lights up everything near, from behind you
	_ground_dust(26, 2.4)
	for i in 10:
		var p := c * Vector3(_rng.randf_range(0.30, 0.75), _rng.randf_range(-0.30, 0.10), _rng.randf_range(-0.2, 0.7))
		_emit(p, back * _rng.randf_range(-2.4, 2.0) + c.basis.x * _rng.randf_range(0.2, 1.8) + Vector3(0, _rng.randf_range(0.0, 0.7), 0), 0.10, _rng.randf_range(0.45, 0.85), 0 if i % 3 else 1, _rng.randf_range(0.9, 1.9))


func _ground_dust(n: int, push: float) -> void:
	var c := view.global_position
	var hit := _ray(c, c + Vector3(0, -2.3, 0))
	if hit.is_empty():
		return
	var col: Color = DUST.get(_surface(hit), Color(0.68, 0.62, 0.53))
	Mats.effect("puff").set_shader_parameter("dust_col", col)
	var f := -view.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	for i in _some(n * (1.0 if quality > 1 else 0.6)):
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		_emit((hit["position"] as Vector3) + d * _rng.randf_range(0.2, 0.8) + f * 0.6 + Vector3(0, 0.05, 0), d * _rng.randf_range(0.8, 2.6) * push + f * 0.5 * push + Vector3(0, _rng.randf_range(0.1, 0.8), 0), 0.10, _rng.randf_range(0.35, 0.70) * sqrt(push), 1, _rng.randf_range(0.9, 1.8))


func _emit(p: Vector3, v: Vector3, s0: float, s1: float, kind: int, life: float) -> void:
	_puff.set_instance_transform(_puff_i, Transform3D(Basis(v, Vector3(s0, s1, kind), Vector3(_clock, life, _rng.randf())), p))
	_puff_i = (_puff_i + 1) % PUFFS


func _some(x: float) -> int:
	return int(x) + int(_rng.randf() < x - floorf(x))


func _ball() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))


# ================================================================= every frame
## g: where the gun is in front of the eye now.
func update(dt: float, g: Transform3D, aim: float) -> void:
	_idle = 0.0
	_clock += dt
	if _id == "" or not _open():
		return
	var f := _f
	var at := view.global_position
	_speed = _speed.lerp((at - _was) / maxf(dt, 0.001) if at.distance_to(_was) < 1.0 else Vector3.ZERO, minf(1.0, dt * 12.0))
	_was = at
	# the flash and its light
	var age := _t / LIFE
	if age < 1.0:
		var m := Mats.effect("flash")
		var tip: Vector3 = g * (_gun["muzzle"] as Vector3)
		_flash.transform = Transform3D(g.basis, tip)
		_flash.visible = true
		m.set_shader_parameter("age", age)
		m.set_shader_parameter("power", _power * lerpf(1.0, 0.7, aim))
		m.set_shader_parameter("aim", aim)
		var k := (1.0 - age) * (1.0 - age * 0.5) * _power
		Mats.light_up(tip + g.basis * Vector3(0, 0.02, -0.05), float(f["lit"]) * k * lerpf(1.0, 0.55, aim), GLOW)
		_light.visible = true
		_light.light_energy = float((f["light"] as Array)[0]) * k
		_lit = true
	elif _lit:
		_dark()
	_t += dt
	# the barrel cools down
	for w: String in _heat:
		_heat[w] = maxf(0.0, float(_heat[w]) - dt * (0.040 + 0.05 * float(_heat[w])))
	var hot := smoothstep(0.34, 0.95, float(_heat.get(_id, 0.0)))
	if absf(hot - _hot) > 0.004 or (hot == 0.0 and _hot != 0.0):
		_hot = hot
		var mz: Vector3 = _gun["muzzle"]
		Mats.gun().set_shader_parameter("hot", Vector4(mz.y, -mz.z, 0.16, hot))
	var pm := Mats.effect("puff")
	pm.set_shader_parameter("now", _clock)
	pm.set_shader_parameter("aim", aim)
	_smoke_thread(dt, aim)
	_fly(dt)


## The green dot of a laser. It lies where your bullets go: straight ahead of the eye. (The gun is drawn with its own field of
## view, so the line of its barrel would end somewhere else.) It fades in and out, and jumps with the kick because you do.
func laser(on: bool, dt: float) -> void:
	_dot_on = move_toward(_dot_on, 1.0 if on else 0.0, dt * (9.0 if on else 16.0))
	if _dot_on <= 0.0 or not _open():
		if _dot:
			_dot.visible = false
		return
	if _dot == null:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		_dot = MeshInstance3D.new()
		_dot.name = "Laser"
		_dot.mesh = q
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = SPOT
		m.render_priority = 5
		_dot.material_override = m
		_plain(_dot)
		_dot.extra_cull_margin = 0.0
		world.add_child(_dot)
	var c := view.get_parent() as Node3D
	var from := c.global_position
	var dir := -c.global_basis.z.normalized()
	if from.distance_squared_to(_ask_p) > 1e-6 or dir.distance_squared_to(_ask_d) > 1e-8 or _clock - _ask_t > 0.05:
		_ask_p = from
		_ask_d = dir
		_ask_t = _clock
		_q.exclude = view.get("skip")
		_q.from = from
		_q.to = from + dir * LASER
		_q.collision_mask = 1 | 4 | 64 | 512                       # what a bullet hits (shots.gd)
		_spot = view.get_world_3d().direct_space_state.intersect_ray(_q)
		_q.exclude = []
	_dot.visible = not _spot.is_empty()
	if _spot.is_empty():
		return
	var p: Vector3 = _spot["position"]
	var n: Vector3 = _spot["normal"]
	var d := from.distance_to(p)
	n = (n - dir * 0.35).normalized()                              # turned to you a little, so that it isn't lost on a floor
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	# a real one is smaller, but you'd never find it on a screen: it never gets smaller than some pixels
	var r := 0.016 + 0.0078 * d * tan(deg_to_rad((c as Camera3D).fov if c is Camera3D else 75.0) * 0.5) / 0.767
	_dot.global_transform = Transform3D(Basis(x * r, n.cross(x) * r, n), p + n * 0.004 - dir * (0.010 + 0.004 * d))
	(_dot.material_override as ShaderMaterial).set_shader_parameter("power", _dot_on * smoothstep(LASER, LASER * 0.8, d) * (0.86 + 0.14 * sin(_clock * 61.0)))


const SPOT := """
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform float power = 1.0;
void fragment() {
	// solid in the middle, or it would drown on a sunlit wall; a glow round it
	float r = length(UV * 2.0 - 1.0);
	float core = smoothstep(0.52, 0.30, r);
	float halo = pow(max(1.0 - r, 0.0), 1.8) * 0.30;
	ALBEDO = (vec3(0.03, 1.0, 0.16) * (core * 1.7 + halo) + vec3(0.5, 1.0, 0.55) * smoothstep(0.20, 0.0, r) * 0.7) * power;
	ALPHA = clamp(core * 0.95 + halo * 0.5, 0.0, 1.0) * power;
}
"""
var _ask_p := Vector3.INF
var _ask_d := Vector3.ZERO
var _ask_t := -1.0
var _spot := {}


func _dark() -> void:
	_lit = false
	_flash.visible = false
	_light.visible = false
	Mats.light_up(Vector3.ZERO, 0.0, GLOW)


## While a film or your own fall takes the gun away, nobody calls update(): smoke and cases go on, the flash goes out.
func _process(dt: float) -> void:
	_idle += dt
	if _idle < 0.15 or world == null:
		return
	if _lit:
		_dark()
	_t += dt
	_clock += dt
	_smoke = 0.0
	Mats.effect("puff").set_shader_parameter("now", _clock)
	_smoke_thread(dt, 0.0)
	_fly(dt)


## Smoke climbs from the muzzle once the shooting stops: every point of the thread drifts with the air.
func _smoke_thread(dt: float, aim: float) -> void:
	if quality == 0:
		return
	if _t > 0.25:
		_smoke = maxf(0.0, _smoke - dt * (0.34 + 0.25 * _smoke))
	var any := _smoke > 0.0
	for i in THREAD:
		if _pts[i].w > 0.001:
			any = true
			break
	if not any:
		_thread.visible = false
		return
	var mz := (view.call("muzzle") as Node3D).global_position
	_step += dt / STEP
	while _step >= 1.0:
		_step -= 1.0
		for i in range(THREAD - 1, 0, -1):
			_pts[i] = _pts[i - 1]
	# a muzzle that swings about leaves no thread, only air
	_swing = lerpf(_swing, mz.distance_to(_tip) / maxf(dt, 0.001), minf(1.0, dt * 14.0)) if mz.distance_to(_tip) < 1.0 else 9.0
	_tip = mz
	var w := smoothstep(0.0, 0.7, _smoke) * smoothstep(0.05, 0.30, _t) * smoothstep(0.55, 0.12, _swing)
	if not _thread.visible:
		for i in THREAD:
			_pts[i] = Vector4(mz.x, mz.y, mz.z, 0.0)
	_pts[0] = Vector4(mz.x, mz.y, mz.z, w)
	for i in range(1, THREAD):
		var p := _pts[i]
		# it can't hold a sharp bend
		var o := _pts[i - 1]
		var u := _pts[mini(i + 1, THREAD - 1)]
		var pull := minf(0.45, dt * 7.0)
		p.x += ((o.x + u.x) * 0.5 - p.x) * pull
		p.y += ((o.y + u.y) * 0.5 - p.y) * pull
		p.z += ((o.z + u.z) * 0.5 - p.z) * pull
		if Vector3(p.x - o.x, p.y - o.y, p.z - o.z).length_squared() > 0.0016:
			p.w *= maxf(0.0, 1.0 - dt * 14.0)
		var far := float(i) / THREAD
		var y := p.y * 7.0
		p.x += (0.07 + (0.05 + 0.34 * far) * sin(y * 1.6 + _clock * 1.9) + 0.10 * sin(y * 3.7 - _clock * 2.6)) * dt
		p.z += (0.04 + (0.05 + 0.28 * far) * sin(y * 2.0 + _clock * 1.4 + 2.0)) * dt
		p.y += (0.33 + 0.10 * sin(_clock * 2.3 + i * 0.4)) * dt
		_pts[i] = p
	_thread.visible = true
	var m := Mats.effect("thread")
	m.set_shader_parameter("pts", _pts)
	m.set_shader_parameter("used", float(THREAD))
	m.set_shader_parameter("slide", _step)
	m.set_shader_parameter("aim", aim)


# ================================================================= empty cases
## kind: rifle, pistol, shotgun. g: the gun in front of the eye.
func eject(kind: String, g: Transform3D, force: float) -> void:
	if kind == "" or not _open():
		return
	var out: Vector3
	match kind:
		"shotgun":
			out = Vector3(_rng.randf_range(1.5, 2.0), _rng.randf_range(1.0, 1.4), _rng.randf_range(0.2, 0.6))
		"pistol", "p45":
			out = Vector3(_rng.randf_range(1.2, 1.9), _rng.randf_range(1.3, 2.0), _rng.randf_range(0.3, 0.9))
		"p57":
			out = Vector3(_rng.randf_range(1.8, 2.6), _rng.randf_range(1.0, 1.7), _rng.randf_range(0.2, 0.7))
		_:
			out = Vector3(_rng.randf_range(1.7, 2.6), _rng.randf_range(0.9, 1.7), _rng.randf_range(0.0, 0.7))
	var c := _case(kind, Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, 0.4)), _gun["eject"]), g, out * force)
	# mostly end over end, as the ejector kicks one side of the rim
	var b := view.global_transform.basis.orthonormalized() * g.basis.orthonormalized()
	c.axis = (b * Vector3(_rng.randf_range(-0.35, 0.35), 1.0, _rng.randf_range(-0.5, 0.5))).normalized()
	c.spin = _rng.randf_range(16.0, 34.0) * (0.6 if kind == "shotgun" else 1.0) * (-1.0 if _rng.randf() < 0.2 else 1.0)
	if quality > 0:
		_emit(c.p, c.v * 0.55 + Vector3(0, 0.3, 0), 0.012, 0.075, 3, _rng.randf_range(0.35, 0.6))
		if quality > 1:
			_emit(c.p, b * Vector3(0.3, 0.35, 0.0) + _speed, 0.010, 0.060, 3, _rng.randf_range(0.4, 0.7))


## Cases that slide out and fall, from their places in gun space (a case lies along -Z there).
func drop(kind: String, places: Array, g := (view.gun["root"] as Node3D).transform) -> void:
	if not _open():
		return
	for t: Transform3D in places:
		# a revolver's slide out backwards; the launcher's is flicked out of its side
		var v := Vector3(0.0, -0.02, 0.75) if kind == "magnum" else Vector3(-0.85, 0.0, 0.20)
		var c := _case(kind, t, g, v * _rng.randf_range(0.85, 1.2) + _ball() * 0.09)
		c.axis = (view.global_transform.basis.orthonormalized() * Vector3(1.0, _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.3))).normalized()
		c.spin = _rng.randf_range(2.0, 7.0) * (-1.0 if _rng.randf() < 0.4 else 1.0)
	if quality > 0:
		var p := view.global_transform * (g * (places[0] as Transform3D).origin)
		for i in 2:
			_emit(p, Vector3(_rng.randf_range(-0.1, 0.1), 0.35, _rng.randf_range(-0.1, 0.1)) + _speed, 0.014, 0.090, 3, _rng.randf_range(0.5, 0.9))


## One case on its way: at t in gun space (g: the gun in front of the eye), thrown with v (gun space).
func _case(kind: String, t: Transform3D, g: Transform3D, v: Vector3) -> Case:
	if not _heaps.has(kind):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shape(kind)
		mm.instance_count = CASES[quality]
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -500, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Cases_" + kind
		mi.multimesh = mm
		mi.material_override = Mats.loose()
		mi.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 1200, 8000))
		_plain(mi)
		world.add_child(mi)
		_heaps[kind] = {"mm": mm, "next": 0}
	var h: Dictionary = _heaps[kind]
	var c := Case.new()
	c.kind = kind
	c.slot = h["next"]
	h["next"] = (int(h["next"]) + 1) % (h["mm"] as MultiMesh).instance_count
	for o in _flying:
		if o.kind == kind and o.slot == c.slot:
			_flying.erase(o)
			break
	# where the port is seen: the world's camera has another field of view than the gun
	var cam := view.get_parent() as Camera3D
	var s := tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(Mats.FOV) * 0.5) if cam else 1.0
	var p := g * t.origin
	var vt := view.global_transform
	c.p = vt * Vector3(p.x * s, p.y * s, p.z)
	var hit := _ray(vt.origin, c.p)
	if not hit.is_empty():
		c.p = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.02
	var b := vt.basis.orthonormalized() * g.basis.orthonormalized()
	c.v = b * v + _speed
	c.q = (b * t.basis.orthonormalized()).get_rotation_quaternion()
	c.s0 = s
	_flying.append(c)
	_put(c)
	return c


func _put(c: Case) -> void:
	var s := lerpf(c.s0, 1.12, smoothstep(0.0, 0.5, c.t))
	((_heaps[c.kind] as Dictionary)["mm"] as MultiMesh).set_instance_transform(c.slot, Transform3D(Basis(c.q).scaled(Vector3.ONE * s), c.p))


func _fly(dt: float) -> void:
	_rang -= dt
	var i := 0
	while i < _flying.size():
		var c := _flying[i]
		c.t += dt
		var r: float = {"shotgun": 0.0105, "shell40": 0.0200, "magnum": 0.0070, "p57": 0.0045, "p45": 0.0060}.get(c.kind, 0.0055)
		if c.lie >= 0.0:
			# rolls over on its side, slides a little, stays
			c.lie += dt
			c.q = c.q.slerp(c.flat, minf(1.0, dt * 16.0))
			c.p += c.v * dt
			c.v *= maxf(0.0, 1.0 - dt * 7.0)
			_put(c)
			if c.lie > 0.5:
				_flying.remove_at(i)
			else:
				i += 1
			continue
		c.v.y -= 9.8 * dt
		var to := c.p + c.v * dt
		var hit := _ray(c.p, to + c.v.normalized() * r)
		if hit.is_empty():
			c.p = to
		else:
			var n: Vector3 = hit["normal"]
			var hard := -c.v.dot(n)
			var surf := _surface(hit)
			var soft := surf in ["sand", "grass", "water"]
			c.p = (hit["position"] as Vector3) + n * (r * 1.05)
			c.v = (c.v + n * hard) * (0.35 if soft else 0.68) + n * hard * (0.10 if soft else _rng.randf_range(0.30, 0.44))
			c.v += (_ball() - n * _ball().dot(n)) * minf(hard, 3.0) * 0.10
			c.axis = (c.axis + _ball() * 0.9).normalized()
			c.spin *= _rng.randf_range(0.45, 0.85)
			c.hits += 1
			if hard > 0.55 and c.hits < 4:
				_ring(c.p, {"shotgun": "hull", "shell40": "fat"}.get(c.kind, "brass"), surf, hard)
			if n.y > 0.6 and (hard < 0.75 or c.hits > 5 or soft):
				c.lie = 0.0
				var a := c.q * Vector3.BACK
				a = (a - n * a.dot(n))
				a = a.normalized() if a.length() > 0.05 else n.cross(Vector3(0.3, 0.1, 0.9)).normalized()
				c.flat = Basis(n.cross(a), n, a).orthonormalized().get_rotation_quaternion()
		if c.lie < 0.0:
			c.q = (Quaternion(c.axis, c.spin * dt) * c.q).normalized()
		_put(c)
		if c.t > 6.0:
			_flying.remove_at(i)
		else:
			i += 1


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 1e-10:
		return {}
	_q.from = a
	_q.to = b
	_q.collision_mask = 1
	return view.get_world_3d().direct_space_state.intersect_ray(_q)


static func _surface(hit: Dictionary) -> String:
	var o: Object = hit.get("collider")
	return str(o.get_meta("surface", "stone")) if o else "stone"


func _ring(p: Vector3, what: String, surf: String, hard: float) -> void:
	if _rang > 0.0 or _ear.is_empty():
		return
	var how: Array = RING.get(surf, [1.0, 0.0])
	if float(how[1]) < -40.0:
		return
	_rang = 0.035
	var a := _ear[_ear_i]
	_ear_i = (_ear_i + 1) % _ear.size()
	a.stream = _tinkle(what if what != "fat" else "hull", _rng.randi() % (4 if what == "brass" else 2))
	a.volume_db = -19.0 + float(how[1]) + linear_to_db(clampf(hard / 4.0, 0.12, 1.0))
	a.pitch_scale = float(how[0]) * _rng.randf_range(0.93, 1.08) * (0.52 if what == "fat" else 1.0)
	a.global_position = p
	a.play()


## A case hitting the floor: a click and a few high notes that don't fit each other. A shotgun's plastic hull only
## clacks, with a little of its brass foot in it.
static func _tinkle(what: String, n: int) -> AudioStreamWAV:
	var key := "%s%d" % [what, n]
	if _sounds.has(key):
		return _sounds[key]
	const RATE := 32000
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + n * 13 + (500 if what == "hull" else 0)
	var brass := what == "brass"
	var len_ := int(RATE * (0.20 if brass else 0.11))
	var notes := []
	var base := rng.randf_range(3300.0, 4300.0) if brass else rng.randf_range(1150.0, 1500.0)
	for k: Array in ([[1.0, 1.0, 26.0], [1.52, 0.65, 34.0], [2.31, 0.55, 46.0], [2.93, 0.30, 62.0]] if brass else [[1.0, 1.0, 70.0], [1.83, 0.5, 95.0], [3.1, 0.22, 60.0]]):
		notes.append([base * float(k[0]) * rng.randf_range(0.97, 1.03) * TAU / RATE, float(k[1]), float(k[2]) * rng.randf_range(0.8, 1.25), rng.randf() * TAU])
	var d := PackedByteArray()
	d.resize(len_ * 2)
	# it touches down twice: the mouth, then the foot
	var again := int(RATE * rng.randf_range(0.028, 0.055))
	for i in len_:
		var y := 0.0
		for hit in 2:
			var j := i - hit * again
			if j < 0:
				continue
			var t := float(j) / RATE
			var g := 1.0 if hit == 0 else 0.55
			for q: Array in notes:
				y += sin(j * float(q[0]) * (1.0 if hit == 0 else 1.045) + float(q[3])) * float(q[1]) * exp(-t * float(q[2])) * g * minf(1.0, j / 12.0)
			y += rng.randf_range(-1.0, 1.0) * exp(-t * 900.0) * (0.9 if brass else 1.6) * g
		d.encode_s16(i * 2, int(clampf(y * 0.30 * minf(1.0, (len_ - i) / 300.0), -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = d
	_sounds[key] = s
	return s


## An empty case, its length along Z and its mouth to -Z.
static func _shape(kind: String) -> Mesh:
	if _case_mesh.has(kind):
		return _case_mesh[kind]
	var b := VM.VB.new()
	var shine := func() -> void: b.mat(Color(0.87, 0.67, 0.36), 0.21, 0.97, 0.12, 0.0)
	var sooty := func() -> void: b.mat(Color(0.10, 0.075, 0.05), 0.7, 0.3, 0.0, 0.0)
	var primer := func(z: float, r: float) -> void:
		# the primer in its pocket, with the firing pin's dent
		b.mat(Color(0.74, 0.60, 0.44), 0.28, 0.95, 0.1, 0.0)
		b.lathe(Vector3(0, 0, z), Vector3.BACK, [Vector2(r, 0.0002), Vector2(r * 0.42, 0.0003), Vector2(r * 0.22, -0.0004), Vector2(0, -0.0006)], 8, 0.0)
	if kind == "shotgun":
		shine.call()
		b.lathe(Vector3(0, 0, 0.031), Vector3.FORWARD, [Vector2(0.0040, 0.0), Vector2(0.0110, 0), Vector2(0.0112, 0.0012), Vector2(0.0104, 0.0018), Vector2(0.0103, 0.0030), Vector2(0.0104, 0.0150), Vector2(0.0101, 0.0156)], 14, 0.0)
		primer.call(0.0310, 0.0040)
		# the red hull, ribbed, its mouth opened out where the fold was
		b.mat(Color(0.70, 0.055, 0.045), 0.42, 0.0, 0.25, 0.0)
		b.lathe(Vector3(0, 0, 0.0155), Vector3.FORWARD, [Vector2(0.0101, 0), Vector2(0.0100, 0.030), Vector2(0.0099, 0.036), Vector2(0.0104, 0.0425)], 14, 0.0)
		for i in 8:
			var a := TAU * i / 8.0
			var w := TAU / 8.0 * 0.40
			var p0 := Vector3(cos(a - w) * 0.0104, sin(a - w) * 0.0104, -0.0270)
			var p1 := Vector3(cos(a + w) * 0.0104, sin(a + w) * 0.0104, -0.0270)
			var tip := Vector3(cos(a) * 0.0122, sin(a) * 0.0120, -0.0304)
			var nr := Vector3(cos(a), sin(a), 0.2).normalized()
			b.tri(p0, p1, tip, nr, nr, nr)
			b.tri(p0, p1, tip, -nr, -nr, -nr)
		b.mat(Color(0.20, 0.03, 0.025), 0.8, 0.0, 0.0, 0.0)
		b.lathe(Vector3(0, 0, 0.0155), Vector3.FORWARD, [Vector2(0.0103, 0.0425), Vector2(0.0092, 0.0385), Vector2(0.0088, 0.004), Vector2(0, 0.004)], 10, 0.0)
	elif kind == "shell40":
		b.mat(Color(0.62, 0.60, 0.55), 0.34, 0.88, 0.2, 0.0)
		b.lathe(Vector3(0, 0, 0.023), Vector3.FORWARD, [Vector2(0.0050, 0.0006), Vector2(0.0074, 0), Vector2(0.0212, 0), Vector2(0.0212, 0.0026), Vector2(0.0196, 0.0034), Vector2(0.0200, 0.0060), Vector2(0.0200, 0.0460), Vector2(0.0186, 0.0460)], 24, 0.0)
		sooty.call()
		b.lathe(Vector3(0, 0, 0.023), Vector3.FORWARD, [Vector2(0.0186, 0.0460), Vector2(0.0184, 0.0080), Vector2(0, 0.0080)], 20, 0.0)
		primer.call(0.0225, 0.0052)
	else:
		var long := kind in ["rifle", "p57"]
		var size: Array = {"rifle": [0.0450, 0.0049], "p45": [0.0228, 0.0060], "p57": [0.0288, 0.0040], "magnum": [0.0405, 0.0067]}.get(kind, [0.0195, 0.0049])
		var l: float = size[0]
		var r: float = size[1]
		var h := l * 0.5
		shine.call()
		if long:
			# rim, groove, a body that tapers, a shoulder, the neck
			b.lathe(Vector3(0, 0, h), Vector3.FORWARD, [Vector2(0.0021, 0), Vector2(r, 0), Vector2(r, 0.0011), Vector2(r * 0.80, 0.0016), Vector2(r * 0.80, 0.0024), Vector2(r * 0.99, 0.0036), Vector2(r * 0.93, l * 0.735),
				Vector2(r * 0.64, l * 0.835), Vector2(r * 0.63, l), Vector2(r * 0.54, l)], 10, 0.0)
			sooty.call()
			b.lathe(Vector3(0, 0, h), Vector3.FORWARD, [Vector2(r * 0.54, l), Vector2(r * 0.52, l * 0.82), Vector2(0, l * 0.80)], 7, 0.0)
		else:
			b.lathe(Vector3(0, 0, h), Vector3.FORWARD, [Vector2(0.0021, 0), Vector2(r, 0), Vector2(r, 0.0011), Vector2(r * 0.82, 0.0015), Vector2(r * 0.82, 0.0022), Vector2(r * 0.99, 0.0032), Vector2(r * 0.97, l), Vector2(r * 0.87, l)], 10, 0.0)
			sooty.call()
			b.lathe(Vector3(0, 0, h), Vector3.FORWARD, [Vector2(r * 0.87, l), Vector2(r * 0.84, l * 0.2), Vector2(0, l * 0.2)], 8, 0.0)
		primer.call(h, minf(r * 0.45, 0.0029))
	_case_mesh[kind] = b.commit("case_" + kind)
	return _case_mesh[kind]
