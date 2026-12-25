extends Node3D
## Everything in level 12 that shines, moves or breathes: lamps in and out of doors, searchlights and their beams, steam, haloes round the
## street lamps, fish and seals, the northern lights that grow when the lamps go. Nothing of it without a screen; nothing here is solid but
## the searchlights' glass (one bullet, and that one is out).
##   setup(place, quality)      dark(i): the i-th generator has stopped: its lamps flicker and go, and the sky gets brighter for it
##   shot(body) -> bool         was that a searchlight? Then it's out now
##   way_of(beam) -> where a searchlight shines now (place_lightsout.gd moves them, with or without a screen: guards ask it)
## The soldiers of the other side carry torches: a few lamps go round among those who are nearest to you (they have them in their hands,
## so to speak: where they look, it's bright).

const Kit := preload("res://scripts/line/town_kit.gd")
const Night := preload("res://scripts/line/place_lightsout_look.gd")
const Sky12 := preload("res://scripts/line/light_lightsout.gd")
const POWER := [1.0, 1.16, 1.34, 1.55]     # how bright the northern lights are with 0, 1, 2 and 3 parts of the base dark
const TOWN := [1.0, 0.66, 0.33, 0.0]
const CONE := 6.5                          # degrees from the middle of a beam to its edge
const TORCHES := [5, 8, 12]                # how many at a time, on Low, High and Best
const TORCH_FAR := 70.0
const FLAKES := Color(0.36, 0.47, 0.58, 0.95)      # what falls, at night (weather.gd's flakes shine by themselves)

var place: Node3D
var quality := 1
var off := [false, false, false]
var _lamps: Array = [[], [], [], []]       # by third (3 = battery): [light, its energy]
var _beams: Array = []                     # {pivot, head, light, mat, third, yaw, swing, speed, pitch, t, broken, on}
var _seals: Array = []
var _torches: Array = []                   # {node, light, who}
var _torch_t := 0.0
var _on := Vector3.ONE
var _power := 1.0
var _town := 1.0
var _t := 0.0
var _sun: DirectionalLight3D
var _flakes := false
var _env: Environment
var _tube := 2.0
var _rng := RandomNumberGenerator.new()


func setup(pl: Node3D, q: int) -> void:
	place = pl
	quality = q
	process_priority = 50                                             # after weather.gd and night.gd: this place has the last word on fog and tube
	_rng.seed = 1212
	Night.level(0, 1.0)
	Night.level(1, 1.0)
	Night.level(2, 1.0)
	Night.fed(Vector3.ONE)
	Night.lights(1.0)
	Sky12.show(1.0, 1.0)
	for h in pl._houses:
		var th := mini(int(h.get("third")), 2)
		for b: Array in h.get("bulbs"):
			_lamp(b[0], th, b[1], b[2], b[3], 30.0)
		if h.get("glows") != null:
			for b: Array in h.get("glows"):
				_lamp(b[0], 3, b[1], b[2], b[3], 34.0)
			for s: Array in h.get("shoals"):
				_shoal(s)
			if not (h.get("seal_pool") as Array).is_empty():
				_seal_pool(h.get("seal_pool"))
	var props: Object = pl._out
	for b: Array in props.get("bulbs"):
		_lamp(b[0], 3 if int(b[1]) < 0 else int(b[1]), b[2], b[3], b[4], 95.0 if float(b[3]) > 10.0 else 45.0)
	_haloes(props.get("halos"))
	var smoke: Array = (props.get("smoke") as Array).duplicate()
	for h in pl._houses:
		for s: Array in h.get("smoke"):
			smoke.append([s[0], s[1], mini(int(h.get("third")), 2)])
	_steam(smoke)
	for e: Dictionary in props.get("beams"):
		_searchlight(e)
	for k in int(TORCHES[quality]):
		_torch()


# ================================================================ lamps
func _lamp(p: Vector3, third: int, energy: float, reach: float, col: Color, seen: float) -> void:
	var o := OmniLight3D.new()
	o.light_color = col
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 0.8
	o.light_specular = 0.25
	o.shadow_enabled = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = seen * [0.7, 1.0, 1.2][quality]
	o.distance_fade_length = seen * 0.25
	add_child(o)
	o.position = p
	_lamps[third].append([o, energy])


func _mesh(geo: Kit.Geo, mat: Material, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = geo.mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0:
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 4.0
	return mi


## Many quads that always look at you, in one go. list: [position, custom data]
func _cards(list: Array, mat: Material, box: AABB) -> void:
	if list.is_empty():
		return
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	q.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, Transform3D(Basis(), list[k][0]))
		mm.set_instance_custom_data(k, list[k][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = box
	add_child(mi)


func _haloes(list: Array) -> void:
	_cards(list.map(func(e: Array) -> Array: return [e[0], Color(float(e[1]), float(e[2]), float(e[3]), 0.0)]), Night.halo(), AABB(Vector3(-130, -5, -130), Vector3(260, 40, 260)))


func _steam(list: Array) -> void:
	var out := []
	var n: int = [7, 10, 13][quality]
	for e: Array in list:
		var first := _rng.randf()
		for k in n:
			out.append([e[0], Color(fmod(first + (k + _rng.randf() * 0.5) / n, 1.0), float(e[1]) * _rng.randf_range(0.75, 1.25), float(e[2]), 0.085)])
	_cards(out, Night.steam(), AABB(Vector3(-130, -5, -130), Vector3(260, 60, 260)))


# ================================================================ searchlights
func _searchlight(e: Dictionary) -> void:
	var far: float = e["far"]
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = e["at"]
	var steel := Kit.C(Kit.METAL, 0.22, 0.25, 0.27)
	var m := Kit.Geo.new()
	m.day = Vector2(0.95, 0.0)
	m.tube(Vector3(0, -0.72, 0), Vector3(0, -0.42, 0), 0.20, 0.16, 12, steel, false, true)
	for s: float in [-1.0, 1.0]:
		m.box(s * 0.46 - 0.04, -0.45, -0.09, s * 0.46 + 0.04, 0.10, 0.09, steel)
	m.box(-0.46, -0.48, -0.09, 0.46, -0.40, 0.09, steel)
	pivot.add_child(_mesh(m, Night.outdoor()))
	var head := Node3D.new()
	pivot.add_child(head)
	m = Kit.Geo.new()
	m.day = Vector2(0.95, 0.0)
	m.tube(Vector3(0, 0, 0.42), Vector3(0, 0, 0.18), 0.20, 0.40, 18, steel, true, false)
	m.tube(Vector3(0, 0, 0.18), Vector3(0, 0, -0.36), 0.40, 0.42, 18, steel, false, false)
	m.tube(Vector3(0, 0, -0.30), Vector3(0, 0, -0.36), 0.45, 0.45, 18, Kit.C(Kit.METAL, 0.62, 0.44, 0.08), true, false)
	head.add_child(_mesh(m, Night.outdoor()))
	m = Kit.Geo.new()                                                  # the glass: white hot
	m.tube(Vector3(0, 0, -0.30), Vector3(0, 0, -0.34), 0.40, 0.40, 20, Color(1.0, 1.0, 1.0, 13 / 255.0), false, true)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(3.2, 3.6, 3.8)
	mat.disable_fog = true
	head.add_child(_mesh(m, mat))
	var body := StaticBody3D.new()
	body.collision_layer = 64
	body.collision_mask = 0
	body.set_meta("surface", "glass")
	body.set_meta("beam", _beams.size())
	var cs := CollisionShape3D.new()
	cs.shape = Kit.box_shape(Vector3(0.95, 0.95, 0.85))
	body.add_child(cs)
	head.add_child(body)
	var l := SpotLight3D.new()
	l.light_color = Color(0.84, 0.94, 1.0)
	l.light_energy = 9.0
	l.spot_range = far * 1.25
	l.spot_angle = CONE + 1.0
	l.spot_attenuation = 0.35
	l.spot_angle_attenuation = 0.7
	l.light_specular = 0.6
	l.shadow_enabled = quality >= 2 and _beams.size() in [0, 1]
	l.shadow_blur = 1.4
	head.add_child(l)
	l.position.z = -0.5
	var bm := _beam_material()
	head.add_child(_mesh(_cone(far * 1.02, 0.38, CONE, 28, 0.36), bm))
	_beams.append({"pivot": pivot, "head": head, "glass": mat, "light": l, "mat": bm, "third": e["third"], "yaw": e["yaw"], "swing": e["swing"], "speed": e["speed"], "far": far, "of": e, "on": 1.0})
	_aim(_beams[-1])


func _beam_material() -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.shader = Night.beam_shader()
	bm.set_shader_parameter("noise_tex", Night.Look.noise_texture())
	return bm


## A beam: a cone `ln` long from a round lamp of radius r0, opening `deg` degrees to each side, along -Z. UV.y runs from 0 to 1.
static func _cone(ln: float, r0: float, deg: float, n: int, from: float) -> Kit.Geo:
	var m := Kit.Geo.new()
	var r1 := r0 + ln * tan(deg_to_rad(deg))
	var parts := 6
	for q in n:
		var a := q * TAU / n
		var b := (q + 1) * TAU / n
		var da := Vector3(cos(a), sin(a), 0)
		var db := Vector3(cos(b), sin(b), 0)
		for s in parts:
			var k := m.v.size()
			var t0 := float(s) / parts
			var t1 := float(s + 1) / parts
			for e: Array in [[da, t0], [db, t0], [db, t1], [da, t1]]:
				var dd: Vector3 = e[0]
				var t: float = e[1]
				m.v.append(dd * lerpf(r0, r1, t) + Vector3(0, 0, -from - ln * t))
				m.n.append(dd)
				m.c.append(Color.WHITE)
				m.t.append(Vector2(0.0, t))
			m.i.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))
	return m


## [turned, tipped] of a searchlight (a row of the props' `beams`, "t" = its clock).
static func way_of(e: Dictionary) -> Vector2:
	var t: float = e["t"]
	return Vector2(float(e["yaw"]) + float(e["swing"]) * sin(t), -atan((e["at"] as Vector3).y / (float(e["far"]) * (0.56 + 0.14 * sin(t * 0.7 + 1.0)))))


func _aim(b: Dictionary) -> void:
	var w := way_of(b["of"])
	(b["pivot"] as Node3D).rotation.y = w.x
	(b["head"] as Node3D).rotation.x = w.y


func _shine(b: Dictionary, v: float) -> void:
	b["on"] = v
	(b["light"] as SpotLight3D).light_energy = 9.0 * v
	(b["light"] as SpotLight3D).visible = v > 0.01
	(b["mat"] as ShaderMaterial).set_shader_parameter("on", v)
	(b["glass"] as StandardMaterial3D).albedo_color = Color(3.2, 3.6, 3.8) * v + Color(0.03, 0.035, 0.04)


## Its tower has come down (place_lightsout.gd _own_breaks).
func fallen(i: int) -> void:
	_shine(_beams[i], 0.0)
	(_beams[i]["pivot"] as Node3D).position.y -= 300.0


func shot(body: Object) -> bool:
	if not is_instance_valid(body) or not body.has_meta("beam"):
		return false
	var b: Dictionary = _beams[int(body.get_meta("beam"))]
	if b["of"]["broken"]:
		return true
	b["of"]["broken"] = true
	var head := b["head"] as Node3D
	place._splinters(head.global_position - head.global_basis.z * 0.4, -head.global_basis.z, Vector3(0.3, 0.3, 0.05), true)
	var tw := create_tween()
	for e: Array in [[1.6, 0.04], [0.2, 0.05], [0.8, 0.05], [0.0, 0.22]]:
		tw.tween_method(func(v: float) -> void: _shine(b, v), float(b["on"]), float(e[0]), float(e[1]))
	return true


# ================================================================ torches
func _torch() -> void:
	var n := Node3D.new()
	n.visible = false
	add_child(n)
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.80)
	l.light_energy = 3.2
	l.spot_range = 17.0
	l.spot_angle = 17.0
	l.spot_attenuation = 0.7
	l.spot_angle_attenuation = 0.8
	l.light_specular = 0.4
	l.shadow_enabled = false
	n.add_child(l)
	var mat := _beam_material()
	mat.set_shader_parameter("colour", Color(1.0, 0.94, 0.82))
	mat.set_shader_parameter("on", 0.55)
	n.add_child(_mesh(_cone(7.0, 0.035, 12.0, 14, 0.02), mat, 45.0))
	var g := Kit.Geo.new()
	g.dome(Vector3.ZERO, Vector3(0.040, 0.040, 0.040), 8, 5, Color.WHITE, -PI * 0.5)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(3.4, 3.1, 2.6)
	hot.disable_fog = true
	n.add_child(_mesh(g, hot))
	_torches.append({"node": n, "light": l, "who": null})


## Who carries one now: the nearest of them that are on their feet. Whoever has one keeps it as long as he's among them.
func _share_torches() -> void:
	var gm := place.get_parent()
	var cam := get_viewport().get_camera_3d()
	var all: Variant = gm.get("fighters") if gm else null
	if not all is Array or cam == null:
		return
	var near := []
	for u: Variant in all:
		if not is_instance_valid(u) or int(u.get("team")) != 0 or u.get("brain") == null and u.get("copy") != true or not u.active():
			continue
		var d: float = (u as Node3D).global_position.distance_to(cam.global_position)
		if d < TORCH_FAR:
			near.append([d, u])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	near.resize(mini(near.size(), _torches.size()))
	var want := near.map(func(e: Array) -> Node3D: return e[1])
	for t: Dictionary in _torches:
		if not is_instance_valid(t["who"]) or not t["who"] in want:
			t["who"] = null
		else:
			want.erase(t["who"])
	for t: Dictionary in _torches:
		if t["who"] == null and not want.is_empty():
			t["who"] = want.pop_front()


func _hold_torches() -> void:
	for t: Dictionary in _torches:
		var n: Node3D = t["node"]
		if not is_instance_valid(t["who"]) or not (t["who"] as Node3D).visible:
			n.visible = false
			continue
		var u: Node3D = t["who"]
		var ctl: Dictionary = u.get("ctl")
		var bs := Basis(Vector3.UP, float(ctl["yaw"])) * Basis(Vector3.RIGHT, float(ctl["pitch"]) - 0.06)
		n.global_transform = Transform3D(bs, (u.call("chest") as Vector3) + bs * Vector3(0.16, 0.10, -0.42))
		n.visible = true


# ================================================================ fish and seals
## A round body along z, nose at -z. rings: [z, y, half its width, half its height]
static func body_of(m: Kit.Geo, rings: Array, sides: int, back: Color, belly: Color) -> void:
	var base := m.v.size()
	for r: Array in rings:
		for q in sides + 1:
			var a := q * TAU / sides
			var d := Vector3(cos(a), sin(a), 0)
			var rx := maxf(float(r[2]), 0.0005)
			var ry := maxf(float(r[3]), 0.0005)
			m.v.append(Vector3(d.x * rx, float(r[1]) + d.y * ry, r[0]))
			m.n.append(Vector3(d.x / rx, d.y / ry, 0).normalized())
			var c := back.lerp(belly, smoothstep(0.15, -0.55, d.y))
			c.a = back.a
			m.c.append(c)
			m.t.append(m.day)
	for k in rings.size() - 1:
		for q in sides:
			var a := base + k * (sides + 1) + q
			var b := a + sides + 1
			m.i.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))


func _fish(ln: float, tall: float, back: Color, belly: Color, fin: Color) -> ArrayMesh:
	var m := Kit.Geo.new()
	var h := ln * tall
	var rings := []
	for e: Array in [[-0.5, 0.02, 0.05], [-0.42, 0.32, 0.42], [-0.26, 0.72, 0.86], [-0.05, 0.92, 1.0], [0.14, 0.62, 0.74], [0.30, 0.26, 0.36], [0.38, 0.10, 0.22]]:
		rings.append([float(e[0]) * ln, 0.0, float(e[1]) * h * 0.42, float(e[2]) * h * 0.5])
	body_of(m, rings, 8, back, belly)
	var tail := Vector3(0, 0, 0.36 * ln)
	for s: float in [1.0, -1.0]:
		var n := Vector3(s, 0, 0)
		m.tri(tail, Vector3(0, h * 0.52, 0.54 * ln), Vector3(0, h * 0.04, 0.45 * ln), n, fin)
		m.tri(tail, Vector3(0, -h * 0.52, 0.54 * ln), Vector3(0, -h * 0.04, 0.45 * ln), n, fin)
		m.tri(Vector3(0, h * 0.46, -0.14 * ln), Vector3(0, h * 0.78, 0.10 * ln), Vector3(0, h * 0.34, 0.16 * ln), n, fin)
		m.tri(Vector3(0, -h * 0.40, 0.00), Vector3(0, -h * 0.70, 0.14 * ln), Vector3(0, -h * 0.26, 0.18 * ln), n, fin)
		m.dome(Vector3(s * h * 0.25, h * 0.10, -0.32 * ln), Vector3(h * 0.05, h * 0.075, h * 0.075), 6, 4, Color(0.02, 0.02, 0.03), -PI * 0.5)
	return m.mesh(Night.fish())


func _shoal(s: Array) -> void:
	var c: Vector3 = s[0]
	var hx: float = s[1]
	var hz: float = s[2]
	var hy: float = s[3]
	var n: int = maxi(6, int(int(s[4]) * [0.5, 0.8, 1.0][quality]))
	var kinds := [[0.30, 0.46, Color(0.92, 0.42, 0.10), Color(0.98, 0.80, 0.46), Color(0.96, 0.60, 0.16)], [0.36, 0.30, Color(0.24, 0.44, 0.56), Color(0.80, 0.88, 0.90), Color(0.34, 0.54, 0.62)]]
	if int(s[5]) == 1:
		kinds = [[0.26, 0.60, Color(0.94, 0.78, 0.16), Color(0.98, 0.94, 0.62), Color(0.20, 0.28, 0.44)], [0.44, 0.28, Color(0.36, 0.42, 0.26), Color(0.82, 0.80, 0.66), Color(0.42, 0.44, 0.30)]]
	for k in 2:
		var e: Array = kinds[k]
		var many := maxi(3, int(n * (0.62 if k == 0 else 0.38)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _fish(e[0], e[1], e[2], e[3], e[4])
		mm.instance_count = many
		for q in many:
			var wide := _rng.randf_range(0.25, 0.92) * hx
			var at := c + Vector3(_rng.randf_range(-1.0, 1.0) * (hx - wide), _rng.randf_range(-0.9, 0.9) * hy, 0)
			mm.set_instance_transform(q, Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.7, 1.15)), at))
			mm.set_instance_custom_data(q, Color(_rng.randf(), _rng.randf_range(0.16, 0.42) / maxf(wide, 0.7) * (1.0 if q % 3 else -1.0) * 1.6, wide, hz * _rng.randf_range(0.35, 0.9)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(c - Vector3(hx + 0.5, hy + 0.5, hz + 0.5), Vector3(hx + 0.5, hy + 0.5, hz + 0.5) * 2.0)
		mi.visibility_range_end = 40.0
		add_child(mi)


## A round grey seal with big eyes.
func _seal() -> ArrayMesh:
	var m := Kit.Geo.new()
	m.day = Vector2(0.42, 0.20)
	var back := Kit.C(Kit.PLAIN, 0.38, 0.43, 0.47)
	var belly := Kit.C(Kit.PLAIN, 0.74, 0.75, 0.73)
	body_of(m, [[-0.62, 0.30, 0.02, 0.02], [-0.60, 0.30, 0.08, 0.07], [-0.52, 0.32, 0.15, 0.135], [-0.40, 0.32, 0.165, 0.155], [-0.30, 0.28, 0.165, 0.16], [-0.12, 0.24, 0.24, 0.22], [0.12, 0.21, 0.265, 0.21], [0.36, 0.17, 0.21, 0.165], [0.58, 0.12, 0.11, 0.095], [0.70, 0.09, 0.05, 0.05], [0.74, 0.09, 0.01, 0.01]], 14, back, belly)
	m.dome(Vector3(0, 0.285, -0.60), Vector3(0.075, 0.055, 0.055), 9, 6, belly, -PI * 0.5)
	m.dome(Vector3(0, 0.315, -0.648), Vector3(0.024, 0.017, 0.014), 7, 4, Kit.C(Kit.PLAIN, 0.05, 0.05, 0.06), -PI * 0.5)
	for s: float in [-1.0, 1.0]:
		m.dome(Vector3(s * 0.098, 0.375, -0.535), Vector3(0.034, 0.036, 0.026), 9, 6, Kit.C(Kit.PLAIN, 0.02, 0.02, 0.025), -PI * 0.5)
		m.dome(Vector3(s * 0.104, 0.388, -0.557), Vector3(0.008, 0.008, 0.007), 5, 3, Kit.C(Kit.PLAIN, 0.92, 0.94, 0.95), -PI * 0.5)
		var fl := Transform3D(Basis(Vector3.UP, s * 0.7) * Basis(Vector3(0, 0, 1), s * -0.35), Vector3(s * 0.28, 0.10, -0.12))      # front flippers
		m.obox(fl, Vector3(0.24, 0.028, 0.12), back, 0)
		var hf := Transform3D(Basis(Vector3.UP, s * 0.35), Vector3(s * 0.08, 0.09, 0.80))
		m.obox(hf, Vector3(0.09, 0.024, 0.24), back, 0)
		for q in 3:                                                    # whiskers
			var a := Vector3(s * 0.05, 0.28 - q * 0.012, -0.63)
			m.tube(a, a + Vector3(s * 0.11, 0.02 - q * 0.02, -0.02), 0.0022, 0.001, 3, belly, false, false)
	return m.mesh(Night.room(3))


func _seal_pool(e: Array) -> void:
	var c: Vector3 = e[0]
	var hf: Vector2 = e[1]
	var mesh := _seal()
	for k in 3:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.visibility_range_end = 45.0
		add_child(n)
		_seals.append({"node": n, "c": c, "r": hf, "k": k, "t": k * 2.6})
	var q := PlaneMesh.new()
	q.size = Vector2(hf.x * 2.0 + 0.2, hf.y * 2.0 + 0.15)
	q.material = Night.surface()
	var w := MeshInstance3D.new()
	w.mesh = q
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)
	w.position = c


func _move_seals(dt: float) -> void:
	for s: Dictionary in _seals:
		s["t"] = float(s["t"]) + dt
		var t: float = s["t"]
		var n: MeshInstance3D = s["node"]
		var c: Vector3 = s["c"]
		var r: Vector2 = s["r"]
		if int(s["k"]) == 2:                                          # this one lies on the floe, has a good stretch and looks about
			n.position = c + Vector3(2.75, 0.19, 0.0)
			n.rotation = Vector3(0.10 * maxf(0.0, sin(t * 0.5)), PI * 0.5 + 0.5 * sin(t * 0.21), 0.05 * sin(t * 0.9))
			continue
		var a := t * (0.42 if int(s["k"]) == 0 else -0.36) + float(s["k"]) * 2.0
		var at := Vector3(cos(a) * r.x * 0.44 - 0.9, 0, sin(a) * r.y * 0.52)
		var to := Vector3(-sin(a) * r.x * 0.44, 0, cos(a) * r.y * 0.52) * (1.0 if int(s["k"]) == 0 else -1.0)
		n.position = c + at + Vector3(0, -0.27 + 0.05 * sin(t * 1.7), 0)
		n.rotation = Vector3(0.10 * sin(t * 1.7 + 1.0), atan2(-to.x, -to.z), 0.10 * sin(t * 1.1))


# ================================================================ lights out
func dark(i: int, at_once := false) -> void:
	if i < 0 or i > 2 or off[i]:
		return
	off[i] = true
	if at_once:                                                       # (pictures)
		_feed(0.0, i)
		_power = float(POWER[off.count(true)]) - 0.001
		_town = float(TOWN[off.count(true)])
		return
	var tw := create_tween()
	var now := 1.0
	for e: Array in [[0.30, 0.05], [0.95, 0.06], [0.12, 0.07], [0.12, 0.10], [0.75, 0.05], [0.20, 0.10], [0.42, 0.12], [0.0, 0.55]]:
		tw.tween_method(_feed.bind(i), now, float(e[0]), float(e[1]))
		now = float(e[0])
	tw.tween_callback(func() -> void:
		for l: Array in _lamps[i]:
			(l[0] as Light3D).visible = false)


func _feed(v: float, i: int) -> void:
	Night.level(i, v)
	_on[i] = v
	Night.fed(_on)
	for l: Array in _lamps[i]:
		(l[0] as Light3D).light_energy = float(l[1]) * v
	for b: Dictionary in _beams:
		if int(b["third"]) == i and not b["of"]["broken"]:
			_shine(b, v)


func _process(dt: float) -> void:
	_t += dt
	for b: Dictionary in _beams:
		if float(b["on"]) > 0.05:
			_aim(b)
	_torch_t -= dt
	if _torch_t <= 0.0:
		_torch_t = 0.3
		_share_torches()
	_hold_torches()
	var cam := get_viewport().get_camera_3d()
	if not _seals.is_empty() and cam and cam.global_position.distance_to(_seals[0]["c"]) < 50.0:
		_move_seals(dt)
	var n: int = off.count(true)
	var pw := move_toward(_power, float(POWER[n]), dt * 0.10)
	var tn := move_toward(_town, float(TOWN[n]), dt * 0.12)
	if absf(pw - _power) > 0.0 or absf(tn - _town) > 0.0:
		_power = pw
		_town = tn
		Sky12.show(_power, _town)
		Night.lights(_power)
	# the light from up there: it wanders from green to blue and back, and it's all there is when the lamps are gone
	if _sun == null or not is_instance_valid(_sun):
		_sun = place.get_node_or_null("Sun") as DirectionalLight3D
	if _sun:
		var g := 0.5 + 0.5 * sin(_t * 0.11)
		_sun.light_color = Sky12.MOONLIGHT.lerp(Color(0.46, 1.0, 0.72).lerp(Color(0.58, 0.68, 1.0), g), 0.26 + 0.10 * (_power - 1.0))
		_sun.light_energy = lerpf(0.17, 0.25, _town) + 0.02 * sin(_t * 0.23)
	if _env == null:
		var we := place.get_node_or_null("Sky") as WorldEnvironment
		_env = we.environment if we else null
	if _env:
		_env.ambient_light_energy = lerpf(0.15, Sky12.AMBIENT, _town)
		_env.fog_light_color = Sky12.FOG
	var gm := place.get_parent()
	var falls: Variant = gm.get("weather") if gm else null
	if _env and falls is Node and str((falls as Node).get("kind")) != "":
		var s := float((falls as Node).get("strength"))
		_env.fog_density = Sky12.FOG_THICK + 0.017 * s * s            # snow, but you still see the lights across the fjord
	var eyes: Variant = gm.get("night") if gm else null                 # green eyes: the tube is set for this place. Snow under northern lights
	if eyes is Node and int((eyes as Node).get("mode")) == 1:          # is bright; indoors in the dark it has more to do
		var gain := lerpf(2.3, 1.55, _town)
		var me: Variant = gm.get("me")
		if me is Node3D and place.floor_of((me as Node3D).global_position) >= 0:
			gain = lerpf(2.3, 1.3, _town)
		_tube = lerpf(_tube, gain, minf(1.0, dt * 2.5))
		var tube := (eyes as Node).get("_mat") as ShaderMaterial
		if tube:
			tube.set_shader_parameter("gain", _tube)
	if not _flakes and falls is Node:                                  # flakes shine by themselves: not so white at night
		(falls as Node).set("tint", FLAKES)
		_flakes = true
